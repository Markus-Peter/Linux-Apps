# PLUG – Pause Lovely Uplinks Globally

Which app may go online, and what does it send? PLUG lets you plug or unplug every app's internet
access, pause everything at once, and see how much each app sends and where to. For any Linux desktop;
KDE first, with a widget for Avola's side panels and top bar. Later maybe macOS and Windows.

The name and the tagline stay English in every language. **Status: previews only** – the window and the
widget are drawn with example data; there is no engine and no service yet, and nothing here is built or
installed by an image.

| | |
|---|---|
| Name for people | **PLUG**, tagline "Pause Lovely Uplinks Globally" (initials in the accent colour) |
| Program | `app-plug` |
| App id | `io.github.markuspeter.Plug` |
| Widget | `org.avola.plug` (an `org.avola.` id, so it follows Avola's Roundness slider) |
| Logo | an electric guitar: cable in = online, cable ripping out = the app's logo, acoustic guitar = paused |

## Three levels

1. **Dock strip** (in a vertical side panel): the guitar (opens everything), a pause button (stops
   everything), then one icon per category – AI, web browsers, office, mail and chat, system, games,
   devices. Under each icon a dot per app (filled = online, a ring = paused); a gold number when an app
   of that category waits for an answer. In a top bar the widget is only the guitar.
2. **Pop-up** (from the dock: everything, or one category): the header (mark, PLUG, tagline, pin), what
   goes out right now, Pause everything, the app that waits for an answer (Allow / Once / Block), the
   categories as foldable headings with one row per app (its own icon, today's traffic, the guitar
   switch), Devices (Bluetooth, connected devices, the microphone – KDE's own switches), Open PLUG.
3. **Window**: the header on every page; Overview (sent / received today, apps online, blocked attempts,
   sent per hour by app, top senders, new connections) and one app (Online / Local network only / Ask
   each time / Paused, sent per day, the places it talks to with an allow / block each). Traffic, Places,
   Rules and schedules, Categories, Devices and Settings follow.

## Engines – two tracks, decided later

- **Track A:** OpenSnitch's daemon (`opensnitchd`) as the engine, PLUG as its window. Counts connections,
  asks before a new connection. GPL-3 applies to that track.
- **Track B:** PLUG's own engine – nftables in its own table next to firewalld, apps told apart by the
  systemd scope KDE starts them in; bytes per app and per place, live speed. Written from scratch (no
  OpenSnitch code); Rust is the proposal for its root part.
- Both are built side by side, step by step; the window and the widget are the same for both and show
  which engine runs. Which one ships is decided after the VM tests.

## Rules it follows

- Colours from the desktop only (widget: Kirigami.Theme; window: SystemPalette). The Roundness comes from
  the widget config (`buttonRadius`, written by `avola-dock buttons`) and, in the window, from an optional
  `[look]` block in the config, as in SLIDE.
- Anything that changes the system goes through polkit and asks for the admin password every time
  (`auth_admin`). The widget only calls `app-plug …`; that command asks.
- KDE first: Bluetooth and the microphone are KDE's own switches (BlueZ, PipeWire), only flipped here.
- Texts: `qsTr` in the window, `i18n()` in the widget; en_GB base plus en_US, de, it, fr, es, pt_BR, hi,
  zh_CN, ru (the widget's description is in all of them; the rest comes with the first real build).

## The commands (planned, the QML already calls them)

| Command | What |
|---|---|
| `app-plug status --json [--range today\|7d\|30d]` | everything the widget and the window show (no password) |
| `app-plug app <id> plug\|unplug` / `app-plug app <id> mode online\|lan\|ask\|paused` | one app |
| `app-plug all pause\|resume` | everything at once |
| `app-plug answer <id> allow\|once\|block` | the app that waits for an answer |
| `app-plug device <id> on\|off` | Bluetooth, a device, a microphone (KDE's switches) |
| `app-plug window [--page …]` | opens the window |

## Files

- `qml/` – the window (QtQuick.Controls only; `Btn.qml`, `Tag.qml` from SLIDE; `PlugMark.qml`).
- `plasmoid/org.avola.plug/` – the widget (`PillButton`, `Seg`, `Sub`, `Pin`, `Exec` copied from Avola
  settings / PULSE in Avola-OS-KDE-Shell; keep the copies the same).
- `tools/plug-mark.py` – writes `PlugMark.qml` (both copies) from `tools/plug-mark-paths.json`.
- `tools/preview/` – renders the previews with example data and stand-in Plasma / Kirigami modules:
  ```sh
  pip install PySide6        # plus xvfb for real OpenGL clipping
  cd tools/preview
  PREVIEW_GL=1 QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 1600x1000x24" \
      python3 widget.py /tmp/widget.png dark 100 en vertical      # dark|light, roundness 0-100, en|de, vertical|horizontal
  PREVIEW_GL=1 QT_QPA_PLATFORM=xcb xvfb-run -a -s "-screen 0 1600x1000x24" \
      python3 window.py /tmp/window.png dark 100 en overview      # overview|app
  ```

## Next

- VM tests: OpenSnitch's UI protocol and licence; blocking KDE's app scopes with nftables / systemd.
- The service and `app-plug` itself; then a real build (CMake, translations) – nothing for an image before that.
- Avola: placing the widget in a side panel needs `avola-sidepanels` to place widgets, not only Quick launch
  (shell chat).
