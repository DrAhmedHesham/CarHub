#import "CSListController.h"

@implementation CSListController {
    NSArray<PSSpecifier *> *_carhubSpecifiers;
    BOOL _carhubReentering;
}

- (NSArray<PSSpecifier *> *)buildSpecifiers {
    return @[];
}

- (NSArray<PSSpecifier *> *)specifiers {
    // Settings tears down PSListController's own specifier state when the pane
    // is backgrounded and rebuilds it on resume; its private cache is not
    // exported. Trust PS's state when it has any and re-apply ours when it does
    // not, so a page never comes back blank after a trip to the Home Screen.
    if (_carhubReentering) return _carhubSpecifiers ?: @[];

    _carhubReentering = YES;
    NSArray<PSSpecifier *> *stored = [super specifiers];
    _carhubReentering = NO;
    if (stored.count > 0) return stored;

    if (!_carhubSpecifiers) _carhubSpecifiers = [self buildSpecifiers];
    _carhubReentering = YES;
    [self setSpecifiers:_carhubSpecifiers];
    _carhubReentering = NO;
    return _carhubSpecifiers;
}

- (void)rebuildSpecifiers {
    _carhubSpecifiers = [self buildSpecifiers];
    _carhubReentering = YES;
    [self setSpecifiers:_carhubSpecifiers];
    _carhubReentering = NO;
}

- (PSSpecifier *)buttonNamed:(NSString *)name action:(SEL)action icon:(UIImage *)icon
                 destructive:(BOOL)destructive {
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:name
                                                           target:self
                                                              set:NULL
                                                              get:NULL
                                                           detail:Nil
                                                             cell:PSButtonCell
                                                             edit:Nil];
    specifier.buttonAction = action;
    if (icon) [specifier setProperty:icon forKey:@"iconImage"];
    if (destructive) [specifier setProperty:@YES forKey:@"carhubDestructive"];
    return specifier;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [super tableView:tableView cellForRowAtIndexPath:indexPath];
    // Buttons read as Settings rows in the label color, not as blue links.
    if ([cell isKindOfClass:PSTableCell.class] && ((PSTableCell *)cell).specifier.buttonAction != NULL) {
        BOOL destructive = [[((PSTableCell *)cell).specifier propertyForKey:@"carhubDestructive"] boolValue];
        cell.textLabel.textColor = destructive ? UIColor.systemRedColor : UIColor.labelColor;
    }
    return cell;
}

@end
