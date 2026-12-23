#!/usr/bin/env python3
"""i18n-strings – every text PTLA's catalogue and backend show, for translating (Markus 2026-12-23).

  python3 tools/i18n-strings.py            writes catalogue/i18n/strings.txt (one text per line, in order)
  python3 tools/i18n-strings.py check      how many of them each catalogue/i18n/<lang>.json translates

catalogue/i18n/<lang>.json maps English → translation; a text without one shows in English.
Translated: page title/intro/banner/extra, app badge/summary/source/hover/needs.why, way.why/note, and
every T("…") in libexec/. App names, ids and commands stay as they are.
"""
import ast, json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
FIELDS = {"title", "intro", "h", "x", "text", "badge", "summary", "source", "what", "pro", "con", "how", "why", "note"}


def catalogue_strings():
    out = []
    def walk(o, key=None, path=()):
        if isinstance(o, dict):
            for k, v in o.items():
                if k in ("installNote",) or (path and path[-1] == "way" and k not in ("why", "note")):
                    continue
                walk(v, k, path + (k,))
        elif isinstance(o, list):
            for v in o:
                walk(v, key, path)
        elif isinstance(o, str) and key in FIELDS and o.strip() and len(path) > 1:
            out.append(o)
    walk(json.loads((ROOT / "catalogue/pages.json").read_text()))
    return out


def code_strings():
    out = []
    for f in ("libexec/backend", "libexec/ways.py"):
        src = (ROOT / f).read_text()
        for n in ast.walk(ast.parse(src)):
            if isinstance(n, ast.Call) and (getattr(n.func, "id", None) in ("T", "N_") or getattr(n.func, "attr", None) == "T") \
                    and n.args and isinstance(n.args[0], ast.Constant) and isinstance(n.args[0].value, str):
                out.append((n.lineno, f, n.args[0].value))
    return [s for _, _, s in sorted(out)]


def strings():
    seen, out = set(), []
    for s in catalogue_strings() + code_strings():
        if s not in seen:
            seen.add(s); out.append(s)
    return out


if __name__ == "__main__":
    d = ROOT / "catalogue/i18n"
    d.mkdir(exist_ok=True)
    S = strings()
    if sys.argv[1:] == ["check"]:
        for f in sorted(d.glob("*.json")):
            t = json.loads(f.read_text())
            print(f.stem, sum(1 for s in S if s in t), "of", len(S))
    else:
        assert all("\n" not in s for s in S)
        (d / "strings.txt").write_text("\n".join(S) + "\n")
        print(len(S), "texts,", sum(len(s.split()) for s in S), "words")
