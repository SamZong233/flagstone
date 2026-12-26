# Flag taxonomy

Every flag maps to exactly one `FlagCategory` via `FlagClassifier`. The
classifier checks, in order: an explicit domain table, then name keywords, then
falls back to `.system`. First match wins; all matching is case-insensitive.
This doc lists the categories in display order (as declared in
`App/Model/Flag.swift`) with what lands in each.

| Category | Title | What lands here |
| -------- | ----- | --------------- |
| `appearance` | Appearance & Liquid Glass | Domains `UIKit`, `SwiftUI`, `IconServices`. Names mentioning `solarium`, `glass`, `liquid`, `redesign`, `concept`, `wallpaper`, or `icon`. The iOS 26 visual-redesign flags live here. |
| `homeLock` | Home & Lock Screen | Domain `SpringBoard`. Names mentioning `dock`, `homescreen`, `pocket`, `coversheet`, or `poster`. |
| `spotlight` | Spotlight & Search | Domains `Spotlight`, `SpotlightKnowledge`. Names mentioning `spotlight`. |
| `notifications` | Notifications | Domains `Notification*`, `UserNotifications`. Names mentioning `notification`. |
| `cameraPhotos` | Camera & Photos | Domains `Camera*`, `Photos`, `DocumentCamera`. |
| `messaging` | Messaging | Domains `Messages`, `Sharing`. |
| `media` | Media & Audio | Domains `MediaPlayer`, `SwiftMedia`, `AppleMediaServices`, `Audio*`. |
| `intelligence` | Intelligence & Siri | Domains `Siri*`, `Intelligence*`, `CoreCDP`, `AppleIntelligence`. Names mentioning `siri` or `intelligence`. |
| `privacy` | Privacy & Security | Domains `Passwords`, `Keychain`, `Privacy`, `Security*`. |
| `connectivity` | Networking | Domains `Telephony*`, `WiFi`, `CoreTelephony`, `IDS`. |
| `keyboard` | Keyboard & Input | Names mentioning `keyboard` or `typing`. No dedicated domain — keyword only. |
| `accessibility` | Accessibility | Domains `Accessibility*`. |
| `developer` | Developer & Internal | No domain or keyword rule routes here automatically; it is for flags tagged as internal/developer-facing by other means. |
| `system` | System & Other | Fallback. Any flag no domain-table entry and no name keyword claims. |

## Notes

- The domain table is a single auditable `static let` dictionary in
  `FlagClassifier`; the keyword pass runs only when no domain entry matches.
- Keyword overlaps resolve by the order above: e.g. a `SpringBoard` flag named
  `...spotlight...` classifies as `homeLock` (domain beats keyword), while a
  flag in an unlisted domain named `...glass...` classifies as `appearance`.
- `developer` and `system` carry no positive rule in the current classifier.
  `system` is the explicit catch-all; `developer` exists in the taxonomy for
  flags routed there by future rules or manual overrides.
