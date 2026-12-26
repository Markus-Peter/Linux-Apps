# PLUG – Pause Lovely Uplinks Globally

Which app may go online, and what does it send? PLUG lets you plug or unplug every app's internet
access, unplug everything at once, and see how much each app sends and where to. For any Linux desktop;
KDE first, with a widget for Avola's side panels and top bar. Later maybe macOS and Windows.

The name and the tagline stay English in every language. **Status: engine, command, widget
and window work with real data and passed five VM rounds (2026-12-24), the last one with the Rust engine.
Nothing here is installed by an image.**

| | |
|---|---|
| Name for people | **PLUG**, tagline "Pause Lovely Uplinks Globally" (initials in the accent colour) |
| Program | `app-plug` |
| App id | `io.github.markuspeter.Plug` |
| Widget | `org.avola.plug` (an `org.avola.` id, so it follows Avola's Roundness slider) |
| Logo | an electric guitar: cable in = plugged, cable ripping out = the app's logo, acoustic guitar = unplugged |

## Three levels

1. **Dock strip** (in a vertical side panel): the guitar (opens everything), then one icon per category – AI, web browsers, office, mail and chat, system, games,
   devices. Under each icon a dot per app (filled = plugged in, a ring = unplugged); a gold number when an app
   of that category waits for an answer. While PLUG is off the whole row is there too, in grey and without dots; a
   click opens the pop-up with "Switch PLUG on". In a top bar the widget is only the guitar.
2. **Pop-up** (from the dock: everything, or one category): the header (mark, PLUG, tagline, pin), what
   goes out right now, Unplug everything, the app that waits for an answer (Allow / Once / Block), the
   categories as foldable headings with one row per app (its own icon, today's traffic, the guitar
   switch), Devices (Bluetooth, connected devices, the microphone – KDE's own switches), Open PLUG.
3. **Window** (`app-plug window [--page overview|apps|app:ID|blocked|devices|settings]`): the header on every page; Overview
   (sent / received, apps plugged in, blocked attempts, sent per hour by app, who sends the most, new places), Apps (all,
   by category, with search), one app (Plugged / Local network only / Unplugged, 7 days, category, places it talks to),
   Blocked (which app was blocked, where it wanted to go, how often, when; today, 7 or 30 days),
   Devices, Settings (on / off, what PLUG can not do). Schedules and rules per place are not built.

## The engine

- **PLUG's own engine:** nftables in its own table next to firewalld, apps told apart by the systemd unit the desktop
  starts them in. No OpenSnitch code (Markus dropped the OpenSnitch variant on 2026-12-24). Written in Rust since 2026-12-24;
  the first, Python version is in the history (`2e579b9`) and gave the same answers on the same data.

## Rules it follows

- Colours from the desktop only (widget: Kirigami.Theme; window: SystemPalette). The Roundness comes from
  the widget config (`buttonRadius`, written by `avola-dock buttons`) and, in the window, from an optional
  `[look]` block in the config, as in SLIDE.
- **Passwords (Markus 2026-12-24, an exception for PLUG only):** cutting is one click without a password; letting an
  app, a category or everything back in is two clicks (red for 4 s, the second one does it) without a password; an app
  that was never allowed before needs the admin password every time. The engine enforces the last one itself
  (polkit actions `io.github.markuspeter.Plug.cut | plug | allow | status`), whatever the interface does.
- **Words (Markus 2026-12-24):** connection working = **plugged**, connection cut = **unplugged**, everywhere people see
  it. A switch shows its state (guitar, category button), its tooltip says what a click does. "Pause" stays only in the
  tagline. (Inside the code the modes are still called `online` / `lan` / `paused`.)
- **Off by default.** `app-plug on` / `off` (admin password). At the first switch-on every app installed then counts as
  allowed; an app installed later has to ask.
- KDE first: Bluetooth and the microphone are KDE's own switches (BlueZ, PipeWire), only flipped here.
- Texts: `qsTr` in the window, `i18n()` in the widget; en_GB base plus en_US, de, it, fr, es, pt_BR, hi,
  zh_CN, ru (the widget's description is in all of them; the rest comes with the first real build).

## How the engine works (`engine/`, a small Rust program, runs as root)

- The desktop starts every app in its own systemd unit (`app-<id>@….service`, `app-flatpak-<id>-….scope`). plugd
  watches those cgroup folders and gives each unit a rule in its own table, `inet plug`. Other tables are never touched.
- Online: bytes up / down per app, per place (address + port) and per hour. Local network counted apart. Names come
  from systemd-resolved's cache; websites that share one address show all their names ("a / b"). History: `/var/lib/app-plug/traffic.db`, 30 days, readable by root only.
- Some apps run under two names (Claude Desktop starts as `avola-claude-desktop` and goes on as `com.anthropic.Claude`).
  The menu entry's `StartupWMClass` ties them together: both count as known at the first switch-on, and `app-plug` shows
  and switches them as one app. The same goes for helpers such as `org.kde.discover.notifier`.
- Cut: refused at once (TCP reset / ICMP), local network too; programs on this computer (127.0.0.1) still reachable.
- A unit without a rule yet is held for the milliseconds until it has one, so a new app cannot slip out.
- An app that is uninstalled leaves the list, and a day later PLUG forgets its permission and every other choice: installed
  again, it has to ask (Markus 2026-12-24). The day protects apps that are only missing for a moment, e.g. during an update.
  What it sent stays in the totals. An app without a menu entry of its own is never treated as uninstalled.
- When the engine stops or crashes, its table goes away and every app is online.

**What it can not do**
- Commands started in a terminal count as the terminal.
- The app is recognised by the name the desktop starts it under. A program that wants to cheat can start itself under
  another name or outside the desktop's app folder: PLUG keeps normal apps in check, it is not protection against malware.
- A cut app can still have names looked up by the system's DNS service (it gets the address, but cannot connect). On purpose
  (Markus 2026-12-26): that is how the page "Blocked" can say where it wanted to go.
- "Every app is unplugged" means apps: the system itself (updates, time, DNS) and other users' services stay online.
- Containers (Podman, Docker) and system services are not covered, except `ollama.service` and the ones in the config.

## The commands

`app-plug --help` lists them. `status --json` feeds the widget and the window.

## Languages

British English in the code; en_US, de, fr, es, it, pt_BR, hi, zh_CN, ru. PLUG and the tagline stay English.
- Window: `i18n/plug_<lang>.ts` (`../tools/i18n.sh update|release . plug`, run from here; commit the `.qm` files too).
- Widget: `po/<lang>/….po` (`tools/i18n-widget.sh update|compile`; the `.mo` files go into the widget's own `contents/locale`).
- Password dialog, menu entry, widget description: in `data/` and `metadata.json`. Terminal output of `app-plug` is English.

## Trying it without an image

`./dev-install.sh` (one password), `./dev-install.sh --check`, `./dev-install.sh --remove`. /usr is not touched.
`cargo test` in `engine/` runs the small tests; `sudo unshare -m -n python3 tests/engine-test.py` tests the engine with real traffic in its own network namespace.

## Where the files go in an image

| File | Goes to |
|---|---|
| `bin/app-plug` | `/usr/bin/` |
| `plugd` (built from `engine/`) | `/usr/libexec/app-plug/` |
| `data/app-plug.service` | `/usr/lib/systemd/system/` (not enabled) |
| `data/io.github.markuspeter.Plug1.conf` | `/usr/share/dbus-1/system.d/` |
| `data/io.github.markuspeter.Plug.policy` | `/usr/share/polkit-1/actions/` |
| `data/config.toml` | `/usr/share/app-plug/` |
| `window` (built from `src/`, `qml/`) | `/usr/libexec/app-plug/` |
| `data/io.github.markuspeter.Plug.desktop`, `.svg` | `/usr/share/applications/`, `/usr/share/icons/hicolor/scalable/apps/` |
| `plasmoid/org.avola.plug/` | `/usr/share/plasma/plasmoids/` |

`cmake -B build -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build && cmake --install build` does all of it. The window
needs Qt 6.6 or newer (Core, Gui, Network, Qml, Quick, QuickControls2); the engine needs cargo 1.77 or newer, sqlite-devel and
dbus-devel to build and the plain libraries to run. cargo loads its few libraries from crates.io, pinned in `engine/Cargo.lock`.

Needs: nftables, systemd, polkit, python3-gobject; for Devices bluez, pipewire-utils, wireplumber.

## Files

- `qml/` – the window (QtQuick.Controls only; `Btn.qml`, `Tag.qml` from SLIDE; `PlugMark.qml`).
- `plasmoid/org.avola.plug/` – the widget (`PillButton`, `Seg`, `Sub`, `Pin`, `Exec` copied from Avola
  settings / PULSE in Avola-OS-KDE-Shell; keep the copies the same).
- `tools/plug-mark.py` – writes `PlugMark.qml` (both copies) and the app icon from `tools/plug-mark-paths.json`: the guitar Markus built
  himself, traced from his photo (plugged / ripping), and an acoustic one (unplugged).
- `tools/preview/` – renders the previews with example data and stand-in Plasma / Kirigami modules:
  ```sh
  pip install PySide6        # plus xvfb for real OpenGL clipping
  cd tools/preview
  PREVIEW_GL=1 QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 1600x1000x24" \
      python3 widget.py /tmp/widget.png dark 100 en vertical      # dark|light, roundness 0-100, en|de|fr|…, vertical|horizontal
  PREVIEW_GL=1 QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 1600x1000x24" \
      python3 window.py /tmp/window.png dark 100 en overview      # overview|apps|app:ollama|blocked|devices|settings
  ```

## Next

- Into an image: the handover for the shell and build chats is the project doc `claude/plug-image-handover.md`.
- IPv6 has not been tested with real traffic yet.

The window open at shutdown comes back after login through KDE's own session setting ("On last logout"), checked in the VM.

## Licence

GPL-3.0-only, see `LICENSE` (Markus 2026-12-25): everybody may use, change and share PLUG; whoever passes on a changed version
shares its source code too. The libraries it uses (Rust crates, Qt, SQLite, D-Bus) keep their own licences. This covers
`app-plug/` only, not the other apps in this repo.
