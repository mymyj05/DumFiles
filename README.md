# Dum Files

Repo: <https://github.com/mymyj05/DumFiles>

**Dum Files** is a liquid-glass iOS file manager built on the public
[`worse_query`](https://github.com/forcequitOS/worse_query) sandbox-extension
technique, with the complete file-management engine from
[WQ Files](https://github.com/kolbicz/WQFiles) (GPL-3.0-or-later) as its base.

It browses other apps' data containers, App Groups, extension containers and
system areas on iOS 26/27 without a jailbreak, and includes a **Scope Lab** that
verifies read and write reach for any path, with an automatic one-file
write/read-back/cleanup probe.

## Features

- **Liquid Glass UI** — native iOS 26 `UIGlassEffect` cards, hero and toolbar
  surfaces, with a material fallback on iOS 15–18.
- **Scope Lab** — pick the sandbox or App Group, paste any container path, and
  run a reversible read/write probe:
  extension grant → stat → list/read → create temp file → read back → unlink.
- **File manager** — folder browser, hidden files, search, sorting, favorites,
  recents, Go to Path, multi-select, copy/move/rename/delete, permissions,
  archives, hex/text/plist/SQLite viewers and editors, Wi-Fi sharing.
- **Apps** — per-app data containers, App Groups, extension data, internal
  daemons, app bundles, back up/restore, clear data.
- **Cache Cleaner** — scan and clear app caches, crash logs and leftovers.
- **Backups** — file backups, app backups and Recently Deleted.
- **Access routes** — `worse_query` (iOS 26.0–26.7.3, 27.0–27.3 beta 1) and
  `hotd0g` fallback (iOS 15+, including iOS 27.3 beta 2+ and unsigned builds).
- **44-language upstream UI** trimmed here to English + Simplified Chinese to
  keep the fork small; the upstream localisation files can be dropped back in.

## Build

The repo ships `.github/workflows/build-ipa.yml`. Every push to `main` or manual
**Actions → Build Dum Files IPA → Run workflow** builds on a macOS runner, runs
the upstream host preflight (skipped only where the trimmed test tree is absent),
and uploads `DumFiles.ipa`.

Local build on macOS with Xcode 26:

```bash
chmod +x build.sh
WQ_SKIP_PREFLIGHT=1 ./build.sh
```

The result is an arm64, ad-hoc signed `DumFiles.ipa` with the App Group
entitlement `group.com.dumfiles.app`. The app bundle id is `com.dumfiles.app`.

## Signing and install

The IPA is **unsigned for distribution** (ad-hoc signed). Re-sign it with a tool
that keeps the App Group entitlement:

- **AltStore / SideStore / Impactor** with a free or paid Apple ID — easiest;
  they create the App Group automatically.
- **Sideloadly** with a paid developer account.
- **Feather / ESign / TrollStore** with a provisioning profile that contains an
  App Group, or a TrollStore build.

The upstream signing details are in
[WQ Files' README](https://github.com/kolbicz/WQFiles#signing-the-app-group).
If the app reports **No App Group**, the signer dropped the entitlement; the app
falls back to `hotd0g` on supported iOS versions.

Supported: iOS 26.0–26.7.3 and iOS 27.0–27.3 beta 1 for `worse_query`;
iOS 15+ for the `hotd0g` fallback. Apple patched `worse_query` in iOS 27.3
beta 2 (build 24C5049d).

## Scope Lab details

The probe only runs inside `/private/var/mobile` or `/private/var/containers`.
It creates `dumfiles-scope-<pid>-<uuid>.tmp` in the target folder, reads it
back, and removes it with `unlink(2)` so no backup entry is left behind. It
never edits or deletes existing files. If cleanup fails, the exact path is
shown.

## Credits and licence

Dum Files is a GPL-3.0-or-later derivative of
[WQ Files](https://github.com/kolbicz/WQFiles) by kolbicz. The sandbox escapes
are `worse_query` by Taj C (forcequitOS) and `hotd0g` by lost_fnm. The full
GPL text is in [LICENSE](LICENSE). All upstream copyright and licence notices
are kept.
