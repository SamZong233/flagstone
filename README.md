# Flagstone

A feature-flag workbench for iOS. Browse every on-device FeatureFlag grouped by
category, see which carry an override, and force a single flag on or off without
disturbing the rest of its domain — or add an override for a flag that isn't in
the catalog yet.

Research software for a device you own and are authorized to test. Feature flags
are private, undocumented, and sometimes unfinished; a bad override can crash an
app or make the device loop on boot. **Back up and turn on Find My before
writing anything.**

## Status

Early. The UI and the whole read/classify/custom-flag flow run in the iOS
Simulator on an in-memory backend, so the app is usable and reviewable without
any exploit. The on-device write path (kernel read/write via Terminus) is gated
and **off until verified on hardware** — see `docs/DEVICE.md`.

## Screenshots

Running in the iOS 27.0 Simulator (iPhone 18 Pro) on the in-memory backend:

![Flagstone categories](docs/screenshots/flagstone.png)

## How it works

iOS keeps flag definitions and overrides in different places:

| | Path |
| - | - |
| Definitions | `/System/Library/FeatureFlags/Domain/*.plist` |
| Overrides | `/private/var/preferences/FeatureFlags/Domain/*.plist` |

Flagstone reads the live definitions, merges in any overrides, and classifies
each flag into a category. Forcing a flag writes only that flag's `Enabled`
field into the override directory and preserves every other entry.

A definition is either a real toggle (`Enabled`) or a shipped feature
(`DevelopmentPhase = FeatureComplete`, no toggle). An override can still force a
shipped flag, but some gate further on `DisclosureRequired`; the detail screen
says so.

## Build

```sh
xcodegen generate
xcodebuild -scheme Flagstone \
  -destination 'generic/platform=iOS Simulator' build
```

Run it in the Simulator — it uses the in-memory backend, no signing needed. For
a device, sign and install the app yourself; it never auto-installs.

## Credits & license

Device kernel read/write is [Terminus](https://github.com/SamZong233) (GPL-3.0).
The design is informed by `RomashkaTea/ios-flagflipper` (AGPL-3.0) — behaviour
studied, **source not copied**. Flagstone is licensed GPL-3.0 (`LICENSE`).
