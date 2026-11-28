#import "CSListController.h"

NS_ASSUME_NONNULL_BEGIN

/// Help & Logs: Verbose Logging, Share Logs, Respring.
@interface CSHelpController : CSListController
@end

/// The car-wide Video Delay, with an explanation of when to use it.
@interface CSCarDelayController : CSListController
@end

/// CarHub's version, from the settings bundle.
NSString *CSCarHubVersion(void);

NS_ASSUME_NONNULL_END
