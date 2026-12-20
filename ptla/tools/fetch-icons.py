#!/usr/bin/env python3
"""fetch-icons – the real icons of PTLA-portal's GitHub AppImage apps, for the cards before install.

Run monthly by .github/workflows/ptla-icons.yml (Markus 2026-12-21: "monthly checks, should be
enough for icons"); by hand: python3 ptla/tools/fetch-icons.py [--only <key>] [--dry-run]

For every catalogue app installed as an AppImage from a GitHub release:
  1. the same release and file PTLA-portal would install (ways.github_release / pick_asset),
     downloaded and checked against GitHub's sha256 or the release's checksum file – no checksum,
     no icon;
  2. the icon read out of the AppImage WITHOUT running it: the squashfs inside is opened at the
     end of the ELF runtime with unsquashfs (.DirIcon, else the desktop file's Icon=);
  3. kept only when the project's licence allows passing it on (SPDX id from GitHub's licence API,
     list ALLOWED below) and the project is not in POLICY "never" (logos under their own trademark
     rules); never changed – no recolouring, no resizing of SVGs (PNG > 256 px is scaled down);
  4. saved as ptla/icons/<key>.svg|png, with source, release, file, sha256 and licence in
     ptla/icons/SOURCES.json (shown in the repo, shipped with the icons).
Apps whose licence doesn't allow it (or vendor URLs, installers, npm, containers) keep their letter
tile until installed – then PTLA-portal shows the icon the app put into the menu itself.
"""
import argparse
import datetime
import hashlib
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]                     # ptla/
sys.path.insert(0, str(ROOT / "libexec"))
import ways  # noqa: E402

ICONS = ROOT / "icons"
SOURCES = ICONS / "SOURCES.json"
POLICY = ICONS / "policy.json"
MAX_BYTES = 2_000_000                                          # an icon, not a picture

# licences that allow copying and passing on unchanged files (with the notice in SOURCES.json)
ALLOWED = {"MIT", "MIT-0", "Apache-2.0", "BSD-2-Clause", "BSD-3-Clause", "ISC", "Zlib", "0BSD",
           "Unlicense", "CC0-1.0", "CC-BY-4.0", "CC-BY-SA-4.0", "MPL-2.0", "EPL-2.0",
           "GPL-2.0", "GPL-2.0-only", "GPL-2.0-or-later", "GPL-3.0", "GPL-3.0-only", "GPL-3.0-or-later",
           "LGPL-2.1", "LGPL-2.1-only", "LGPL-2.1-or-later", "LGPL-3.0", "LGPL-3.0-only",
           "LGPL-3.0-or-later", "AGPL-3.0", "AGPL-3.0-only", "AGPL-3.0-or-later"}


def log(*a):
    print(*a, flush=True)


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")


def licence_of(repo):
    """SPDX id GitHub found for the repo ("" when none / not recognised)."""
    try:
        return (ways.fetch_json(f"https://api.github.com/repos/{repo}/license").get("license") or {}).get("spdx_id") or ""
    except Exception:
        return ""


def squashfs_offset(path):
    """Where the squashfs starts in a type-2 AppImage: the end of the ELF runtime (section headers)."""
    with open(path, "rb") as f:
        h = f.read(64)
    if h[:4] != b"\x7fELF":
        raise ValueError("not an ELF AppImage")
    if h[4] == 2:                                              # 64-bit
        shoff, = struct.unpack_from("<Q", h, 0x28)
        shentsize, shnum = struct.unpack_from("<HH", h, 0x3A)
    else:
        shoff, = struct.unpack_from("<I", h, 0x20)
        shentsize, shnum = struct.unpack_from("<HH", h, 0x2E)
    return shoff + shentsize * shnum


def extract_icon(appimage, work):
    """→ (bytes, 'svg'|'png') or (None, why). Never runs the AppImage."""
    off = squashfs_offset(appimage)
    out = work / "sq"
    # the top level, plus where many AppImages keep the real files (the top-level ones are often
    # links into usr/share – Open CAD Studio, MitCad, WinBoat on 2026-12-21)
    r = subprocess.run(["unsquashfs", "-q", "-n", "-o", str(off), "-d", str(out), str(appimage),
                        ".DirIcon", "*.desktop", "*.png", "*.svg",
                        "usr/share/applications", "usr/share/icons/hicolor", "usr/share/pixmaps"],
                       capture_output=True, text=True)
    if not out.is_dir():
        return None, "unsquashfs: " + (r.stderr or r.stdout).strip()[-120:]
    cands = []
    d = out / ".DirIcon"
    if d.is_symlink():                                         # .DirIcon → <name>.png inside the image
        t = os.readlink(d)
        d = (out / t) if not os.path.isabs(t) else out / t.lstrip("/")
    if d.is_file():
        cands.append(d)
    names = []
    for desk in list(out.glob("*.desktop")) + list(out.glob("usr/share/applications/*.desktop")):
        try:
            m = re.search(r"^Icon=(.+)$", desk.resolve().read_text(errors="replace"), re.M)
        except OSError:                                        # a link to a file not extracted
            continue
        if m:
            names.append(Path(m.group(1).strip()).stem)
    hic = out / "usr/share/icons/hicolor"
    def size_of(f):
        m = re.match(r"(\d+)x", f.parent.parent.name)
        return int(m.group(1)) if m else (10000 if f.parent.parent.name == "scalable" else 0)
    for name in names:
        cands += [out / f"{name}.svg", out / f"{name}.png"]
        cands += sorted(list(hic.glob(f"*/apps/{name}.svg")) + list(hic.glob(f"*/apps/{name}.png")),
                        key=size_of, reverse=True)
        cands += [out / f"usr/share/pixmaps/{name}.svg", out / f"usr/share/pixmaps/{name}.png"]
    cands += sorted(out.glob("*.svg")) + sorted(out.glob("*.png"))
    cands += sorted(list(hic.glob("*/apps/*.svg")) + list(hic.glob("*/apps/*.png")), key=size_of, reverse=True)
    for c in cands:
        try:
            c = c.resolve()
            if not c.is_file() or out.resolve() not in c.parents or c.stat().st_size > MAX_BYTES:
                continue
            data = c.read_bytes()
        except OSError:
            continue
        if data[:8] == b"\x89PNG\r\n\x1a\n":
            return data, "png"
        head = data[:2000].decode(errors="replace").lower()
        if "<svg" in head or (head.lstrip().startswith("<?xml") and "<svg" in data.decode(errors="replace").lower()):
            txt = data.decode(errors="replace").lower()
            if "<script" in txt or re.search(r"(xlink:)?href\s*=\s*[\"']\s*(https?:|file:|//)", txt):
                continue                                       # nothing that runs or loads from outside
            return data, "svg"
    return None, "no icon inside"


def small_png(data):
    """PNG wider than 256 px → 256 px (Pillow when there, else unchanged)."""
    try:
        from io import BytesIO
        from PIL import Image
        im = Image.open(BytesIO(data))
        if im.width <= 256:
            return data
        im = im.convert("RGBA")
        im.thumbnail((256, 256), Image.LANCZOS)
        b = BytesIO()
        im.save(b, "PNG")
        return b.getvalue()
    except Exception:
        return data


def apps():
    cat = json.loads((ROOT / "catalogue/pages.json").read_text())
    seen = set()
    for p in cat["pages"]:
        for a in p.get("apps", []):
            w = a.get("way") or {}
            if w.get("method") == "appimage" and w.get("repo") and slug(a["name"]) not in seen:
                seen.add(slug(a["name"]))
                yield slug(a["name"]), a["name"], w


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--only")
    ap.add_argument("--dry-run", action="store_true")
    o = ap.parse_args()
    if not shutil.which("unsquashfs"):
        sys.exit("needs unsquashfs (squashfs-tools)")
    if os.environ.get("GITHUB_TOKEN"):
        ways.UA["Authorization"] = f"Bearer {os.environ['GITHUB_TOKEN']}"
    ICONS.mkdir(exist_ok=True)
    try:
        src = json.loads(SOURCES.read_text())
    except (OSError, ValueError):
        src = {}
    try:
        never = json.loads(POLICY.read_text()).get("never", {})
    except (OSError, ValueError):
        never = {}
    report = {"kept": [], "same": [], "skipped": []}
    for key, name, w in apps():
        if o.only and key != o.only:
            continue
        repo = w["repo"]
        if key in never or repo in never:
            report["skipped"].append(f"{name}: policy – {never.get(key) or never.get(repo)}")
            continue
        lic = licence_of(repo)
        if lic not in ALLOWED:
            report["skipped"].append(f"{name}: licence {lic or 'not found'}")
            for f in ICONS.glob(f"{key}.*"):                  # a licence change: the copy goes
                if f.suffix in (".svg", ".png") and not o.dry_run:
                    f.unlink()
            src.pop(key, None)
            continue
        try:
            rel, asset = ways.github_release(repo, w.get("match"))
        except Exception as e:
            report["skipped"].append(f"{name}: release – {e}")
            continue
        if not asset:
            report["skipped"].append(f"{name}: no AppImage in the releases")
            continue
        if src.get(key, {}).get("file") == asset["name"] and (ICONS / src[key].get("icon", "-")).exists():
            report["same"].append(name)
            continue
        sha, how = ways.expected_sha(rel, asset)
        if not sha:
            report["skipped"].append(f"{name}: no checksum for {asset['name']}")
            continue
        with tempfile.TemporaryDirectory() as t:
            t = Path(t)
            img = t / "app.AppImage"
            log(f"{name}: {asset['name']} ({asset.get('size', 0) / 1e6:.0f} MB)")
            got = hashlib.sha256()
            try:
                with urllib.request.urlopen(urllib.request.Request(
                        asset["browser_download_url"], headers={"User-Agent": ways.UA["User-Agent"]}), timeout=120) as r, \
                        open(img, "wb") as f:
                    for chunk in iter(lambda: r.read(1 << 20), b""):
                        f.write(chunk)
                        got.update(chunk)
            except Exception as e:                            # one app failing never stops the rest
                report["skipped"].append(f"{name}: download – {e}")
                continue
            if got.hexdigest() != sha:
                report["skipped"].append(f"{name}: checksum does not match ({how})")
                continue
            try:
                data, kind = extract_icon(img, t)
            except (OSError, ValueError, struct.error) as e:
                data, kind = None, str(e)
            if not data:
                report["skipped"].append(f"{name}: {kind}")
                continue
            if kind == "png":
                data = small_png(data)
            if not o.dry_run:
                for f in ICONS.glob(f"{key}.*"):
                    if f.suffix in (".svg", ".png"):
                        f.unlink()
                (ICONS / f"{key}.{kind}").write_bytes(data)
            src[key] = {"name": name, "icon": f"{key}.{kind}", "repo": repo,
                        "release": rel.get("tag_name", ""), "file": asset["name"], "sha256": sha,
                        "licence": lic, "licence_url": f"https://github.com/{repo}",
                        "fetched": datetime.date.today().isoformat()}
            report["kept"].append(f"{name} ({lic}, {kind})")
    if not o.dry_run:
        SOURCES.write_text(json.dumps(dict(sorted(src.items())), indent=1, ensure_ascii=False) + "\n")
    for k, v in report.items():
        log(f"\n{k}: {len(v)}")
        for x in v:
            log(f"  {x}")


if __name__ == "__main__":
    main()
