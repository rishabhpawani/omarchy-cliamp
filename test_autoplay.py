from autoplay import pick, video_id

A, B, C = "aaaaaaaaaaa", "bbbbbbbbbbb", "ccccccccccc"
assert video_id("https://www.youtube.com/watch?v=" + A) == A
assert video_id("https://music.youtube.com/watch?list=x&v=" + A) == A
assert video_id("https://youtu.be/" + B) == B
assert video_id("/home/me/song.flac") is None

e = lambda i, d=200: {"id": i, "duration": d, "title": "<b>t</b>"}
got = pick([e(A), e(B), e(C), e(C), e("short"), e("ddddddddddd", None), e("eeeeeeeeeee", 3600)],
           ["https://youtu.be/" + B], A)
assert [t["path"][-11:] for t in got] == [C]
print("ok")

# the wrapper only takes over resolving and streaming a YouTube song
import os
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "bin", "yt-dlp")).read()
ns = {}
exec("def plays_youtube" + src.split("def plays_youtube")[1].split("\nif plays_youtube")[0], ns)
y = "https://www.youtube.com/watch?v=" + A
assert ns["plays_youtube"](["-f", "x", "-o", "-", "--", y])
assert ns["plays_youtube"](["-f", "x", "--simulate", "--print", "urls", "--", y])
assert not ns["plays_youtube"](["--flat-playlist", "-j", "--", y])
assert not ns["plays_youtube"](["-f", "x", "-o", "-", "--", "https://soundcloud.com/a/b"])
print("wrapper ok")

from autoplay import session_tracks

assert session_tracks({"tracks": [{"path": "a", "junk": 1}, {"title": "no path"}], "index": 9}) == ([{"path": "a"}], 0)
assert session_tracks({"tracks": [{"path": "a"}, {"path": "b"}], "index": 1})[1] == 1
assert session_tracks({}) == ([], 0)
print("session ok")

from autoplay import without_device

assert without_device('theme = "x"\naudio_device = "a"\n[s]\nk = 1\n') == 'theme = "x"\n[s]\nk = 1\n'
assert without_device("theme = 1\n") == "theme = 1\n"
print("output ok")

import subprocess, sys
import autoplay

assert autoplay.run("echo", "hi") == "hi\n"
for args, kw, error in ((["yes"], {"limit": 1000}, ValueError),
                        (["sh", "-c", "sleep 9"], {"timeout": 0.3}, subprocess.TimeoutExpired),
                        (["false"], {}, subprocess.CalledProcessError)):
    try:
        autoplay.run(*args, **kw)
        raise AssertionError(args)
    except error:
        pass
# a local song is never looked up online
autoplay.ytdlp = lambda target: sys.exit("looked up " + target)
autoplay.main("/home/me/song.flac")
print("limits ok")

import os, tempfile
with tempfile.TemporaryDirectory() as d:
    victim, config = os.path.join(d, "victim"), os.path.join(d, "config.toml")
    open(victim, "w").write("keep")
    open(config, "w").write('audio_device = "a"\nk = 1\n')
    os.symlink(victim, config + ".tmp")  # a planted link is left alone
    autoplay.rewrite(config, autoplay.without_device)
    assert open(victim).read() == "keep" and open(config).read() == "k = 1\n"
    assert sorted(os.listdir(d)) == ["config.toml", "config.toml.tmp", "victim"]
print("rewrite ok")

with tempfile.TemporaryDirectory() as d:
    path = os.path.join(d, "session.json")
    open(path, "w").write("old"); os.chmod(path, 0o644)
    autoplay.replace_file(path, "new")
    assert open(path).read() == "new" and os.stat(path).st_mode & 0o777 == 0o600
    real, autoplay.os.fchmod = os.fchmod, lambda *a: (_ for _ in ()).throw(PermissionError())
    try:
        autoplay.replace_file(path, "secret")
        raise AssertionError("published without permissions")
    except PermissionError:
        pass
    finally:
        autoplay.os.fchmod = real
    assert open(path).read() == "new" and os.listdir(d) == ["session.json"]
print("private session ok")

with tempfile.TemporaryDirectory() as d:
    victim, link, hard = (os.path.join(d, n) for n in ("victim", "link", "hard"))
    open(victim, "w").write("keep"); os.chmod(victim, 0o644)
    os.symlink(victim, link)
    for path in (link, hard):
        if path == hard:
            os.link(victim, hard)
        try:
            autoplay.read_own(path)
            raise AssertionError("followed " + path)
        except OSError:
            pass
    assert os.stat(victim).st_mode & 0o777 == 0o644
    autoplay.store(link, "new")  # replaces the link, not its target
    assert open(victim).read() == "keep" and not os.path.islink(link) and autoplay.read_own(link) == "new"
print("own files ok")

big = [{"path": "/m/%d" % i, "title": "\u0416" * 2000} for i in range(100)] + [{"path": "x" * 200000}]
made = autoplay.batches(big)
assert [t for b in made for t in b] == big[:-1]  # order kept, the unsendable one left out
assert all(len(__import__("json").dumps({"tracks": b}, ensure_ascii=False).encode()) < 131072 for b in made)
assert autoplay.batches([{"path": "/m/\udcff"}])
print("batches ok")

import json
def player(fail_at=None, edit_at=None):
    queue, state, calls = ["old1", "old2"], {"revision": 1}, []
    def call(method, params=None):
        if method != "state.get":
            calls.append(method)
            if len(calls) == edit_at:  # someone else changes the queue
                queue.insert(0, "theirs")
                state["revision"] += 1
            if params["if_revision"] != state["revision"]:
                raise subprocess.CalledProcessError(1, "conflict")
            if method == "queue.add":
                if len(calls) == fail_at:
                    raise subprocess.TimeoutExpired("cliamp", 1)
                queue.extend(params["tracks"])
            elif method == "queue.remove":
                del queue[params["index"]]
            state["revision"] += 1
        now = {"length": len(queue), "revision": state["revision"]}
        return json.dumps({"queue": now} if method == "state.get" else {"state": {"queue": now}})
    return queue, call

def fails(call):
    try:
        autoplay.replace_queue(call, [["a", "b"], ["c"]], 2)
    except (subprocess.TimeoutExpired, subprocess.CalledProcessError):
        return True
    return False

queue, call = player()
assert not fails(call) and queue == ["a", "b", "c"]
queue, call = player(fail_at=2)
assert fails(call) and queue == ["old1", "old2"]
# an edit during the upload or the removal stops us, and their song survives
for at in (2, 3, 4, 5):
    queue, call = player(edit_at=at)
    assert fails(call) and "theirs" in queue, (at, queue)
    assert at == 5 or "old1" in queue, (at, queue)  # by call 5 the old songs are rightly gone
print("resume keeps the queue ok")
