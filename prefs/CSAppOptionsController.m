#import "CSAppOptionsController.h"
#import "CSPrefsStore.h"
#import "CSConfig.h"
#import "CSCarPreview.h"
#import "CSSettingsCells.h"
#import "CSPrefsUI.h"

// One app's page: its icon and status, the live car preview with Orientation,
// Interface and Scale, a Video section (Fill Screen and the app's own Video
// Delay), Presets and Reset, and Remove from CarPlay. Every change applies to
// the car right away.
@implementation CSAppOptionsController {
    CSHeaderView *_header;
}

- (NSString *)bundleIdentifier {
    id value = [self.specifier propertyForKey:@"carsurfBundle"];
    return [value isKindOfClass:NSString.class] ? value : @"";
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.specifier.name ?: @"App";
    _header = [[CSHeaderView alloc] initWithIcon:CSAppIconImage(self.bundleIdentifier, 64.0)
                                        iconSide:64.0
                                           title:self.specifier.name ?: @"App"
                                        subtitle:nil];
    self.table.tableHeaderView = _header;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    BOOL on = [CSPrefsStore.sharedStore isAppEnabled:self.bundleIdentifier];
    _header.subtitleLabel.text = on ? @"● On your car" : @"Not on your car";
    _header.subtitleLabel.textColor = on ? UIColor.systemGreenColor : UIColor.secondaryLabelColor;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CSSizeTableHeader(self.table);
}

- (NSArray<PSSpecifier *> *)buildSpecifiers {
    NSMutableArray<PSSpecifier *> *result = [NSMutableArray new];

    PSSpecifier *display = [PSSpecifier groupSpecifierWithName:@"Car Display"];
    [display setProperty:@"Auto picks Wide for apps that rotate and Tall for apps that only work "
                         @"upright, and draws the app 1:1 like a stock CarPlay app. A scale below 1x fits "
                         @"more on screen, but some video players stop playing there. iPad gives apps that "
                         @"support it their iPad layout; it applies the next time the app opens."
                  forKey:@"footerText"];
    [result addObject:display];
    PSSpecifier *preview = [PSSpecifier preferenceSpecifierNamed:@"Car Display"
                                                         target:self
                                                            set:NULL
                                                            get:NULL
                                                         detail:Nil
                                                           cell:PSSegmentCell
                                                           edit:Nil];
    [preview setProperty:CSCarPreviewCell.class forKey:@"cellClass"];
    [preview setProperty:@(CSCarPreviewCellHeight) forKey:@"height"];
    [preview setProperty:self.bundleIdentifier forKey:CSPreviewScopeKey];
    [result addObject:preview];

    PSSpecifier *video = [PSSpecifier groupSpecifierWithName:@"Video"];
    [video setProperty:@"Fill Screen zooms video to cover the whole car display, trimming the top "
                       @"and bottom instead of black bars. If the picture runs ahead of the sound, "
                       @"raise Video Delay until they match."
                forKey:@"footerText"];
    [result addObject:video];
    PSSpecifier *fill = [PSSpecifier preferenceSpecifierNamed:@"Fill Screen with Video"
                                                      target:self
                                                         set:@selector(setVideoFill:specifier:)
                                                         get:@selector(readVideoFill:)
                                                      detail:Nil
                                                        cell:PSSwitchCell
                                                        edit:Nil];
    [fill setProperty:CSSettingsIcon(@"arrow.up.left.and.arrow.down.right", UIColor.systemIndigoColor)
               forKey:@"iconImage"];
    [result addObject:fill];
    PSSpecifier *delay = [PSSpecifier preferenceSpecifierNamed:@"Video Delay"
                                                        target:self
                                                           set:NULL
                                                           get:NULL
                                                        detail:Nil
                                                          cell:PSSegmentCell
                                                          edit:Nil];
    [delay setProperty:CSDelayCell.class forKey:@"cellClass"];
    [delay setProperty:self.bundleIdentifier forKey:@"carhubScope"];
    [delay setProperty:@(96.0) forKey:@"height"];
    [result addObject:delay];

    [result addObject:[PSSpecifier groupSpecifierWithName:nil]];
    [result addObject:[self buttonNamed:@"Presets" action:@selector(showPresets)
                                   icon:CSSettingsIcon(@"wand.and.stars", UIColor.systemPinkColor)
                            destructive:NO]];
    [result addObject:[self buttonNamed:@"Reset All Display Settings" action:@selector(confirmReset)
                                   icon:CSSettingsIcon(@"arrow.uturn.backward", UIColor.systemGrayColor)
                            destructive:NO]];

    PSSpecifier *removeGroup = [PSSpecifier groupSpecifierWithName:nil];
    [removeGroup setProperty:@"The app itself is never modified." forKey:@"footerText"];
    [result addObject:removeGroup];
    [result addObject:[self buttonNamed:@"Remove from CarPlay" action:@selector(removeFromCarPlay)
                                   icon:CSSettingsIcon(@"minus.circle.fill", UIColor.systemRedColor)
                            destructive:YES]];
    return result;
}

#pragma mark - Values

- (id)readVideoFill:(PSSpecifier *)specifier {
    return @([[CSPrefsStore.sharedStore value:@"videoFill" forApp:self.bundleIdentifier] boolValue]);
}

- (void)setVideoFill:(id)value specifier:(PSSpecifier *)specifier {
    [CSPrefsStore.sharedStore setValue:[value boolValue] ? @YES : nil key:@"videoFill"
                                forApp:self.bundleIdentifier];
}

#pragma mark - Actions

- (void)showPresets {
    CSPresentDisplayPresets(self, self.bundleIdentifier, nil, ^{ [self.table reloadData]; });
}

- (void)confirmReset {
    UIAlertController *sheet = [UIAlertController
        alertControllerWithTitle:nil
                         message:@"Orientation and scale go back to Auto, the interface to iPhone, and Fill Screen and Video Delay turn off."
                  preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Reset All Display Settings"
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *action) {
        [CSPrefsStore.sharedStore resetDisplayOverridesForApp:self.bundleIdentifier];
        [self.table reloadData];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect =
        CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)removeFromCarPlay {
    [CSPrefsStore.sharedStore setApp:self.bundleIdentifier enabled:NO];
    [self.navigationController popViewControllerAnimated:YES];
}

@end
