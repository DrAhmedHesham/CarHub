#import "CSConfigLocation.h"
#import <unistd.h>

static NSString *const kPrefsPath =
    @"/var/mobile/Library/Preferences/com.pavunato.carsurf.plist";

/// Ordered by reachability from an app sandbox, not by preference. Location is
/// what matters: the old /var/tmp relay was already mode 0644 and still
/// unreadable from an app, because the sandbox — not the filesystem — refused
/// it. /var/jb is reachable, /Library covers a rootful install, /var/tmp is
/// kept last for compatibility with relays older installs already wrote.
static NSString *const kRelayPaths[] = {
    @"/var/jb/Library/CarSurf/relay.plist",
    @"/Library/CarSurf/relay.plist",
    @"/var/tmp/.carsurf-relay.plist",
};

NSString *CSPreferencesPath(void) {
    return kPrefsPath;
}

BOOL CSPreferencesReadable(void) {
    // The directory, not the file: a fresh install has no file yet, and the
    // sandbox decision is made on the directory either way.
    return access(kPrefsPath.stringByDeletingLastPathComponent.fileSystemRepresentation,
                  R_OK) == 0;
}

NSString *CSRelayMirrorPath(void) {
    return kRelayPaths[0];
}

NSArray<NSString *> *CSConfigCandidatePaths(void) {
    static NSArray *all;
    static NSArray *prefsOnly;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableArray *paths = [NSMutableArray arrayWithObject:kPrefsPath];
        for (size_t i = 0; i < sizeof(kRelayPaths) / sizeof(*kRelayPaths); i++) {
            [paths addObject:kRelayPaths[i]];
        }
        all = [paths copy];
        prefsOnly = @[ kPrefsPath ];
    });
    // A process that can see the preferences directory must go by the real
    // file alone. Falling back to a relay there meant deleting the preferences
    // left SpringBoard running on the last relayed copy, still enabled.
    return CSPreferencesReadable() ? prefsOnly : all;
}

NSString *CSConfigChangeNotification(void) {
    return @"com.pavunato.carsurf/reload";
}
