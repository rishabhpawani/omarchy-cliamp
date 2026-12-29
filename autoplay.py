#!/usr/bin/env python3
"""Append YouTube's Mix for the playing track to cliamp's queue. 
Usage: autoplay.py YOUTUBE_URL | autoplay.py --play QUERY_OR_URL
       autoplay.py --search QUERY | autoplay.py --add play|next TRACK_JSON
       autoplay.py --start | autoplay.py --resume SESSION_FILE | autoplay.py --save SESSION_FILE |
       autoplay.py --check SESSION_FILE | autoplay.py --load FILE | autoplay.py --store FILE TEXT | autoplay.py --default-output CONFIG_TOML"""
import json, os, re, stat, subprocess, sys, tempfile, threading, time

YT = re.compile(r"(?:youtube\.com/watch\?(?:[^#]*&)?v=|youtu\.be/)([\w-]{11})(?![\w-])")

def video_id(path):
    m = YT.search(path)
    return m.group(1) if m else None

def pick(entries, queued, seed, limit=10):
    seen = {video_id(p) for p in queued} | {seed, None}
    tracks = []
    for e in entries:
        vid, secs = e.get("id"), e.get("duration")
        # no duration means live; over 15 minutes means a compilation
        if vid in seen or not re.fullmatch(r"[\w-]{11}", vid or "") or not secs or secs > 900:
            continue
        seen.add(vid)
        tracks.append({"path": "https://www.youtube.com/watch?v=" + vid,
                       "title": str(e.get("title") or vid)[:200],
                       "artist": str(e.get("channel") or e.get("uploader") or "")[:100],
                       "duration": int(secs), "stream": True})
    return tracks[:limit]

def run(*cmd, timeout=45, limit=8 << 20):
    """A command's output, with a deadline and a size limit."""
    # helpers stay in our process group, so the plugin's timeout(1) stops them with us
    with subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as p:
        expired = threading.Event()
        clock = threading.Timer(timeout, lambda: (expired.set(), p.kill()))
        clock.start()
        try:
            out = p.stdout.read(limit + 1)
            if len(out) > limit:
                p.kill()
            code = p.wait()
        finally:
            clock.cancel()
    if expired.is_set():
        raise subprocess.TimeoutExpired(cmd, timeout)
    if len(out) > limit:
        raise ValueError(cmd[0] + " sent too much")
    if code:
        raise subprocess.CalledProcessError(code, cmd)
    return out.decode(errors="replace")

def succeeds(*cmd):
    try:
        return subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15).returncode == 0
    except subprocess.TimeoutExpired:
        return False

def ytdlp(target):
    return json.loads(run("yt-dlp", "--flat-playlist", "--playlist-end", "25", "-J", "--", target))["entries"]

def main(path):
    seed = video_id(path)
    if not seed:  # never look a local song up online
        return
    entries = ytdlp(f"https://www.youtube.com/watch?v={seed}&list=RD{seed}")
    queue = json.loads(run("cliamp", "queue", "--json"))
    items = queue.get("items") or []
    # the user may have changed the queue while yt-dlp ran
    if not items or queue["index"] != len(items) - 1 or items[-1]["path"] != path:
        return
    tracks = pick(entries, [i["path"] for i in items], seed)
    if not tracks:
        sys.exit("no related tracks")
    run("cliamp", "remote", "call", "queue.add", "--params",
        json.dumps({"tracks": tracks, "if_revision": queue["revision"]}))

def system_rate():
    """PipeWire's sample rate, so cliamp does not resample on the way out."""
    try:
        m = re.search(r"key:'clock\.rate' value:'(\d+)'", run("pw-metadata", "-n", "settings"))
    except (OSError, subprocess.SubprocessError):
        return None
    return m.group(1) if m and 22050 <= int(m.group(1)) <= 192000 else None

def session_tracks(session):
    """The saved queue, reduced to the fields queue.add takes."""
    keep = ("path", "title", "artist", "album", "duration", "stream", "live")
    tracks = [{k: t[k] for k in keep if k in t} for t in session.get("tracks", []) if isinstance(t, dict) and t.get("path")]
    index = session.get("index", 0)
    if not tracks or not isinstance(index, int) or not 0 <= index < len(tracks):
        index = 0
    return tracks, index

def batches(tracks, limit=100_000):
    """queue.add parameters, each small enough to be one command argument (Linux allows 128 KiB)."""
    out, batch, size = [], [], 0
    for track in tracks:
        # surrogateescape: file names need not be valid UTF-8
        length = len(json.dumps(track, ensure_ascii=False).encode(errors="surrogateescape")) + 2
        if length > limit:
            out.append(None)  # cannot be sent at all
            continue
        if size + length > limit:
            out.append(batch)
            batch, size = [], 0
        batch.append(track)
        size += length
    return [b for b in out + [batch] if b]

def replace_queue(call, ready, index):
    """Swap the queue for the saved one without ever being left with neither.

    The new songs go after the old ones, which are removed only once all have
    arrived. Every change requires the queue revision our previous change left,
    so an edit from elsewhere stops us instead of moving the positions under us.
    """
    queue = json.loads(call("state.get"))["queue"]
    old, length, revision = queue["length"], queue["length"], queue["revision"]

    def change(method, params):
        nonlocal length, revision
        reply = json.loads(call(method, {**params, "if_revision": revision}))
        length, revision = reply["state"]["queue"]["length"], reply["state"]["queue"]["revision"]

    try:
        for batch in ready:
            change("queue.add", {"tracks": batch})
        if length != old + sum(map(len, ready)):
            raise ValueError("the saved queue did not arrive whole")
    except BaseException:
        # take back what we added; refused, and left alone, if the queue moved on
        for i in reversed(range(old, length)):
            change("queue.remove", {"index": i})
        raise
    for i in reversed(range(old)):
        change("queue.remove", {"index": i})
    change("queue.play", {"index": index})

def resume(path):
    session = json.loads(read_own(path))
    tracks, index = session_tracks(session)
    ready = batches(tracks)
    sendable = [t for batch in ready for t in batch]
    if sendable != tracks:
        index = next((i for i, t in enumerate(sendable) if t == tracks[index]), 0)
    tracks = sendable
    if not tracks:
        sys.exit("nothing to resume")
    start()
    call = lambda method, params=None: run("cliamp", "remote", "call", method,
                                           *(["--params", json.dumps(params, ensure_ascii=False)] if params else []))
    replace_queue(call, ready, index)
    position = int(session.get("position") or 0)
    if position < 5:
        return
    for _ in range(100):
        player = json.loads(call("state.get"))["player"]
        if player["seekable"] and not player["buffering"]:
            # best effort: a stream that refuses to seek just plays from the start
            succeeds("cliamp", "remote", "call", "player.seek", f"position={position}")
            return
        time.sleep(0.2)

def replace_file(path, text, mode=0o600):
    """Publish a file in one step; it has its permissions before it has its name."""
    fd, temp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".cliamp-")  # created 0600
    try:
        with os.fdopen(fd, "w") as f:
            os.fchmod(f.fileno(), mode)
            f.write(text)
        os.replace(temp, path)
    except BaseException:
        os.unlink(temp)
        raise

def read_own(path, limit=8 << 20):
    """One of the plugin's own files: a regular file of this user, never through a link."""
    fd = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    with os.fdopen(fd, "rb") as f:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or info.st_uid != os.getuid() or info.st_nlink != 1:
            raise PermissionError(path + " is not the plugin's own file")
        os.fchmod(fd, 0o600)  # older versions left it readable by others
        data = f.read(limit + 1)
    if len(data) > limit:
        raise ValueError(path + " is too large")
    return data.decode()

def store(path, text):
    """Replaces whatever is at the path, so a link there is never written through."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    replace_file(path, text)

def save(path):
    """What is playing, with its file paths and titles, for this user only."""
    call = lambda method, params=None: json.loads(run("cliamp", "remote", "call", method, *(["--params", json.dumps(params)] if params else [])))
    state = call("state.get")
    index, revision = state["queue"]["index"], state["queue"]["revision"]
    # shortcut: keeps at most 500 songs around the current one; raise the pages if anyone needs more
    first, items = max(0, index - 100), []
    for offset in range(first, first + 500, 50):  # small pages: cliamp refuses replies over 1 MiB
        reply = call("queue.list", {"offset": offset, "limit": 50})
        if reply["revision"] != revision:
            sys.exit("the queue changed while it was read")  # the next save gets it
        page = reply.get("items") or []
        items += page
        if len(page) < 50:
            break
    at = index - first
    if not 0 <= at < len(items):
        sys.exit("nothing to save")
    store(path, json.dumps({"tracks": items, "index": at, "position": state["player"]["position"]}))

def without_device(config):
    """cliamp's config minus the saved output device, so it follows the system again."""
    return re.sub(r"(?m)^audio_device\s*=.*\n?", "", config)

def default_output(path):
    run("cliamp", "remote", "call", "device.set", "--params",
        json.dumps({"name": run("pactl", "get-default-sink").strip()}))
    rewrite(path, without_device)

def rewrite(path, change):
    """Replace a file through a new, unguessable temporary file beside it."""
    path = os.path.realpath(path)  # a symlinked config stays a symlink
    with open(path) as f:
        text = f.read((1 << 20) + 1)
    if len(text) > 1 << 20:
        raise ValueError(path + " is too large")
    text = change(text)
    replace_file(path, text, os.stat(path).st_mode & 0o777)

def start():
    """Start cliamp without a terminal if it is not running."""
    up = lambda: succeeds("cliamp", "status")
    if up():
        return
    # bin/yt-dlp goes first on the player's PATH only, for faster song starts
    fast = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bin")
    rate = system_rate()
    player = subprocess.Popen(["cliamp", "--daemon", *(["--sample-rate", rate] if rate else [])], start_new_session=True,
                     env={**os.environ, "PATH": fast + os.pathsep + os.environ.get("PATH", "")},
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    deadline = time.monotonic() + 10  # well inside the plugin's own timeout
    while time.monotonic() < deadline:
        # its default list loads just after it answers; adding earlier would put ours ahead of it
        if up() and json.loads(run("cliamp", "queue", "--json")).get("items"):
            return
        time.sleep(0.1)
    if not up():
        player.kill()  # it runs in its own session, so nothing else would stop it
        sys.exit("cliamp did not start")

def search(query):
    return pick(ytdlp("ytsearch8:" + query), [], None, limit=8)

def add(mode, track):
    start()
    run("cliamp", "remote", "call", "queue.add", "--params",
        json.dumps({"tracks": [json.loads(track)], mode: True}))

def play(query):
    if query.startswith(("https://", "http://")):
        params = {"paths": [query]}
    else:
        tracks = pick(ytdlp("ytsearch5:" + query), [], None, limit=1)
        if not tracks:
            sys.exit("nothing found")
        params = {"tracks": tracks}
    start()
    run("cliamp", "remote", "call", "queue.add", "--params", json.dumps({**params, "play": True}))

if __name__ == "__main__":
    if sys.argv[1] == "--default-output":
        default_output(sys.argv[2])
    elif sys.argv[1] == "--save":
        save(sys.argv[2])
    elif sys.argv[1] == "--check":
        sys.exit(0 if read_own(sys.argv[2]) else 1)
    elif sys.argv[1] == "--load":
        print(read_own(sys.argv[2], 65536))
    elif sys.argv[1] == "--store":
        store(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == "--resume":
        resume(sys.argv[2])
    elif sys.argv[1] == "--start":
        start()
    elif sys.argv[1] == "--play":
        play(sys.argv[2])
    elif sys.argv[1] == "--search":
        print(json.dumps(search(sys.argv[2])))
    elif sys.argv[1] == "--add" and sys.argv[2] in ("play", "next"):
        add(sys.argv[2], sys.argv[3])
    else:
        main(sys.argv[1])
