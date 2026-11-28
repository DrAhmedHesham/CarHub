#define CS_TAG "traits"

#import "CSAppInternal.h"
#import "CSLog.h"
#import "CSPrivate.h"
#import "CSRuntime.h"
#import <stdatomic.h>

// Gate G3. Apps that switch on traitCollection.userInterfaceIdiom see
// UIUserInterfaceIdiomCarPlay and either fall through to a default branch with
// no layout or refuse to build a UI at all. Reporting Phone keeps them on the
// code path they were written for.
//
// This used to also point +[UIScreen mainScreen] at the car screen, for apps
// that lay out against mainScreen.bounds rather than their scene's coordinate
// space. That was an opt-in per-app switch, and it is gone: the viewport is
// measured from the head unit's own scene now (CSCarViewportForWindow), so the
// override bought nothing but a phone-side UI laying out wrongly while bridged.

/// The idiom mode currently selected for this app, refreshed whenever the
/// preferences change (CSTraitsRefresh) so Interface switches live. Read on
/// every idiom query, hence a plain atomic rather than a config lookup.
static atomic_long gIdiomMode = CSIdiomModePhone;

/// Set when this app keeps dying right after launch with the iPad interface;
/// it then gets the iPhone interface until Interface is switched to iPhone and
/// back, which retries iPad.
static atomic_bool gPadBlocked;

/// Launch bookkeeping in the app's own tmp folder (always writable, even in the
/// sandbox): "quick" counts launches that ended within 20 seconds.
static void CSCheckPadLaunchSafety(CSIdiomMode requested) {
    NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"carhub-launch.plist"];
    NSMutableDictionary *state = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy]
        ?: [NSMutableDictionary new];
    if (requested != CSIdiomModePad) {
        [state removeObjectForKey:@"padBlocked"];
        state[@"quick"] = @0;
        [state writeToFile:path atomically:YES];
        return;
    }
    NSInteger quick = [state[@"quick"] integerValue];
    if (quick >= 2) state[@"padBlocked"] = @YES;
    if ([state[@"padBlocked"] boolValue]) {
        atomic_store(&gPadBlocked, true);
        CSLog("iPad interface turned off for this app: it quit right after launch %ld times "
              "with it. Using the iPhone interface; switch Interface to iPhone and back to retry.",
              (long)quick);
    }
    state[@"quick"] = @(quick + 1);
    [state writeToFile:path atomically:YES];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        NSMutableDictionary *now = [[NSDictionary dictionaryWithContentsOfFile:path] mutableCopy]
            ?: [NSMutableDictionary new];
        now[@"quick"] = @0;
        [now writeToFile:path atomically:YES];
    });
}

void CSTraitsRefresh(void) {
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier ?: @"";
    CSIdiomMode mode = [CSConfig.sharedConfig optionsForBundle:bundleID].idiomMode;
    static dispatch_once_t launchOnce;
    dispatch_once(&launchOnce, ^{ CSCheckPadLaunchSafety(mode); });
    if (mode == CSIdiomModePad && atomic_load(&gPadBlocked)) mode = CSIdiomModePhone;
    atomic_store(&gIdiomMode, (long)mode);
}

#pragma mark - Idiom

static UIUserInterfaceIdiom (*orig_userInterfaceIdiom)(id, SEL);
static UIUserInterfaceIdiom (*orig_deviceUserInterfaceIdiom)(id, SEL);

/// Both getters are process-global, so an override installed for the head unit
/// also answers every query the app's own phone-side UI makes. Settings is where
/// that bit: with no car scene of its own it still reported Pad, so
/// -[PSListController showConfirmationViewForSpecifier:] took the iPad branch,
/// threw building the "Forget This Car" alert, and aborted Preferences on every
/// tap — the car could not be forgotten at all. Bound to an actual car session
/// instead, which is also true from scene configuration onwards and so still
/// covers a CarPlay-launched app deciding its layout.
static UIUserInterfaceIdiom CSForcedIdiom(UIUserInterfaceIdiom original) {
    if (!CSIsBridgingForCar()) return original;

    switch ((CSIdiomMode)atomic_load(&gIdiomMode)) {
        case CSIdiomModePhone: return UIUserInterfaceIdiomPhone;
        case CSIdiomModePad:   return UIUserInterfaceIdiomPad;
        case CSIdiomModeAuto:  return original;
    }
    return original;
}

/// Once for each outcome rather than once overall, because the gate flips when a
/// car scene appears and a single line cannot show both sides of it.
static void CSLogIdiomOverrideOnce(const char *source,
                                     UIUserInterfaceIdiom original,
                                     UIUserInterfaceIdiom forced) {
    static dispatch_once_t appliedOnce;
    static dispatch_once_t leftAloneOnce;
    if (forced != original) {
        dispatch_once(&appliedOnce, ^{
            CSLog("idiom query via %s: original=%ld forced=%ld", source,
                    (long)original, (long)forced);
        });
    } else {
        dispatch_once(&leftAloneOnce, ^{
            CSLog("idiom query via %s: original=%ld left alone (bridgingForCar=%d)",
                    source, (long)original, CSIsBridgingForCar());
        });
    }
}

static UIUserInterfaceIdiom cs_userInterfaceIdiom(id self, SEL _cmd) {
    UIUserInterfaceIdiom idiom = orig_userInterfaceIdiom(self, _cmd);
    UIUserInterfaceIdiom forced = CSForcedIdiom(idiom);
    CSLogIdiomOverrideOnce("UITraitCollection", idiom, forced);
    return forced;
}

static UIUserInterfaceIdiom cs_deviceUserInterfaceIdiom(id self, SEL _cmd) {
    UIUserInterfaceIdiom idiom = orig_deviceUserInterfaceIdiom(self, _cmd);
    UIUserInterfaceIdiom forced = CSForcedIdiom(idiom);
    CSLogIdiomOverrideOnce("UIDevice", idiom, forced);
    return forced;
}

#pragma mark - Haptics

// Taps on the car screen are delivered to the app as ordinary touches, so its
// haptic feedback fired on the iPhone in the driver's pocket or mount. Stock
// CarPlay apps never buzz the phone; while the app is on the car, neither does
// a bridged one.
static void (*orig_impact)(id, SEL);
static void (*orig_impactIntensity)(id, SEL, CGFloat);
static void (*orig_selection)(id, SEL);
static void (*orig_notification)(id, SEL, NSInteger);

static void cs_impact(id self, SEL _cmd) {
    if (!CSIsBridgingForCar()) orig_impact(self, _cmd);
}
static void cs_impactIntensity(id self, SEL _cmd, CGFloat intensity) {
    if (!CSIsBridgingForCar()) orig_impactIntensity(self, _cmd, intensity);
}
static void cs_selection(id self, SEL _cmd) {
    if (!CSIsBridgingForCar()) orig_selection(self, _cmd);
}
static void cs_notification(id self, SEL _cmd, NSInteger type) {
    if (!CSIsBridgingForCar()) orig_notification(self, _cmd, type);
}

static void CSInstallHapticMute(void) {
    CSSwizzleInstanceMethod(CSLookupClass("UIImpactFeedbackGenerator"), @selector(impactOccurred),
                            (IMP)cs_impact, (IMP *)&orig_impact);
    CSSwizzleInstanceMethod(CSLookupClass("UIImpactFeedbackGenerator"), @selector(impactOccurredWithIntensity:),
                            (IMP)cs_impactIntensity, (IMP *)&orig_impactIntensity);
    CSSwizzleInstanceMethod(CSLookupClass("UISelectionFeedbackGenerator"), @selector(selectionChanged),
                            (IMP)cs_selection, (IMP *)&orig_selection);
    CSSwizzleInstanceMethod(CSLookupClass("UINotificationFeedbackGenerator"), @selector(notificationOccurred:),
                            (IMP)cs_notification, (IMP *)&orig_notification);
}

#pragma mark - Install

void CSInstallTraitOverrides(void) {
    CSTraitsRefresh();
    CSInstallHapticMute();
    // Installed whatever the current mode, so changing Interface in Settings
    // takes effect without relaunching. Each query costs two atomic loads.
    BOOL traitIdiom = CSSwizzleInstanceMethod(UITraitCollection.class,
                                              @selector(userInterfaceIdiom),
                                              (IMP)cs_userInterfaceIdiom,
                                              (IMP *)&orig_userInterfaceIdiom);
    BOOL deviceIdiom = CSSwizzleInstanceMethod(UIDevice.class,
                                               @selector(userInterfaceIdiom),
                                               (IMP)cs_deviceUserInterfaceIdiom,
                                               (IMP *)&orig_deviceUserInterfaceIdiom);
    CSLog("trait overrides installed (traitIdiom=%d deviceIdiom=%d mode=%ld)",
          traitIdiom, deviceIdiom, atomic_load(&gIdiomMode));
}
