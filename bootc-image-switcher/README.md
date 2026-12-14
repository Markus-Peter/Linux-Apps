# Bootc Image Switcher

A small app for image-based ("atomic", bootc/ostree) systems: see which system images are on the
machine, keep or lock one, update, and switch to another of **your own, signed** images.
Planned 2026-12-13/14 in the Gladsheim "KDE shell extension" chat. **Status: spec only – nothing
is built yet.**

Every button runs the standard command and shows its output – no hidden logic. Every change asks
for the admin password in the desktop's own password dialog.

## Where it is used

- **Gladsheim (KDE):** the **boot table** button in the bottom-left corner opens the app on the left
  half of the screen, rising above the button (placed by a KWin window rule – a KDE setting). Also
  started by "System images" in Gladsheim Settings and from the start menu.
- **Other builds:** a normal app window from the start menu / launcher. It runs on any desktop
  that has a polkit agent.

## What the window shows

1. **Header:** the running image, its channel, and whether it is locked.
2. **Banner** when a newer image is ready ("newer than the one that broke – try it?"), with
   *Install for next start*.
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
  every image says its base (e.g. `org.gladsheim.base=fedora`; final name to settle).
- **No separate catalogue file.** The image names come from the config file shipped in the image
  (ghcr.io can't list a whole account without a login); the **versions and channels are read live**
  from the registry (tag list) when the app opens and once a day. A new image name appears with
  the next image update; new versions appear at once.

## Config (shipped by each build) – proposal

```toml
# /usr/share/bootc-image-switcher/config.toml  (a build may override in /etc)
registry  = "ghcr.io/markus-peter"
base      = "fedora"                     # this build's base; only same-base images are listed
images    = { "gladsheim-tuxedo-dx" = "Gladsheim · TUXEDO DX (KDE)", "gladsheim-tuxedo-mini" = "Gladsheim · TUXEDO Mini (KDE)" }
```

## Security

- Every change asks for the admin password **every time** (polkit `auth_admin`, nothing
  remembered, no "allow without asking" rule). The dialog shows the exact command.
- Only own, **signed** images are offered; the cosign signature – not the name – is what counts.
  **To check in each image:** that `bootc switch` really enforces the signature (containers policy
  for the registry); otherwise unsigned images would be accepted.
- The real risk is a taken-over GitHub account, because CI signs images automatically: protect it
  with 2FA/passkey and require approval for the signing workflow (protected environment).

## Still to decide when building

- Toolkit: Qt 6 / Kirigami (fits KDE, runs elsewhere) is the likely choice.
- How the privileged commands run: `pkexec` per command, or a tiny helper with its own polkit
  actions (clearer password dialog text).
- Packaging (RPM for Fedora builds; others later).

The design sketch is on Markus's design canvas "Gladsheim KDE desktop – first throw"
(boards "Bootc Image Switcher … opened by the boot table" and "Bottom-panel version").
