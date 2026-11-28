#import "CSPreferencesShim.h"

NS_ASSUME_NONNULL_BEGIN

/// Video Delay slider. With the specifier's "carhubScope" set to @"defaults" it
/// edits the car-wide value; set to a bundle identifier it edits that app's
/// own value, shows the car default underneath, and offers "Use Car Default".
@interface CSDelayCell : PSTableCell
@end

/// The home page's Apps row: title, the icons of the apps on the car, a count.
@interface CSAppsSummaryCell : PSTableCell
@end

/// "Off" or "150 ms" for a delay in seconds.
NSString *CSDelayText(double seconds);

NS_ASSUME_NONNULL_END
