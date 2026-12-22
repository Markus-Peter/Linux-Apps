"""Shared parts of the Bootc Image Switcher backend (user side) and helper (root side):
the config file, the state file, and reading the machine's system images.

Nothing here changes the system. Only `helper` does, and only through pkexec."""

import json
import os
import re
import shutil
import subprocess
import tomllib
from pathlib import Path

CONFIG_FILES = [Path("/usr/share/bootc-image-switcher/config.toml"),
                Path("/etc/bootc-image-switcher/config.toml")]          # /etc wins
STATE_FILE = Path("/etc/bootc-image-switcher/state.json")             # written by helper only
AUTO_UPDATE_TIMERS = ["rpm-ostreed-automatic.timer", "bootc-fetch-apply-updates.timer"]

TAG_RE = re.compile(r"^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
NAME_RE = re.compile(r"^[a-z0-9][a-z0-9._-]{0,127}$")
REGISTRY_RE = re.compile(r"^[a-z0-9.-]+(:[0-9]+)?(/[a-z0-9._-]+)+$")
CHANNELS = ["dev", "testing", "stable"]


def load_config():
    """Merge the build's config files. Bad or missing values give an empty image list."""
    cfg = {"registry": "", "base": "", "images": {}, "channels": CHANNELS, "look": {},
           "reboot": ["systemctl", "reboot"]}
    for f in CONFIG_FILES:
        try:
            with open(f, "rb") as fh:
                data = tomllib.load(fh)
        except (OSError, tomllib.TOMLDecodeError):
            continue
        for k in ("registry", "base", "channels"):
            if k in data:
                cfg[k] = data[k]
        if isinstance(data.get("images"), dict):
            cfg["images"] = dict(data["images"])
        if isinstance(data.get("look"), dict):
            cfg["look"] = dict(data["look"])
        # the "Restart now" button (Markus 2026-12-22): the build's own restart command, e.g.
        # Avola's ["avola-power", "reboot"]; a list of words, no shell
        r = data.get("reboot_command")
        if isinstance(r, list) and r and all(isinstance(x, str) and x for x in r):
            cfg["reboot"] = list(r)
    reg = str(cfg["registry"]).strip().lower().rstrip("/")
    cfg["registry"] = reg if REGISTRY_RE.match(reg) else ""
    cfg["images"] = {k: str(v) for k, v in cfg["images"].items() if NAME_RE.match(str(k))}
    cfg["channels"] = [c for c in cfg["channels"] if isinstance(c, str) and TAG_RE.match(c)]
    return cfg


def read_look(cfg):
    """The desktop's look the build points to ([look] in the config), or None: then the window
    keeps the desktop style's own buttons. Today one value: roundness 0–100 (0 = square,
    100 = round ends), read from a `key=value` file in the user's home, e.g. Avola's
    ~/.local/state/avola/bar-buttons (radius=…), which its menu's Roundness slider writes."""
    lk = cfg.get("look") or {}
    f = str(lk.get("roundness_file", "")).strip()
    if not f:
        return None
    key = str(lk.get("roundness_key", "radius"))
    try:
        val = int(lk.get("roundness_default", 100))
    except (TypeError, ValueError):
        val = 100
    try:
        for line in Path(os.path.expanduser(f)).read_text().splitlines():
            k, _, v = line.partition("=")
            if k.strip() == key and v.strip().lstrip("-").isdigit():
                val = int(v.strip())              # the last line wins, as in avola-dock
    except OSError:
        pass
    return {"roundness": max(0, min(100, val))}


def load_state():
    try:
        st = json.loads(STATE_FILE.read_text())
    except (OSError, ValueError):
        st = {}
    st.setdefault("locked", None)       # checksum of the locked image, or None
    st.setdefault("keep", {})           # checksum -> unix time when the 1-week pin ends
    return st


def have(cmd):
    return shutil.which(cmd) is not None


def tool():
    """'rpm-ostree' on Fedora Atomic, else 'bootc' (e.g. Arch-based bootc builds)."""
    return "rpm-ostree" if have("rpm-ostree") else "bootc"


def run_json(argv):
    r = subprocess.run(argv, capture_output=True, text=True, timeout=60)
    if r.returncode != 0:
        raise RuntimeError((r.stderr or r.stdout).strip() or f"{argv[0]} failed")
    return json.loads(r.stdout)


def split_ref(ref):
    """An image reference in any of ostree's notations → (transport, 'ghcr.io/x', 'img', 'tag').
      ostree-image-signed:docker://ghcr.io/x/img:tag        (signature checked)
      ostree-unverified-image:docker://ghcr.io/x/img:tag
      ostree-unverified-registry:ghcr.io/x/img:tag          (e.g. after a plain `bootc switch`)
      ostree-remote-image:<remote>:docker://ghcr.io/x/img:tag
      ostree-remote-registry:<remote>:ghcr.io/x/img:tag
      docker://ghcr.io/x/img:tag  or  ghcr.io/x/img:tag"""
    ref = ref or ""
    transport = ""
    m = re.match(r"^(ostree-[a-z-]+):(?:([A-Za-z0-9_.-]+):(?=(?:docker://)?[a-z0-9.-]+[./]))?(.*)$", ref)
    if m and m.group(1) in ("ostree-image-signed", "ostree-unverified-image", "ostree-unverified-registry",
                             "ostree-remote-image", "ostree-remote-registry"):
        transport, ref = m.group(1), m.group(3)
    if ref.startswith("docker://"):
        ref = ref[len("docker://"):]
    tag = ""
    if "@" in ref:
        ref = ref.split("@", 1)[0]
    last = ref.rsplit("/", 1)
    if len(last) == 2 and ":" in last[1]:
        name, tag = last[1].rsplit(":", 1)
        ref = last[0] + "/" + name
    repo, _, name = ref.rpartition("/")
    return transport, repo, name, tag


def deployments():
    """The images on this machine, newest-first as the system lists them.
    Each: index (as rpm-ostree lists it), ostree index (for `ostree admin pin`, None if
    staged), checksum, version, timestamp, booted, staged, pinned, ref parts, digest.
    ostree counts like `ostree admin status`: a staged deployment IS number 0 (it just can't be
    pinned) – so the ostree index is the same as rpm-ostree's (VM 2026-12-18: with an update
    staged, "Keep 1 week" on the running image tried to pin 0 = the staged one)."""
    out = []
    if tool() == "rpm-ostree":
        data = run_json(["rpm-ostree", "status", "--json"])
        for i, d in enumerate(data.get("deployments", [])):
            staged = bool(d.get("staged"))
            ref = d.get("container-image-reference", "")
            transport, repo, name, tag = split_ref(ref)
            out.append({
                "index": i,
                "ostreeIndex": None if staged else i,
                "checksum": d.get("checksum", ""),
                "version": d.get("container-image-version") or d.get("version") or "",
                "timestamp": d.get("container-image-timestamp") or d.get("timestamp") or 0,
                "booted": bool(d.get("booted")),
                "staged": staged,
                "pinned": bool(d.get("pinned")),
                "ref": ref, "transport": transport, "repo": repo, "image": name, "tag": tag,
                "digest": d.get("container-image-reference-digest", ""),
            })
    else:
        data = run_json(["bootc", "status", "--json"])
        st = data.get("status", {})
        for i, (key, d) in enumerate((k, st.get(k)) for k in ("staged", "booted", "rollback")):
            if not d:
                continue
            img = (d.get("image") or {})
            ref = (img.get("image") or {}).get("image", "")
            transport, repo, name, tag = split_ref(ref)
            out.append({
                "index": len(out), "ostreeIndex": None,
                "checksum": (d.get("ostree") or {}).get("checksum", ""),
                "version": img.get("version") or "", "timestamp": img.get("timestamp") or 0,
                "booted": key == "booted", "staged": key == "staged",
                "pinned": bool(d.get("pinned")),
                "ref": ref, "transport": transport, "repo": repo, "image": name, "tag": tag,
                "digest": img.get("imageDigest", ""),
            })
    return out
