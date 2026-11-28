#import "CSPreferencesShim.h"

NS_ASSUME_NONNULL_BEGIN

/// Base for CarHub's settings pages. Builds its specifiers once with
/// -buildSpecifiers and keeps them across Settings' own state resets, offers
/// Settings-style button rows, and draws those buttons in the label color.
@interface CSListController : PSListController
/// Subclasses return the page's specifiers.
- (NSArray<PSSpecifier *> *)buildSpecifiers;
/// Rebuilds the specifiers (after something structural changed).
- (void)rebuildSpecifiers;
/// A tappable row with a Settings-style icon. `destructive` draws it in red.
- (PSSpecifier *)buttonNamed:(NSString *)name action:(SEL)action icon:(nullable UIImage *)icon
                 destructive:(BOOL)destructive;
@end

NS_ASSUME_NONNULL_END
