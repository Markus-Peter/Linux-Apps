#!/usr/bin/env bash
# Translations of the widget (KDE's own system; the window: ../tools/i18n.sh update|release app-plug plug).
#   tools/i18n-widget.sh update    new and changed texts into po/<lang>/plasma_applet_org.avola.plug.po
#   tools/i18n-widget.sh compile   check them and write the .mo files into the widget (contents/locale, Plasma finds
#                                  them there by itself; commit them too, so an install needs no gettext)
set -euo pipefail
cd "$(dirname "$0")/.."
D=plasma_applet_org.avola.plug W=plasmoid/org.avola.plug
case ${1:-} in
    update)
        mapfile -t files < <(find "$W" -name '*.qml' | sort)
        xgettext --from-code=UTF-8 -L JavaScript --keyword= -ki18n:1 -ki18nc:1c,2 -ki18np:1,2 -ki18ncp:1c,2,3 --package-name=PLUG -o "po/$D.pot" "${files[@]}"
        sed -i 's/\bjavascript-format\b/kde-format/; /^"POT-Creation-Date/d' "po/$D.pot"
        for po in po/*/"$D.po"; do msgmerge --quiet --update --backup=none "$po" "po/$D.pot"; done ;;
    compile)
        for po in po/*/"$D.po"; do
            l=$(basename "$(dirname "$po")"); mkdir -p "$W/contents/locale/$l/LC_MESSAGES"
            echo -n "$l: "; msgfmt --check --statistics "$po" -o "$W/contents/locale/$l/LC_MESSAGES/$D.mo"
        done ;;
    *) sed -n '2,7p' "$0"; exit 2 ;;
esac
