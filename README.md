# Dum Files

Repo: <https://github.com/mymyj05/DumFiles>

**Dum Files** is a hotd0g-first iOS file manager with an original **Dum** design
language: ink-black aurora canvas, pebble glass, rounded display type and mono
telemetry. It uses the proven file-system engine and safety layer from
[WQ Files](https://github.com/kolbicz/WQFiles) (GPL-3.0-or-later), but the shell,
navigation, file browser, Apps, Cache, Vault, Settings and Scope screens are
built fresh for this project.

Access is **Filza-like**: path trail, back/forward history, parent, hidden files,
search, sort, multi-select, copy/move/delete/rename, new folder/file, jump-to
roots and Go to Path. Deep editors (text, hex, plist, SQLite, archives, media)
and the full WQ Files preference list remain available through **Open in
Advanced**.

## Access route

- **hotd0g** is the default route. It uses the Siri Shortcuts service and needs
  no App Group. On iOS 18 and iOS 27 a FileProvider carrier is normally required;
  choose any folder under **On My iPhone** in Settings → **hotd0g carrier**.
- **worse_query** is the automatic fallback. It needs the App Group entitlement
  (`group.com.dumfiles.app`) and works on iOS 26.0–26.7.3 and iOS 27.0–27.3 beta 1.
- Apple patched `worse_query` in iOS 27.3 beta 2 (build 24C5049d); hotd0g remains
  the route there.

The route can be changed in Settings (Automatic / Prefer hotd0g / worse_query
only). Existing access is explained by the engine's Log.

## Features

- **Dum UI** — one dark design language: animated aurora, glass pebble panels,
  SF Rounded display type, monospaced micro labels, droplet orbit signal, and a
  custom floating dock. No WQ Files home, Prism tabs, cards or table styling.
- **Filza-like Files** — breadcrumb trail, history, parent, filter, sort,
  hidden files, multi-select, copy/move/delete/rename, new folder/file, path
  jump, long-press actions and a selection bar. "Open in Advanced" reaches the
  full engine browser.
- **Apps** — shared hotd0g-first app-container scan, names, bundle IDs, icons
  and sizes; tap to open in Files, long-press for Advanced/copy.
- **Cache** — measures `Library/Caches` and `tmp` per app, selectable rows,
  clears selected cache layers and re-reads the result.
- **Vault** — File Backups, App Backups and Recently Deleted.
- **Scope Lab** — pick the sandbox, App Group or any container path and run a
  reversible grant → list/read → write → read-back → unlink probe.
- **Settings** — access route, App Group, hotd0g status, carrier setup, cache
  reset, full engine settings and credits.
- **Deep engine** — text/hex/plist/SQLite editors, archive/media viewers,
  backup/restore, permissions, Wi-Fi sharing and all WQ Files preferences.

## Build

The repo ships `.github/workflows/build-ipa.yml`. Every push to `main` or
**Actions → Build Dum Files IPA → Run workflow** builds on a macOS runner with
Xcode 26 and uploads `DumFiles.ipa`.

Local build on macOS with Xcode 26:

```bash
chmod +x build.sh
WQ_SKIP_PREFLIGHT=1 ./build.sh
```

The result is an arm64, ad-hoc signed `DumFiles.ipa` with App Group
`group.com.dumfiles.app`. Bundle ID: `com.dumfiles.app`. Minimum iOS: 15.0.

## Signing and install

The IPA is **ad-hoc signed** and must be re-signed by a sideloading tool:

- **AltStore / SideStore / Impactor** with a free or paid Apple ID — simplest;
  they create the App Group that the worse_query fallback needs.
- **Sideloadly** with a paid developer account.
- **Feather / ESign / TrollStore** with a provisioning profile that contains the
  App Group (hotd0g itself does not need one).

If the app reports **No App Group**, the signer dropped it; hotd0g can still work
where its carrier is available.

## Scope Lab details

The probe only runs inside `/private/var/mobile` or `/private/var/containers`.
It creates `dumfiles-scope-<pid>-<uuid>.tmp` in the target folder, reads it
back, and removes it with `unlink(2)` so no backup entry is left behind. It
never edits or deletes existing files. If cleanup fails, the exact path is shown.

## Credits and licence

Dum Files is GPL-3.0-or-later. The file-system engine, safety checks and deep
editors are derived from [WQ Files](https://github.com/kolbicz/WQFiles) by
kolbicz. Sandbox escapes: `hotd0g` by Simon Münch (lostfnm) and `worse_query`
by Taj C (forcequitOS). Full licence text: [LICENSE](LICENSE). All upstream
copyright and licence notices are kept.
