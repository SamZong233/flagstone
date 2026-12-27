#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Thin Objective-C surface over the vendored Terminus engine, written for
// Flagstone. Swift never touches the kernel or sandbox APIs directly; it calls
// these three functions. The heavy work (KASLR, the ANE primitive, token
// issue) lives in Engine/; this file only drives it and opens the sandbox so
// the pure-Swift FeatureFlagStore can read the on-device catalog.

/// YES when machine/build is inside the iOS 27 Terminus range (build major 24;
/// 26.x is 23). This is only a coarse gate — the exact kernel geometry is
/// validated by Terminus's target profile inside `FSTerminusPrepareRead`, which
/// fails closed on any build that profile does not know.
FOUNDATION_EXPORT BOOL FSTerminusSupported(NSString *machine, NSString *build);

/// Label for the active target, e.g. "Terminus · iPhone19,2 · 24A446".
FOUNDATION_EXPORT NSString *FSTerminusName(NSString *machine, NSString *build);

/// Opens a short Terminus session, issues read-write sandbox-extension tokens
/// for the two FeatureFlags directories, consumes them in this process, then
/// tears the KRW session down (the tokens outlive it). After it returns 0 the
/// app can read `/System/Library/FeatureFlags` and
/// `/private/var/preferences/FeatureFlags`. Returns non-zero on failure; call
/// `FSTerminusLastError` for the reason. `logger` receives progress lines.
FOUNDATION_EXPORT int FSTerminusPrepareRead(void (^_Nullable logger)(NSString *line));

/// Human-readable reason for the last `FSTerminusPrepareRead` failure.
FOUNDATION_EXPORT NSString *FSTerminusLastError(void);

NS_ASSUME_NONNULL_END
