#!/usr/bin/env python3
"""Append YouTube's Mix for the playing track to cliamp's queue. 
Usage: autoplay.py PATH TITLE ARTIST | autoplay.py --play QUERY_OR_URL
       autoplay.py --search QUERY | autoplay.py --add play|next TRACK_JSON"""
import json, os, re, subprocess, sys, time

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

def run(*cmd):
    return subprocess.run(cmd, capture_output=True, text=True, check=True, timeout=45).stdout

def ytdlp(target):
    return json.loads(run("yt-dlp", "--flat-playlist", "--playlist-end", "25", "-J", "--", target))["entries"]

def main(path, title, artist):
    seed = video_id(path) or ytdlp("ytsearch1:" + f"{artist} {title}".strip())[0]["id"]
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

def start():
    """Start cliamp without a terminal if it is not running."""
    up = lambda: subprocess.run(["cliamp", "status"], capture_output=True).returncode == 0
    if up():
        return
    # bin/yt-dlp goes first on the player's PATH only, for faster song starts
    fast = os.path.join(os.path.dirname(os.path.abspath(__file__)), "bin")
    subprocess.Popen(["cliamp", "--daemon"], start_new_session=True,
                     env={**os.environ, "PATH": fast + os.pathsep + os.environ.get("PATH", "")},
                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(50):
        # its default list loads just after it answers; adding earlier would put ours ahead of it
        if up() and json.loads(run("cliamp", "queue", "--json")).get("items"):
            return
        time.sleep(0.1)
    if not up():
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
    if sys.argv[1] == "--start":
        start()
    elif sys.argv[1] == "--play":
        play(sys.argv[2])
    elif sys.argv[1] == "--search":
        print(json.dumps(search(sys.argv[2])))
    elif sys.argv[1] == "--add" and sys.argv[2] in ("play", "next"):
        add(sys.argv[2], sys.argv[3])
    else:
        main(*sys.argv[1:4])
