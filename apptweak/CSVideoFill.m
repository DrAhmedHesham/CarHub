#define CS_TAG "video"

// Fill Screen for video. A car display is far wider than 16:9 (a typical one is
// about 2.7:1), so a video fitted to it gets black bars on both sides. With the
// per-app "Fill Screen" option on, video layers on the car display are set to
// aspect-fill instead: the picture covers the whole area and the top and bottom
// are cropped, like pinch-to-zoom in fullscreen on a phone.
//
// Video is drawn by AVPlayerLayer or AVSampleBufferDisplayLayer. Their gravity
// is changed in three places so every case is covered: when the app sets it,
// when the layer lays out (a new player that never sets gravity), and across
// the whole car window when the option or the car state changes.

#import "CSAppInternal.h"
#import "CSLog.h"
#import "CSRuntime.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <stdatomic.h>
#import <CoreMedia/CoreMedia.h>

static NSString *const kGravityFit = @"AVLayerVideoGravityResizeAspect";
static NSString *const kGravityFill = @"AVLayerVideoGravityResizeAspectFill";
static const void *kRequestedGravityKey = &kRequestedGravityKey;

static atomic_bool gFillActive;

// Video Delay. A head unit that buffers audio longer than it reports makes the
// picture run ahead of the sound. Frames handed to an AVSampleBufferDisplayLayer
// (YouTube and most streaming players) carry presentation timestamps; moving
// them later by the delay holds the picture back by exactly that much against
// the player's clock, so it lines up with the late audio.
static _Atomic double gVideoDelay;
static void (*gOrigEnqueue)(id, SEL, CMSampleBufferRef);

static void cs_enqueueSampleBuffer(id self, SEL _cmd, CMSampleBufferRef buffer) {
    double delay = atomic_load(&gVideoDelay);
    if (delay <= 0.0 || !buffer || !CMSampleBufferIsValid(buffer)) {
        gOrigEnqueue(self, _cmd, buffer);
        return;
    }
    CMItemCount count = 0;
    if (CMSampleBufferGetSampleTimingInfoArray(buffer, 0, NULL, &count) != noErr || count <= 0 || count > 64) {
        gOrigEnqueue(self, _cmd, buffer);
        return;
    }
    CMSampleTimingInfo timing[64];
    CMSampleBufferGetSampleTimingInfoArray(buffer, count, timing, &count);
    CMTime offset = CMTimeMakeWithSeconds(delay, 1000000);
    for (CMItemCount i = 0; i < count; i++) {
        if (CMTIME_IS_VALID(timing[i].presentationTimeStamp)) {
            timing[i].presentationTimeStamp = CMTimeAdd(timing[i].presentationTimeStamp, offset);
        }
        if (CMTIME_IS_VALID(timing[i].decodeTimeStamp)) {
            timing[i].decodeTimeStamp = CMTimeAdd(timing[i].decodeTimeStamp, offset);
        }
    }
    CMSampleBufferRef shifted = NULL;
    if (CMSampleBufferCreateCopyWithNewTiming(kCFAllocatorDefault, buffer, count, timing, &shifted) == noErr && shifted) {
        gOrigEnqueue(self, _cmd, shifted);
        CFRelease(shifted);
    } else {
        gOrigEnqueue(self, _cmd, buffer);
    }
}

static void CSInstallDelayHook(void) {
    static BOOL installed = NO;
    if (installed) return;
    Class cls = CSLookupClass("AVSampleBufferDisplayLayer");
    if (!cls) return;
    installed = CSSwizzleInstanceMethod(cls, @selector(enqueueSampleBuffer:),
                                        (IMP)cs_enqueueSampleBuffer, (IMP *)&gOrigEnqueue);
    CSLog("video delay hook installed=%d", installed);
}

typedef void (*CSSetGravityIMP)(id, SEL, NSString *);
typedef void (*CSLayoutIMP)(id, SEL);

static CSSetGravityIMP gOrigSetGravity[2];
static CSLayoutIMP gOrigLayout[2];
static Class gVideoClasses[2];

static NSInteger CSVideoClassIndex(id layer) {
    for (NSInteger i = 0; i < 2; i++) {
        if (gVideoClasses[i] && [layer isKindOfClass:gVideoClasses[i]]) return i;
    }
    return -1;
}

/// YES when the layer is part of a window on the car display.
static BOOL CSLayerIsOnCar(CALayer *layer) {
    UIScreen *car = CSCarScreen();
    if (!car) return NO;
    for (CALayer *current = layer; current; current = current.superlayer) {
        id delegate = current.delegate;
        if ([delegate isKindOfClass:UIView.class]) {
            UIWindow *window = ((UIView *)delegate).window;
            if (window) return window.windowScene.screen == car;
        }
    }
    return NO;
}

/// The gravity this layer should have right now.
static NSString *CSWantedGravity(CALayer *layer) {
    NSString *requested = objc_getAssociatedObject(layer, kRequestedGravityKey) ?: kGravityFit;
    if (atomic_load(&gFillActive) && CSLayerIsOnCar(layer)) return kGravityFill;
    return requested;
}

static void CSApplyGravity(CALayer *layer) {
    NSInteger index = CSVideoClassIndex(layer);
    if (index < 0 || !gOrigSetGravity[index]) return;
    NSString *wanted = CSWantedGravity(layer);
    NSString *current = [layer valueForKey:@"videoGravity"];
    if ([current isEqualToString:wanted]) return;
    gOrigSetGravity[index](layer, @selector(setVideoGravity:), wanted);
}

static void cs_setVideoGravity0(id self, SEL _cmd, NSString *gravity) {
    objc_setAssociatedObject(self, kRequestedGravityKey, gravity, OBJC_ASSOCIATION_COPY_NONATOMIC);
    gOrigSetGravity[0](self, _cmd, CSWantedGravity(self));
}
static void cs_setVideoGravity1(id self, SEL _cmd, NSString *gravity) {
    objc_setAssociatedObject(self, kRequestedGravityKey, gravity, OBJC_ASSOCIATION_COPY_NONATOMIC);
    gOrigSetGravity[1](self, _cmd, CSWantedGravity(self));
}
static void cs_layoutSublayers0(id self, SEL _cmd) {
    gOrigLayout[0](self, _cmd);
    if (atomic_load(&gFillActive) || objc_getAssociatedObject(self, kRequestedGravityKey)) CSApplyGravity(self);
}
static void cs_layoutSublayers1(id self, SEL _cmd) {
    gOrigLayout[1](self, _cmd);
    if (atomic_load(&gFillActive) || objc_getAssociatedObject(self, kRequestedGravityKey)) CSApplyGravity(self);
}

/// Hooks a video layer class once it exists (AVFoundation loads lazily).
static void CSInstallVideoHooks(void) {
    static const char *const names[2] = { "AVPlayerLayer", "AVSampleBufferDisplayLayer" };
    static const IMP setters[2] = { (IMP)cs_setVideoGravity0, (IMP)cs_setVideoGravity1 };
    static const IMP layouts[2] = { (IMP)cs_layoutSublayers0, (IMP)cs_layoutSublayers1 };
    for (NSInteger i = 0; i < 2; i++) {
        if (gVideoClasses[i]) continue;
        Class cls = CSLookupClass(names[i]);
        if (!cls) continue;
        gVideoClasses[i] = cls;
        CSSwizzleInstanceMethod(cls, @selector(setVideoGravity:), setters[i], (IMP *)&gOrigSetGravity[i]);
        CSSwizzleInstanceMethod(cls, @selector(layoutSublayers), layouts[i], (IMP *)&gOrigLayout[i]);
        CSLog("video fill hooks installed on %s", names[i]);
    }
}

static NSUInteger CSApplyGravityInTree(CALayer *layer) {
    NSUInteger found = 0;
    if (CSVideoClassIndex(layer) >= 0) { CSApplyGravity(layer); found++; }
    for (CALayer *sublayer in layer.sublayers.copy) found += CSApplyGravityInTree(sublayer);
    return found;
}

void CSVideoFillUpdate(void) {
    NSString *bundleID = NSBundle.mainBundle.bundleIdentifier ?: @"";
    CSAppOptions *options = [CSConfig.sharedConfig optionsForBundle:bundleID];
    BOOL onCar = CSHasActiveCarScene() && !CSCarContentIsOnPhone();
    double delay = onCar ? options.videoDelay : 0.0;
    if (delay > 0.0) CSInstallDelayHook();
    if (atomic_exchange(&gVideoDelay, delay) != delay) {
        CSLog("video delay %.0f ms", delay * 1000.0);
    }
    BOOL active = options.videoFill && onCar;
    BOOL changed = atomic_exchange(&gFillActive, active) != active;
    if (active) CSInstallVideoHooks();
    if (!changed && !active) return;

    // Existing players: fix them now rather than on their next layout pass.
    UIScreen *car = CSCarScreen();
    NSUInteger layers = 0;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (car && windowScene.screen != car && !changed) continue;
        for (UIWindow *window in windowScene.windows) layers += CSApplyGravityInTree(window.layer);
    }
    CSLog("video fill %s (%lu video layer(s) updated now; new ones follow on layout)",
          active ? "on" : "off", (unsigned long)layers);
}
