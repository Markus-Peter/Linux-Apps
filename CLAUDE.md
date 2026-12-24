# Linux-Apps – notes for Claude

Markus's own Linux apps, one folder per app (created 2026-12-14). Apps here are used by several
image builds (Avola OS KDE, formerly Gladsheim = Fedora Atomic KDE, Atomic Hyprland, Starhaven = Arch), so:

- **No build-specific values in the code.** Registry, image names and similar values
  come from a config file the build ships (see each app's README).
- **KDE first on KDE builds:** if a KDE setting can do it, use the setting – an app only switches
  KDE settings, never replaces them. Apps must still run on non-KDE desktops.
- **Colours** come from the desktop's colour scheme, never hard-coded.
- **Security:** anything that changes the system goes through polkit and asks for the admin
  password every time (`auth_admin`, nothing remembered). Never add "allow without asking" rules.
  **One exception, for PLUG only** (`app-plug`, Markus 2026-12-24): cutting an app off is one click without a password;
  letting an app, a category or everything back in is two clicks (red, then done) without a password; an app that was
  never allowed before needs the admin password every time.
- Each app keeps its own README (what, how to install, config, status) up to date.
- Working rules: explain before pushing, push only after Markus's OK; ask before every build;
  test in a VM first (no 3D acceleration); give a time estimate before long jobs.
- **Every new app of our own gets its page in the "Welcome to Avola" tour right away** (Markus 2026-12-24): a page
  and a picture like the others (dark and light), translated, added to `Exec`'s page list. The tour is in
  `Markus-Peter/Avola-OS-KDE-Shell`, `share/welcome/` (read `docs/welcome-tour.md` there).
