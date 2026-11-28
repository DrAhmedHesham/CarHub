#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Written by crash-loop protection (and usable by hand) to keep CarHub off.
extern NSString *const CSKillSwitchPath;
/// Why crash-loop protection turned CarHub off, shown once in Settings.
extern NSString *const CSSafeModeNotePath;

/// A Settings-style row icon: a white SF Symbol on a rounded, colored square.
UIImage *_Nullable CSSettingsIcon(NSString *symbolName, UIColor *color);

/// An app's home-screen icon, rounded and rendered at `side` points.
UIImage *_Nullable CSAppIconImage(NSString *bundleIdentifier, CGFloat side);

/// The same icon from a shared cache, rendered off the main thread the first
/// time. Returns the cached image right away when there is one (and then does
/// not call `completion`); otherwise returns nil and calls `completion` on the
/// main thread once rendered.
UIImage *_Nullable CSCachedAppIcon(NSString *bundleIdentifier, CGFloat side,
                                   void (^_Nullable completion)(UIImage *icon));

/// Gives an Auto Layout table header the table's width and the height it needs.
/// Call from -viewDidLayoutSubviews.
void CSSizeTableHeader(UITableView *table);

/// Asks before restarting the Home Screen, then does it.
void CSPromptRespring(UIViewController *controller, NSString *title, NSString *message);
void CSRespring(void);

/// Centered icon, title and status line above an app's page.
@interface CSHeaderView : UIView
- (instancetype)initWithIcon:(nullable UIImage *)icon
                    iconSide:(CGFloat)iconSide
                       title:(NSString *)title
                    subtitle:(nullable NSString *)subtitle;
@property (nonatomic, readonly) UILabel *subtitleLabel;
@end

/// The home page's graphite banner: icon, name, tagline and a status pill.
@interface CSHeroHeader : UIView
- (instancetype)initWithIcon:(nullable UIImage *)icon title:(NSString *)title tagline:(NSString *)tagline;
/// Updates the pill: green "On · N apps" or grey "Off".
- (void)setOn:(BOOL)on appCount:(NSUInteger)count;
@end

NS_ASSUME_NONNULL_END
