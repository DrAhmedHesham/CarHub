#import "CSCarPreview.h"
#import "CSPrefsStore.h"
#import <CoreText/SFNTLayoutTypes.h>

NSString *const CSPreviewScopeKey = @"carhubScope";
const CGFloat CSCarPreviewCellHeight = 458.0;

/// Car screens are typically 230-270 points tall; Auto scale is previewed for a
/// 250 point screen (the car itself computes it from its real height).
static const CGFloat kPreviewAutoScale = 1.0;

static const CGFloat kPreviewHeight = 176.0;

#pragma mark - Preview drawing

@implementation CSCarPreviewView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.opaque = NO;
        self.contentMode = UIViewContentModeRedraw;
        _scale = 1.0;
        _layoutMode = CSLayoutModeHorizontal;
        _idiomMode = CSIdiomModePhone;
        _landscapeApp = YES;
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = @"Car display preview";
    }
    return self;
}

- (void)setLayoutMode:(CSLayoutMode)layoutMode { _layoutMode = layoutMode; [self setNeedsDisplay]; }
- (void)setIdiomMode:(CSIdiomMode)idiomMode { _idiomMode = idiomMode; [self setNeedsDisplay]; }
- (void)setScale:(CGFloat)scale {
    _scale = MIN(MAX(scale, kCSMinScale), kCSMaxScale);
    [self setNeedsDisplay];
}

static void CSFillRounded(CGRect rect, CGFloat radius, UIColor *color) {
    if (rect.size.width <= 0 || rect.size.height <= 0) return;
    [color setFill];
    [[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:radius] fill];
}

- (void)drawRect:(CGRect)rect {
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    // A typical landscape head unit: 800x480 points with CarPlay's sidebar on
    // the left. Everything below is measured in those real points (k converts
    // them to preview points), so proportions match a real car.
    const CGSize carPoints = CGSizeMake(800, 480);
    const CGFloat sidebarPoints = 86;
    CGFloat k = MIN((self.bounds.size.width - 4) / carPoints.width,
                    (self.bounds.size.height - 4) / carPoints.height);
    CGSize screenSize = CGSizeMake(carPoints.width * k, carPoints.height * k);
    CGRect screen = CGRectMake((self.bounds.size.width - screenSize.width) / 2,
                               (self.bounds.size.height - screenSize.height) / 2,
                               screenSize.width, screenSize.height);

    // Bezel and screen.
    CSFillRounded(CGRectInset(screen, -2, -2), 14 * k + 2, [UIColor colorWithWhite:0.22 alpha:1]);
    CSFillRounded(screen, 14 * k, [UIColor colorWithWhite:0.04 alpha:1]);

    // CarPlay sidebar: time, three app icons, home button.
    CGRect sidebar = CGRectMake(screen.origin.x, screen.origin.y, sidebarPoints * k, screen.size.height);
    UIColor *chrome = [UIColor colorWithWhite:0.16 alpha:1];
    CGFloat iconSide = 46 * k;
    CGFloat iconX = CGRectGetMidX(sidebar) - iconSide / 2;
    CSFillRounded(CGRectMake(iconX + 6 * k, screen.origin.y + 22 * k, iconSide - 12 * k, 10 * k), 3 * k, chrome);
    NSArray<UIColor *> *dock = @[ UIColor.systemGreenColor, UIColor.systemBlueColor, UIColor.systemRedColor ];
    for (NSUInteger i = 0; i < dock.count; i++) {
        CSFillRounded(CGRectMake(iconX, screen.origin.y + (64 + 62 * i) * k, iconSide, iconSide),
                      11 * k, dock[i]);
    }
    CGFloat home = 30 * k;
    CGRect homeRect = CGRectMake(CGRectGetMidX(sidebar) - home / 2, CGRectGetMaxY(screen) - 52 * k, home, home);
    [chrome setFill];
    [[UIBezierPath bezierPathWithRoundedRect:homeRect cornerRadius:8 * k] fill];

    // The app's viewport, as CSSceneBridge computes it.
    CGRect usable = CGRectMake(CGRectGetMaxX(sidebar), screen.origin.y,
                               CGRectGetMaxX(screen) - CGRectGetMaxX(sidebar), screen.size.height);
    // Auto follows the app's own orientation; phone apps are portrait, so it
    // lands on the tall column for nearly all of them.
    BOOL tall = self.layoutMode == CSLayoutModeVertical ||
                (self.layoutMode == CSLayoutModeAuto && !self.landscapeApp);
    CGRect viewport = usable;
    if (tall) {
        CGFloat width = usable.size.height * (9.0 / 16.0);
        viewport.origin.x += (usable.size.width - width) / 2;
        viewport.size.width = width;
    }
    viewport = CGRectInset(viewport, 3 * k, 3 * k);

    CGContextSaveGState(ctx);
    [[UIBezierPath bezierPathWithRoundedRect:viewport cornerRadius:8 * k] addClip];
    [[UIColor colorWithRed:0.96 green:0.96 blue:0.97 alpha:1] setFill];
    UIRectFill(viewport);

    // The app lays out a canvas 1/scale times larger, shrunk back by scale.
    CGFloat s = self.scale;
    CGContextTranslateCTM(ctx, viewport.origin.x, viewport.origin.y);
    CGContextScaleCTM(ctx, k * s, k * s);
    CGSize canvas = CGSizeMake(viewport.size.width / (k * s), viewport.size.height / (k * s));
    [self drawAppInCanvas:canvas];
    CGContextRestoreGState(ctx);

    // Outline the viewport so its shape reads at a glance.
    [[UIColor colorWithWhite:1 alpha:0.18] setStroke];
    UIBezierPath *outline = [UIBezierPath bezierPathWithRoundedRect:viewport cornerRadius:8 * k];
    outline.lineWidth = 1;
    [outline stroke];
}

/// A generic app, in real points: a navigation bar and a list on iPhone; a
/// sidebar with a grid of content on iPad.
- (void)drawAppInCanvas:(CGSize)canvas {
    UIColor *bar = [UIColor colorWithWhite:1 alpha:1];
    UIColor *line = [UIColor colorWithWhite:0.86 alpha:1];
    UIColor *text = [UIColor colorWithWhite:0.72 alpha:1];
    UIColor *accent = UIColor.systemBlueColor;

    // iPad layout needs room for a sidebar; on a narrow canvas an iPad-style
    // app collapses to its compact layout, just as it would on a real device.
    BOOL pad = self.idiomMode == CSIdiomModePad && canvas.width >= 500;
    CGFloat sidebarWidth = pad ? MIN(300, canvas.width * 0.34) : 0;

    // Navigation bar.
    CSFillRounded(CGRectMake(0, 0, canvas.width, 56), 0, bar);
    CSFillRounded(CGRectMake(0, 56, canvas.width, 1), 0, line);
    CSFillRounded(CGRectMake(sidebarWidth + 16, 20, MIN(140, canvas.width * 0.4), 16), 5, text);
    CSFillRounded(CGRectMake(canvas.width - 40, 18, 24, 20), 6, accent);

    if (pad) {
        CSFillRounded(CGRectMake(0, 0, sidebarWidth, canvas.height), 0, [UIColor colorWithWhite:0.93 alpha:1]);
        CSFillRounded(CGRectMake(sidebarWidth, 0, 1, canvas.height), 0, line);
        for (CGFloat y = 72; y < canvas.height; y += 44) {
            BOOL selected = y == 72;
            if (selected) CSFillRounded(CGRectMake(8, y - 6, sidebarWidth - 16, 36), 8, accent);
            CSFillRounded(CGRectMake(20, y + 4, 16, 16), 4, selected ? UIColor.whiteColor : accent);
            CSFillRounded(CGRectMake(46, y + 6, sidebarWidth * 0.5, 12), 4,
                          selected ? [UIColor colorWithWhite:1 alpha:0.85] : text);
        }
        CGFloat tileW = 150, tileH = 110, gap = 16;
        for (CGFloat y = 76; y < canvas.height; y += tileH + gap + 24) {
            for (CGFloat x = sidebarWidth + gap; x + tileW <= canvas.width - gap + 1; x += tileW + gap) {
                CSFillRounded(CGRectMake(x, y, tileW, tileH), 12, [UIColor colorWithWhite:0.82 alpha:1]);
                CSFillRounded(CGRectMake(x, y + tileH + 8, tileW * 0.7, 10), 4, text);
            }
        }
        return;
    }

    // iPhone: a list of rows with icons and two lines of text.
    for (CGFloat y = 57; y < canvas.height; y += 60) {
        CSFillRounded(CGRectMake(16, y + 10, 40, 40), 9, [UIColor colorWithWhite:0.80 alpha:1]);
        CSFillRounded(CGRectMake(68, y + 16, MIN(200, canvas.width - 100), 12), 4, text);
        CSFillRounded(CGRectMake(68, y + 34, MIN(130, canvas.width - 120), 10), 4,
                      [UIColor colorWithWhite:0.82 alpha:1]);
        CSFillRounded(CGRectMake(68, y + 59, canvas.width - 68, 1), 0, line);
    }
}

@end

#pragma mark - Presets

void CSPresentDisplayPresets(UIViewController *controller, NSString *scope, UIView *anchor,
                             void (^applied)(void)) {
    UIAlertController *sheet =
        [UIAlertController alertControllerWithTitle:@"Presets"
                                             message:@"Sets orientation and scale in one tap."
                                      preferredStyle:UIAlertControllerStyleActionSheet];
    // NSNull clears a value, which brings back Auto.
    NSArray<NSArray *> *presets = @[
        @[ @"Automatic  \u00b7  fits your car", NSNull.null, NSNull.null ],
        @[ @"Full Screen  \u00b7  Wide, Auto scale", @(CSLayoutModeHorizontal), NSNull.null ],
        @[ @"Like the Phone  \u00b7  Tall", @(CSLayoutModeVertical), NSNull.null ],
        @[ @"Larger Controls  \u00b7  Wide, 1.00\u00d7", @(CSLayoutModeHorizontal), @1.0 ],
        @[ @"More Content  \u00b7  Wide, 0.70\u00d7 (not for video)", @(CSLayoutModeHorizontal), @0.7 ],
    ];
    for (NSArray *preset in presets) {
        [sheet addAction:[UIAlertAction actionWithTitle:preset[0]
                                                  style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) {
            [CSPrefsStore.sharedStore setDisplayValues:@{ @"layoutMode" : preset[1], @"scale" : preset[2] }
                                                 scope:scope];
            if (applied) applied();
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    // iPad presents action sheets as popovers, which need an anchor.
    UIPopoverPresentationController *popover = sheet.popoverPresentationController;
    if (popover) {
        UIView *source = anchor ?: controller.view;
        popover.sourceView = source;
        popover.sourceRect = source.bounds;
    }
    [controller presentViewController:sheet animated:YES completion:nil];
}

#pragma mark - Cell

static UIFont *CSMonospacedDigitFont(UIFont *font) {
    UIFontDescriptor *descriptor = [font.fontDescriptor fontDescriptorByAddingAttributes:@{
        UIFontDescriptorFeatureSettingsAttribute : @[ @{
            UIFontFeatureTypeIdentifierKey : @(kNumberSpacingType),
            UIFontFeatureSelectorIdentifierKey : @(kMonospacedNumbersSelector),
        } ],
    }];
    return [UIFont fontWithDescriptor:descriptor size:0] ?: font;
}

@implementation CSCarPreviewCell {
    CSCarPreviewView *_preview;
    UILabel *_summary;
    UISegmentedControl *_orientation;
    UISegmentedControl *_interface;
    BOOL _scaleAuto;
    UISlider *_slider;
    UILabel *_scaleValue;
    UIButton *_scaleReset;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style
              reuseIdentifier:(NSString *)reuseIdentifier
                    specifier:(PSSpecifier *)specifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier specifier:specifier];
    if (!self) return nil;
    self.selectionStyle = UITableViewCellSelectionStyleNone;
    self.titleLabel.hidden = YES;

    _preview = [[CSCarPreviewView alloc] initWithFrame:CGRectZero];
    _summary = [self captionLabel];
    _summary.textAlignment = NSTextAlignmentCenter;

    // Wide fills the car screen; Tall is a phone-shaped 9:16 column for apps
    // that only work upright. (Auto existed too, but for a phone app it always
    // meant Tall, so it is shown and saved as Tall.)
    _orientation = [[UISegmentedControl alloc] initWithItems:@[ @"Auto", @"Wide", @"Tall" ]];
    _orientation.accessibilityLabel = @"Orientation";
    [_orientation addTarget:self action:@selector(orientationChanged:) forControlEvents:UIControlEventValueChanged];

    _interface = [[UISegmentedControl alloc] initWithItems:@[ @"iPhone", @"iPad" ]];
    _interface.accessibilityLabel = @"Interface";
    [_interface addTarget:self action:@selector(interfaceChanged:) forControlEvents:UIControlEventValueChanged];


    _slider = [[UISlider alloc] initWithFrame:CGRectZero];
    _slider.minimumValue = kCSMinScale;
    _slider.maximumValue = kCSMaxScale;
    _slider.accessibilityLabel = @"Scale";
    UIImageSymbolConfiguration *glyph =
        [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIImageSymbolWeightMedium];
    _slider.minimumValueImage = [[UIImage systemImageNamed:@"textformat.size.smaller" withConfiguration:glyph]
        imageWithTintColor:UIColor.secondaryLabelColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    _slider.maximumValueImage = [[UIImage systemImageNamed:@"textformat.size.larger" withConfiguration:glyph]
        imageWithTintColor:UIColor.secondaryLabelColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    [_slider addTarget:self action:@selector(sliderMoved:) forControlEvents:UIControlEventValueChanged];
    // Saving posts a change notification every CarPlay process reacts to, so a
    // drag only updates the preview and the value is saved on release.
    [_slider addTarget:self action:@selector(sliderReleased:)
      forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];

    // Back to 1.00x in one tap (or a double tap on the slider).
    UIButtonConfiguration *reset = UIButtonConfiguration.grayButtonConfiguration;
    reset.title = @"Auto";
    reset.image = [UIImage systemImageNamed:@"arrow.counterclockwise"
                          withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10
                                                                                          weight:UIImageSymbolWeightSemibold]];
    reset.imagePadding = 3;
    reset.buttonSize = UIButtonConfigurationSizeMini;
    reset.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    _scaleReset = [UIButton buttonWithConfiguration:reset primaryAction:nil];
    _scaleReset.accessibilityLabel = @"Set scale back to Auto";
    [_scaleReset addTarget:self action:@selector(resetScale) forControlEvents:UIControlEventPrimaryActionTriggered];
    UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(resetScale)];
    doubleTap.numberOfTapsRequired = 2;
    [_slider addGestureRecognizer:doubleTap];

    _scaleValue = [[UILabel alloc] initWithFrame:CGRectZero];
    _scaleValue.font = CSMonospacedDigitFont([UIFont preferredFontForTextStyle:UIFontTextStyleBody]);
    _scaleValue.textColor = UIColor.secondaryLabelColor;
    _scaleValue.textAlignment = NSTextAlignmentRight;

    UILabel *orientationLabel = [self rowLabel:@"Orientation"];
    UILabel *interfaceLabel = [self rowLabel:@"Interface"];
    UILabel *scaleLabel = [self rowLabel:@"Scale"];

    for (UIView *view in @[ _preview, _summary, orientationLabel, _orientation, interfaceLabel,
                            _interface, scaleLabel, _scaleValue, _scaleReset, _slider ]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:view];
    }

    UILayoutGuide *m = self.contentView.layoutMarginsGuide;
    UIView *c = self.contentView;
    [NSLayoutConstraint activateConstraints:@[
        [_preview.topAnchor constraintEqualToAnchor:c.topAnchor constant:14],
        [_preview.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_preview.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_preview.heightAnchor constraintEqualToConstant:kPreviewHeight],

        [_summary.topAnchor constraintEqualToAnchor:_preview.bottomAnchor constant:8],
        [_summary.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_summary.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],

        [orientationLabel.topAnchor constraintEqualToAnchor:_summary.bottomAnchor constant:16],
        [orientationLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_orientation.topAnchor constraintEqualToAnchor:orientationLabel.bottomAnchor constant:8],
        [_orientation.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_orientation.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_orientation.heightAnchor constraintEqualToConstant:32],

        [interfaceLabel.topAnchor constraintEqualToAnchor:_orientation.bottomAnchor constant:16],
        [interfaceLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_interface.topAnchor constraintEqualToAnchor:interfaceLabel.bottomAnchor constant:8],
        [_interface.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_interface.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_interface.heightAnchor constraintEqualToConstant:32],

        [scaleLabel.topAnchor constraintEqualToAnchor:_interface.bottomAnchor constant:16],
        [scaleLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_scaleValue.firstBaselineAnchor constraintEqualToAnchor:scaleLabel.firstBaselineAnchor],
        [_scaleReset.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [_scaleReset.centerYAnchor constraintEqualToAnchor:scaleLabel.centerYAnchor],
        [_scaleValue.trailingAnchor constraintEqualToAnchor:_scaleReset.leadingAnchor constant:-8],
        [_scaleValue.leadingAnchor constraintGreaterThanOrEqualToAnchor:scaleLabel.trailingAnchor constant:8],
        [_slider.topAnchor constraintEqualToAnchor:scaleLabel.bottomAnchor constant:6],
        [_slider.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [_slider.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
    ]];

    [self reloadFromStore];
    return self;
}

- (UILabel *)rowLabel:(NSString *)text {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
    label.text = text;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    label.textColor = UIColor.labelColor;
    return label;
}

- (UILabel *)captionLabel {
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    label.textColor = UIColor.secondaryLabelColor;
    label.numberOfLines = 1;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.8;
    return label;
}

- (void)refreshCellContentsWithSpecifier:(PSSpecifier *)specifier {
    [super refreshCellContentsWithSpecifier:specifier];
    self.titleLabel.hidden = YES;
    [self reloadFromStore];
}

// Settings disables cells it considers non-interactive (a static text row has
// no setter), which also switched off every control inside this one. The
// controls here write the preferences themselves, so the cell always stays live.
- (void)setCellEnabled:(BOOL)enabled {
    [super setCellEnabled:YES];
    self.userInteractionEnabled = YES;
    self.contentView.userInteractionEnabled = YES;
}

#pragma mark Store

- (NSString *)scope {
    id scope = [self.specifier propertyForKey:CSPreviewScopeKey];
    return [scope isKindOfClass:NSString.class] && [scope length] > 0 ? scope : @"defaults";
}

- (BOOL)isDefaults { return [self.scope isEqualToString:@"defaults"]; }

/// The value the tweak will actually use: this app's override, else the
/// global default, else CSConfig's built-in default.
- (id)valueForKey:(NSString *)key fallback:(id)fallback {
    CSPrefsStore *store = CSPrefsStore.sharedStore;
    id value = self.isDefaults ? nil : [store value:key forApp:self.scope];
    if (!value) value = [store defaultValueForKey:key];
    return value ?: fallback;
}

- (void)storeValue:(id)value forKey:(NSString *)key {
    CSPrefsStore *store = CSPrefsStore.sharedStore;
    if (self.isDefaults) {
        [store setDefaultValue:value forKey:key];
    } else {
        [store setValue:value key:key forApp:self.scope];
    }
}

/// Whether the app declares a landscape orientation, read from its Info.plist.
static BOOL CSBundleSupportsLandscape(NSString *bundleID) {
    if (bundleID.length == 0 || [bundleID isEqualToString:@"defaults"]) return YES;
    Class proxyClass = NSClassFromString(@"LSApplicationProxy");
    id proxy = [proxyClass respondsToSelector:@selector(applicationProxyForIdentifier:)]
        ? [proxyClass performSelector:@selector(applicationProxyForIdentifier:) withObject:bundleID] : nil;
    NSURL *url = [proxy respondsToSelector:@selector(bundleURL)] ? [proxy performSelector:@selector(bundleURL)] : nil;
    NSDictionary *info = url ? [NSDictionary dictionaryWithContentsOfURL:[url URLByAppendingPathComponent:@"Info.plist"]] : nil;
    NSArray *orientations = info[@"UISupportedInterfaceOrientations~iphone"] ?: info[@"UISupportedInterfaceOrientations"];
    if (![orientations isKindOfClass:NSArray.class] || orientations.count == 0) return YES;
    for (NSString *orientation in orientations) {
        if ([orientation isKindOfClass:NSString.class] && [orientation containsString:@"Landscape"]) return YES;
    }
    return NO;
}

- (void)reloadFromStore {
    NSInteger layout = [[self valueForKey:@"layoutMode" fallback:@(CSLayoutModeAuto)] integerValue];
    if (layout < 0 || layout > 2) layout = CSLayoutModeAuto;
    id storedScale = [self valueForKey:@"scale" fallback:nil];
    _scaleAuto = storedScale == nil;
    double scale = _scaleAuto ? kPreviewAutoScale : [storedScale doubleValue];
    if (!isfinite(scale) || scale <= 0) scale = 1.0;
    scale = MIN(MAX(scale, kCSMinScale), kCSMaxScale);

    _orientation.selectedSegmentIndex = layout;
    BOOL pad = [[self valueForKey:@"idiomMode" fallback:@(CSIdiomModePhone)] integerValue] == CSIdiomModePad;
    _interface.selectedSegmentIndex = pad ? 1 : 0;
    _preview.idiomMode = pad ? CSIdiomModePad : CSIdiomModePhone;
    _slider.value = scale;
    _preview.landscapeApp = CSBundleSupportsLandscape(self.scope);
    _preview.layoutMode = layout;
    _preview.scale = scale;
    [self updateLabels];
}

- (void)resetScale {
    // Back to Auto: no saved scale, so the car fits it to its own screen.
    if (self.isDefaults) {
        [CSPrefsStore.sharedStore setDefaultValue:nil forKey:@"scale"];
    } else {
        [CSPrefsStore.sharedStore setValue:nil key:@"scale" forApp:self.scope];
    }
    [UIView animateWithDuration:0.2 animations:^{ [self reloadFromStore]; [self layoutIfNeeded]; }];
}

- (void)updateLabels {
    _scaleValue.text = _scaleAuto ? @"Auto" : [NSString stringWithFormat:@"%.2f\u00d7", _preview.scale];
    _scaleReset.hidden = _scaleAuto;
    BOOL tall = _preview.layoutMode == CSLayoutModeVertical ||
                (_preview.layoutMode == CSLayoutModeAuto && !_preview.landscapeApp);
    NSString *shape = tall ? @"Tall 9:16" : @"Wide";
    if (_preview.layoutMode == CSLayoutModeAuto) shape = [@"Auto: " stringByAppendingString:shape];
    if (_preview.idiomMode == CSIdiomModePad) shape = [shape stringByAppendingString:@"  \u00b7  iPad"];
    NSString *scale = _scaleAuto ? @"scale fitted to your car"
                                 : [NSString stringWithFormat:@"%.2f\u00d7", _preview.scale];
    _summary.text = [NSString stringWithFormat:@"%@  \u00b7  %@", shape, scale];
}

#pragma mark Actions

- (void)orientationChanged:(UISegmentedControl *)control {
    CSLayoutMode mode = (CSLayoutMode)control.selectedSegmentIndex; // Auto, Wide, Tall
    _preview.layoutMode = mode;
    [self updateLabels];
    // Auto is the default: store nothing for it.
    [self storeValue:mode == CSLayoutModeAuto ? nil : @(mode) forKey:@"layoutMode"];
}

- (void)interfaceChanged:(UISegmentedControl *)control {
    BOOL pad = control.selectedSegmentIndex == 1;
    _preview.idiomMode = pad ? CSIdiomModePad : CSIdiomModePhone;
    [self updateLabels];
    // iPhone is the default: store nothing for it.
    [self storeValue:pad ? @(CSIdiomModePad) : nil forKey:@"idiomMode"];
}

- (void)sliderMoved:(UISlider *)slider {
    _scaleAuto = NO;
    _preview.scale = round(slider.value * 100.0) / 100.0;
    [self updateLabels];
    // VoiceOver adjustments and other programmatic changes have no touch-up.
    if (!slider.isTracking) [self saveScale];
}

- (void)sliderReleased:(UISlider *)slider {
    [self saveScale];
}

- (void)saveScale {
    double value = round(_slider.value * 100.0) / 100.0;
    double current = [[self valueForKey:@"scale" fallback:@(1.0)] doubleValue];
    // An app page that has no override yet still saves one when the user moves
    // the slider, even to the inherited value, so the choice sticks.
    BOOL hasOwnValue = self.isDefaults
        ? [CSPrefsStore.sharedStore defaultValueForKey:@"scale"] != nil
        : [CSPrefsStore.sharedStore value:@"scale" forApp:self.scope] != nil;
    if (hasOwnValue && fabs(current - value) < 0.0001) return;
    [self storeValue:@(value) forKey:@"scale"];
}

@end
