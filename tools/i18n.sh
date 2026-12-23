#!/usr/bin/env bash
# Translations of the apps here (Markus 2026-12-23) – Qt's own system: qsTr() in QML / tr() in C++,
# one .ts file per language (i18n/<app>_<lang>.ts, edited by people), compiled to .qm files that are
# built into the app (qrc :/i18n). The app loads the one for the desktop's language; a text without
# a translation – or a language without a file – shows in English.
#
#   tools/i18n.sh update <app-folder> <prefix>   new/changed texts into every .ts file (lupdate)
#   tools/i18n.sh release <app-folder> <prefix>  compile the .qm files (lrelease) – commit them too,
#                                                so the image build needs no Qt translation tools
# Languages (every Avola project): en_US de fr es it pt_BR hi zh_CN ru; British English is the code.
# Tools: lupdate/lrelease from Qt (qt6-linguist) or pip's pyside6 (pyside6-lupdate/-lrelease).
set -euo pipefail
LANGS=(en_US de fr es it pt_BR hi zh_CN ru)
cmd=${1:-} app=${2:-} prefix=${3:-}
[[ -n $cmd && -d $app && -n $prefix ]] || { sed -n '2,12p' "$0"; exit 1; }
pick() { for t in "$@"; do command -v "$t" >/dev/null && { echo "$t"; return; }; done; echo "no $1 found" >&2; exit 1; }
cd "$app"
mkdir -p i18n
case $cmd in
    update)
        lupdate=$(pick lupdate-qt6 lupdate pyside6-lupdate)
        mapfile -t files < <(find qml src -name '*.qml' -o -name '*.cpp' 2>/dev/null | sort)
        for l in "${LANGS[@]}"; do "$lupdate" -no-obsolete "${files[@]}" -ts "i18n/${prefix}_${l}.ts" >/dev/null; done
        echo "updated ${#LANGS[@]} languages" ;;
    release)
        lrelease=$(pick lrelease-qt6 lrelease pyside6-lrelease)
        for ts in i18n/*.ts; do "$lrelease" -silent "$ts" -qm "${ts%.ts}.qm"; done
        ls i18n/*.qm | wc -l | xargs echo "compiled:" ;;
    *) sed -n '2,12p' "$0"; exit 1 ;;
esac
