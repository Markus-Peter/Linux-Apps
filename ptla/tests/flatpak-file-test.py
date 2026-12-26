#!/usr/bin/env python3
"""A developer's own Flatpak file (way "flatpak-bundle"), with a stand-in for flatpak that refuses what the real one refuses
without the admin password (Markus's TUXEDO, 2026-12-26).   python3 tests/flatpak-file-test.py"""
import hashlib, io, json, os, sys, tempfile
from contextlib import redirect_stdout
from pathlib import Path

T = Path(tempfile.mkdtemp())
os.environ.update(HOME=str(T), LANG="C", LANGUAGE="", JOURNAL_STREAM="test")
for k in ("XDG_STATE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
    os.environ.pop(k, None)
(T / "bin").mkdir()
(T / "bin/flatpak").write_text(f'''#!/usr/bin/env python3
import json, sys
from pathlib import Path
D = Path("{T}/fp.json"); s = json.loads(D.read_text()) if D.exists() else {{"user": {{}}, "system": {{}}, "remotes": [], "calls": []}}
a = sys.argv[1:]; s["calls"].append(" ".join(a)); where = "user" if "--user" in a else "system"; rc = 0
if a[0] == "list":
    for i, v in s[where].items(): print(i + ("\\t" + v if any("version" in x for x in a) else ""))
elif a[0] == "remote-add":
    if where == "system": print("error: not allowed for user"); rc = 1
    elif "flathub" not in s["remotes"]: s["remotes"].append("flathub")
elif a[0] == "install" and "flathub" in a:
    if s.get("admin", True) or "--noninteractive" not in a: s[where][a[-1]] = "1"
    else: print("error: Flatpak system operation Deploy not allowed for user"); rc = 1
elif a[0] == "install":
    f = Path(a[-1]).read_text()
    if where == "system": print("error: Flatpak system operation ConfigureRemote not allowed for user"); rc = 1
    elif f == "broken": print("error: The runtime org.example.Platform was not found"); rc = 1
    elif s[where].get("org.example.App") and "--reinstall" not in a: print("error: org.example.App is already installed"); rc = 1
    else: s[where]["org.example.App"] = f; print("Installing 1/1")
D.write_text(json.dumps(s)); sys.exit(rc)
''')
(T / "bin/flatpak").chmod(0o755)
os.environ["PATH"] = f"{T}/bin:{os.environ['PATH']}"
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "libexec"))
import ways  # noqa: E402

W = {"method": "flatpak-bundle", "id": "org.example.App", "repo": "example/app"}
A = {"name": "Example", "way": W}
latest, bad, sent = "v1.0", False, []


def release(repo, pattern):
    data = "broken" if bad else latest.lstrip("v")
    return {"tag_name": latest}, {"name": "x64.flatpak", "browser_download_url": "https://github.com/x", "digest": "sha256:" + hashlib.sha256(data.encode()).hexdigest()}


def download(url, dest, key, label=""):
    data = "broken" if bad else latest.lstrip("v")
    Path(dest).write_text(data)
    return hashlib.sha256(data.encode()).hexdigest()


ways.bundle_release, ways.download, ways.notify = release, download, lambda t, x: sent.append(x)
ways.has_gearlever = lambda: False
fail = 0


def fp(**kw):
    p = T / "fp.json"
    s = json.loads(p.read_text()) if p.exists() else {"user": {}, "system": {}, "remotes": [], "calls": []}
    s.update(kw); p.write_text(json.dumps(s)); return s


def ok(what, good, more=""):
    global fail
    print(("ok    " if good else "FAIL  ") + what + ("" if good else f": {more}"))
    fail |= not good


def quiet(f, *a, **k):
    b = io.StringIO()
    with redirect_stdout(b):
        r = f(*a, **k)
    return r, b.getvalue()


def update():
    return quiet(ways.update_all, lambda k: A if k == "example" else None, [("example", A)])


r, _ = quiet(ways.install_flatpak_bundle, "example", A, W)
s = fp()
ok("installs without a password, for this user", r[0] == 0 and s["user"] == {"org.example.App": "1.0"}, r)
ok("nothing system-wide was tried", not any(c.startswith(("install --system", "remote-add --system")) for c in s["calls"]), s["calls"])
ok("the runtime's source is there for this user", s["remotes"] == ["flathub"])
fp(calls=[]); update(); ok("daily update, same version: nothing installed", not any(c.startswith("install") for c in fp()["calls"]))
latest = "v2.0"; r, _ = update()
ok("daily update brings the new version", fp()["user"] == {"org.example.App": "2.0"} and r == ["Example v2.0"] and sent == ["Example v2.0"], r)
fp(user={}); latest = "v3.0"; update()
ok("removed in Discover: it stays away", fp()["user"] == {} and "example" not in ways.record(), ways.record())
fp(user={"org.example.App": "3.0"}, calls=[]); r, _ = update()
ok("installed by hand and new: taken over, not downloaded", ways.record()["example"]["version"] == "v3.0" and not any(c.startswith("install") for c in fp()["calls"]), ways.record())
ways.remember("example", None); latest = "v4.0"; update()
ok("installed by hand and old: taken over and updated", fp()["user"] == {"org.example.App": "4.0"} and ways.record()["example"]["version"] == "v4.0")
ways.remember("example", None); fp(user={}, system={"org.example.App": "1.0"}); r, _ = quiet(ways.install_flatpak_bundle, "example", A, W)
ok("installed for everyone: no second copy", r[0] == 1 and "everyone" in r[1] and fp()["user"] == {}, r)
fp(system={}); bad = True; r, _ = quiet(ways.install_flatpak_bundle, "example", A, W)
ok("a failure shows Flatpak's own reason", r[0] == 1 and r[1].endswith("The runtime org.example.Platform was not found"), r)
bad = False
fp(system={}, calls=[], admin=True); r, _ = quiet(ways.flatpak_system, ["install", "flathub", "org.kde.kate"], "kate")
ok("Flathub app, admin user: at once, no question", r == 0 and len(fp()["calls"]) == 1, fp()["calls"])
fp(system={}, calls=[], admin=False); r, t = quiet(ways.flatpak_system, ["install", "flathub", "org.kde.kate"], "kate")
ok("Flathub app, user without admin rights: Flatpak may ask", r == 0 and "admin password" in t and "org.kde.kate" in fp()["system"], t)
sys.exit(fail)
