#!/usr/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright (C) 2026 Markus Peter
# Try PLUG on a running system WITHOUT building an image. Atomic systems too: /usr is not touched.
#
#   ./dev-install.sh            your part:  widget → ~/.local/share/plasma/plasmoids/org.avola.plug, app-plug → ~/.local/bin
#                               the window (when the package has it, prebuilt/window) → ~/.local/libexec/app-plug, menu entry
#                               root part (ONE password): engine → /usr/local/libexec/app-plug, service, bus and
#                               password rules → /etc. The service is installed but stays OFF: switch it on in the
#                               widget or with `app-plug on`.
#   ./dev-install.sh --remove   switches PLUG off and takes everything out again, PLUG's own data too
#   ./dev-install.sh --check    says what is installed, changes nothing
set -euo pipefail
SRC=$(cd "$(dirname "$0")" && pwd)
DATA=${XDG_DATA_HOME:-$HOME/.local/share}
ID=io.github.markuspeter
HOMEFILES=("$HOME/.local/libexec/app-plug/window" "$DATA/applications/$ID.Plug.desktop" "$DATA/icons/hicolor/scalable/apps/$ID.Plug.svg")
ROOTFILES=(/usr/local/libexec/app-plug/plugd /etc/systemd/system/app-plug.service "/etc/dbus-1/system.d/$ID.Plug1.conf"
           "/etc/polkit-1/actions/$ID.Plug.policy" /etc/app-plug/config.toml)

# the engine: from the package, else freshly built (cargo build --release in engine/)
ENGINE=$SRC/prebuilt/plugd; [[ -x $ENGINE ]] || ENGINE=$SRC/engine/target/release/plugd

root_reload() { systemctl daemon-reload; busctl call org.freedesktop.DBus / org.freedesktop.DBus ReloadConfig >/dev/null; systemctl try-restart polkit.service; }
root_install() {
    install -Dm755 "$ENGINE" "${ROOTFILES[0]}"
    install -d /etc/systemd/system
    sed 's#/usr/libexec/app-plug/#/usr/local/libexec/app-plug/#' "$SRC/data/app-plug.service" > "${ROOTFILES[1]}"
    install -Dm644 "$SRC/data/$ID.Plug1.conf" "${ROOTFILES[2]}"
    install -Dm644 "$SRC/data/$ID.Plug.policy" "${ROOTFILES[3]}"
    install -Dm644 "$SRC/data/config.toml" "${ROOTFILES[4]}"
    command -v restorecon >/dev/null && restorecon -RF /usr/local/libexec/app-plug "${ROOTFILES[@]:1}" || true
    command -v chcon >/dev/null && chcon -t bin_t "${ROOTFILES[0]}" 2>/dev/null || true      # as in /usr/libexec, so systemd may start it
    root_reload
    systemctl try-restart app-plug.service          # already on: take the new version
}
root_remove() {
    systemctl disable --now app-plug.service 2>/dev/null || true
    rm -f "${ROOTFILES[@]}"
    rmdir /usr/local/libexec/app-plug /etc/app-plug 2>/dev/null || true
    rm -rf /var/lib/app-plug
    root_reload
}
check() {
    local f; for f in "$HOME/.local/bin/app-plug" "$DATA/plasma/plasmoids/org.avola.plug/metadata.json" "${HOMEFILES[@]}" "${ROOTFILES[@]}"; do
        [[ -e $f ]] && echo "there    $f" || echo "missing  $f"; done
    pkaction --action-id "$ID.Plug.allow" --verbose 2>/dev/null | grep -E 'Plug|active' || echo "missing  polkit does not know PLUG's password rules"
    echo "service  $(systemctl is-active app-plug.service 2>/dev/null || true), $(systemctl is-enabled app-plug.service 2>/dev/null || true)"
}

case ${1:-} in
    --root-install) root_install ;;
    --root-remove)  root_remove ;;
    --check)        check ;;
    --remove)
        pkexec bash "$SRC/dev-install.sh" --root-remove
        rm -rf "$HOME/.local/bin/app-plug" "$HOME/.local/libexec/app-plug" "${HOMEFILES[@]}" "$DATA/plasma/plasmoids/org.avola.plug"
        echo "PLUG is gone. Take the widget out of the panel if it is still there." ;;
    "")
        [[ $EUID -ne 0 ]] || { echo "Run this as yourself, not as root – it asks for the password once." >&2; exit 1; }
        [[ -x $ENGINE ]] || { echo "No engine: run  cargo build --release  in $SRC/engine first." >&2; exit 1; }
        if ldd "$ENGINE" | grep "not found"; then echo "the engine misses these libraries" >&2; exit 1; fi
        install -Dm755 "$SRC/bin/app-plug" "$HOME/.local/bin/app-plug"
        rm -rf "$DATA/plasma/plasmoids/org.avola.plug"; mkdir -p "$DATA/plasma/plasmoids"
        cp -r "$SRC/plasmoid/org.avola.plug" "$DATA/plasma/plasmoids/"
        if [[ -x $SRC/prebuilt/window ]]; then
            install -Dm755 "$SRC/prebuilt/window" "${HOMEFILES[0]}"
            install -Dm644 "$SRC/data/$ID.Plug.svg" "${HOMEFILES[2]}"
            mkdir -p "$DATA/applications"
            sed "s#^Exec=app-plug#Exec=$HOME/.local/bin/app-plug#" "$SRC/data/$ID.Plug.desktop" > "${HOMEFILES[1]}"
            missing=$(ldd "${HOMEFILES[0]}" | grep 'not found' || true); [[ -z $missing ]] || echo "the window misses: $missing"
        fi
        pkexec bash "$SRC/dev-install.sh" --root-install
        check ;;
    *) sed -n '4,15p' "$0"; exit 2 ;;
esac
