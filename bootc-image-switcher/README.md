# Bootc Image Switcher

A small app for image-based ("atomic", bootc/ostree) systems: see which system images are on the
machine, keep or lock one, update, and switch to another of **your own, signed** images.
Planned 2026-12-13/14 in the Gladsheim "KDE shell extension" chat. **Status (2026-12-15): first
version built** – compiles, the window and the helper are tested with stand-in system tools; not yet
tried on a real machine (VM test next).

Every button runs the standard command and shows its output – no hidden logic. Every change asks
for the admin password in the desktop's own password dialog.

## Where it is used

- **Avola OS KDE (formerly Gladsheim):** the image-switcher button of the Avola menu opens the app on the left
  half of the screen, rising above the button (placed by a KWin window rule – a KDE setting). Also
  started by "System images" in Avola settings and from the start menu.
- **Other builds:** a normal app window from the start menu / launcher. It runs on any desktop
  that has a polkit agent.

**Name (Markus 2026-12-22): SLIDE – Switch Lovely Images Directly and Easily.** Only the name people see
(menu entry, window title, the header with its mark and the tagline's initials in the highlight colour); the
program, app id, polkit actions, timer and `/etc/bootc-image-switcher/` keep their names. Compact window
(470 × 700, smaller margins and buttons, same parts as before).

**Unpacking progress (Markus 2026-12-22):** after the download bootc only reports "step 0 of 1" until the
image is unpacked, so the bar estimates it – the downloaded size × how many seconds unpacking took per GB on
this computer (learned after each update, `~/.config/bootc-image-switcher-unpack.ini`, starts at 45 s/GB), at
most 95 % until bootc reports the end, the text says "(estimated)".

**Icon (2026-12-22, was three stacked discs 2026-12-21):** three discs sliding along with an arrow, in a ring (`qml/SlideLogo.qml` draws the same), `data/io.github.markuspeter.BootcImageSwitcher.svg` (hicolor
scalable). Its colours are the desktop's (`current-color-scheme`: Background + Highlight), so it follows the
theme; the same picture is the "System images" button of the Avola menu.

## What the window shows

1. **Header:** the running image, its channel, and whether it is locked.
2. **Banner** when a newer image is ready ("newer than the one that broke – try it?"), with
   *Install for next start*. Once it is downloaded and waiting (staged): *Don't install it* and, on the
   right, **Restart now** (2026-12-22) – click twice ("Click again to restart", 4 s), like the Avola
   menu's power buttons. No password (a restart by the logged-in user). The command comes from the
   config, `reboot_command` (Avola: `["avola-power", "reboot"]`), else `systemctl reboot`.
3. **Image cards** – running, fallback, extra backup – each with version, channel, date, signed
   yes/no, a note, and its buttons.
4. **Check for updates · Update now.**
5. **Switch image:** dropdowns **System**, **Channel** (dev / testing / stable), **Version**
   (latest + the permanent date tags), then *Switch at next start*. **No paste field.**

## Buttons and the commands they run

| Button | Command (Fedora Atomic) |
|---|---|
| Show images | `rpm-ostree status --json` |
| Boot the other image next | `rpm-ostree rollback` (any index: `ostree admin set-default <n>` – verify on Fedora 45) |
| Keep 1 week (extra backup) | `ostree admin pin <n>`; a timer unpins it after 7 days (`ostree admin pin --unpin <n>`) |
| Lock | pin + make it the default + pause automatic updates |
| Unlock / Unpin | `ostree admin pin --unpin <n>` |
| Remove | `ostree admin undeploy <n>` (confirmation; never the running image) |
| Check / Update now | `rpm-ostree upgrade --check` / `rpm-ostree upgrade` |
| Switch image | `bootc switch <ref>` |
| Restart now (only while an image is staged) | `reboot_command` from the config, else `systemctl reboot` – no pkexec |

**To work out for non-Fedora builds:** the `rpm-ostree` / `ostree` commands are Fedora's. A build
without them (e.g. an Arch-based bootc image) needs the matching `bootc` commands
(`bootc status`, `bootc upgrade`, `bootc rollback`, …) – pinning may not exist there.

## Lock after a failed update

- After an update fails, the working image is **locked**: pinned, made the default, automatic
  updates paused.
- The lock ends once a **newer** image than the broken one has started fine – but the app **asks
  first**. While locked, a newer image shows as "ready – try it?".

## The image list (Switch image) – decided 2026-12-14

- **Only the build owner's own images** (for Markus: `ghcr.io/markus-peter`) – no Bluefin, no
  Fedora, no other publishers. Anyone who wants another image switches in a terminal
  (`sudo bootc switch <image>`); the app is meant for staying within the family.
- Only images with the **same base** as the running one (Fedora ↔ Fedora, Arch ↔ Arch). A label on
  every image says its base (e.g. `org.avola.base=fedora`; final name to settle).
- **No separate catalogue file.** The image names come from the config file shipped in the image
  (ghcr.io can't list a whole account without a login); the **versions and channels are read live**
  from the registry (tag list) when the app opens and once a day. A new image name appears with
  the next image update; new versions appear at once.

## Config (shipped by each build) – proposal

```toml
# /usr/share/bootc-image-switcher/config.toml  (a build may override in /etc)
registry  = "ghcr.io/markus-peter"
base      = "fedora"                     # this build's base; only same-base images are listed
images    = { "avola-os-kde-tuxedo-dx" = "Avola OS KDE · TUXEDO DX", "avola-os-kde-tuxedo-mini" = "Avola OS KDE · TUXEDO Mini" }
```

## Security

- Every change asks for the admin password **every time** (polkit `auth_admin`, nothing
  remembered, no "allow without asking" rule). The dialog shows the exact command.
- Only own, **signed** images are offered; the cosign signature – not the name – is what counts.
  **To check in each image:** that `bootc switch` really enforces the signature (containers policy
  for the registry); otherwise unsigned images would be accepted.
- The real risk is a taken-over GitHub account, because CI signs images automatically: protect it
  with 2FA/passkey and require approval for the signing workflow (protected environment).

## How it is built (decided 2026-12-15)

| Part | Where | What |
|---|---|---|
| Window | `src/main.cpp`, `qml/*.qml` | Qt 6 Quick, plain Qt Quick Controls (no Kirigami, so it runs on any desktop). C++ only starts commands; colours only from the desktop palette. On Plasma it uses KDE's own style; elsewhere Fusion. One window: a second start brings the first to the front. |
| Reading | `libexec/backend` | `status` (images, lock/keep, config), `tags <image>` (channels + dated versions, read live from the registry, anonymous), `check [max-age]` (is a newer image on the running channel? cached in `~/.cache/bootc-image-switcher/`). No password. |
| Changing | `libexec/helper` via `pkexec` | the only part running as root; a fixed list of verbs (below); images named by **checksum**, never by list position; refuses anything outside the config (registry, image names, tag pattern). |
| Password dialog | `data/*.policy` | one polkit action per verb with its own message, all `auth_admin` (+ a generic fallback action). |
| Keep 1 week | `data/bootc-image-switcher-expire.timer` | daily; unpins kept images whose week is over. State: `/etc/bootc-image-switcher/state.json` (root writes, everyone reads). |

Helper verbs → commands (Fedora Atomic; on bootc-only systems the bootc equivalents, without pinning):

| Verb | Runs |
|---|---|
| `rollback` | `rpm-ostree rollback` |
| `default <checksum>` | drops a waiting image (`rpm-ostree cleanup --pending`), then `rpm-ostree rollback` or `ostree admin set-default <n>` |
| `keep <checksum>` / `unpin <checksum>` | `ostree admin pin <n>` / `ostree admin pin --unpin <n>` |
| `lock <checksum>` | pin + boot it next + `systemctl disable --now rpm-ostreed-automatic.timer` |
| `unlock` | unpin (unless kept) + timer on again |
| `remove <checksum>` | `ostree admin undeploy <n>` (never the running or locked image; a waiting one: `rpm-ostree cleanup --pending`) |
| `upgrade` | `rpm-ostree upgrade` (refused while locked) |
| `switch <image> <tag>` | `bootc switch --enforce-container-sigpolicy <registry>/<image>:<tag>` (refused while locked) |

**Image notations:** the running image can be recorded as `ostree-image-signed:docker://…`,
`ostree-unverified-registry:…`, `ostree-remote-registry:<remote>:…` and others – all are read.
(Found in Markus's VM 2026-12-16: the update check said "not one of the configured images" because
only the `docker://` form was understood.)

**Signature:** the card says "Signed" when `/etc/containers/policy.json` demands a signature for
the running image (on Avola OS KDE: a `sigstoreSigned` rule per spin, our cosign key). That is what
decides on every download – also for an `unverified` notation, which only means bootc didn't insist
on a strict policy *default*; it still checks the image's own rule (bootc source, ostree-ext:
`ContainerPolicyAllowInsecure` defers to policy.json). `--enforce-container-sigpolicy` (used by
"Switch at next start") additionally needs a policy whose overall default is not
`insecureAcceptAnything` – Avola OS KDE has that from image 45.20261216.3 on (default `reject`, explicit
"accept" per transport for podman/distrobox); on older images the switch is refused with
"containers-policy.json specifies a default of `insecureAcceptAnything`".

**Not yet:** locking *automatically* after a failed update (needs a boot-health check – later);
the lock is set and lifted by hand for now. **To check in the VM:** `ostree admin set-default`
on Fedora 45, that pkexec picks the per-verb messages (`exec.argv1` annotation), and the window
placement by the boot table.

## Install

```sh
cmake -S . -B build -DCMAKE_INSTALL_PREFIX=/usr && cmake --build build
sudo cmake --install build          # bin, libexec, polkit action, desktop file, timer
sudo systemctl enable --now bootc-image-switcher-expire.timer
# then ship a config (see data/config.example.toml) at /usr/share/bootc-image-switcher/config.toml
```

Needs at run time: Qt 6 (Core, Gui, Network, Qml, Quick, Quick Controls), Python 3.11+, pkexec
with a polkit agent, rpm-ostree/ostree or bootc. To build: CMake, a C++17 compiler, Qt 6 dev files.

**Try it on an atomic system without an image build:** build in a toolbox, then
`sudo bootc usr-overlay` (a temporary writable /usr, gone at the next boot) and
`sudo cmake --install build`.

The design sketch is on Markus's design canvas "Gladsheim KDE desktop – first throw"
(boards "Bootc Image Switcher … opened by the boot table" and "Bottom-panel version").

## Update check (2026-12-19)
The window checks the registry by itself when it opens (a result up to 5 minutes old is reused)
and every 30 minutes while it is open, without a message. A newer image shows in the banner with its
version ("45.20261219.5 is ready to download" – read from the image's
`org.opencontainers.image.version` label; without it, just "A newer image is ready"). "Check for
updates" still checks at once. Before, the window only showed the last cached check, which could be
hours old.


## Size and look (2026-12-20)

Markus: on a half screen the window was small with a lot of empty space, and the buttons should
look like the Avola menu's.

- **Size grows with the window.** Text, buttons, icons, spacing and corners are scaled from the
  desktop's own font (the desktop's font setting still rules): ×1.15 on a small window, up to ×1.6
  on a big one (`s` in `Main.qml`). The command output, when shown, fills the rest of the window.
- **The desktop's look, if the build points to it** – optional `[look]` in the config:
  ```toml
  [look]
  roundness_file    = "~/.local/state/avola/bar-buttons"   # key=value lines in the user's home
  roundness_key     = "radius"                             # 0 = square … 100 = round ends
  roundness_default = 100                                  # when the file or key is missing
  ```
  `backend status` reports it as `"look": {"roundness": n}` (re-read every 30 s, so a change in
  the Avola menu's Roundness slider shows within half a minute). With a look, buttons
  (`Btn.qml`), drop-downs (`Choice.qml`), tags and cards are drawn like the Avola menu: soft tint
  of the text colour, the chosen one lit in the accent colour, corners from the roundness.
  Colours still only from the desktop palette.
- **Without `[look]`** nothing changes: the desktop style's own buttons and fields (KDE's on
  Plasma, Fusion elsewhere). The swap is a QML `Binding`, so the style's parts come back as soon
  as there is no look.
- Tested offscreen with Fusion (no look, roundness 0, 60, 100; 880 px and 1760 px windows); still
  to check on Plasma with KDE's style in the VM.

## Progress bar (2026-12-20)

Update and Switch show a bar under the status line instead of only the spinning circle
(Markus 2026-12-20). `helper` runs `bootc upgrade|switch` with `--progress-fd` (bootc's
experimental JSON-lines progress: pulling → importing → staging) and passes each event on as one
`@@progress {json}` line; the window takes those lines out of the output and shows
"Downloading · 640 MB of 1.9 GB · about 3 min left · 34 %". The time left comes from the
download speed over the last 20 seconds. Steps without byte counts (importing, staging) show
"step 2 of 3". The option is detected with `bootc upgrade --progress-fd 3 --help` (bootc refuses
fds 0–2), so a bootc without it is never handed an unknown option.

**Update on Fedora Atomic (VM 2026-12-20: the bar only said "Preparing …" until the end):** Update ran
`rpm-ostree upgrade`, which has no progress fd. Now Update uses `bootc upgrade --progress-fd`
whenever bootc may update the system – no rpm-ostree changes of its own (layered or replaced packages,
removals; the same rule Universal Blue's uupd uses). With such changes it stays `rpm-ostree upgrade`,
and `helper` reads its printed layer lines ("layers needed: N (X MB)", one "Fetching … (Y MB)… done"
per layer) and turns them into the same bar (bytes of finished layers, time left); after the download
"Installing for the next start" without numbers.

**Colours (Markus 2026-12-20: "move in a neighbouring colour, easier to see"):** `qml/ProgressLine.qml` –
the filled part in the desktop's accent; what moves (stripes while there are no numbers yet, a soft
band over the filled part once there are) in a neighbouring colour of the accent (hue 30° away,
a little lighter). Colours only from the desktop palette.

## Languages (2026-12-23)
English (British, in the code), US English, German, French, Spanish, Italian, Portuguese (Brazil),
Hindi, Simplified Chinese and Russian – Qt's own system: `qsTr()` in the QML, `i18n/slide_<lang>.ts`
(the translations), compiled `.qm` files built into the app. SLIDE follows the desktop's language
(KDE: System Settings → Region & Language); a missing text or language shows in English. After
changing texts: `tools/i18n.sh update bootc-image-switcher slide`, translate the new entries in the
`.ts` files, `tools/i18n.sh release bootc-image-switcher slide`, commit the `.ts` and `.qm` files.
The name and its tagline ("Switch Lovely Images Directly and Easily") stay English.
