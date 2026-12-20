# PTLA-portal icons

The real icons of the apps PTLA-portal installs as AppImages from GitHub releases, shown on their
cards before install. Filled once a month by `.github/workflows/ptla-icons.yml`
(`ptla/tools/fetch-icons.py`) – don't add icons by hand.

- Each icon is copied **unchanged** (large PNGs only scaled down to 256 px) from the same release file
  PTLA-portal installs, checked against its sha256, read out without running it.
- Only from projects whose licence allows passing files on (SPDX id from GitHub, list in the script)
  and that are not in `policy.json` → `never`. `SOURCES.json` names for each icon its project, release,
  file, sha256 and licence – the notice that goes with it.
- Avola never ships or shows recoloured logos: these copies are never tinted. (Users may tint their
  own installed icons locally – PTLA "App icons".)
- Everything else (closed apps, vendor downloads, installers, npm tools, containers) shows its letter
  tile until installed; then PTLA-portal shows the icon the app put into the menu itself.
