#import "CSSettingsCells.h"
#import "CSPrefsStore.h"
#import "CSPrefsUI.h"

NSString *CSDelayText(double seconds) {
    long ms = lround(seconds * 1000.0 / 10.0) * 10;
    return ms <= 0 ? @"Off" : [NSString stringWithFormat:@"%ld ms", ms];
}

#pragma mark - Video Delay

@implementation CSDelayCell {
    UISlider *_slider;
    UILabel *_value;
    UIButton *_useDefault;
    UILabel *_caption;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
                    specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    self.titleLabel.hidden = YES;

    UIImageView *icon = [[UIImageView alloc] initWithImage:CSSettingsIcon(@"waveform", UIColor.systemPurpleColor)];
    UILabel *title = [[UILabel alloc] init];
    title.text = @"Video Delay";
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];

    _value = [[UILabel alloc] init];
    _value.font = [UIFont monospacedDigitSystemFontOfSize:[UIFont preferredFontForTextStyle:UIFontTextStyleBody].pointSize
                                                   weight:UIFontWeightRegular];
    _value.textColor = UIColor.secondaryLabelColor;
    [_value setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIButtonConfiguration *config = UIButtonConfiguration.grayButtonConfiguration;
    config.title = @"Use Car Default";
    config.buttonSize = UIButtonConfigurationSizeMini;
    config.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    _useDefault = [UIButton buttonWithConfiguration:config primaryAction:nil];
    [_useDefault addTarget:self action:@selector(useDefault) forControlEvents:UIControlEventPrimaryActionTriggered];

    _slider = [[UISlider alloc] init];
    _slider.minimumValue = 0;
    _slider.maximumValue = 500;
    _slider.accessibilityLabel = @"Video delay in milliseconds";
    UIImageSymbolConfiguration *glyph =
        [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightMedium];
    _slider.minimumValueImage = [[UIImage systemImageNamed:@"play.fill" withConfiguration:glyph]
        imageWithTintColor:UIColor.secondaryLabelColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    _slider.maximumValueImage = [[UIImage systemImageNamed:@"clock" withConfiguration:glyph]
        imageWithTintColor:UIColor.secondaryLabelColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    [_slider addTarget:self action:@selector(moved:) forControlEvents:UIControlEventValueChanged];
    [_slider addTarget:self action:@selector(save)
      forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];

    _caption = [[UILabel alloc] init];
    _caption.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    _caption.textColor = UIColor.secondaryLabelColor;
    _caption.numberOfLines = 2;

    for (UIView *view in @[ icon, title, _value, _useDefault, _slider, _caption ]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:view];
    }
    UILayoutGuide *m = self.contentView.layoutMarginsGuide;
    [NSLayoutConstraint activateConstraints:@[
        [icon.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [icon.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:11],
        [icon.widthAnchor constraintEqualToConstant:29],
        [icon.heightAnchor constraintEqualToConstant:29],
        [title.leadingAnchor constraintEqualToAnchor:icon.trailingAnchor constant:15],
        [title.centerYAnchor constraintEqualToAnchor:icon.centerYAnchor],
        [_useDefault.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_useDefault.centerYAnchor constraintEqualToAnchor:icon.centerYAnchor],
        [_value.trailingAnchor constraintEqualToAnchor:_useDefault.leadingAnchor constant:-8],
        [_value.centerYAnchor constraintEqualToAnchor:icon.centerYAnchor],
        [_value.leadingAnchor constraintGreaterThanOrEqualToAnchor:title.trailingAnchor constant:8],
        [_slider.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_slider.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_slider.topAnchor constraintEqualToAnchor:icon.bottomAnchor constant:10],
        [_caption.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_caption.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_caption.topAnchor constraintEqualToAnchor:_slider.bottomAnchor constant:6],
    ]];
    [self reload];
    return self;
}

- (void)setCellEnabled:(BOOL)enabled { [super setCellEnabled:YES]; }

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    self.titleLabel.hidden = YES;
    [self reload];
}

- (NSString *)scope {
    id scope = [self.specifier propertyForKey:@"carhubScope"];
    return [scope isKindOfClass:NSString.class] && [scope length] ? scope : @"defaults";
}

- (BOOL)isApp { return ![self.scope isEqualToString:@"defaults"]; }

- (double)carDefault {
    return [[CSPrefsStore.sharedStore defaultValueForKey:@"videoDelay"] doubleValue];
}

- (id)ownValue {
    return self.isApp ? [CSPrefsStore.sharedStore value:@"videoDelay" forApp:self.scope]
                      : [CSPrefsStore.sharedStore defaultValueForKey:@"videoDelay"];
}

- (void)reload {
    id own = self.ownValue;
    double seconds = own ? [own doubleValue] : self.carDefault;
    _slider.value = (float)(seconds * 1000.0);
    _value.text = CSDelayText(seconds);
    _useDefault.hidden = !(self.isApp && own);
    _caption.hidden = !self.isApp;
    _caption.text = [NSString stringWithFormat:@"Car default is %@. Change it here only if this app is out "
                                               @"of sync when others are fine.",
                                               CSDelayText(self.carDefault).lowercaseString];
}

- (void)moved:(UISlider *)slider {
    _value.text = CSDelayText(slider.value / 1000.0);
    if (!slider.isTracking) [self save];
}

- (void)save {
    long ms = lroundf(_slider.value / 10.0f) * 10;
    double seconds = ms / 1000.0;
    id own = self.ownValue;
    if (own && fabs([own doubleValue] - seconds) < 0.0005) return;
    if (self.isApp) {
        [CSPrefsStore.sharedStore setValue:@(seconds) key:@"videoDelay" forApp:self.scope];
    } else {
        [CSPrefsStore.sharedStore setDefaultValue:ms ? @(seconds) : nil forKey:@"videoDelay"];
    }
    [self reload];
}

- (void)useDefault {
    [CSPrefsStore.sharedStore setValue:nil key:@"videoDelay" forApp:self.scope];
    [UIView animateWithDuration:0.2 animations:^{ [self reload]; }];
}

@end

#pragma mark - Apps row

@implementation CSAppsSummaryCell {
    UIStackView *_icons;
    UILabel *_count;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
                    specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier];
    if (!self) return nil;
    _icons = [[UIStackView alloc] init];
    _icons.spacing = -5; // slightly overlapped, like a stack of icons
    _icons.translatesAutoresizingMaskIntoConstraints = NO;
    _count = [[UILabel alloc] init];
    _count.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    _count.textColor = UIColor.secondaryLabelColor;
    _count.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:_icons];
    [self.contentView addSubview:_count];
    [NSLayoutConstraint activateConstraints:@[
        [_count.trailingAnchor constraintEqualToAnchor:self.contentView.layoutMarginsGuide.trailingAnchor],
        [_count.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
        [_icons.trailingAnchor constraintEqualToAnchor:_count.leadingAnchor constant:-8],
        [_icons.centerYAnchor constraintEqualToAnchor:self.contentView.centerYAnchor],
    ]];
    return self;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    self.detailTextLabel.text = nil;
    NSArray<NSString *> *enabled = CSPrefsStore.sharedStore.enabledBundleIdentifiers;
    _count.text = enabled.count ? [NSString stringWithFormat:@"%lu", (unsigned long)enabled.count] : @"None";
    for (UIView *view in _icons.arrangedSubviews) [view removeFromSuperview];
    for (NSString *bundleID in [enabled subarrayWithRange:NSMakeRange(0, MIN(enabled.count, 3))]) {
        UIImageView *view = [[UIImageView alloc] init];
        view.translatesAutoresizingMaskIntoConstraints = NO;
        view.layer.cornerRadius = 5;
        view.layer.cornerCurve = kCACornerCurveContinuous;
        view.layer.borderWidth = 1.5;
        view.layer.borderColor = UIColor.secondarySystemGroupedBackgroundColor.CGColor;
        view.clipsToBounds = YES;
        [view.widthAnchor constraintEqualToConstant:22].active = YES;
        [view.heightAnchor constraintEqualToConstant:22].active = YES;
        __weak UIImageView *weakView = view;
        view.image = CSCachedAppIcon(bundleID, 22, ^(UIImage *icon) { weakView.image = icon; });
        [_icons addArrangedSubview:view];
    }
}

@end
