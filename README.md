# Linux-Apps

Small Linux apps by Markus Peter, each in its own folder, each usable in any of the image
builds (Avola OS KDE, Atomic Hyprland, Starhaven …) – nothing in here depends on one build.

| App | Folder | What it does | Status |
|---|---|---|---|
| Bootc Image Switcher | [`bootc-image-switcher/`](bootc-image-switcher/) | Shows the system images on the machine (running, fallback, backup), keeps or locks one, updates, and switches to another of your own signed images – every change asks for the admin password | first version built, VM test next |
| PTLA-portal – Portal to Lovely Apps | [`ptla/`](ptla/) | App home: hand-picked apps, every installed app shown once (remove, switch, no duplicates), app icons in theme colours, search all of Flathub | version 2: every catalogue app installs (Flatpak, Homebrew, home, AppImage via Gear Lever, installers, npm, Podman services), Your apps, Flathub search, App icons in theme colours |
| PLUG – Pause Lovely Uplinks Globally | [`app-plug/`](app-plug/) | Plug or unplug each app's internet access, unplug everything at once, see what each app sends and where to; a dock widget for side panels and a window | engine, command, widget and window work (four VM rounds); off by default; not in an image yet – the root part becomes Rust first |

## How an app is used in a build

A build pins a commit of this repo and installs only the app folders it wants. Each app's
README says what it installs and which config file a build ships with it.
