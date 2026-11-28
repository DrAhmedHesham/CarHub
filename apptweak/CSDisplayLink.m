#define CS_TAG "clock"

// Gate G4: give the app a frame clock that belongs to the display it is on.
//
// Measured on device — YouTube Music on a connected head unit, phone display
// asleep, app foreground-active on the car scene:
//
//     displayLink main=0 car=60 tick(s)/s
//
// A CADisplayLink created the ordinary way belongs to the *main* display, and
// the main display is asleep for the whole drive. So every bridged app has a
// stopped frame clock on the head unit: a scrubber that never advances, a
// synced-lyrics list that never scrolls, any custom animation frozen — while
// the same app's timer-driven UI keeps working, which is what makes the symptom
// look app-specific rather than systemic.
//
// A bridged app is therefore handed a link that follows whichever display is
// actually running. The car screen's link drives it; a link on the screen the
// app originally asked for stands by and takes over if the car one stops — the
// vehicle is unplugged, the app stays alive on the phone, and the link it has
// been holding since the drive has to keep working. The app sees one ordinary
// CADisplayLink and never learns about the second.

#import "CSAppInternal.h"
#import "CSLog.h"
#import "CSRuntime.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/message.h>

/// How long the standby link waits after the last car-screen tick before it
/// starts delivering. Six frames at 60Hz: long enough that a normally running
/// car link never lets it through, short enough to be invisible when the car
/// display goes away mid-animation.
static const CFTimeInterval kCSStandbyGrace = 0.1;

/// While the car link is ticking, the standby link only needs to notice when
/// it stops, so it runs at this low rate instead of the phone's full refresh
/// rate (up to 120Hz on ProMotion) and takes the app's rate back on takeover.
static const NSInteger kCSStandbyIdleFPS = 10;

static const void *kCSPairKey = &kCSPairKey;

/// Creating the pair re-enters both hooks (they are how the two links are made).
static _Thread_local BOOL gBuilding = NO;

@interface CSDisplayLinkPair : NSObject
- (instancetype)initWithTarget:(id)target selector:(SEL)selector;
- (void)adoptPrimary:(CADisplayLink *)primary standby:(CADisplayLink *)standby;
- (void)addStandbyToRunLoop:(NSRunLoop *)runLoop forMode:(NSRunLoopMode)mode;
- (void)removeStandbyFromRunLoop:(NSRunLoop *)runLoop forMode:(NSRunLoopMode)mode;
- (void)invalidateStandby;
@end

/// The standby link's target. CADisplayLink retains its target, so pointing it
/// at the pair directly made pair and standby keep each other alive forever if
/// the app dropped its link without invalidating it.
@interface CSStandbyTickProxy : NSObject
@property (nonatomic, weak) CSDisplayLinkPair *pair;
@end

@interface CSDisplayLinkPair ()
- (void)csStandbyTick:(CADisplayLink *)link;
@end

@implementation CSStandbyTickProxy
- (void)csStandbyTick:(CADisplayLink *)link {
    CSDisplayLinkPair *pair = self.pair;
    if (pair) {
        [pair csStandbyTick:link];
    } else {
        [link invalidate];
    }
}
@end

@implementation CSDisplayLinkPair {
    id _target;                    // strong, exactly as CADisplayLink retains it
    SEL _selector;
    __weak CADisplayLink *_primary; // the app holds this one; weak breaks the cycle
    CADisplayLink *_standby;
    CFTimeInterval _lastPrimaryTick;
    BOOL _standbyIdle;
}

- (void)dealloc {
    [_standby invalidate];
}

- (instancetype)initWithTarget:(id)target selector:(SEL)selector {
    self = [super init];
    if (!self) return nil;
    _target = target;
    _selector = selector;
    return self;
}

- (void)adoptPrimary:(CADisplayLink *)primary standby:(CADisplayLink *)standby {
    _primary = primary;
    _standby = standby;
}

- (void)addStandbyToRunLoop:(NSRunLoop *)runLoop forMode:(NSRunLoopMode)mode {
    [_standby addToRunLoop:runLoop forMode:mode];
}

- (void)removeStandbyFromRunLoop:(NSRunLoop *)runLoop forMode:(NSRunLoopMode)mode {
    [_standby removeFromRunLoop:runLoop forMode:mode];
}

- (void)invalidateStandby {
    [_standby invalidate];
    _standby = nil;      // releases the link that retains this pair
    _target = nil;
}

- (void)csForward:(CADisplayLink *)link {
    id target = _target;
    if (!target) return;
    // The app's selector may take the link or no argument at all; an extra
    // argument to a method that ignores it is harmless.
    ((void (*)(id, SEL, CADisplayLink *))objc_msgSend)(target, _selector, link);
}

- (void)setStandbyPaused:(BOOL)paused {
    if (_standby && _standby.isPaused != paused) _standby.paused = paused;
}

/// Copies the app's requested rate onto the standby link (used on takeover and
/// whenever the app changes its rate while the standby is delivering).
- (void)syncStandbyRate {
    CADisplayLink *primary = _primary;
    if (!_standby || !primary || _standbyIdle) return;
    if (@available(iOS 15.0, *)) {
        _standby.preferredFrameRateRange = primary.preferredFrameRateRange;
    } else {
        _standby.preferredFramesPerSecond = primary.preferredFramesPerSecond;
    }
}

- (void)csPrimaryTick:(CADisplayLink *)link {
    _lastPrimaryTick = CACurrentMediaTime();
    if (_standby && !_standbyIdle) {
        _standbyIdle = YES;
        if (@available(iOS 15.0, *)) {
            _standby.preferredFrameRateRange =
                CAFrameRateRangeMake(kCSStandbyIdleFPS, kCSStandbyIdleFPS, kCSStandbyIdleFPS);
        } else {
            _standby.preferredFramesPerSecond = kCSStandbyIdleFPS;
        }
    }
    [self csForward:link];
}

- (void)csStandbyTick:(CADisplayLink *)link {
    CADisplayLink *primary = _primary;
    // Paused is the app's decision and applies to the pair, not to one link.
    if (!primary || primary.isPaused) return;
    if (CACurrentMediaTime() - _lastPrimaryTick < kCSStandbyGrace) return;
    if (_standbyIdle) {
        _standbyIdle = NO;
        [self syncStandbyRate];
    }
    [self csForward:link];
}

@end

static void CSLogBridgedClockOnce(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        CSLog("display links are now driven by the head unit's screen, with the "
              "app's original screen on standby");
    });
}

/// Returns the link to hand back to the app, or nil to let the original
/// implementation answer.
static CADisplayLink *CSMakeBridgedLink(UIScreen *carScreen, UIScreen *originalScreen,
                                        id target, SEL selector) {
    if (gBuilding || !target || !selector || !carScreen) return nil;

    CSDisplayLinkPair *pair = [[CSDisplayLinkPair alloc] initWithTarget:target
                                                               selector:selector];
    CSStandbyTickProxy *proxy = [CSStandbyTickProxy new];
    proxy.pair = pair;
    gBuilding = YES;
    CADisplayLink *primary = [carScreen displayLinkWithTarget:pair
                                                     selector:@selector(csPrimaryTick:)];
    CADisplayLink *standby = originalScreen && originalScreen != carScreen
        ? [originalScreen displayLinkWithTarget:proxy
                                       selector:@selector(csStandbyTick:)]
        : nil;
    gBuilding = NO;

    if (!primary) return nil;
    [pair adoptPrimary:primary standby:standby];
    // Ties the pair's lifetime to the link the app holds.
    objc_setAssociatedObject(primary, kCSPairKey, pair, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    CSLogBridgedClockOnce();
    return primary;
}

static CSDisplayLinkPair *CSPairForLink(CADisplayLink *link) {
    return objc_getAssociatedObject(link, kCSPairKey);
}

#pragma mark - Hooks

static CADisplayLink *(*orig_classDisplayLink)(id, SEL, id, SEL);

static CADisplayLink *cs_classDisplayLink(id self, SEL _cmd, id target, SEL selector) {
    CADisplayLink *bridged = CSMakeBridgedLink(CSCarScreen(), UIScreen.mainScreen,
                                               target, selector);
    return bridged ?: orig_classDisplayLink(self, _cmd, target, selector);
}

static CADisplayLink *(*orig_screenDisplayLink)(UIScreen *, SEL, id, SEL);

static CADisplayLink *cs_screenDisplayLink(UIScreen *self, SEL _cmd, id target,
                                           SEL selector) {
    UIScreen *car = CSCarScreen();
    if (self == car) return orig_screenDisplayLink(self, _cmd, target, selector);
    CADisplayLink *bridged = CSMakeBridgedLink(car, self, target, selector);
    return bridged ?: orig_screenDisplayLink(self, _cmd, target, selector);
}

// The standby link has to be registered, unregistered and torn down exactly as
// the app does it to the link it holds — including never firing at all if the
// app never puts its link in a run loop.

static void (*orig_addToRunLoop)(CADisplayLink *, SEL, NSRunLoop *, NSRunLoopMode);

static void cs_addToRunLoop(CADisplayLink *self, SEL _cmd, NSRunLoop *runLoop,
                            NSRunLoopMode mode) {
    orig_addToRunLoop(self, _cmd, runLoop, mode);
    [CSPairForLink(self) addStandbyToRunLoop:runLoop forMode:mode];
}

static void (*orig_removeFromRunLoop)(CADisplayLink *, SEL, NSRunLoop *, NSRunLoopMode);

static void cs_removeFromRunLoop(CADisplayLink *self, SEL _cmd, NSRunLoop *runLoop,
                                 NSRunLoopMode mode) {
    orig_removeFromRunLoop(self, _cmd, runLoop, mode);
    [CSPairForLink(self) removeStandbyFromRunLoop:runLoop forMode:mode];
}

static void (*orig_setPaused)(CADisplayLink *, SEL, BOOL);

static void cs_setPaused(CADisplayLink *self, SEL _cmd, BOOL paused) {
    orig_setPaused(self, _cmd, paused);
    // A paused app link must not leave the standby link waking the main thread.
    [CSPairForLink(self) setStandbyPaused:paused];
}

static void (*orig_setPreferredFramesPerSecond)(CADisplayLink *, SEL, NSInteger);

static void cs_setPreferredFramesPerSecond(CADisplayLink *self, SEL _cmd, NSInteger fps) {
    orig_setPreferredFramesPerSecond(self, _cmd, fps);
    [CSPairForLink(self) syncStandbyRate];
}

static void (*orig_setPreferredFrameRateRange)(CADisplayLink *, SEL, CAFrameRateRange);

static void cs_setPreferredFrameRateRange(CADisplayLink *self, SEL _cmd, CAFrameRateRange range) {
    orig_setPreferredFrameRateRange(self, _cmd, range);
    [CSPairForLink(self) syncStandbyRate];
}

static void (*orig_invalidate)(CADisplayLink *, SEL);

static void cs_invalidate(CADisplayLink *self, SEL _cmd) {
    [CSPairForLink(self) invalidateStandby];
    orig_invalidate(self, _cmd);
}

#pragma mark - Install

void CSInstallDisplayLinkBridge(void) {
    // Looked up, never messaged. This runs from a dylib constructor, and
    // +[UIScreen class] there sends +initialize, which walks into
    // -[_UIApplicationConfigurationLoader _loadInitializationContext...] and
    // blocks on a dispatch_once UIKit has not reached yet: the app dies on the
    // 20-second process-launch watchdog, every launch. Device-verified.
    Class screen = CSLookupClass("UIScreen");
    Class link = CSLookupClass("CADisplayLink");

    // All five hooks defer to the original implementation until a car scene is
    // live, so installing them costs a bridged-app launch nothing.
    BOOL classLink = CSSwizzleClassMethod(
        link, @selector(displayLinkWithTarget:selector:),
        (IMP)cs_classDisplayLink, (IMP *)&orig_classDisplayLink);
    BOOL screenLink = CSSwizzleInstanceMethod(
        screen, @selector(displayLinkWithTarget:selector:),
        (IMP)cs_screenDisplayLink, (IMP *)&orig_screenDisplayLink);
    BOOL add = CSSwizzleInstanceMethod(
        link, @selector(addToRunLoop:forMode:),
        (IMP)cs_addToRunLoop, (IMP *)&orig_addToRunLoop);
    BOOL remove = CSSwizzleInstanceMethod(
        link, @selector(removeFromRunLoop:forMode:),
        (IMP)cs_removeFromRunLoop, (IMP *)&orig_removeFromRunLoop);
    BOOL invalidate = CSSwizzleInstanceMethod(
        link, @selector(invalidate),
        (IMP)cs_invalidate, (IMP *)&orig_invalidate);
    CSSwizzleInstanceMethod(link, @selector(setPaused:),
                            (IMP)cs_setPaused, (IMP *)&orig_setPaused);
    CSSwizzleInstanceMethod(link, @selector(setPreferredFramesPerSecond:),
                            (IMP)cs_setPreferredFramesPerSecond,
                            (IMP *)&orig_setPreferredFramesPerSecond);
    CSSwizzleInstanceMethod(link, @selector(setPreferredFrameRateRange:),
                            (IMP)cs_setPreferredFrameRateRange,
                            (IMP *)&orig_setPreferredFrameRateRange);

    CSLog("display link bridge installed (class=%d screen=%d add=%d remove=%d "
          "invalidate=%d)", classLink, screenLink, add, remove, invalidate);

    if (!classLink && !screenLink) {
        CSLog("WARNING: no display-link hook landed; animations an app drives "
              "from a display link will stay frozen on the head unit.");
    }
}
