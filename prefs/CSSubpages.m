#import "CSSubpages.h"
#import "CSPrefsStore.h"
#import "CSPrefsUI.h"
#import "CSSettingsCells.h"
#import "CSConfigLocation.h"

NSString *CSCarHubVersion(void) {
    NSString *version = [[NSBundle bundleForClass:CSHelpController.class]
        objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return version.length > 0 ? version : @"1.0.0";
}

#pragma mark - Help & Logs

@implementation CSHelpController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Help & Logs";
}

- (NSArray<PSSpecifier *> *)buildSpecifiers {
    NSMutableArray<PSSpecifier *> *specifiers = [NSMutableArray new];

    PSSpecifier *logs = [PSSpecifier groupSpecifierWithName:@"Logs"];
    [logs setProperty:@"Something not working? Turn on Verbose Logging, try it again, then "
                      @"Share Logs to send one file with everything needed to look into it. "
                      @"Leave logging off for everyday use."
               forKey:@"footerText"];
    [specifiers addObject:logs];

    PSSpecifier *verbose = [PSSpecifier preferenceSpecifierNamed:@"Verbose Logging"
                                                         target:self
                                                            set:@selector(setVerbose:specifier:)
                                                            get:@selector(readVerbose:)
                                                         detail:Nil
                                                           cell:PSSwitchCell
                                                           edit:Nil];
    [verbose setProperty:CSSettingsIcon(@"ladybug.fill", UIColor.systemGrayColor) forKey:@"iconImage"];
    [specifiers addObject:verbose];
    [specifiers addObject:[self buttonNamed:@"Share Logs" action:@selector(shareLogs)
                                       icon:CSSettingsIcon(@"square.and.arrow.up", UIColor.systemBlueColor)
                                destructive:NO]];

    PSSpecifier *system = [PSSpecifier groupSpecifierWithName:nil];
    [system setProperty:@"Restarts the Home Screen and CarPlay. Rarely needed: CarHub applies "
                        @"changes live, except turning it on or off."
                 forKey:@"footerText"];
    [specifiers addObject:system];
    [specifiers addObject:[self buttonNamed:@"Respring" action:@selector(confirmRespring)
                                       icon:CSSettingsIcon(@"arrow.clockwise", UIColor.systemOrangeColor)
                                destructive:NO]];
    return specifiers;
}

- (id)readVerbose:(PSSpecifier *)specifier {
    return [CSPrefsStore.sharedStore globalValueForKey:@"verboseLogging"] ?: @NO;
}

- (void)setVerbose:(id)value specifier:(PSSpecifier *)specifier {
    [CSPrefsStore.sharedStore setGlobalValue:[value boolValue] ? @YES : nil forKey:@"verboseLogging"];
}

- (void)confirmRespring {
    CSPromptRespring(self, @"Respring?", @"Your Home Screen will restart.");
}

static void CSAppendLog(NSMutableString *out, NSString *title, NSString *path, NSUInteger limit) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!handle) return;
    unsigned long long size = [handle seekToEndOfFile];
    [handle seekToFileOffset:size > limit ? size - limit : 0];
    NSData *data = [handle readDataToEndOfFile];
    [handle closeFile];
    NSString *text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (text.length == 0) return;
    [out appendFormat:@"\n===== %@ (%@) =====\n%@\n", title, path, text];
}

- (void)shareLogs {
    NSMutableString *report = [NSMutableString new];
    NSOperatingSystemVersion os = NSProcessInfo.processInfo.operatingSystemVersion;
    NSString *model = UIDevice.currentDevice.model;
    [report appendFormat:@"CarHub %@\niOS %ld.%ld.%ld (%@)\nGenerated %@\n",
                         CSCarHubVersion(), (long)os.majorVersion, (long)os.minorVersion,
                         (long)os.patchVersion, model, [NSDate date]];

    // Settings, so a report shows exactly what was configured.
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:CSPreferencesPath()];
    [report appendFormat:@"\n===== Settings =====\n%@\n", prefs ?: @"(none)"];

    NSString *shared = @"/var/mobile/Library/Logs/carsurf.log";
    CSAppendLog(report, @"Previous log", [shared stringByAppendingString:@".1"], 512 * 1024);
    CSAppendLog(report, @"Log", shared, 1024 * 1024);
    CSAppendLog(report, @"Log (tmp)", @"/var/tmp/carsurf.log", 256 * 1024);

    // Sandboxed apps log into their own containers.
    NSString *containers = @"/var/mobile/Containers/Data/Application";
    for (NSString *uuid in [NSFileManager.defaultManager contentsOfDirectoryAtPath:containers error:nil]) {
        NSString *path = [[containers stringByAppendingPathComponent:uuid]
                          stringByAppendingPathComponent:@"tmp/carsurf.log"];
        if ([NSFileManager.defaultManager fileExistsAtPath:path]) {
            CSAppendLog(report, @"App log", path, 128 * 1024);
        }
    }

    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.dateFormat = @"yyyy-MM-dd-HHmm";
    NSString *name = [NSString stringWithFormat:@"CarHub-Logs-%@.txt", [formatter stringFromDate:[NSDate date]]];
    NSURL *file = [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
    NSError *error = nil;
    if (![report writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:&error]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Couldn't Create Logs"
                                                                       message:error.localizedDescription
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[ file ]
                                                                        applicationActivities:nil];
    UIPopoverPresentationController *popover = share.popoverPresentationController;
    if (popover) {
        popover.sourceView = self.view;
        popover.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    }
    [self presentViewController:share animated:YES completion:nil];
}


@end

#pragma mark - Video Delay (car-wide)

@implementation CSCarDelayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Video Delay";
}

- (NSArray<PSSpecifier *> *)buildSpecifiers {
    PSSpecifier *group = [PSSpecifier groupSpecifierWithName:nil];
    [group setProperty:@"Some cars play sound later than the picture. Play a video with someone "
                       @"talking and raise this until their lips match the sound. It's a property "
                       @"of the car, so this one setting covers every app; an app that is still off "
                       @"can have its own value on its page. Works with YouTube and most video players."
                forKey:@"footerText"];
    PSSpecifier *delay = [PSSpecifier preferenceSpecifierNamed:@"Video Delay"
                                                        target:self
                                                           set:NULL
                                                           get:NULL
                                                        detail:Nil
                                                          cell:PSSegmentCell
                                                          edit:Nil];
    [delay setProperty:CSDelayCell.class forKey:@"cellClass"];
    [delay setProperty:@"defaults" forKey:@"carhubScope"];
    [delay setProperty:@(96.0) forKey:@"height"];
    return @[ group, delay ];
}

@end
