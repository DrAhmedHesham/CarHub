#import "CSRootListController.h"
#import "CSAppGridController.h"
#import "CSSubpages.h"
#import "CSSettingsCells.h"
#import "CSPrefsStore.h"
#import "CSPrefsUI.h"

// Home: a graphite banner with the live status, then one short list —
// Enable CarHub, Apps (opens the app grid), Video Delay, Help & Logs and
// Source Code. Everything about a single app lives on that app's own page.
@implementation CSRootListController {
    CSHeroHeader *_hero;
}

- (NSArray<PSSpecifier *> *)buildSpecifiers {
    NSMutableArray<PSSpecifier *> *specifiers = [NSMutableArray new];

    PSSpecifier *mainGroup = [PSSpecifier groupSpecifierWithName:nil];
    [mainGroup setProperty:@"Turning CarHub on or off takes effect after a respring. "
                           @"Everything else applies right away."
                    forKey:@"footerText"];
    [specifiers addObject:mainGroup];

    PSSpecifier *enabled = [PSSpecifier preferenceSpecifierNamed:@"Enable CarHub"
                                                         target:self
                                                            set:@selector(setEnabled:specifier:)
                                                            get:@selector(readEnabled:)
                                                         detail:Nil
                                                           cell:PSSwitchCell
                                                           edit:Nil];
    [enabled setProperty:CSSettingsIcon(@"power", UIColor.systemGreenColor) forKey:@"iconImage"];
    [specifiers addObject:enabled];

    [specifiers addObject:[PSSpecifier groupSpecifierWithName:nil]];
    PSSpecifier *apps = [PSSpecifier preferenceSpecifierNamed:@"Apps"
                                                      target:self
                                                         set:NULL
                                                         get:NULL
                                                      detail:CSAppGridController.class
                                                        cell:PSLinkCell
                                                        edit:Nil];
    [apps setProperty:CSAppsSummaryCell.class forKey:@"cellClass"];
    [apps setProperty:CSSettingsIcon(@"square.grid.2x2.fill", UIColor.systemBlueColor) forKey:@"iconImage"];
    [specifiers addObject:apps];

    PSSpecifier *delay = [PSSpecifier preferenceSpecifierNamed:@"Video Delay"
                                                       target:self
                                                          set:NULL
                                                          get:@selector(readDelaySummary:)
                                                       detail:CSCarDelayController.class
                                                         cell:PSLinkListCell
                                                         edit:Nil];
    [delay setProperty:CSSettingsIcon(@"waveform", UIColor.systemPurpleColor) forKey:@"iconImage"];
    [specifiers addObject:delay];

    PSSpecifier *aboutGroup = [PSSpecifier groupSpecifierWithName:nil];
    [aboutGroup setProperty:[NSString stringWithFormat:@"CarHub %@ by Ahmed Hesham\nBased on CarSurf by pavunato",
                                                       CSCarHubVersion()]
                     forKey:@"footerText"];
    [aboutGroup setProperty:@(NSTextAlignmentCenter) forKey:@"footerAlignment"];
    [specifiers addObject:aboutGroup];

    PSSpecifier *help = [PSSpecifier preferenceSpecifierNamed:@"Help & Logs"
                                                      target:self
                                                         set:NULL
                                                         get:NULL
                                                      detail:CSHelpController.class
                                                        cell:PSLinkCell
                                                        edit:Nil];
    [help setProperty:CSSettingsIcon(@"lifepreserver.fill", UIColor.systemGrayColor) forKey:@"iconImage"];
    [specifiers addObject:help];
    [specifiers addObject:[self buttonNamed:@"Source Code" action:@selector(openSourceCode)
                                       icon:CSSettingsIcon(@"chevron.left.forwardslash.chevron.right",
                                                           [UIColor colorWithWhite:0.25 alpha:1.0])
                                destructive:NO]];
    return specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    NSBundle *bundle = [NSBundle bundleForClass:[self class]];
    UIImage *logo = [UIImage imageNamed:@"logo" inBundle:bundle compatibleWithTraitCollection:nil];
    _hero = [[CSHeroHeader alloc] initWithIcon:logo title:@"CarHub" tagline:@"Every app, on CarPlay."];
    self.table.tableHeaderView = _hero;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self updateStatus];
    // The Apps row and Video Delay value change on the pages behind them.
    [self.table reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CSSizeTableHeader(self.table);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    // Crash-loop protection turned CarHub off: say so once, and offer the way back.
    NSString *note = [NSString stringWithContentsOfFile:CSSafeModeNotePath encoding:NSUTF8StringEncoding error:nil];
    if (note.length == 0 || self.presentedViewController) return;
    [NSFileManager.defaultManager removeItemAtPath:CSSafeModeNotePath error:nil];
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:@"CarHub Turned Itself Off"
                         message:[note stringByAppendingString:@" CarHub was switched off to keep your iPhone "
                                                               @"stable. If you just changed or removed another "
                                                               @"tweak, it is safe to turn it back on."]
                  preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Keep Off" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Turn Back On" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        [self setEnabled:@YES specifier:nil];
        [self.table reloadData];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (BOOL)isEffectivelyOn {
    return [[CSPrefsStore.sharedStore globalValueForKey:@"enabled"] boolValue] &&
           ![NSFileManager.defaultManager fileExistsAtPath:CSKillSwitchPath];
}

- (void)updateStatus {
    [_hero setOn:[self isEffectivelyOn] appCount:CSPrefsStore.sharedStore.enabledAppCount];
}

#pragma mark - Values

- (id)readEnabled:(PSSpecifier *)specifier {
    return @([self isEffectivelyOn]);
}

- (void)setEnabled:(id)value specifier:(PSSpecifier *)specifier {
    BOOL on = [value boolValue];
    // Turning CarHub on also clears a kill switch left by crash-loop protection
    // (or touched by hand), which would otherwise keep it off regardless.
    if (on) [NSFileManager.defaultManager removeItemAtPath:CSKillSwitchPath error:nil];
    [CSPrefsStore.sharedStore setGlobalValue:@(on) forKey:@"enabled"];
    [self updateStatus];
    // SpringBoard only installs CarHub's hooks at launch, so this needs a respring.
    dispatch_async(dispatch_get_main_queue(), ^{
        CSPromptRespring(self, on ? @"CarHub Is On" : @"CarHub Is Off", @"Respring now to apply this change.");
    });
}

- (id)readDelaySummary:(PSSpecifier *)specifier {
    return CSDelayText([[CSPrefsStore.sharedStore defaultValueForKey:@"videoDelay"] doubleValue]);
}

- (void)openSourceCode {
    NSURL *url = [NSURL URLWithString:@"https://github.com/DrAhmedHesham/CarHub"];
    [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
}

@end
