#import "FlagstoneBridge.h"

#import "krw.h"
#import "sandbox_token.h"

#import <Foundation/Foundation.h>
#include <sys/sysctl.h>

// Private sandbox entry point: hand a token issued by Terminus to the kernel
// and it grants this process the access the token describes. Declared here
// because there is no public header for it.
extern int64_t sandbox_extension_consume(const char *token);

// The two directories Flagstone reads. The system definitions live on the
// read-only system volume; the overrides live on the data volume. A read-write
// token for each is enough to read both — writing overrides is a separate,
// gated path (see DeviceBackend.setOverride).
static NSString *const kFlagSystemDir = @"/System/Library/FeatureFlags";
static NSString *const kFlagOverrideDir = @"/private/var/preferences/FeatureFlags";

static NSString *gLastError = @"";

static NSString *FSSysctlString(const char *name) {
    size_t size = 0;
    if (sysctlbyname(name, NULL, &size, NULL, 0) != 0 || size < 2) {
        return @"";
    }
    char *buffer = malloc(size);
    if (!buffer) {
        return @"";
    }
    NSString *value = @"";
    if (sysctlbyname(name, buffer, &size, NULL, 0) == 0) {
        value = [NSString stringWithUTF8String:buffer] ?: @"";
    }
    free(buffer);
    return value;
}

static int FSBuildMajor(NSString *build) {
    int major = 0;
    for (NSUInteger index = 0; index < build.length; ++index) {
        unichar character = [build characterAtIndex:index];
        if (character < '0' || character > '9') {
            break;
        }
        major = major * 10 + (character - '0');
    }
    return major;
}

BOOL FSTerminusSupported(NSString *machine, NSString *build) {
    if (![machine hasPrefix:@"iPhone"] && ![machine hasPrefix:@"iPad"]) {
        return NO;
    }
    return FSBuildMajor(build) >= 24;
}

NSString *FSTerminusName(NSString *machine, NSString *build) {
    return [NSString stringWithFormat:@"Terminus · %@ · %@",
                                      machine.length ? machine : @"?",
                                      build.length ? build : @"?"];
}

static int FSConsumeTokens(NSDictionary<NSString *, NSString *> *tokens) {
    int consumed = 0;
    for (NSString *path in tokens) {
        NSString *token = tokens[path];
        if (![token isKindOfClass:NSString.class] || token.length == 0) {
            continue;
        }
        if (sandbox_extension_consume(token.UTF8String) >= 0) {
            ++consumed;
        }
    }
    return consumed;
}

int FSTerminusPrepareRead(void (^_Nullable logger)(NSString *line)) {
    NSString *machine = FSSysctlString("hw.machine");
    NSString *build = FSSysctlString("kern.osversion");
    if (!FSTerminusSupported(machine, build)) {
        gLastError = [NSString stringWithFormat:@"Unsupported Terminus target %@/%@.",
                                                machine.length ? machine : @"?",
                                                build.length ? build : @"?"];
        return -1;
    }

    krw_log_block_t krwLogger = nil;
    if (logger) {
        krwLogger = ^(NSString *line) {
            logger(line);
        };
    }

    int status = krw_init(krwLogger);
    if (status == KRWStatusSlideStaged) {
        // KASLR is leaked on the first call and the carrier is built on the
        // second; Terminus signals this with a staged status, not an error.
        status = krw_init(krwLogger);
    }
    if (status != KRWStatusOK) {
        NSString *detail = krw_last_error();
        gLastError = [NSString stringWithFormat:@"Terminus initialization failed: %@",
                                                detail.length ? detail : @"unknown error"];
        return status;
    }

    NSString *failure = nil;
    NSDictionary<NSString *, NSString *> *tokens =
        krw_sandbox_issue_tokens(@[ kFlagSystemDir, kFlagOverrideDir ], krwLogger, &failure);

    // The exploit session is only needed to mint the tokens. Tear it down
    // before touching the filesystem — the consumed extensions survive it.
    int closeStatus = krw_deinit();
    if (closeStatus != KRWStatusOK && logger) {
        logger(@"Warning: Terminus session did not close cleanly.");
    }

    if (tokens.count == 0) {
        gLastError = [NSString stringWithFormat:@"No sandbox tokens were issued: %@",
                                                failure.length ? failure
                                                               : @"Terminus failed to issue tokens"];
        return -1;
    }

    if (FSConsumeTokens(tokens) == 0) {
        gLastError = @"Sandbox tokens were issued but the sandbox stayed closed.";
        return -1;
    }

    gLastError = @"";
    if (logger) {
        logger(@"FeatureFlags directories are now readable.");
    }
    return 0;
}

NSString *FSTerminusLastError(void) {
    return gLastError.length ? gLastError : @"unknown Terminus error";
}
