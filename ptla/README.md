# PTLA-portal – Portal to Lovely Apps

Avola's app home: pick apps from a hand-picked list, see everything installed on the computer
(however it got there), remove or switch apps, give app icons the theme's colours, and search all
of Flathub. "Portal is Avola's home for apps." The name pairs with AVOLA (A Vault Of Lovely Apps).

**Name (Markus 2026-12-20): PTLA-portal** – where people read it (app menu, window title, docs, the
"first-boot helper" name is gone everywhere). Technical id stays `ptla` (folder `ptla/`, command `ptla`,
desktop file `io.github.markuspeter.PTLA`), so nothing that builds on it has to change.

**Status (2026-12-20): version 1 built** (Markus 16:50: "build the first part"). Design "PTLA-portal – design"
(all pages, every theme): https://claude.ai/artifact/P2E33yi9HJrxEVd5Q5fWkv
App list "PTLA-portal – app list" (sheet): https://claude.ai/artifact/M7bM78AwA6DfdhfQEKGeq3 · catalogue page "PTLA-portal": https://claude.ai/artifact/JkCz4Cwd28BT8QVnf6HUAs
Decisions and build notes: project doc `claude/welcome-helper-windows-apps-handover.md`.

### Version 1 – what it does
- **Welcome** (first start: big logo in the desktop's accent, no menu; from then on the page menu is on the
  left). Opens by itself only at the first login (`ptla --first-login` from the autostart entry exits once the
  welcome was seen – `~/.local/state/avola/ptla-welcome.done`).
- **The 15 groups** with every app: icon (Flathub's AppStream icon when the computer has it, else a letter tile),
  badge, one line, source, hover card (what, plus, minus, how). Nothing ticked by default.
  - Greyed with the reason: "Needs Avola dx – switch first" (+ "Open Image Switcher").
  - Or "Comes with the next PTLA-portal version – …" for the ways v1 can't install yet.
  - `requires`: ticking Ollama adds Homebrew ("added – another app needs it"), installed first.
- **Review & install:** the list, one button, a bar over all apps, the state of each (its last output line).
- **Your apps:** every Flatpak (system and user, also from Discover), home installs (`avola-app list`), Claude
  Code, Homebrew formulae (`brew leaves`), PTLA's web apps.
  - Remove the way it came in; "Also delete settings and data" is off by default.
  - "Open in Discover".
  - The same name twice → "Installed twice – keep one?".
- **More apps:** Flathub search in the local AppStream data (`flatpak search`, the same list Discover shows);
  ticked results go to Review.
- **Install ways in v1** (`way` in `catalogue/pages.json`, format 2):

| Way | What it does | Apps |
|---|---|---|
| `flatpak` | `flatpak install --system flathub <id>` – Flatpak's own prompt, as in Discover | 102 apps; ids checked against Flathub, 2026-12-20 |
| `home` | `avola-app install <id>` – only when the image's `avola-app list` knows the id, else greyed "comes with the next Avola image" | Claude Desktop, VS Code, Proton Pass / Mail / Authenticator; **Sublime Text** and **ChatGPT** once the image's avola-app has them |
| `brew-setup` | `avola-brew setup` in a Konsole window – it asks for the password once | Homebrew |
| `brew` | `brew install <formula>` | Ollama, Codex CLI, Gemini CLI, OpenCode |
| `script` | the official installer | Claude Code: `curl -fsSL https://claude.ai/install.sh \| bash` |
| `webapp` | a menu entry: own window in a Chromium-based Flatpak browser if one is installed, else the default browser | Gemini, Copilot, Perplexity, Grok, DeepSeek, Le Chat, Nano Banana, Midjourney |
| `dropbox` | `dropbox start -i` (Dropbox's own download) + KDE's Dolphin Dropbox plugin switched on; the sidebar entries come from the image's `avola-user-setup` at the next login | Dropbox |
| `image` | part of the dx image | Proton VPN |

- **App colours:** only the desktop palette; buttons and cards follow Avola's Roundness.

### Added 2026-12-20 evening (build chat's Bluefin dx list, `claude/bluefin-dx-apps-shell-handover.md`)
- **Homebrew:** restic, rclone, BorgBackup (Backup & sync); tmux, gum, numactl, podman-tui (Software
  development); fastfetch, wl-clipboard (System tools). Each pulls Homebrew in.
- **Flatpak:** Flatpak Builder (Software development); Piper (System tools, dx only – needs `ratbagctl`).
- **Part of the image:** an `image` way may name its rpm (`package`); installed = its command or its rpm,
  shown as "Part of Avola ✓" (Proton VPN on dx).
- **WinBoat:** Podman or Docker (dx has Docker CE now). Nothing in the list pulls ROCm (local AI uses Vulkan).
- **Dropbox:** after `dropbox start -i` the image's original entry (`/usr/share/avola/dropbox/dropbox.desktop`)
  is copied to `~/.local/share/applications/` – the menu entry shows at once.
- A home install the image's `avola-app` doesn't know yet reads "Comes with the next Avola image".

### Version 1 – not yet (greyed with "Comes with the next PTLA-portal version")
- AppImages:
  - ArtCraft;
  - SolidCraft, Open CAD Studio, MitCad;
  - WinBoat, WinPodX;
  - LM Studio, ComfyUI, AnythingLLM.
- OpenClaw (npm), Hermes Agent (installer), n8n / Open WebUI (Podman Quadlets).
- App icons tinting (`tools/icon-tint.py` is the prototype).
- "Switch to …", the watcher for new installs, the after-switch check.
- **Decided (Markus 2026-12-20):**
  - **GitHub Desktop → GitHub Desktop Plus** (`org.desktop_plus.desktop-plus`, an up-to-date fork), because
    Flathub no longer maintains the GitHub Desktop Flatpak.
  - **Sublime Text:** a home install like VS Code (`avola-app` entry `sublime-text`, Sublime HQ's own
    download), because its Flatpak is no longer maintained.
  - **The image's "… – click to install" menu entries go:** PTLA-portal is the one place for adding apps.
- **Renamed on Flathub:**
  - Minder → `io.github.phase1geo.minder`;
  - OrcaSlicer → `com.orcaslicer.OrcaSlicer`;
  - Lychee Slicer → `io.mango3d.LycheeSlicer`.

### Build and install
```
cmake -B build -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build && cmake --install build
```
Needs Qt 6.4+ (Core, Gui, Network, Qml, Quick, QuickControls2), like the Bootc Image Switcher.

| Installs | Where |
|---|---|
| `ptla` | `/usr/bin` |
| `backend` | `/usr/libexec/ptla` |
| catalogue + logo template | `/usr/share/ptla` |
| menu entry `io.github.markuspeter.PTLA.desktop` | |
| `/etc/xdg/autostart/ptla-first-login.desktop` | |

- **Config the build ships:** `/usr/share/ptla/config.json` (or `/etc/ptla/config.json`), e.g. `{"edition": "dx"}`.
  The edition only changes wording; whether a dx app can be ticked is decided by its `needs.commands`.
- **Try from a checkout:**

```
PTLA_LIBEXEC=$PWD/libexec PTLA_QML_DIR=$PWD/qml build/ptla
```

  The backend finds the catalogue next to it.

## What is in this folder now

| Path | What |
|---|---|
| `catalogue/pages.json` | Catalogue (format 2): 17 pages, 159 apps with summary, badge, source, hover card, `needs`, `requires` and `way` (how v1 installs it). |
| `src/`, `qml/`, `libexec/backend`, `CMakeLists.txt` | The app (v1). |
| `data/*.desktop`, `data/config.example.json` | Menu entry, first-login autostart, config example. |
| `data/logo/ptla-logo-template.svg` | The logo (B2): Avola's two arches, light from the door, a soft light carpet with a round end, app tiles and our own fox, lion and bird coming out. Colour placeholders `{ACCENT}`, `{OUTER}`, `{TINT..}`. |
| `data/logo/ptla-logo-*.svg` | Ready versions: Avola dark, Avola light, Supernova neon magenta. |
| `tools/ptla-logo.py` | Fills the template with a theme's accent (halo, carpet, inner arch) and text colour (outer arch). |
| `tools/icon-tint.py` | Prototype of the App icons step: one icon in theme colours, six versions (Shaded default, Flat, Inverted, Two accents, Hue shift, Soft mono). |

All drawings are our own. No brand logo is copied or changed in anything we ship (fox, lion and
bird are not Firefox, Thunderbird or Brave).

## How it works (as designed)

- **Welcome:** first start – big logo left, PTLA + "Portal to Lovely Apps", short introduction,
  the four parts in a small list. From the second start on the page menu is always on the left.
  Opens by itself only at the first login ("Open again at next login" is off); always in the app
  menu as PTLA-portal.
- **Add apps:** 15 groups (Browsers, Security & passwords, Proton, Backup & sync, Communication,
  Office, Artwork & photo, ArtCraft, CAD, 3D printing, Music & video, System tools, Windows apps,
  Software development, AI), then App icons, More apps, Review & install. Nothing is ticked by
  default; "★ Recommended" is only a badge. Every app has a hover card.
- **Nothing is installed at first boot except Flathub and Gear Lever** (Markus 2026-12-20). What
  used to come by itself is now in PTLA, marked **"★ Highly recommended"** (Dropbox: "★ Recommended"; first in its group,
  accent-coloured badge), installed exactly the way it was before:
  Obsidian (Office, Flatpak), Visual Studio Code
  (Software development, `avola-app` home install), Homebrew (Software development, `avola-brew
  setup`), Claude Desktop (AI, `avola-app` home install), Claude Code (AI, Anthropic's official
  installer into ~/.local/bin). **Dropbox** (Backup & sync) is only "★ Recommended"; it installs
  Dropbox's own download together with the Dolphin plugin (KDE's setting switched on) and the Nautilus
  extension, plus the sidebar entries. The **AI** group (Markus 2026-12-20) lists 26 apps by how much they are used: Claude Desktop,
  Claude Code (★ Highly recommended), then for fairness the big competitors – ChatGPT (OpenAI's Linux rpm,
  home install), Gemini, Copilot, Perplexity, Grok, DeepSeek, Le Chat, Nano Banana, Midjourney (web apps: a
  menu entry that opens the site in its own window) – then Ollama and LM Studio (★ Recommended), Codex CLI,
  Gemini CLI, OpenCode, OpenClaw, Hermes Agent, ComfyUI, n8n, Open WebUI, GPT4All, Jan, Alpaca, AnythingLLM,
  Speech Note. Icons of the web apps and several tools are neutral placeholders in the design; the real icon
  comes from the app/site at install.
- **`requires`** (Markus 2026-12-20): an app that needs another app to install (today: Homebrew for Ollama,
  Codex CLI, Gemini CLI, OpenCode, OpenClaw) shows "Needs Homebrew · added with it" on its card; ticking it
  ticks Homebrew too, and PTLA installs Homebrew first. Distrobox needs are dx-only and use `needs` (greyed out
  on mini) instead.
- **Install methods:** Flatpak from Flathub; Proton apps straight from Proton (VPN from Proton's
  signed repo, Pass/Mail/Authenticator rpm checked against Proton's SHA-512, into the home
  folder); AppImages (ArtCraft, new CAD apps, WinBoat, WinPodX) from the project's GitHub release,
  checked against the release checksum, managed by Gear Lever; home installs via the build's
  `avola-app`. Proton note: no ties to Proton, no kickbacks; chosen for open code, a full suite
  and Swiss privacy law.
- **Each entry lists what it needs** (`needs`: edition, commands, why). On an edition that can't
  run it, the entry stays **visible but greyed out** and can't be ticked (Markus 2026-12-20); its
  card says "Needs Avola dx – switch to the dx image first" with the reason from `why` and an
  "Open Image Switcher" button. Same in Review (nothing greyed can get there) and in Your apps
  (an app installed on dx that no longer works after a switch to mini is marked "needs dx").
  Checked 2026-12-20 – needs dx: **WinBoat, WinPodX** (Podman Compose, FreeRDP 3, KVM),
  **Proton VPN** (an rpm in the dx image; mini can't add system packages), **DistroShelf**
  (Distrobox), More apps results that exist **only as Fedora packages** (Distrobox).
  **ClamUI** needs ClamAV on the system (`clamscan`, `freshclam`): dx gets ClamAV in the image
  (Markus 2026-12-20), the daemon and automatic updates off – scans and updates only when started
  from ClamUI; mini has none, so ClamUI is greyed out there.
  Everything else works on mini: all other Flatpaks bring what they need (Podman Desktop uses the
  `podman` of the Kinoite base), Proton Pass/Mail/Authenticator and the AppImages (ArtCraft, the
  new CAD apps) are home installs (`avola-app`, Gear Lever).
- **Your apps:** every installed app once, with how it is installed: image, Flatpak (also those
  from Discover – same Flatpak database), home install, AppImage, Distrobox export, Homebrew.
  Remove the way it came in ("Also delete settings and data" off by default); "Installed twice"
  → keep one; "Switch to …" installs the new way, copies settings, removes the old. Image apps:
  no remove, KDE's "Hide from menu". "Open in Discover" per app (KDE first – Discover stays the
  store for browsing and system updates).
- **Watcher:** a user path unit sees new Flatpak exports / menu entries: tints new icons if "All
  apps" is on, and notifies "… is installed twice – keep one?".
- **After a mini ↔ dx switch:** opens once on Your apps if there are duplicates or missing needs.
- **App icons:** Original | Theme colours, All apps | Choose… (image apps included). Each icon
  starts Shaded, a drop-down per icon picks another version; stored per app in
  `~/.local/state/avola/icons.json`, kept across theme changes. Writes a small icon theme in the
  home folder (`Inherits=` the current one) and switches KDE's icon theme setting to it; apps that
  name their icon by path get a user copy of their menu entry. Undo = KDE's icon setting.
- **More apps:** search of the same AppStream catalogue Discover uses (local, updated with the
  system); ticked apps go to Review. RPM-only programs: on dx, into a Distrobox + menu export.
- **Security:** system-wide changes only through polkit with the admin password every time
  (system Flatpaks use Flatpak's own prompt, as in Discover). No "allow without asking".

## Catalogue format (to finish when building)

Each app in `pages.json` gets: `id` (one per app, used for the duplicate check), `ways` (all
known install ways with how to detect each: `rpm`, `flatpak:<id>`, `home:<avola-app id>`,
`appimage:<repo>`, `distrobox:<exported name>`, `brew:<formula>`), `install` (the way PTLA uses),
`needs` (`edition: dx`, `commands`, `why` – already filled in for the dx-only apps), optional `prefer` per edition.

## Install (later)

The build pins a commit of this repo and installs `ptla/` (app, catalogue, logo). Config the
build ships: edition (mini/dx), theme colours come from KDE's colour scheme.
