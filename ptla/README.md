# PTLA-portal – Portal to Lovely Apps

Avola's app home: pick apps from a hand-picked list, see everything installed on the computer
(however it got there), remove or switch apps, give app icons the theme's colours, and search all
of Flathub. "Portal is Avola's home for apps." The name pairs with AVOLA (A Vault Of Lovely Apps).

**Name (Markus 2026-12-20): PTLA-portal** – where people read it (app menu, window title, docs, the
"first-boot helper" name is gone everywhere). Technical id stays `ptla` (folder `ptla/`, command `ptla`,
desktop file `io.github.markuspeter.PTLA`), so nothing that builds on it has to change.

**Status (2026-12-20): version 2 built** – every catalogue app installs, App icons work (see below).
Version 1 built (Markus 16:50: "build the first part"). Design "PTLA-portal – design"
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
| `image` | part of the image | Proton VPN (dx), fastfetch, wl-clipboard (since 45.20261222.0) |
| `flatpak-bundle` | a developer's own `.flatpak` file – with `repo` the newest GitHub release, checked against GitHub's SHA-256 of the file (or `url` + pinned `sha256`), then `flatpak install --user --bundle` (runtime from Flathub); updated by the daily update (2026-12-22). For this user only, no password: system-wide Flatpak asks for the admin password, at every update too, and failed (2026-12-26) | Subtitle Edit (not on Flathub) |

- **App colours:** only the desktop palette; buttons and cards follow Avola's Roundness.

### Added 2026-12-20 evening (build chat's Bluefin dx list, `claude/bluefin-dx-apps-shell-handover.md`)
- **Homebrew:** restic, rclone, BorgBackup (Backup & sync); tmux, gum, numactl, podman-tui (Software
  development); fastfetch, wl-clipboard (System tools). Each pulls Homebrew in.
- **Flatpak:** Flatpak Builder (Software development); Piper (System tools, dx only – needs `ratbagctl`).
- **Part of the image:** an `image` way may name its rpm (`package`); installed = its command or its rpm,
  shown as "Part of Avola ✓" (Proton VPN on dx).
- **WinBoat:** Podman or Docker (dx has Docker CE now). Nothing in the list pulls ROCm (local AI uses Vulkan).
- **Dropbox** is no longer in PTLA (Markus 2026-12-25): it comes ready with the image, only the sign-in is left.
- A home install the image's `avola-app` doesn't know yet reads "Comes with the next Avola image".

### Version 2 (2026-12-20 evening, Markus: "finish it") – every app installs
Nothing in the catalogue is greyed for "next version" any more. New ways (`libexec/ways.py`):

| Way | What it does | Apps |
|---|---|---|
| `appimage` + `repo` | newest GitHub release with a Linux x86-64 AppImage (stable first, else the newest pre-release); **sha256 = GitHub's digest of the file** (or the release's checksum file) – no checksum, no install; Gear Lever integrates it (`--integrate -y --replace --update-url …/releases/download/*/<name with * for the version>`) | the 15 ArtCraft apps + ArtCraft Launcher (`storytold/*`), SolidCraft (`tangency-labs/solidcraft`), Open CAD Studio (`HakanSeven12/OpenCADStudio`), MitCad (`mitcad/Mitcad`), WinBoat (`TibixDev/winboat`), WinPodX (`kernalix7/winpodx`), ComfyUI (`Comfy-Org/Comfy-Desktop`) |
| `appimage` + `url` | the vendor's fixed HTTPS download (no checksum published – said so in the card) | LM Studio |
| `script` | the vendor's installer, saved to a file and run with stdin closed (every question → "no") | AnythingLLM (its installer checks its own checksum; into `~/AppImages`), Hermes Agent (`hermesagent.com/install.sh`) |
| `npm` | `npm install -g --prefix ~/.local` with Homebrew's Node (installed first) | OpenClaw (then `openclaw onboard --install-daemon` in a terminal) |
| `quadlet` | `podman pull`, a Quadlet `~/.config/containers/systemd/ptla-<unit>.container` (AutoUpdate=registry, starts at login), a menu entry that opens its page | n8n (`localhost:5678`), Open WebUI (`localhost:3000`, host network, talks to Ollama) |

- **No FUSE 2** (`libfuse.so.2` missing – Avola mini today): Gear Lever's menu entry gets
  `env APPIMAGE_EXTRACT_AND_RUN=1`, so old-style AppImages still start (they unpack each start). The
  build chat's proposal to add `fuse` + `fuse-libs` to mini makes that unnecessary.
- **Your apps** also lists every Gear Lever AppImage (also ones added outside PTLA – Gear Lever's own
  list), installer apps, npm apps and Podman services (with running/stopped); removes each the way
  it came in (Gear Lever `--remove --delete`, npm uninstall, stop + remove the Quadlet; the data
  volume only with "Also delete settings and data").
- PTLA's own record: `~/.local/state/avola/ptla-installed.json`.
- **`ptla --page <mine|icons|more|review|group title>`** opens on that page.

### App icons (version 2)
- Original | Theme colours; All apps | Choose …; a drop-down per app: Shaded (default), Flat, Inverted,
  Two accents, Hue shift, Soft mono; a live preview (original → tinted) on every card.
- C++ (`src/icontint.*`, port of `tools/icon-tint.py`): renders each app's icon from the user's own icon
  theme, tints it, writes `~/.local/share/icons/Avola-Tinted-A|B` (32–256 px, `Inherits=` the user's
  theme), switches KDE's icon setting with KDE's `plasma-changeicons`. Menu entries that name their icon
  by a full path (Gear Lever's AppImages) get `Icon=ptla-tint-<id>` with the old value kept in
  `X-PTLA-OriginalIcon` (a system entry gets a user copy, as KDE's menu editor does).
  "Original" puts everything back and switches to the user's theme again.
- Second accent: Avola's partner colour (`avola-partner json`), else the opposite hue.
- Choices: `~/.local/state/avola/icons.json`. **`ptla --retint`** redraws in the current colours;
  `avola-partner` runs it after a change of the bar-icon colour. **`ptla --retint --accent #rrggbb
  --window #rrggbb --text #rrggbb`** draws them for the colours KDE is *about to get*: the shell's
  `avola-colours` runs it (and waits, ~1.5 s) *before* every theme / accent change, then switches KDE's
  colours (Markus 2026-12-23). Reason: Plasma's icons (Kirigami.Icon) reload when the colours, their
  size or their state change – not when the icon theme changes – so icons switched after the colours
  stayed old in the tray and the side panels until hovered. Afterwards `avola-colours` runs
  `--retint --if-changed`, which redraws only if KDE ended up with other colours than expected. **`ptla --retint --if-changed`** (autostart `ptla-retint.desktop`, every login)
  redraws only when colours, choices or the image (`/usr/lib/os-release`) changed – a hash in
  `icons.json` → `sig`; otherwise it does nothing.
- **Bar icons (2026-12-21):** with Avola settings → Colours in the bar → icons on Accent or Partner, and
  "Tray icons: Tinted too", the tinted set also gets copies of KDE's monochrome Status icons (volume,
  network, battery, brightness, weather …) and the notification bell, in that colour. They are SVG text
  with only `.ColorScheme-Text` changed (the `current-color-scheme` block renamed, so KDE doesn't paint
  over it), so they stay sharp at the size the bar uses; fixed colours inside stay KDE's. Their folders
  and `index.theme` sections are copied from the user's theme and its parents. Generic action icons
  (arrows, paste) stay KDE's – apps use them in their toolbars. Text colour → no copies.

### Still to come
- "Switch to …" (move an app from one way to another with its settings), the watcher that notices a
  second copy installed outside PTLA, the check after an edition switch (`ptla --page mine`).
- **Renamed on Flathub (done):** Minder → `io.github.phase1geo.minder`; OrcaSlicer → `com.orcaslicer.OrcaSlicer`;
  Lychee Slicer → `io.mango3d.LycheeSlicer`. **Decided 20 Dec:** GitHub Desktop → GitHub Desktop Plus;
  Sublime Text → home install; the image's "click to install" entries are gone.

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
| `data/io.github.markuspeter.PTLA.svg` | The app icon (start menu, dock, window; Markus 2026-12-26): the logo with fewer, bigger figures – door, fox, lion, one app – in a gold ring like PLUG's. Fixed colours. |
| `tools/ptla-logo.py` | Fills the template with a theme's accent (halo, carpet, inner arch) and text colour (outer arch). |
| `tools/icon-tint.py` | Prototype of the App icons step: one icon in theme colours, six versions (Shaded default, Flat, Inverted, Two accents, Hue shift, Soft mono). |

All drawings are our own. No brand logo is copied or changed in anything we ship (fox, lion and
bird are not Firefox, Thunderbird or Brave).

## How it works (as designed)

- **Welcome:** first start – big logo left, PTLA + "Portal To Lovely Apps" (P T L A in the highlight colour, like SLIDE), short introduction,
  the four parts in a small list. From the second start on the page menu is always on the left.
  Opens by itself only at the first login ("Open again at next login" is off); always in the app
  menu as PTLA-portal.
- **Add apps:** 15 groups (Browsers, Security & passwords, Proton, Backup & sync, Communication,
  Office, Artwork & photo, ArtCraft, CAD, 3D printing, Music & video, System tools, Windows apps,
  Software development, AI), then App icons, More apps, Review & install. Nothing is ticked by
  default; "★ Recommended" is only a badge. Every app has a hover card.
- **Nothing is installed at first boot except Flathub and Gear Lever** (Markus 2026-12-20). What
  used to come by itself is now in PTLA, marked **"★ Highly recommended"** (first in its group,
  accent-coloured badge), installed exactly the way it was before:
  Obsidian (Office, Flatpak), Visual Studio Code
  (Software development, `avola-app` home install), Homebrew (Software development, `avola-brew
  setup`), Claude Desktop (AI, `avola-app` home install), Claude Code (AI, Anthropic's official
  installer into ~/.local/bin). The **AI** group (Markus 2026-12-20) lists 26 apps by how much they are used: Claude Desktop,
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

## Catalogue format
`pages.json` format 2: per app `name`, `badge`, `summary`, `source`, `hover` (what, pro, con, how),
optional `needs` (`edition`, `commands`, `why`), optional `requires` (other apps, by name), and `way`:
`flatpak` (`id`), `home` (`id`), `brew-setup`, `brew` (`formula`), `script` (`url`, `check` | `path`,
`env`, `remove`, `note`), `webapp` (`url`), `image` (`command`, `package`), `appimage`
(`repo` [+ `asset` regex] | `url` [+ `file`, `update_url`, `note`], `match`), `npm` (`package`,
`args`, `check`, `note`), `quadlet` (`image`, `unit`, `ports`, `volumes`, `env`, `network`, `open`),
`flatpak-bundle` (`id`, `repo` [+ `asset` regex] | `url` + `sha256` [+ `version`]).

## The daily update (Markus 2026-12-22)
`ptla`'s backend `update` runs once a day from Avola's `avola-app-update.service` (the build adds it next to
`avola-app update all`). It covers what has no updater of its own:
- **Flatpak files** (`flatpak-bundle` with `repo`): a newer GitHub release → downloaded, checksum-checked,
  reinstalled; a notification names what was updated. One that was removed (in Discover, too) stays away, one installed by hand is taken over (2026-12-26).
  Steps and failures: `journalctl -t ptla`. Test: `python3 tests/flatpak-file-test.py`.
- **npm** installs: `npm update -g --prefix ~/.local <package>`.
- **Podman services** (Quadlets, `AutoUpdate=registry`): `podman auto-update`.
- **AppImages** – switch in Your apps, "Update AppImages automatically": on → `gearlever --update --all --yes`
  (Gear Lever's own command); off (default) → `gearlever --list-updates`, a notification when some can be updated.
- **Flathub apps** – switch "Update Flathub apps automatically": on → `flatpak update -y` (system and user); off
  (default) → Discover tells, as KDE does.
Settings: `~/.config/avola/ptla-updates.json`. Home installs and Homebrew stay with `avola-app update all`.

## Install (later)

The build pins a commit of this repo and installs `ptla/` (app, catalogue, logo). Config the
build ships: edition (mini/dx), theme colours come from KDE's colour scheme.

## App icons – safe rewrite (VM 2026-12-21)
A theme change started `ptla --retint` twice; both rewrote `Avola-Tinted-A` while it was active, so every
KDE app logged "Icon theme not found" and the Claude entry (`Icon=ptla-tint-…`) showed a blank page.
Now: one run at a time (`icons.json.lock`); the new set is built in `Avola-Tinted-X.tmp` and renamed into
the slot that is neither active nor written last (`icons.json` → `slot`), then KDE is switched; the other
slot stays until the next run. Renamed icons also get their untinted original in
`~/.local/share/icons/hicolor/<size>/apps/ptla-tint-<id>.png`, so another icon set shows the real logo;
"Original" removes those.

## App icons – tray icons too (Markus 2026-12-21)
Tray icons (KDE's StatusNotifierItem, read with `busctl`) that the app asks for **by name** get a tinted copy
in the same icon set, if they are coloured (monochrome / `-symbolic` ones already follow the text colour).
Names seen once are kept (`icons.json` → `trayIcons`), so apps that aren't running keep their tint. Icons in an
app's own folder (`IconThemePath`) or sent as a picture (Electron apps) stay as they are. App icons →
Tray icons: "Tinted too" (default) | "Leave them" (`tray: false`).

## Languages (2026-12-23)
The app's own texts in English (British, in the code), US English, German, French, Spanish, Italian,
Portuguese (Brazil), Hindi, Simplified Chinese and Russian – Qt's own system: `qsTr()`/`tr()`,
`i18n/ptla_<lang>.ts`, compiled `.qm` files built into the app; it follows the desktop's language
(KDE: System Settings → Region & Language), a missing text or language shows in English. After
changing texts: `tools/i18n.sh update ptla ptla`, translate the new entries, `tools/i18n.sh release ptla
ptla`, commit `.ts` and `.qm`. Names stay English (PTLA, "Portal To Lovely Apps", app names).
**The catalogue and the progress lines** (app descriptions, pros and cons, how each is installed, page
texts, "Getting … from …" lines): `catalogue/i18n/<lang>.json` maps the English text to its translation
(`{"English": "Translation"}`); the backend (`ways.T()`) shows the translation for the desktop's language
(LANGUAGE, LC_ALL, LC_MESSAGES, LANG), English for anything missing. App names, ids and commands stay
as they are. After changing the catalogue: `python3 ptla/tools/i18n-strings.py` (writes
`catalogue/i18n/strings.txt`, every text to translate) and `… check` (how many each language has);
add the new texts to every `<lang>.json`. Texts in code: `T("…")` / `ways.T("…")`, or `N_("…")` where
they are looked up later.
