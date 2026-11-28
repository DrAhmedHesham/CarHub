#import "CSPreferencesShim.h"

NS_ASSUME_NONNULL_BEGIN

/// Video Delay slider. "carhubScope" is a bundle identifier (that app's own
/// value, with Reset once it has one) or @"defaults" (the value every app
/// falls back to).
@interface CSDelayCell : PSTableCell
@end

/// The home page's Apps row: title, the icons of the apps on the car, a count.
@interface CSAppsSummaryCell : PSTableCell
@end

/// "Off" or "150 ms" for a delay in seconds.
NSString *CSDelayText(double seconds);

NS_ASSUME_NONNULL_END
