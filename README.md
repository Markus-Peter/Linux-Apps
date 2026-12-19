# Linux-Apps

Small Linux apps by Markus Peter, each in its own folder, each usable in any of the image
builds (Avola OS KDE, Atomic Hyprland, Starhaven …) – nothing in here depends on one build.

| App | Folder | What it does | Status |
|---|---|---|---|
| Bootc Image Switcher | [`bootc-image-switcher/`](bootc-image-switcher/) | Shows the system images on the machine (running, fallback, backup), keeps or locks one, updates, and switches to another of your own signed images – every change asks for the admin password | first version built, VM test next |

## How an app is used in a build

A build pins a commit of this repo and installs only the app folders it wants. Each app's
README says what it installs and which config file a build ships with it.
