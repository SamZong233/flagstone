# Device write path (iPhone19,2 / 24A446, A20)

This is why `DeviceBackend.canWrite` is `false` until the owner verifies it on
hardware, and what the two candidate implementations are. **No kernel struct
offset here is ever to be guessed and tried on a live device — a wrong write can
brick it. Offsets come from patchfinding the exact kernelcache, then
verification.**

## Scope

The app targets the **iOS 27 range Terminus covers** (build major 24); the iOS 26
/ DarkSword wave is out of scope. `DeviceBackend` splits this in two:

- **Reading** flags is admitted across the whole iOS 27 era (`isTerminusEra`).
  Anything older fails closed in `prepareAccess`.
- **Writing** an override is a kernel operation and admits only exact, verified
  build profiles (`isProfiledTarget` — currently `iPhone19,2/24A446`,
  `iPhone19,4/24A94425`). The sections below are that write path.

## What already works on A20

On `iPhone19,2/24A446`, the Terminus core works: KASLR, kernel read/write, and
**sandbox-token issuance** for `/` and `/private/var`. A flag-flipper built on
this (`RomashkaTea/ios-flagflipper`) reaches the point of writing an override and
lists all live flag domains. So reads and the MTE-safe token path are fine on
A20.

The MTE-safe write is a bounded, neighbour-preserving store: zero exactly the 8
target bytes, never touch a neighbouring granule with a different tag. The
unsigned-max carrier is unsafe on small MTE-tagged heap objects; the zero carrier
is the one used.

## The blocker

Writing the override file needs more than a sandbox token: the directory
`/private/var/preferences` is root-owned, so Unix permissions still apply. The
flag flipper temporarily `chown`s the directory via a borrowed helper
(`apfs_own`/`getvnodefor`). On A20/24A446 that helper reads a non-canonical
pointer (`0xbad6…`, top nibble `0xb`) and fails closed:

```
APFS ownership helper failed for /private/var/preferences (uid=501 gid=0):
kreadbuf range 0xbad6fe2fa8ba5830+0x8 is not canonical kernel memory
```

Cause: the helper walks `proc → p_fd (embedded filedesc) + fd_ofiles →
fileproc → fp_glob → fileglob → fg_data (vnode) → v_data` using hardcoded
offsets tuned for other builds, and reads those pointers without XPAC-stripping
(the token walker strips every pointer; this helper does not). At least one
offset is wrong for A20, and/or a pointer is PAC-signed and unstripped.

## Candidate A — fix the chown offsets

Find the correct `off_proc_p_fd`, `off_filedesc_fd_ofiles`, `off_fileproc_fp_glob`,
`off_fileglob_fg_data`, `off_vnode_v_data` for the 24A446 kernelcache, and add
XPACD to each `kread` in the walk. Narrow but requires offline patchfinding of
the exact kernelcache (no `ipsw`/`img4` tooling here yet — decompressing the
kernelcache is the first hurdle).

## Candidate B — temporary root via a bounded ucred patch (preferred to study)

Avoid the broken filedesc/vnode walk entirely. Terminus's sandbox-token walk
already reaches `ucred` (`proc → proc_ro → ucred`), so that pointer is known and
correctly tagged. Then:

1. Read `ucred.cr_posix.cr_uid` (and svuid/gid) — a stable, well-known XNU
   offset, verified against 24A446, not guessed.
2. Bounded-write `cr_uid = 0` with the same MTE-safe zero/exact carrier.
3. Write the override file as root through the normal VFS (no chown needed).
4. Restore the original `cr_uid` immediately; keep an on-device receipt in case
   the app is interrupted before restore, and refuse further writes until
   repaired.

This reuses only pointers Terminus already resolves correctly on A20 and a
single stable cred offset, so it sidesteps the exact failure above. It is still
a privileged kernel write and must be verified on hardware before `canWrite` is
set true.

## Decision

Implement the backend so either path plugs into `DeviceBackend.setOverride`
behind `prepareAccess`. Default `canWrite = false`. Pursue **Candidate B** first
in research; fall back to A. Ship neither as "working" until the owner confirms
on the device.
