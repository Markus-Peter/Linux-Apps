"""PTLA-portal – the install ways beyond Flatpak / Homebrew / home installs (2026-12-20):

  appimage   from a GitHub release (sha256 = GitHub's asset digest or the release's checksum file)
             or a vendor's fixed URL; Gear Lever integrates it (menu entry, updates)
  script     a vendor's official installer, saved to a file first and run without a terminal
             (stdin closed, so every question it asks is answered "no")
  npm        a global npm package into ~/.local, with Homebrew's Node
  quadlet    an official container image as the user's own Podman service (Podman Quadlet)
  flatpak-bundle  a developer's own .flatpak file (apps not on Flathub, e.g. Subtitle Edit): the
             newest GitHub release (or a file pinned by URL + SHA-256), installed for this user –
             system-wide it needs the admin password, also for every update; its runtime comes from Flathub

Everything goes into the home folder; nothing asks for the admin password.
Every step prints "@@app <key> line <text>" so the window shows it.
"""
import codecs
import hashlib
import json
import os
import re
import select
import shutil
import subprocess
import syslog
import time
import urllib.request
from pathlib import Path

HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state") / "avola"
APPS = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "applications"
QUADLETS = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "containers/systemd"
RECORD = STATE / "ptla-installed.json"
APPIMAGES = HOME / "AppImages"                       # Gear Lever's default folder
GEARLEVER = "it.mijorus.gearlever"
BREW_BIN = Path("/home/linuxbrew/.linuxbrew/bin")
UA = {"User-Agent": "PTLA-portal (Avola OS)", "Accept": "application/vnd.github+json"}


# --- translations (Markus 2026-12-23) ------------------------------------------------------------
# The catalogue and the progress lines in the desktop's language: catalogue/i18n/<lang>.json maps the
# English text to the translation ({"English": "Übersetzung"}); a text that is missing stays English.
# The language: LANGUAGE (KDE sets it from System Settings → Region & Language), LC_ALL, LC_MESSAGES, LANG.
def languages():
    out = []
    for var in ("LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"):
        for part in (os.environ.get(var) or "").split(":"):
            code = part.split(".")[0].split("@")[0]
            if not code or code in ("C", "POSIX"):
                continue
            for c in (code, code.split("_")[0]):
                if c not in out:
                    out.append(c)
        if out and var == "LANGUAGE":
            break
    return out


_TR = None


def T(text):
    """The translation of a text (English when there is none)."""
    global _TR
    if _TR is None:
        _TR = {}
        here = Path(__file__).resolve().parent
        dirs = [Path(os.environ.get("PTLA_DATA") or "/usr/share/ptla") / "catalogue/i18n",
                here.parent / "catalogue/i18n"]
        for lang in reversed(languages()):            # the first language wins
            for d in dirs:
                try:
                    _TR.update(json.loads((d / f"{lang}.json").read_text()))
                    break
                except (OSError, ValueError):
                    continue
    return _TR.get(text, text) if text else text


def say(key, state, text=""):
    """A step for the window – and for the journal, so a failure can be looked up later (journalctl -t ptla; 2026-12-26)."""
    print(f"@@app {key} {state} {text}", flush=True)
    if not os.environ.get("JOURNAL_STREAM") and not re.search(r"\d ?%", text):     # a service's output is there anyway
        syslog.openlog("ptla")
        syslog.syslog(syslog.LOG_WARNING if state == "failed" else syslog.LOG_INFO, f"{key} {state} {text}".strip())


# --- what went wrong, and Flathub (Markus 2026-12-25: a new laptop without internet at the first start never got
# Flathub, and PTLA only said "stopped (code 1)") -------------------------------------------------------
FLATHUB = "https://dl.flathub.org/repo/flathub.flatpakrepo"
LAST = {}                                            # key → the last line a command printed


def why(key, code):
    """The reason to show: the command's own last line, else the exit code."""
    line = re.sub(r"^(error|F|E)\s*:\s*", "", LAST.get(key, ""), flags=re.I).strip()
    if re.search(r"resolve host|could not connect|network is unreachable|timed? ?out", line, re.I):
        return T("No internet connection, or the server can't be reached. Try again when you are online.")
    return line[:160] or T("stopped (code {code})").format(code=code)


def ensure_flathub(key):
    """Flathub as the system's Flatpak source, if it is missing or switched off (Avola adds it by itself after the
    start, but only once there is internet). Flatpak asks for the password itself. Returns True when it is there."""
    def remotes(*opt):
        r = subprocess.run(["flatpak", "remotes", "--system", "--columns=name", *opt], capture_output=True, text=True)
        return r.stdout.split()
    if "flathub" in remotes():
        return True
    say(key, "line", T("Flathub is not set up yet – setting it up first"))
    if "flathub" in remotes("--show-disabled"):
        code = run(["flatpak", "remote-modify", "--system", "--enable", "flathub"], key)
    else:
        code = run(["flatpak", "remote-add", "--system", "--if-not-exists", "flathub", FLATHUB], key)
    return code == 0


def run(cmd, key, env=None, stdin=subprocess.DEVNULL):
    """Run a command, pass each output line on; returns the exit code. A program that the command leaves running in the
    background can keep the output open for ever (Dropbox, Markus's laptop 2026-12-25: the whole queue stood still) –
    so once the command itself has ended, reading stops after two quiet seconds."""
    LAST.pop(key, None)
    try:
        p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, stdin=stdin, env=env)
    except OSError as e:
        LAST[key] = str(e)
        say(key, "line", str(e))
        return 127
    decode = codecs.getincrementaldecoder("utf-8")("replace").decode
    rest, last, ended = "", "", None

    def show(line):
        nonlocal last
        line = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", line).strip()
        if line and line != last:
            last = LAST[key] = line
            say(key, "line", line[-160:])

    fd = p.stdout.fileno()
    while True:
        if select.select([fd], [], [], 0.5)[0]:
            data = os.read(fd, 65536)
            if not data:
                break
            *lines, rest = (rest + decode(data)).replace("\r", "\n").split("\n")
            for line in lines:
                show(line)
            if ended is None or time.monotonic() - ended < 10:      # a chatty background program: 10 s at most
                continue
        if p.poll() is not None:
            ended = ended or time.monotonic()
            if time.monotonic() - ended >= 2:
                break
    show(rest)
    p.stdout.close()
    return p.wait()


def flatpak_system(args, key):
    """A system-wide Flatpak step from the window. People with admin rights need no password for Flathub apps (Flatpak's own
    polkit rule); for everyone else Flatpak refuses at once because of --noninteractive – then it runs again and may ask."""
    code = run(["flatpak", *args[:1], "--system", "-y", "--noninteractive", *args[1:]], key)
    if code and "not allowed for user" in LAST.get(key, ""):
        say(key, "line", T("This account needs the admin password for that – asking for it"))
        code = run(["flatpak", *args[:1], "--system", "-y", *args[1:]], key)
    return code


# --- PTLA's own record of what it installed these ways -----------------------------------------
def record():
    try:
        return json.loads(RECORD.read_text())
    except (OSError, ValueError):
        return {}


def remember(key, info):
    r = record()
    if info is None:
        r.pop(key, None)
    else:
        r[key] = info
    STATE.mkdir(parents=True, exist_ok=True)
    tmp = RECORD.with_suffix(".tmp")
    tmp.write_text(json.dumps(r, indent=1) + "\n")
    tmp.replace(RECORD)


# --- Gear Lever --------------------------------------------------------------------------------
def gearlever(*args):
    return ["flatpak", "run", GEARLEVER, *args]


def has_gearlever():
    return shutil.which("flatpak") and subprocess.run(
        ["flatpak", "info", GEARLEVER], capture_output=True).returncode == 0


def gearlever_list():
    """[{name, path, desktop_id}] of every integrated AppImage (Gear Lever's own list)."""
    if not has_gearlever():
        return []
    try:
        r = subprocess.run(gearlever("--list-installed", "--json"), capture_output=True, text=True, timeout=60)
        start = r.stdout.find("{")
        return json.loads(r.stdout[start:]).get("installed", []) if start >= 0 else []
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return []


def fuse2():
    """Old-style AppImages (Electron's) need libfuse.so.2; Avola mini may not have it."""
    for d in ("/usr/lib64", "/usr/lib", "/lib64"):
        if Path(d, "libfuse.so.2").exists():
            return True
    return False


# --- downloading ------------------------------------------------------------------------------
def fetch_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=30) as r:
        return json.loads(r.read().decode())


def download(url, dest, key, label="Downloading"):
    """Download with progress lines; returns the sha256 of what arrived."""
    h = hashlib.sha256()
    req = urllib.request.Request(url, headers={"User-Agent": UA["User-Agent"]})
    with urllib.request.urlopen(req, timeout=60) as r, open(dest, "wb") as f:
        total = int(r.headers.get("Content-Length") or 0)
        got, last = 0, 0.0
        while True:
            chunk = r.read(1 << 20)
            if not chunk:
                break
            f.write(chunk)
            h.update(chunk)
            got += len(chunk)
            now = time.monotonic()
            if now - last > 0.7:
                last = now
                mb = got / 1e6
                say(key, "line", f"{label} · {mb:.0f} MB" + (f" of {total / 1e6:.0f} MB · {got * 100 // total} %" if total else ""))
    return h.hexdigest()


ARCH_BAD = re.compile(r"(aarch64|arm64|armhf|armv7|i386|i686)", re.I)
ARCH_GOOD = re.compile(r"(x86[_-]64|amd64|x64)", re.I)


def pick_asset(assets, pattern=None):
    imgs = [a for a in assets if a.get("name", "").lower().endswith(".appimage")
            and not ARCH_BAD.search(a["name"])]
    if pattern:
        imgs = [a for a in imgs if re.search(pattern, a["name"])] or imgs
    imgs.sort(key=lambda a: (not ARCH_GOOD.search(a["name"]), len(a["name"])))
    return imgs[0] if imgs else None


def github_release(repo, pattern=None):
    """The newest release of repo that has a Linux x86-64 AppImage (stable first, else the newest
    pre-release). Returns (release, asset)."""
    try:
        rel = fetch_json(f"https://api.github.com/repos/{repo}/releases/latest")
        a = pick_asset(rel.get("assets", []), pattern)
        if a:
            return rel, a
    except Exception:
        pass
    for rel in fetch_json(f"https://api.github.com/repos/{repo}/releases?per_page=15"):
        if rel.get("draft"):
            continue
        a = pick_asset(rel.get("assets", []), pattern)
        if a:
            return rel, a
    return None, None


def expected_sha(rel, asset):
    """sha256 GitHub keeps for every uploaded file (asset "digest"), else the release's own
    checksum file (SHA256SUMS, *.sha256, checksums.txt)."""
    d = asset.get("digest") or ""
    if d.startswith("sha256:"):
        return d.split(":", 1)[1].lower(), "GitHub's checksum of the release file"
    for a in rel.get("assets", []):
        n = a["name"].lower()
        if n in (asset["name"].lower() + ".sha256", asset["name"].lower() + ".sha256sum") or \
                re.search(r"(sha256sums|checksums?)(\.txt)?$", n):
            try:
                with urllib.request.urlopen(urllib.request.Request(
                        a["browser_download_url"], headers={"User-Agent": UA["User-Agent"]}), timeout=30) as r:
                    txt = r.read().decode(errors="replace")
            except Exception:
                continue
            for line in txt.splitlines():
                m = re.match(r"([0-9a-fA-F]{64})\s+\*?(.+)$", line.strip())
                if m and (m.group(2).strip() == asset["name"] or n.endswith(".sha256")):
                    return m.group(1).lower(), f"the release's {a['name']}"
            m = re.search(r"\b([0-9a-fA-F]{64})\b", txt)
            if m and n.endswith((".sha256", ".sha256sum")):
                return m.group(1).lower(), f"the release's {a['name']}"
    return None, None


def update_url(repo, name):
    """Gear Lever's GitHub update source: the file name with the version replaced by *."""
    pat = re.sub(r"v?\d+(?:\.\d+)+(?:-(?:rc|beta|alpha|pre|nightly)[0-9A-Za-z.]*)?", "*", name)
    return f"https://github.com/{repo}/releases/download/*/{pat}"


def integrate(path, key, upd=None):
    cmd = gearlever("--integrate", str(path), "-y", "--replace")
    if upd:
        cmd += ["--update-url", upd]
    return run(cmd, key)


def find_integrated(before, name_hint):
    """The Gear Lever entry that is new (or matches the app's name)."""
    now = gearlever_list()
    old = {e.get("path") for e in before}
    new = [e for e in now if e.get("path") not in old]
    if new:
        return new[0]
    hint = re.sub(r"[^a-z0-9]", "", name_hint.lower())
    for e in now:
        if hint and hint in re.sub(r"[^a-z0-9]", "", (e.get("name") or "").lower() + Path(e.get("path", "")).name.lower()):
            return e
    return None


def no_fuse_fix(entry, key):
    """Without FUSE 2: the menu entry runs the AppImage by unpacking it each start (slower, but it
    starts). Only the Exec lines of the entry Gear Lever wrote are changed."""
    if fuse2() or not entry or not entry.get("desktop_id"):
        return
    f = APPS / entry["desktop_id"]
    if not f.is_file():
        return
    txt = f.read_text()
    new = re.sub(r"^Exec=(?!env APPIMAGE_EXTRACT_AND_RUN)", "Exec=env APPIMAGE_EXTRACT_AND_RUN=1 ", txt, flags=re.M)
    if new != txt:
        f.write_text(new)
        say(key, "line", T("No FUSE 2 on this system – the app unpacks itself at each start (a little slower)"))


def install_appimage(key, a, w):
    name = a["name"]
    if not has_gearlever():
        say(key, "line", T("Gear Lever is missing – installing it first"))
        code = 0 if ensure_flathub(key) else 1
        code = code or flatpak_system(["install", "flathub", GEARLEVER], key)
        if code:
            return 1, T("Gear Lever could not be installed: {why}").format(why=why(key, code))
    APPIMAGES.mkdir(parents=True, exist_ok=True)
    tmpdir = APPIMAGES / ".ptla-download"
    tmpdir.mkdir(exist_ok=True)
    note = ""
    if w.get("repo"):
        say(key, "line", T("Looking up the newest release of {repo}").format(repo=w['repo']))
        try:
            rel, asset = github_release(w["repo"], w.get("asset"))
        except Exception as e:
            return 1, f"GitHub didn't answer ({e})"
        if not asset:
            return 1, "the newest releases have no Linux AppImage"
        want, how = expected_sha(rel, asset)
        if not want:
            return 1, "the release publishes no checksum – not installed"
        dest = tmpdir / asset["name"]
        got = download(asset["browser_download_url"], dest, key)
        if got != want:
            dest.unlink(missing_ok=True)
            return 1, "checksum does not match – the download was deleted"
        say(key, "line", T("Checksum OK ({how}) · {version}").format(how=how, version=rel.get('tag_name', '')))
        upd = update_url(w["repo"], asset["name"])
        version = rel.get("tag_name", "")
    else:
        dest = tmpdir / (w.get("file") or re.sub(r"[^A-Za-z0-9]+", "-", name) + ".AppImage")
        download(w["url"], dest, key)
        note = w.get("note", "")
        upd, version = w.get("update_url"), ""
    dest.chmod(0o755)
    before = gearlever_list()
    code = integrate(dest, key, upd)
    shutil.rmtree(tmpdir, ignore_errors=True)
    if code:
        return code, "Gear Lever could not add it"
    entry = find_integrated(before, name)
    no_fuse_fix(entry, key)
    remember(key, {"way": "appimage", "name": name, "path": (entry or {}).get("path", ""),
                   "version": version, "source": w.get("repo") or w.get("url")})
    return 0, note or "in the app menu · Gear Lever keeps it updated"


# --- a developer's own Flatpak bundle (Markus 2026-12-22: Subtitle Edit is not on Flathub) -------
def bundle_release(repo, pattern):
    """The newest stable release of repo and its .flatpak file (pattern: a regex for its name)."""
    rel = fetch_json(f"https://api.github.com/repos/{repo}/releases/latest")
    for x in rel.get("assets", []):
        if x.get("name", "").endswith(".flatpak") and re.search(pattern or r"x86[_-]?64|x64", x["name"]):
            return rel, x
    return rel, None


def flatpak_has(app_id, where):
    """Is the app installed there ("user" | "system")?"""
    r = subprocess.run(["flatpak", "list", "--app", f"--{where}", "--columns=application"], capture_output=True, text=True)
    return app_id in r.stdout.split()


def flatpak_version(app_id):
    r = subprocess.run(["flatpak", "list", "--app", "--user", "--columns=application,version"], capture_output=True, text=True)
    for line in r.stdout.splitlines():
        p = line.split("\t")
        if p[0] == app_id:
            return p[1].strip() if len(p) > 1 else ""
    return ""


def install_flatpak_bundle(key, a, w, quiet_if_same=False):
    """A developer's own .flatpak file, for this user. With `repo`: the newest release, checked against
    GitHub's SHA-256 of the file – PTLA's daily update brings newer ones (Markus 2026-12-22). With `url` +
    `sha256`: that one pinned file. Not system-wide (Markus's TUXEDO, 2026-12-26): a file brings its own source, and
    adding one for everyone needs the admin password – now and at every update, where nobody is there to type it."""
    STATE.mkdir(parents=True, exist_ok=True)
    if flatpak_has(w["id"], "system"):               # never a second copy next to it
        return 1, T("{app} is already installed for everyone – PTLA can't change that without the admin password").format(app=a["name"])
    dest = STATE / f".ptla-{key}.flatpak"
    if w.get("repo"):
        say(key, "line", T("Looking up the newest release of {repo}").format(repo=w['repo']))
        try:
            rel, asset = bundle_release(w["repo"], w.get("asset"))
        except Exception as e:
            return 1, f"GitHub didn't answer ({e})"
        if not asset:
            return 1, "the newest release has no Linux Flatpak file"
        version = rel.get("tag_name", "")
        have = (record().get(key) or {}).get("version")
        if quiet_if_same and not have and flatpak_version(w["id"]) == version.lstrip("vV"):
            # installed by hand and already the newest: from now on PTLA keeps it up to date
            remember(key, {"way": "flatpak-bundle", "name": a["name"], "id": w["id"], "version": version, "source": w["repo"]})
            return 0, "up to date"
        if quiet_if_same and have == version:
            return 0, "up to date"
        want, how = expected_sha(rel, asset)
        if not want:
            return 1, "the release publishes no checksum – not installed"
        url = asset["browser_download_url"]
    else:
        url, want, how, version = w["url"], w["sha256"].lower(), "pinned SHA-256", w.get("version", "")
    say(key, "line", T("Getting {app} {version} from {site}").format(app=a['name'], version=version, site=url.split('/')[2]))
    got = download(url, dest, key)
    if got != want:
        dest.unlink(missing_ok=True)
        return 1, "checksum does not match – the download was deleted"
    say(key, "line", T("Checksum OK ({how}) · {version}").format(how=how, version=version))
    # the runtime it needs comes from Flathub, for this user too when it isn't on the computer (no password)
    run(["flatpak", "remote-add", "--user", "--if-not-exists", "flathub", FLATHUB], key)
    # --reinstall also replaces an older version; --or-update does nothing for a file (flatpak 1.18, install_bundle)
    code = run(["flatpak", "install", "--user", "-y", "--noninteractive", "--reinstall", "--bundle", str(dest)], key)
    dest.unlink(missing_ok=True)
    if code:
        return code, T("Flatpak could not install the file") + ": " + why(key, code)
    remember(key, {"way": "flatpak-bundle", "name": a["name"], "id": w["id"], "version": version,
                   "source": w.get("repo") or url})
    return 0, "in the app menu · updated by PTLA once a day"


# --- the daily update (Markus 2026-12-22): every install way that has no updater of its own ------
SETTINGS = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config") / "avola/ptla-updates.json"
DEFAULTS = {"appimages": "notify", "flatpaks": "discover"}   # the two switches in "Your apps"


def update_settings():
    try:
        return {**DEFAULTS, **json.loads(SETTINGS.read_text())}
    except (OSError, ValueError):
        return dict(DEFAULTS)


def set_update_setting(k, v):
    st = update_settings()
    if k not in DEFAULTS:
        raise SystemExit("unknown setting " + k)
    st[k] = v
    SETTINGS.parent.mkdir(parents=True, exist_ok=True)
    SETTINGS.write_text(json.dumps(st, indent=1) + "\n")


def notify(title, text):
    if shutil.which("notify-send"):
        subprocess.run(["notify-send", "-a", "PTLA-portal", "-i", "system-software-update", title, text],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def flatpak_files_first(apps):
    """The record of the developers' Flatpak files, as it really is: one that was removed (in Discover, too) must not come
    back with its next release; one that was installed by hand is taken over. apps: [(key, app)] of the catalogue."""
    if not shutil.which("flatpak"):
        return
    for key, a in apps:
        w = a.get("way") or {}
        if w.get("method") != "flatpak-bundle" or not w.get("repo"):
            continue
        rec, here = record().get(key), flatpak_has(w["id"], "user")
        if rec and not here:
            remember(key, None)
        elif here and not rec:
            remember(key, {"way": "flatpak-bundle", "name": a["name"], "id": w["id"], "version": "", "source": w["repo"]})


def update_all(find_app, apps=()):
    """Run once a day (avola-app-update): Flatpak bundles from their GitHub releases, npm installs,
    Podman services (podman auto-update), AppImages (Gear Lever: update or tell), Flathub apps
    (only when switched on – else Discover tells). Returns the names that were updated."""
    st, done, notes = update_settings(), [], []
    flatpak_files_first(apps)
    for key, rec in record().items():
        a = find_app(key)
        w = (a or {}).get("way") or {}
        try:
            if rec.get("way") == "flatpak-bundle" and w.get("method") == "flatpak-bundle" and w.get("repo"):
                old = rec.get("version")
                code, note = install_flatpak_bundle(key, a, w, quiet_if_same=True)
                if code:
                    say(key, "line", T("update skipped: {reason}").format(reason=note))
                elif note != "up to date":
                    done.append(f"{a['name']} {record()[key].get('version', '')}")
                    if old:
                        say(key, "line", T("updated from {old}").format(old=old))
            elif rec.get("way") == "npm" and (BREW_BIN / "npm").exists():
                env = dict(os.environ, PATH=f"{BREW_BIN}:{os.environ.get('PATH', '')}")
                if run([str(BREW_BIN / "npm"), "update", "-g", "--prefix", str(HOME / ".local"), rec["package"]], key, env=env) == 0:
                    say(key, "line", T("npm: up to date"))
        except Exception as e:                       # one app's trouble never stops the others
            say(key, "line", T("update skipped: {reason}").format(reason=str(e)[:120]))
    if any(r.get("way") == "quadlet" for r in record().values()) and shutil.which("podman"):
        run(["podman", "auto-update"], "update")     # pulls newer images of AutoUpdate=registry units
    if has_gearlever():
        if st["appimages"] == "auto":
            if run(["flatpak", "run", GEARLEVER, "--update", "--all", "--yes"], "update") == 0:
                notes.append("AppImages updated with Gear Lever")
        else:
            r = subprocess.run(["flatpak", "run", GEARLEVER, "--list-updates", "--json"], capture_output=True, text=True, timeout=600)
            try:
                n = len(json.loads(r.stdout).get("updates", []))
            except ValueError:
                n = r.stdout.count("[Update available")
            if n:
                notify(T("AppImage updates"), (T("{n} AppImages can be updated – open Gear Lever.") if n > 1 else T("1 AppImage can be updated – open Gear Lever.")).format(n=n))
    if st["flatpaks"] == "auto" and shutil.which("flatpak"):
        run(["flatpak", "update", "--system", "-y", "--noninteractive"], "update")
        run(["flatpak", "update", "--user", "-y", "--noninteractive"], "update")
        notes.append(T("Flathub apps updated"))
    if done:
        notify(T("Apps updated"), ", ".join(done))
    return done + notes


# --- official installer scripts ---------------------------------------------------------------
def expand(p):
    return Path(os.path.expanduser(p)) if p else None


def install_script(key, a, w):
    tmp = STATE / f".ptla-{key}-installer.sh"
    STATE.mkdir(parents=True, exist_ok=True)
    say(key, "line", T("Getting the official installer from {site}").format(site=w['url'].split('/')[2]))
    download(w["url"], tmp, key, T("Getting the installer"))
    env = dict(os.environ)
    for k, v in (w.get("env") or {}).items():
        env[k] = os.path.expanduser(v)
        if k.endswith("_DIR"):
            Path(env[k]).mkdir(parents=True, exist_ok=True)
    code = run(["bash", str(tmp)], key, env=env)
    tmp.unlink(missing_ok=True)
    chk = expand(w.get("path"))
    ok = (chk.exists() if chk else False) or (w.get("check") and shutil.which(w["check"])) or \
        (w.get("check") and (HOME / ".local/bin" / w["check"]).exists())
    if not ok:
        return code or 1, "the installer did not finish"
    remember(key, {"way": "script", "name": a["name"], "check": w.get("check", ""), "path": w.get("path", ""),
                   "remove": w.get("remove", [])})
    return 0, w.get("note", "")


# --- npm with Homebrew's Node ------------------------------------------------------------------
def install_npm(key, a, w):
    brew = BREW_BIN / "brew"
    if not brew.exists():
        return 1, "needs Homebrew first"
    if not (BREW_BIN / "npm").exists():
        say(key, "line", T("Installing Node.js with Homebrew"))
        if run([str(brew), "install", "node"], key):
            return 1, "Node.js could not be installed"
    env = dict(os.environ, PATH=f"{BREW_BIN}:{os.environ.get('PATH', '')}")
    cmd = [str(BREW_BIN / "npm"), "install", "-g", "--prefix", str(HOME / ".local"), w["package"]] + w.get("args", [])
    code = run(cmd, key, env=env)
    if code or not (HOME / ".local/bin" / w["check"]).exists():
        return code or 1, "npm could not install it"
    remember(key, {"way": "npm", "name": a["name"], "package": w["package"].split("@latest")[0],
                   "check": w["check"]})
    return 0, w.get("note", "")


# --- Podman Quadlets ---------------------------------------------------------------------------
def quadlet_text(a, w):
    lines = ["# Written by PTLA-portal – " + a["name"] + " as your own Podman service.",
             "# Remove it in PTLA-portal → Your apps (or delete this file and run",
             "# systemctl --user daemon-reload).",
             "[Unit]", f"Description={a['name']} (PTLA-portal)", "",
             "[Container]", f"Image={w['image']}", f"ContainerName=ptla-{w['unit']}", "AutoUpdate=registry"]
    lines += [f"PublishPort={p}" for p in w.get("ports", [])]
    lines += [f"Volume={v}" for v in w.get("volumes", [])]
    lines += [f"Environment={e}" for e in w.get("env", [])]
    if w.get("network"):
        lines.append(f"Network={w['network']}")
    lines += ["", "[Service]", "Restart=on-failure", "TimeoutStartSec=300", "",
              "[Install]", "WantedBy=default.target", ""]
    return "\n".join(lines)


def systemctl(*a):
    return subprocess.run(["systemctl", "--user", *a], capture_output=True, text=True)


def install_quadlet(key, a, w):
    if not shutil.which("podman"):
        return 1, "needs Podman"
    say(key, "line", T("Getting {image}").format(image=w['image']))
    if run(["podman", "pull", w["image"]], key):
        return 1, "the container image could not be downloaded"
    QUADLETS.mkdir(parents=True, exist_ok=True)
    (QUADLETS / f"ptla-{w['unit']}.container").write_text(quadlet_text(a, w))
    systemctl("daemon-reload")
    r = systemctl("start", f"ptla-{w['unit']}.service")
    if r.returncode:
        say(key, "line", (r.stderr or r.stdout).strip()[-160:])
        return 1, "the service did not start"
    if w.get("open"):                                  # a menu entry that opens its page
        APPS.mkdir(parents=True, exist_ok=True)
        (APPS / f"ptla-web-{key}.desktop").write_text(
            "[Desktop Entry]\nType=Application\n"
            f"Name={a['name']}\nComment={a.get('summary', '')}\n"
            f"Exec=xdg-open {w['open']}\nIcon=internet-web-browser\nCategories=Network;Development;\n"
            "X-PTLA=quadlet\n")
    remember(key, {"way": "quadlet", "name": a["name"], "unit": w["unit"], "volumes": w.get("volumes", [])})
    return 0, f"running · opens at {w['open']}" if w.get("open") else "running"


# --- what is installed / removing --------------------------------------------------------------
def installed_by_way(key, w, gl=None):
    m = w.get("method")
    rec = record().get(key)
    if m == "appimage":
        if rec and rec.get("path") and Path(rec["path"]).exists():
            return True
        gl = gl if gl is not None else gearlever_list()
        hint = re.sub(r"[^a-z0-9]", "", (w.get("match") or key).lower())
        return any(hint and hint in re.sub(r"[^a-z0-9]", "", (e.get("name") or "").lower() + Path(e.get("path", "")).name.lower())
                   for e in gl)
    if m == "script":
        p = expand(w.get("path"))
        return bool((p and p.exists()) or (w.get("check") and ((HOME / ".local/bin" / w["check"]).exists()
                                                              or shutil.which(w["check"]))))
    if m == "npm":
        return (HOME / ".local/bin" / w["check"]).exists()
    if m == "quadlet":
        return (QUADLETS / f"ptla-{w['unit']}.container").exists()
    return False


# --- icons of installed apps (Markus 2026-12-21: the real icon once the app is there) ------------
ICON_DIRS = [Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "icons",
             Path("/usr/share/icons"), Path("/var/lib/flatpak/exports/share/icons")]


def icon_file(icon):
    """A desktop file's Icon= value → a picture file ("" when none): an absolute path as it is,
    a name looked up in hicolor (scalable first, then the biggest PNG) and /usr/share/pixmaps."""
    if not icon:
        return ""
    if icon.startswith("/"):
        return icon if Path(icon).is_file() else ""
    for base in ICON_DIRS:
        h = base / "hicolor"
        if (h / "scalable/apps" / f"{icon}.svg").is_file():
            return str(h / "scalable/apps" / f"{icon}.svg")
        best = (0, "")
        for f in h.glob(f"*/apps/{icon}.png"):
            m = re.match(r"(\d+)x", f.parent.parent.name)
            if m and int(m.group(1)) > best[0]:
                best = (int(m.group(1)), str(f))
        if best[1]:
            return best[1]
    for ext in ("svg", "png"):
        if Path(f"/usr/share/pixmaps/{icon}.{ext}").is_file():
            return f"/usr/share/pixmaps/{icon}.{ext}"
    return ""


def desktop_icon(desktop):
    """The app's OWN icon from its menu entry – X-PTLA-OriginalIcon when App icons tinted it."""
    try:
        txt = Path(desktop).read_text(errors="replace")
    except OSError:
        return ""
    m = re.search(r"^X-PTLA-OriginalIcon=(.+)$", txt, re.M) or re.search(r"^Icon=(.+)$", txt, re.M)
    return icon_file(m.group(1).strip()) if m else ""


def gl_entry(key, w, gl):
    rec = record().get(key) or {}
    for e in gl or []:
        if rec.get("path") and e.get("path") == rec["path"]:
            return e
    hint = re.sub(r"[^a-z0-9]", "", (w.get("match") or key).lower())
    for e in gl or []:
        if hint and hint in re.sub(r"[^a-z0-9]", "", (e.get("name") or "").lower() + Path(e.get("path", "")).name.lower()):
            return e
    return None


def installed_icon(key, w, gl=None):
    """The icon an installed app brought along (its menu entry), "" when none."""
    m = w.get("method")
    if m == "appimage":
        e = gl_entry(key, w, gl if gl is not None else gearlever_list())
        return desktop_icon(APPS / e["desktop_id"]) if e and e.get("desktop_id") else ""
    if m == "script":
        for f in APPS.glob("*.desktop"):              # the installer's own menu entry
            n = re.sub(r"[^a-z0-9]", "", f.stem.lower())
            if n and re.sub(r"[^a-z0-9]", "", key) in n:
                return desktop_icon(f)
    return ""


def your_apps(names):
    """Your apps entries for these ways (Gear Lever's whole list, so AppImages added outside PTLA
    show too)."""
    res = []
    for e in gearlever_list():
        res.append({"kind": "appimage", "id": e.get("path", ""), "name": e.get("name") or Path(e.get("path", "")).stem,
                    "how": "AppImage · Gear Lever" + (f" · {e['current_version']}" if e.get("current_version") else ""),
                    "icon": desktop_icon(APPS / e["desktop_id"]) if e.get("desktop_id") else "",
                    "removable": True, "data": False})
    for key, r in record().items():
        if r.get("way") == "script" and (expand(r.get("path")) or Path("/nonexistent")).exists() or \
                r.get("way") == "script" and r.get("check") and (HOME / ".local/bin" / r["check"]).exists():
            res.append({"kind": "script", "id": key, "name": r["name"], "how": T("Home install · official installer"),
                        "icon": "", "removable": True, "data": False})
        elif r.get("way") == "npm" and (HOME / ".local/bin" / r["check"]).exists():
            res.append({"kind": "npm", "id": key, "name": r["name"], "how": T("npm · Homebrew's Node · in ~/.local"),
                        "icon": "", "removable": True, "data": False})
        elif r.get("way") == "quadlet" and (QUADLETS / f"ptla-{r['unit']}.container").exists():
            act = systemctl("is-active", f"ptla-{r['unit']}.service").stdout.strip()
            res.append({"kind": "quadlet", "id": key, "name": r["name"],
                        "how": T("Podman service · {state}").format(state=T("running") if act == "active" else act or T("stopped")),
                        "icon": "", "removable": True, "data": True})
    return res


def remove(kind, ident, data=False):
    if kind == "appimage":
        r = subprocess.run(gearlever("--remove", ident, "--delete", "-y"), capture_output=True, text=True)
        print((r.stdout + r.stderr).strip()[-300:])
        for k, rec in list(record().items()):
            if rec.get("path") == ident:
                remember(k, None)
        return r.returncode
    rec = record().get(ident) or {}
    if kind == "script":
        for p in rec.get("remove", []) or []:
            p = expand(p)
            if p and p.is_dir():
                shutil.rmtree(p, ignore_errors=True)
            elif p:
                p.unlink(missing_ok=True)
        if rec.get("check"):
            (HOME / ".local/bin" / rec["check"]).unlink(missing_ok=True)
        remember(ident, None)
        return 0
    if kind == "npm":
        env = dict(os.environ, PATH=f"{BREW_BIN}:{os.environ.get('PATH', '')}")
        r = subprocess.run([str(BREW_BIN / "npm"), "uninstall", "-g", "--prefix", str(HOME / ".local"),
                            rec.get("package", ident)], capture_output=True, text=True, env=env)
        print((r.stdout + r.stderr).strip()[-300:])
        if r.returncode == 0:
            remember(ident, None)
        return r.returncode
    if kind == "quadlet":
        unit = rec.get("unit", ident)
        systemctl("stop", f"ptla-{unit}.service")
        (QUADLETS / f"ptla-{unit}.container").unlink(missing_ok=True)
        systemctl("daemon-reload")
        (APPS / f"ptla-web-{ident}.desktop").unlink(missing_ok=True)
        if data:
            for v in rec.get("volumes", []):
                vol = v.split(":")[0]
                if vol and "/" not in vol:
                    subprocess.run(["podman", "volume", "rm", "-f", vol], capture_output=True)
        remember(ident, None)
        return 0
    print("can't remove this here")
    return 1
