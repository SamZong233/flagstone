# Flagstone — implementation spec

The contract every module implements. Core types already exist in
`App/Model/Flag.swift` and `App/Backend/FlagBackend.swift` — **do not redefine
them**; import and use them as written. Target iOS 26+, SwiftUI, Swift 5.9+.

## File manifest

| File | Owner module | Purpose |
| ---- | ------------ | ------- |
| `App/Model/Flag.swift` | core (done) | `Flag`, `FlagPhase`, `OverrideState`, `FlagCategory`. |
| `App/Backend/FlagBackend.swift` | core (done) | `FlagBackend` protocol, `AccessState`, `FlagBackendError`. |
| `App/Model/FlagClassifier.swift` | Model | `FlagClassifier.category(for:)` + `category(domain:name:)`. |
| `App/Model/FeatureFlagStore.swift` | Model | plist read/write of defs + overrides. |
| `App/Backend/PreviewBackend.swift` | Backend | in-memory backend for Simulator. |
| `App/Backend/DeviceGate.swift` | Backend | pick backend from machine/build. |
| `App/Backend/DeviceBackend.swift` | Backend | device backend (Terminus); **stub + documented**, see §Device. |
| `App/Views/FlagState.swift` | Views | `@MainActor final class FlagState: ObservableObject`. |
| `App/Views/RootView.swift` | Views | category list, search, access banner. |
| `App/Views/CategoryView.swift` | Views | flags in one category. |
| `App/Views/FlagRow.swift` | Views | one row. |
| `App/Views/FlagDetailView.swift` | Views | Force On/Off/Default. |
| `App/Views/AddFlagSheet.swift` | Views | add a custom override. |
| `App/FlagstoneApp.swift` | Glue | `@main`, injects `FlagState`. |
| `project.yml`, `App/Resources/Info.plist`, `App/Resources/Assets.xcassets` | Glue | XcodeGen + bundle. |

## Model

### FlagClassifier
```swift
enum FlagClassifier {
    static func category(for flag: Flag) -> FlagCategory
    static func category(domain: String, name: String) -> FlagCategory
}
```
Rule order (first match wins), case-insensitive:
1. **Explicit domain table** — map well-known domains to a category, e.g.
   `SpringBoard`→`.homeLock`, `Spotlight`/`SpotlightKnowledge`→`.spotlight`,
   `UIKit`/`SwiftUI`/`IconServices`→`.appearance`, `Telephony*`/`WiFi`/`CoreTelephony`/`IDS`→`.connectivity`,
   `Messages`/`Sharing`→`.messaging`, `Camera*`/`Photos`/`DocumentCamera`→`.cameraPhotos`,
   `MediaPlayer`/`SwiftMedia`/`AppleMediaServices`/`Audio*`→`.media`,
   `Siri*`/`Intelligence*`/`CoreCDP`/`AppleIntelligence`→`.intelligence`,
   `Passwords`/`Keychain`/`Privacy`/`Security*`→`.privacy`,
   `Accessibility*`→`.accessibility`, `Notification*`/`UserNotifications`→`.notifications`.
2. **Name keyword** — `solarium|glass|liquid|redesign|concept|wallpaper|icon`→`.appearance`;
   `spotlight`→`.spotlight`; `keyboard|typing`→`.keyboard`; `notification`→`.notifications`;
   `dock|homescreen|pocket|coversheet|poster`→`.homeLock`; `siri|intelligence`→`.intelligence`.
3. Fallback `.system`.
Keep the domain table in one `static let` dictionary so it is auditable.

### FeatureFlagStore
Pure file logic, no backend protocol.
```swift
struct FeatureFlagStore {
    var systemDir: URL    // /System/Library/FeatureFlags/Domain
    var overrideDir: URL  // /private/var/preferences/FeatureFlags/Domain
    func loadDefinitions() throws -> [Flag]          // defs merged with overrides
    func readOverride(domain: String, name: String) -> OverrideState
    func writeOverride(domain: String, name: String, state: OverrideState) throws
}
```
Definition entry parsing (per domain plist, value is a dict):
- has `Enabled: Bool` → `.toggle(value)`
- else `DevelopmentPhase == "FeatureComplete"` → `.featureComplete`
- else has `DevelopmentPhase` → `.phase(string)`
- else `.unspecified`
- `DisclosureRequired` present → `disclosureRequired = true`
Override write: `.forcedOn/.forcedOff` set `{<name>: {Enabled: bool}}` merged into
the domain's override plist; `.none` removes the `<name>` entry (delete the file
if it becomes empty). Preserve all other keys. Use atomic writes.

## Backend

- **PreviewBackend**: `canWrite = true`; `loadFlags()` returns a bundled sample
  set (~40 flags across every category, a realistic mix of `.toggle`,
  `.featureComplete`, some `DisclosureRequired`, a few pre-forced); overrides
  held in memory; `prepareAccess` → `.ready`; `setOverride` mutates memory.
  Ship the sample data as a `FlagSeed.json` in Resources or an inline array.
- **DeviceGate**: `static func makeBackend() -> FlagBackend`. In the Simulator
  (`#if targetEnvironment(simulator)`) always `PreviewBackend`. On device, read
  `hw.machine`/`kern.osversion`; if it matches a profiled Terminus target
  (`iPhone19,2/24A446`, `iPhone19,4/24A94425`) return `DeviceBackend`, else a
  read-only `PreviewBackend`-like backend seeded from the *real* system defs
  with `canWrite = false` and an `.unsupported` reason.
- **DeviceBackend**: reads real defs via `FeatureFlagStore`; `prepareAccess`
  and `setOverride` are **stubbed** with a clear `// DEVICE TODO` referencing
  `docs/DEVICE.md`. Do not invent kernel calls. `canWrite` reflects whether the
  write path is wired (false until the owner verifies on hardware).

## Views (HIG + Liquid Glass + unslop)

- `FlagState` holds the backend, `[Flag]`, grouped cache, `AccessState`,
  search text, "forced only" filter; exposes `load()`, `prepareAccess()`,
  `setOverride(_:_:_:)`, `addCustomFlag(...)`. `@MainActor`, `@Published`.
- `RootView`: `NavigationStack` → `List` of categories (icon + title + count +
  forced-count badge). `.searchable`. A toolbar toggle for "Forced only". A top
  banner showing `AccessState` (Prepare Access button when not ready / not
  writable). Apply `.glassEffect` to the banner and floating controls; use
  `GlassEffectContainer` where multiple glass elements group. Inset grouped list.
- `CategoryView`: list of `FlagRow`; section by phase (Toggles / FeatureComplete
  / Other) optional.
- `FlagRow`: name (monospaced-digit not needed), domain subtitle, trailing state
  chip (On / Off / Default / Forced On / Forced Off). No emoji. Tap → detail.
- `FlagDetailView`: shows domain, name, declared value, phase, disclosure note,
  predicted value; a segmented `Force On | Force Off | Use Default`; a note when
  `disclosureRequired` or `.featureComplete` (override may be ignored). Writes
  via `FlagState`.
- `AddFlagSheet`: domain + name fields, initial Force On/Off; validates
  non-empty; warns if the flag is not in the system defs (allowed — you can
  override an unknown flag). On save, inserts a forced override.

**unslop rules:** no gradients/glow/emoji/uppercase-tracked labels/pulsing.
Real hierarchy, SF Symbols, Dynamic Type, honest one-line copy. Destructive or
device-write affordances read plainly and never auto-confirm.

## Device (summary; full note in docs/DEVICE.md)

Override file is `/private/var/preferences/FeatureFlags/Domain/<Domain>.plist`.
Writing it needs root (the dir is root-owned) even with a Terminus sandbox
token. Two candidate paths — (a) fix FlagFlipper's `apfs_own` chown offsets for
`iPhone19,2/24A446`, or (b) temporary-root via a bounded ucred patch reusing
Terminus's working proc→ucred walk. **Neither is guessed on-device.** Until the
owner verifies one on hardware, `DeviceBackend.canWrite == false`.
