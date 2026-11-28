#import "CSPrefsUI.h"
#import "CSPreferencesShim.h"
#import <objc/message.h>

NSString *const CSKillSwitchPath = @"/var/mobile/Library/Preferences/.carsurf-disable";
NSString *const CSSafeModeNotePath = @"/var/mobile/Library/Preferences/.carhub-safemode";

UIImage *CSSettingsIcon(NSString *symbolName, UIColor *color) {
    const CGFloat side = 29.0;
    UIImageSymbolConfiguration *config =
        [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightSemibold];
    UIImage *symbol = [[UIImage systemImageNamed:symbolName withConfiguration:config]
        imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];

    UIGraphicsImageRendererFormat *format = UIGraphicsImageRendererFormat.preferredFormat;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer =
        [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:6.5] fill];
        if (!symbol) return;
        CGSize size = symbol.size;
        CGFloat scale = MIN(1.0, MIN(19.0 / MAX(size.width, 1.0), 19.0 / MAX(size.height, 1.0)));
        CGSize drawn = CGSizeMake(size.width * scale, size.height * scale);
        [symbol drawInRect:CGRectMake((side - drawn.width) / 2.0, (side - drawn.height) / 2.0,
                                      drawn.width, drawn.height)];
    }];
}

UIImage *CSAppIconImage(NSString *bundleIdentifier, CGFloat side) {
    if (bundleIdentifier.length == 0 ||
        ![UIImage respondsToSelector:@selector(_applicationIconImageForBundleIdentifier:format:scale:)]) {
        return nil;
    }
    UIImage *icon = [UIImage _applicationIconImageForBundleIdentifier:bundleIdentifier
                                                                format:2
                                                                 scale:UIScreen.mainScreen.scale];
    if (!icon) return nil;
    UIGraphicsImageRendererFormat *format = UIGraphicsImageRendererFormat.preferredFormat;
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer =
        [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side)
                                    cornerRadius:side * 0.225] addClip];
        [icon drawInRect:CGRectMake(0, 0, side, side)];
    }];
}

UIImage *CSCachedAppIcon(NSString *bundleIdentifier, CGFloat side, void (^completion)(UIImage *)) {
    static NSCache<NSString *, UIImage *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSCache new]; });
    if (bundleIdentifier.length == 0) return nil;
    NSString *key = [NSString stringWithFormat:@"%@@%.0f", bundleIdentifier, side];
    UIImage *cached = [cache objectForKey:key];
    if (cached) return cached;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        UIImage *icon = CSAppIconImage(bundleIdentifier, side);
        if (!icon) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [cache setObject:icon forKey:key];
            if (completion) completion(icon);
        });
    });
    return nil;
}

void CSSizeTableHeader(UITableView *table) {
    UIView *header = table.tableHeaderView;
    CGFloat width = table.bounds.size.width;
    if (!header || width <= 0) return;
    CGSize fitting = [header systemLayoutSizeFittingSize:CGSizeMake(width, 0)
                           withHorizontalFittingPriority:UILayoutPriorityRequired
                                 verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    CGFloat height = ceil(fitting.height);
    if (fabs(header.frame.size.width - width) < 0.5 && fabs(header.frame.size.height - height) < 0.5) return;
    header.frame = CGRectMake(0, 0, width, height);
    table.tableHeaderView = header;
}

void CSRespring(void) {
    // Settings cannot spawn processes, so ask the system to restart the render
    // server the way the Reset Settings flow does (options 4 = respring).
    Class actionClass = NSClassFromString(@"SBSRelaunchAction");
    Class serviceClass = NSClassFromString(@"FBSSystemService");
    if (!actionClass || !serviceClass) return;
    id action = ((id (*)(Class, SEL, NSString *, NSUInteger, NSURL *))objc_msgSend)(
        actionClass, @selector(actionWithReason:options:targetURL:), @"CarHub", 4, nil);
    if (!action) return;
    id service = ((id (*)(Class, SEL))objc_msgSend)(serviceClass, @selector(sharedService));
    ((void (*)(id, SEL, NSSet *, id))objc_msgSend)(service, @selector(sendActions:withResult:),
                                                   [NSSet setWithObject:action], nil);
}

void CSPromptRespring(UIViewController *controller, NSString *title, NSString *message) {
    if (controller.presentedViewController) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Respring" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) { CSRespring(); }]];
    [controller presentViewController:alert animated:YES completion:nil];
}

static UIImageView *CSIconView(UIImage *icon, CGFloat side) {
    UIImageView *view = [[UIImageView alloc] initWithImage:icon];
    view.translatesAutoresizingMaskIntoConstraints = NO;
    view.contentMode = UIViewContentModeScaleAspectFit;
    view.layer.cornerRadius = side * 0.225;
    view.layer.cornerCurve = kCACornerCurveContinuous;
    view.clipsToBounds = YES;
    [NSLayoutConstraint activateConstraints:@[
        [view.widthAnchor constraintEqualToConstant:side],
        [view.heightAnchor constraintEqualToConstant:side],
    ]];
    return view;
}

#pragma mark - App page header

@implementation CSHeaderView {
    UILabel *_subtitleLabel;
}

- (instancetype)initWithIcon:(UIImage *)icon iconSide:(CGFloat)iconSide title:(NSString *)title
                    subtitle:(NSString *)subtitle {
    self = [super initWithFrame:CGRectMake(0, 0, 320, 160)];
    if (!self) return nil;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 3;
    [self addSubview:stack];

    if (icon) {
        UIView *holder = [[UIView alloc] init];
        holder.translatesAutoresizingMaskIntoConstraints = NO;
        holder.layer.shadowColor = UIColor.blackColor.CGColor;
        holder.layer.shadowOpacity = 0.2f;
        holder.layer.shadowRadius = 8;
        holder.layer.shadowOffset = CGSizeMake(0, 3);
        UIImageView *iconView = CSIconView(icon, iconSide);
        [holder addSubview:iconView];
        [NSLayoutConstraint activateConstraints:@[
            [iconView.topAnchor constraintEqualToAnchor:holder.topAnchor],
            [iconView.bottomAnchor constraintEqualToAnchor:holder.bottomAnchor],
            [iconView.leadingAnchor constraintEqualToAnchor:holder.leadingAnchor],
            [iconView.trailingAnchor constraintEqualToAnchor:holder.trailingAnchor],
        ]];
        [stack addArrangedSubview:holder];
        [stack setCustomSpacing:10 afterView:holder];
    }

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:22 weight:UIFontWeightBold];
    titleLabel.textColor = UIColor.labelColor;
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    [stack addArrangedSubview:titleLabel];

    _subtitleLabel = [[UILabel alloc] init];
    _subtitleLabel.text = subtitle;
    _subtitleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    _subtitleLabel.textColor = UIColor.secondaryLabelColor;
    _subtitleLabel.textAlignment = NSTextAlignmentCenter;
    [stack addArrangedSubview:_subtitleLabel];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.topAnchor constant:10],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-14],
        [stack.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:self.leadingAnchor constant:16],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:self.trailingAnchor constant:-16],
    ]];
    return self;
}

- (UILabel *)subtitleLabel { return _subtitleLabel; }

@end

#pragma mark - Home banner

@implementation CSHeroHeader {
    UILabel *_status;
    UIView *_pill;
}

- (instancetype)initWithIcon:(UIImage *)icon title:(NSString *)title tagline:(NSString *)tagline {
    self = [super initWithFrame:CGRectMake(0, 0, 320, 230)];
    if (!self) return nil;
    // Line the card up with the grouped cells below it.
    self.preservesSuperviewLayoutMargins = YES;
    self.directionalLayoutMargins = NSDirectionalEdgeInsetsZero;

    // Graphite in light and dark mode alike: the banner is the brand, like the icon.
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.layer.cornerRadius = 18;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    CAGradientLayer *gradient = [CAGradientLayer layer];
    gradient.colors = @[ (id)[UIColor colorWithRed:0.24 green:0.24 blue:0.26 alpha:1].CGColor,
                         (id)[UIColor colorWithRed:0.06 green:0.06 blue:0.07 alpha:1].CGColor ];
    gradient.startPoint = CGPointMake(0.2, 0);
    gradient.endPoint = CGPointMake(0.8, 1);
    [card.layer insertSublayer:gradient atIndex:0];
    [self addSubview:card];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = 3;
    [card addSubview:stack];

    if (icon) {
        UIImageView *iconView = CSIconView(icon, 64);
        [stack addArrangedSubview:iconView];
        [stack setCustomSpacing:10 afterView:iconView];
    }
    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
    titleLabel.textColor = UIColor.whiteColor;
    titleLabel.accessibilityTraits = UIAccessibilityTraitHeader;
    [stack addArrangedSubview:titleLabel];

    UILabel *taglineLabel = [[UILabel alloc] init];
    taglineLabel.text = tagline;
    taglineLabel.font = [UIFont systemFontOfSize:14];
    taglineLabel.textColor = [UIColor colorWithWhite:1 alpha:0.62];
    [stack addArrangedSubview:taglineLabel];
    [stack setCustomSpacing:12 afterView:taglineLabel];

    _pill = [[UIView alloc] init];
    _pill.layer.cornerRadius = 11;
    _pill.layer.cornerCurve = kCACornerCurveContinuous;
    _status = [[UILabel alloc] init];
    _status.translatesAutoresizingMaskIntoConstraints = NO;
    _status.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    [_pill addSubview:_status];
    [NSLayoutConstraint activateConstraints:@[
        [_status.topAnchor constraintEqualToAnchor:_pill.topAnchor constant:4],
        [_status.bottomAnchor constraintEqualToAnchor:_pill.bottomAnchor constant:-4],
        [_status.leadingAnchor constraintEqualToAnchor:_pill.leadingAnchor constant:10],
        [_status.trailingAnchor constraintEqualToAnchor:_pill.trailingAnchor constant:-10],
    ]];
    [stack addArrangedSubview:_pill];

    [NSLayoutConstraint activateConstraints:@[
        [card.topAnchor constraintEqualToAnchor:self.topAnchor constant:6],
        [card.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-6],
        [card.leadingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.leadingAnchor],
        [card.trailingAnchor constraintEqualToAnchor:self.layoutMarginsGuide.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-18],
        [stack.centerXAnchor constraintEqualToAnchor:card.centerXAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:card.leadingAnchor constant:16],
    ]];
    [self setOn:NO appCount:0];
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *card = self.subviews.firstObject;
    CALayer *gradient = card.layer.sublayers.firstObject;
    gradient.frame = card.bounds;
}

- (void)setOn:(BOOL)on appCount:(NSUInteger)count {
    if (on) {
        _status.text = count == 0 ? @"● On" : [NSString stringWithFormat:@"● On · %lu app%@",
                                                    (unsigned long)count, count == 1 ? @"" : @"s"];
        _status.textColor = [UIColor colorWithRed:0.19 green:0.82 blue:0.35 alpha:1];
        _pill.backgroundColor = [UIColor colorWithRed:0.19 green:0.82 blue:0.35 alpha:0.16];
    } else {
        _status.text = @"● Off";
        _status.textColor = [UIColor colorWithWhite:1 alpha:0.6];
        _pill.backgroundColor = [UIColor colorWithWhite:1 alpha:0.1];
    }
    _status.accessibilityLabel = on ? [NSString stringWithFormat:@"CarHub is on, %lu apps", (unsigned long)count]
                                    : @"CarHub is off";
}

@end
