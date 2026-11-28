#import "CSSubpages.h"
#import "CSPrefsStore.h"
#import "CSPrefsUI.h"
#import "CSSettingsCells.h"
#import "CSConfigLocation.h"
#import <MessageUI/MessageUI.h>

/// Where users can send their logs for help.
static NSString *const kSupportEmail = @"carhub@drahmed.me";

NSString *CSCarHubVersion(void) {
    NSString *version = [[NSBundle bundleForClass:CSHelpController.class]
        objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return version.length > 0 ? version : @"1.0.0";
}

#pragma mark - Help & Logs

@interface CSHelpController () <MFMailComposeViewControllerDelegate>
@end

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

/// One line per recent crash: app, time, crash type and reason. Reading the
/// full reports is not needed to see which app died and why.
static void CSAppendCrashSummaries(NSMutableString *out) {
    NSString *directory = @"/var/mobile/Library/Logs/CrashReporter";
    NSFileManager *files = NSFileManager.defaultManager;
    NSArray<NSString *> *names = [files contentsOfDirectoryAtPath:directory error:nil];
    if (!names) {
        [out appendString:@"\n===== Crashes =====\n(crash reports not readable)\n"];
        return;
    }
    NSDate *cutoff = [NSDate dateWithTimeIntervalSinceNow:-2 * 24 * 3600];
    NSMutableArray<NSDictionary *> *recent = [NSMutableArray new];
    for (NSString *name in names) {
        if (![name hasSuffix:@".ips"] || [name containsString:@"resource"] || [name hasPrefix:@"JetsamEvent"] ||
            [name hasPrefix:@"WiFi"] || [name hasPrefix:@"xp_"]) continue;
        NSString *path = [directory stringByAppendingPathComponent:name];
        NSDate *modified = [files attributesOfItemAtPath:path error:nil].fileModificationDate;
        if (modified && [modified compare:cutoff] == NSOrderedDescending) {
            [recent addObject:@{ @"path" : path, @"date" : modified }];
        }
    }
    [recent sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [b[@"date"] compare:a[@"date"]];
    }];
    [out appendFormat:@"\n===== Crashes (last 2 days, %lu) =====\n", (unsigned long)recent.count];
    for (NSDictionary *entry in [recent subarrayWithRange:NSMakeRange(0, MIN(recent.count, 15))]) {
        NSString *text = [NSString stringWithContentsOfFile:entry[@"path"] encoding:NSUTF8StringEncoding error:nil];
        NSRange newline = [text rangeOfString:@"\n"];
        if (!text || newline.location == NSNotFound) {
            [out appendFormat:@"%@ (unreadable)\n", [entry[@"path"] lastPathComponent]];
            continue;
        }
        NSData *body = [[text substringFromIndex:newline.location + 1] dataUsingEncoding:NSUTF8StringEncoding];
        NSDictionary *report = [NSJSONSerialization JSONObjectWithData:body options:0 error:nil];
        NSDictionary *exception = report[@"exception"];
        NSDictionary *termination = report[@"termination"];
        NSString *reason = termination[@"indicator"] ?: [termination[@"details"] firstObject] ?: @"";
        id asi = report[@"asi"];
        [out appendFormat:@"%@  %@  %@ %@  %@%@\n", [entry[@"path"] lastPathComponent], entry[@"date"],
                          exception[@"type"] ?: @"", exception[@"signal"] ?: @"", reason,
                          asi ? [NSString stringWithFormat:@"  %@", asi] : @""];
    }
}

/// Builds the report file; nil (after telling the user) if it can't be written.
- (NSURL *)writeLogReport {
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

    CSAppendCrashSummaries(report);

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
        return nil;
    }
    return file;
}

- (void)shareLogs {
    UIAlertController *sheet = [UIAlertController
        alertControllerWithTitle:@"Share Logs"
                         message:@"Sends one file with CarHub's settings and logs. It contains no messages, "
                                 @"photos or passwords."
                  preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Email to CarHub Support" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) { [self emailLogs]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Share\u2026" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) { [self presentShareSheet]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.view;
    sheet.popoverPresentationController.sourceRect =
        CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)emailLogs {
    if (![MFMailComposeViewController canSendMail]) {
        UIAlertController *alert = [UIAlertController
            alertControllerWithTitle:@"Mail Isn't Set Up"
                             message:[NSString stringWithFormat:@"Add an account in the Mail app, or choose Share and "
                                                                @"send the file to %@ another way.", kSupportEmail]
                      preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"Share\u2026" style:UIAlertActionStyleDefault
                                                handler:^(UIAlertAction *action) { [self presentShareSheet]; }]];
        [alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    NSURL *file = [self writeLogReport];
    NSData *data = file ? [NSData dataWithContentsOfURL:file] : nil;
    if (!data) return;

    NSOperatingSystemVersion os = NSProcessInfo.processInfo.operatingSystemVersion;
    MFMailComposeViewController *mail = [MFMailComposeViewController new];
    mail.mailComposeDelegate = self;
    [mail setToRecipients:@[ kSupportEmail ]];
    [mail setSubject:[NSString stringWithFormat:@"CarHub %@ logs (iOS %ld.%ld.%ld)", CSCarHubVersion(),
                                                (long)os.majorVersion, (long)os.minorVersion, (long)os.patchVersion]];
    [mail setMessageBody:@"What happened, and what were you doing when it did?\n\n" isHTML:NO];
    [mail addAttachmentData:data mimeType:@"text/plain" fileName:file.lastPathComponent];
    [self presentViewController:mail animated:YES completion:nil];
}

- (void)mailComposeController:(MFMailComposeViewController *)controller
          didFinishWithResult:(MFMailComposeResult)result
                        error:(NSError *)error {
    [controller dismissViewControllerAnimated:YES completion:nil];
}

- (void)presentShareSheet {
    NSURL *file = [self writeLogReport];
    if (!file) return;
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


