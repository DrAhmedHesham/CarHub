#import "CSPreferencesShim.h"
#import "CSConfig.h"

NS_ASSUME_NONNULL_BEGIN

/// Draws a CarPlay head unit with an app inside it, laid out exactly the way
/// CSSceneBridge sizes the real car window: CarPlay's sidebar on the left, the
/// app in the remaining area (Wide) or a centered 9:16 column (Tall), and the
/// app's canvas enlarged by 1/scale and shrunk back to fit.
@interface CSCarPreviewView : UIView
@property (nonatomic) CSLayoutMode layoutMode;
@property (nonatomic) CSIdiomMode idiomMode;
@property (nonatomic) CGFloat scale;
/// Whether the app can rotate; with Auto orientation it picks Wide or Tall.
@property (nonatomic) BOOL landscapeApp;
@end

/// One cell holding the preview and the three display controls. Reads and
/// writes CSPrefsStore directly, scoped by the specifier's "carhubScope"
/// property: @"defaults" for the global defaults, or a bundle identifier for
/// that app's overrides (falling back to the defaults when it has none).
@interface CSCarPreviewCell : PSTableCell
@end

extern NSString *const CSPreviewScopeKey;

/// Shows the display presets as an action sheet and saves the one picked for
/// `scope` (@"defaults" or a bundle identifier), then calls `applied`.
void CSPresentDisplayPresets(UIViewController *controller, NSString *scope,
                             UIView *_Nullable anchor, void (^_Nullable applied)(void));
extern const CGFloat CSCarPreviewCellHeight;

NS_ASSUME_NONNULL_END
