#import "CSPreferencesShim.h"

NS_ASSUME_NONNULL_BEGIN

/// Apps as a grid of icons, apps on the car first. Tap an app that is off to
/// add it; tap an app on the car to open its settings (where it can also be
/// removed). Holding any app offers Customize.
@interface CSAppGridController : PSViewController
@end

NS_ASSUME_NONNULL_END
