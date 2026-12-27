# Vendored engine — Terminus

Flagstone's device backend reads the on-device FeatureFlags catalog through the
**Terminus** kernel read/write primitive. Terminus is vendored here under
`Engine/`; Flagstone's own code (the `App/` layer, including `FlagstoneBridge`)
is original and only *drives* this engine.

## What is vendored

| Path | From | Purpose |
| --- | --- | --- |
| `krw/` | Terminus | ANE-primitive kernel R/W, target profiles, sandbox-token issue |
| `kaslr/` | Terminus | KASLR slide recovery |
| `libgrabkernel2/` | [libgrabkernel2](https://github.com/verygenericname/libgrabkernel2) | fetch the exact kernelcache |
| `partial/` | Terminus | partial-file / IPSW helpers |
| `resources/*.hwx` | Terminus | ANE carrier templates |

The DarkSword path and the `kpf` runtime patchfinder are **not** vendored:
Terminus derives geometry from `krw/target_profile.m` for the exact build, so no
runtime patchfinder is needed, and DarkSword is out of scope on A19+ MIE silicon.

## License

Terminus is **GPL-3.0**; see `LICENSE.txt`. libgrabkernel2 and the partial
helper keep their own `LICENSE` files in their folders. Flagstone links this
engine as a whole and is distributed under the same terms. Only the owner's
own device is a target.

## What Flagstone uses it for

One non-destructive operation: `FSTerminusPrepareRead` opens a short Terminus
session, calls `krw_sandbox_issue_tokens` for the two FeatureFlags directories,
consumes the tokens, and tears the session down. After that the sandbox lets the
app read the flag catalog. Flagstone issues **no kernel writes** — the override
*write* path stays gated (see `App/Backend/DeviceBackend.swift` and
`docs/DEVICE.md`).
