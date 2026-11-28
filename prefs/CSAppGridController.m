#import "CSAppGridController.h"
#import "CSAppOptionsController.h"
#import "CSPrefsStore.h"
#import "CSPrefsUI.h"
#import "CSPrivate.h"
#import "CSAppFilter.h"
#import "CSConfig.h"

static NSString *const kSectionOn = @"on";
static NSString *const kSectionAll = @"all";
static const CGFloat kIconSide = 56;

#pragma mark - Cell

/// One app: its icon (ringed in green with a check badge when it is on the
/// car, dimmed when not) and its name.
@interface CSAppGridCell : UICollectionViewCell
@property (nonatomic, copy) NSString *bundleIdentifier;
- (void)configureWithName:(NSString *)name on:(BOOL)on;
@end

@implementation CSAppGridCell {
    UIImageView *_icon;
    UIView *_ring;
    UIImageView *_badge;
    UILabel *_name;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _ring = [[UIView alloc] init];
    _ring.layer.cornerRadius = (kIconSide + 8) * 0.25;
    _ring.layer.cornerCurve = kCACornerCurveContinuous;
    _ring.layer.borderWidth = 2.5;
    _ring.layer.borderColor = UIColor.systemGreenColor.CGColor;

    _icon = [[UIImageView alloc] init];
    _icon.layer.cornerRadius = kIconSide * 0.225;
    _icon.layer.cornerCurve = kCACornerCurveContinuous;
    _icon.clipsToBounds = YES;
    _icon.backgroundColor = UIColor.tertiarySystemFillColor;

    UIImageSymbolConfiguration *badgeConfig =
        [UIImageSymbolConfiguration configurationWithPointSize:18 weight:UIImageSymbolWeightBold];
    badgeConfig = [badgeConfig configurationByApplyingConfiguration:
        [UIImageSymbolConfiguration configurationWithPaletteColors:@[ UIColor.whiteColor, UIColor.systemGreenColor ]]];
    _badge = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"checkmark.circle.fill"
                                                        withConfiguration:badgeConfig]];
    _badge.layer.shadowColor = UIColor.blackColor.CGColor;
    _badge.layer.shadowOpacity = 0.25f;
    _badge.layer.shadowRadius = 2;
    _badge.layer.shadowOffset = CGSizeMake(0, 1);

    _name = [[UILabel alloc] init];
    _name.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    _name.textAlignment = NSTextAlignmentCenter;
    _name.lineBreakMode = NSLineBreakByTruncatingTail;

    for (UIView *view in @[ _ring, _icon, _badge, _name ]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.contentView addSubview:view];
    }
    [NSLayoutConstraint activateConstraints:@[
        [_icon.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:6],
        [_icon.centerXAnchor constraintEqualToAnchor:self.contentView.centerXAnchor],
        [_icon.widthAnchor constraintEqualToConstant:kIconSide],
        [_icon.heightAnchor constraintEqualToConstant:kIconSide],
        [_ring.centerXAnchor constraintEqualToAnchor:_icon.centerXAnchor],
        [_ring.centerYAnchor constraintEqualToAnchor:_icon.centerYAnchor],
        [_ring.widthAnchor constraintEqualToConstant:kIconSide + 8],
        [_ring.heightAnchor constraintEqualToConstant:kIconSide + 8],
        [_badge.centerXAnchor constraintEqualToAnchor:_icon.trailingAnchor constant:-2],
        [_badge.centerYAnchor constraintEqualToAnchor:_icon.topAnchor constant:2],
        [_name.topAnchor constraintEqualToAnchor:_ring.bottomAnchor constant:5],
        [_name.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:2],
        [_name.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-2],
    ]];
    self.isAccessibilityElement = YES;
    self.accessibilityTraits = UIAccessibilityTraitButton;
    self.accessibilityHint = @"Adds or removes it from your car. Hold for more options.";
    return self;
}

- (void)configureWithName:(NSString *)name on:(BOOL)on {
    _name.text = name;
    _name.textColor = on ? UIColor.labelColor : UIColor.secondaryLabelColor;
    _ring.hidden = !on;
    _badge.hidden = !on;
    _icon.alpha = on ? 1.0 : 0.55;
    self.accessibilityLabel = name;
    self.accessibilityValue = on ? @"On your car" : @"Off";

    NSString *bundleID = self.bundleIdentifier;
    __weak CSAppGridCell *weakSelf = self;
    _icon.image = CSCachedAppIcon(bundleID, kIconSide, ^(UIImage *icon) {
        CSAppGridCell *cell = weakSelf;
        if ([cell.bundleIdentifier isEqualToString:bundleID]) cell->_icon.image = icon;
    });
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15 animations:^{
        self.contentView.transform = highlighted ? CGAffineTransformMakeScale(0.92, 0.92)
                                                 : CGAffineTransformIdentity;
    }];
}

@end

#pragma mark - Section header

@interface CSGridHeader : UICollectionReusableView
@property (nonatomic, readonly) UILabel *label;
@end

@implementation CSGridHeader

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;
    _label = [[UILabel alloc] init];
    _label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];
    _label.textColor = UIColor.secondaryLabelColor;
    _label.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:_label];
    [NSLayoutConstraint activateConstraints:@[
        [_label.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:4],
        [_label.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [_label.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
        [_label.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-6],
    ]];
    return self;
}

@end

#pragma mark - Video apps

/// Video players get a one-tap setup offer when turned on: their App Store
/// category is Photo & Video or Entertainment, or they are a known player.
static BOOL CSIsVideoApp(LSApplicationProxy *proxy) {
    static NSSet *known;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        known = [NSSet setWithArray:@[
            @"com.google.ios.youtube", @"com.netflix.Netflix", @"com.apple.tv", @"tv.twitch",
            @"com.amazon.aiv.AIVApp", @"com.disney.disneyplus", @"org.videolan.vlc-ios",
            @"com.firecore.infuse", @"com.plexapp.plex", @"com.hbo.hbonow", @"com.wbd.stream",
            @"net.mbc.shahid", @"com.osn.osnplus", @"com.vimeo", @"com.google.ios.youtubekids",
        ]];
    });
    if ([known containsObject:proxy.applicationIdentifier]) return YES;
    if ([proxy respondsToSelector:@selector(genreID)]) {
        NSInteger genre = [[proxy performSelector:@selector(genreID)] integerValue];
        if (genre == 6008 || genre == 6016) return YES; // Photo & Video, Entertainment
    }
    return NO;
}

#pragma mark - Controller

@interface CSAppGridController () <UICollectionViewDelegate, UISearchResultsUpdating>
@end

@implementation CSAppGridController {
    UICollectionView *_collection;
    UICollectionViewDiffableDataSource<NSString *, NSString *> *_source;
    NSArray<NSString *> *_order;                       // every app, sorted by name
    NSDictionary<NSString *, NSString *> *_names;      // bundle id -> name
    NSSet<NSString *> *_videoApps;
    UISearchController *_search;
    NSString *_query;
    UIActivityIndicatorView *_spinner;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Apps";
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    NSCollectionLayoutSize *itemSize =
        [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:0.25]
                                       heightDimension:[NSCollectionLayoutDimension absoluteDimension:96]];
    NSCollectionLayoutItem *item = [NSCollectionLayoutItem itemWithLayoutSize:itemSize];
    NSCollectionLayoutSize *groupSize =
        [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1]
                                       heightDimension:[NSCollectionLayoutDimension absoluteDimension:96]];
    NSCollectionLayoutGroup *group = [NSCollectionLayoutGroup horizontalGroupWithLayoutSize:groupSize
                                                                                subitems:@[ item ]];
    NSCollectionLayoutSection *section = [NSCollectionLayoutSection sectionWithGroup:group];
    section.contentInsets = NSDirectionalEdgeInsetsMake(0, 16, 14, 16);
    NSCollectionLayoutSize *headerSize =
        [NSCollectionLayoutSize sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1]
                                       heightDimension:[NSCollectionLayoutDimension estimatedDimension:34]];
    section.boundarySupplementaryItems = @[ [NSCollectionLayoutBoundarySupplementaryItem
        boundarySupplementaryItemWithLayoutSize:headerSize
                                    elementKind:UICollectionElementKindSectionHeader
                                      alignment:NSRectAlignmentTop] ];
    UICollectionViewCompositionalLayout *layout =
        [[UICollectionViewCompositionalLayout alloc] initWithSection:section];

    _collection = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    _collection.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _collection.backgroundColor = UIColor.systemGroupedBackgroundColor;
    _collection.delegate = self;
    _collection.alwaysBounceVertical = YES;
    _collection.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:_collection];

    __weak CSAppGridController *weakSelf = self;
    UICollectionViewCellRegistration *cells =
        [UICollectionViewCellRegistration registrationWithCellClass:CSAppGridCell.class
                                               configurationHandler:^(CSAppGridCell *cell, NSIndexPath *indexPath,
                                                                      NSString *bundleID) {
        CSAppGridController *controller = weakSelf;
        cell.bundleIdentifier = bundleID;
        [cell configureWithName:controller->_names[bundleID] ?: bundleID
                             on:[CSPrefsStore.sharedStore isAppEnabled:bundleID]];
    }];
    UICollectionViewSupplementaryRegistration *headers =
        [UICollectionViewSupplementaryRegistration registrationWithSupplementaryClass:CSGridHeader.class
                                                                          elementKind:UICollectionElementKindSectionHeader
                                                                 configurationHandler:^(CSGridHeader *header,
                                                                                        NSString *kind,
                                                                                        NSIndexPath *indexPath) {
        CSAppGridController *controller = weakSelf;
        NSString *section = [controller->_source.snapshot.sectionIdentifiers objectAtIndex:indexPath.section];
        NSUInteger count = [controller->_source.snapshot numberOfItemsInSection:section];
        if ([section isEqualToString:kSectionOn]) {
            header.label.text = [NSString stringWithFormat:@"ON YOUR CAR · %lu", (unsigned long)count];
        } else {
            header.label.text = controller->_query.length ? @"RESULTS" : @"ALL APPS";
        }
    }];
    _source = [[UICollectionViewDiffableDataSource alloc]
        initWithCollectionView:_collection
                  cellProvider:^UICollectionViewCell *(UICollectionView *view, NSIndexPath *indexPath, NSString *bundleID) {
        return [view dequeueConfiguredReusableCellWithRegistration:cells forIndexPath:indexPath item:bundleID];
    }];
    _source.supplementaryViewProvider = ^UICollectionReusableView *(UICollectionView *view, NSString *kind,
                                                                    NSIndexPath *indexPath) {
        return [view dequeueConfiguredReusableSupplementaryViewWithRegistration:headers forIndexPath:indexPath];
    };

    _search = [[UISearchController alloc] initWithSearchResultsController:nil];
    _search.searchResultsUpdater = self;
    _search.obscuresBackgroundDuringPresentation = NO;
    _search.searchBar.placeholder = @"Search Apps";
    self.navigationItem.searchController = _search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_spinner];
    [NSLayoutConstraint activateConstraints:@[
        [_spinner.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_spinner.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
    ]];
    [_spinner startAnimating];
    [self loadApps];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    // An app may have been removed on its own page.
    if (_order) [self applySnapshotAnimated:NO reconfigureAll:YES];
}

#pragma mark Data

/// Reading every installed app from LaunchServices takes a moment, so it runs
/// in the background and the grid fills in when it is done.
- (void)loadApps {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        Class workspaceClass = NSClassFromString(@"LSApplicationWorkspace");
        id workspace = [workspaceClass performSelector:@selector(defaultWorkspace)];
        NSArray<LSApplicationProxy *> *all = [workspace performSelector:@selector(allApplications)];
        NSMutableArray<LSApplicationProxy *> *visible = [NSMutableArray new];
        for (LSApplicationProxy *proxy in all) {
            NSString *type = proxy.applicationType;
            if (![type isEqualToString:@"User"] && ![type isEqualToString:@"System"]) continue;
#if CARSURF_HIDE_SYSTEM_APPS
            if ([type isEqualToString:@"System"]) continue;
#endif
            if (!CSAppIsUserVisible(proxy, NULL)) continue;
            [visible addObject:proxy];
        }
        [visible sortUsingComparator:^NSComparisonResult(LSApplicationProxy *a, LSApplicationProxy *b) {
            return [a.localizedName ?: @"" localizedCaseInsensitiveCompare:b.localizedName ?: @""];
        }];
        NSMutableArray<NSString *> *order = [NSMutableArray new];
        NSMutableDictionary<NSString *, NSString *> *names = [NSMutableDictionary new];
        NSMutableSet<NSString *> *video = [NSMutableSet new];
        for (LSApplicationProxy *proxy in visible) {
            NSString *bundleID = proxy.applicationIdentifier;
            if (bundleID.length == 0 || names[bundleID]) continue;
            [order addObject:bundleID];
            names[bundleID] = proxy.localizedName ?: bundleID;
            if (CSIsVideoApp(proxy)) [video addObject:bundleID];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            self->_order = order;
            self->_names = names;
            self->_videoApps = video;
            [self->_spinner stopAnimating];
            [self applySnapshotAnimated:NO reconfigureAll:NO];
        });
    });
}

- (void)applySnapshotAnimated:(BOOL)animated reconfigureAll:(BOOL)reconfigure {
    NSMutableArray<NSString *> *on = [NSMutableArray new];
    NSMutableArray<NSString *> *rest = [NSMutableArray new];
    for (NSString *bundleID in _order) {
        if (_query.length && ![_names[bundleID] localizedCaseInsensitiveContainsString:_query]) continue;
        if ([CSPrefsStore.sharedStore isAppEnabled:bundleID]) [on addObject:bundleID];
        else [rest addObject:bundleID];
    }
    NSDiffableDataSourceSnapshot<NSString *, NSString *> *snapshot = [NSDiffableDataSourceSnapshot new];
    if (on.count) {
        [snapshot appendSectionsWithIdentifiers:@[ kSectionOn ]];
        [snapshot appendItemsWithIdentifiers:on intoSectionWithIdentifier:kSectionOn];
    }
    if (rest.count) {
        [snapshot appendSectionsWithIdentifiers:@[ kSectionAll ]];
        [snapshot appendItemsWithIdentifiers:rest intoSectionWithIdentifier:kSectionAll];
    }
    if (reconfigure) [snapshot reconfigureItemsWithIdentifiers:snapshot.itemIdentifiers];
    // Headers carry counts; reload them with the sections.
    [snapshot reloadSectionsWithIdentifiers:snapshot.sectionIdentifiers];
    [_source applySnapshot:snapshot animatingDifferences:animated];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *query = [searchController.searchBar.text
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    query = query.length ? query : nil;
    if (query == _query || [query isEqualToString:_query]) return;
    _query = query;
    if (_order) [self applySnapshotAnimated:YES reconfigureAll:NO];
}

#pragma mark Actions

- (void)setApp:(NSString *)bundleID on:(BOOL)on {
    [CSPrefsStore.sharedStore setApp:bundleID enabled:on];
    [[UIImpactFeedbackGenerator new] impactOccurred];
    NSDiffableDataSourceSnapshot *current = _source.snapshot;
    if ([current indexOfItemIdentifier:bundleID] != NSNotFound) {
        [current reconfigureItemsWithIdentifiers:@[ bundleID ]];
        [_source applySnapshot:current animatingDifferences:NO];
    }
    [self applySnapshotAnimated:YES reconfigureAll:NO];
    if (on && [_videoApps containsObject:bundleID]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self suggestVideoSetupForApp:bundleID];
        });
    }
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [collectionView deselectItemAtIndexPath:indexPath animated:NO];
    NSString *bundleID = [_source itemIdentifierForIndexPath:indexPath];
    if (!bundleID) return;
    [self setApp:bundleID on:![CSPrefsStore.sharedStore isAppEnabled:bundleID]];
}

- (UIContextMenuConfiguration *)collectionView:(UICollectionView *)collectionView
    contextMenuConfigurationForItemAtIndexPath:(NSIndexPath *)indexPath
                                         point:(CGPoint)point {
    NSString *bundleID = [_source itemIdentifierForIndexPath:indexPath];
    if (!bundleID) return nil;
    __weak CSAppGridController *weakSelf = self;
    return [UIContextMenuConfiguration configurationWithIdentifier:bundleID previewProvider:nil
                                                    actionProvider:^UIMenu *(NSArray<UIMenuElement *> *suggested) {
        BOOL on = [CSPrefsStore.sharedStore isAppEnabled:bundleID];
        UIAction *customize = [UIAction actionWithTitle:@"Customize"
                                                  image:[UIImage systemImageNamed:@"slider.horizontal.3"]
                                             identifier:nil
                                                handler:^(UIAction *action) {
            CSAppGridController *controller = weakSelf;
            if (![CSPrefsStore.sharedStore isAppEnabled:bundleID]) [controller setApp:bundleID on:YES];
            [controller openSettingsForApp:bundleID];
        }];
        UIAction *toggle = [UIAction actionWithTitle:on ? @"Remove from Car" : @"Add to Car"
                                               image:[UIImage systemImageNamed:on ? @"minus.circle" : @"plus.circle"]
                                          identifier:nil
                                             handler:^(UIAction *action) {
            [weakSelf setApp:bundleID on:!on];
        }];
        if (on) toggle.attributes = UIMenuElementAttributesDestructive;
        CSAppGridController *controller = weakSelf;
        NSString *title = controller ? (controller->_names[bundleID] ?: @"") : @"";
        return [UIMenu menuWithTitle:title children:@[ customize, toggle ]];
    }];
}

- (void)openSettingsForApp:(NSString *)bundleID {
    PSSpecifier *specifier = [PSSpecifier preferenceSpecifierNamed:_names[bundleID] ?: bundleID
                                                            target:self
                                                               set:NULL
                                                               get:NULL
                                                            detail:CSAppOptionsController.class
                                                              cell:PSLinkCell
                                                              edit:Nil];
    [specifier setProperty:bundleID forKey:@"carsurfBundle"];
    CSAppOptionsController *controller = [CSAppOptionsController new];
    controller.specifier = specifier;
    if ([controller respondsToSelector:@selector(setRootController:)]) [controller setRootController:self.rootController];
    if ([controller respondsToSelector:@selector(setParentController:)]) [controller setParentController:self];
    [self.navigationController pushViewController:controller animated:YES];
}

- (void)suggestVideoSetupForApp:(NSString *)bundleID {
    CSPrefsStore *store = CSPrefsStore.sharedStore;
    // Only for an app that is on, once, and never over settings already chosen.
    if (self.presentedViewController || ![store isAppEnabled:bundleID] ||
        [store value:@"videoFill" forApp:bundleID] || [store value:@"layoutMode" forApp:bundleID]) {
        return;
    }
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:[NSString stringWithFormat:@"Set Up %@ for Video?", _names[bundleID] ?: @"This App"]
                         message:@"Wide uses the whole car screen and Fill Screen removes the black bars "
                                 @"beside videos by trimming a little off the top and bottom. You can "
                                 @"change this anytime: hold the app's icon and choose Customize."
                  preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Not Now" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Use Video Setup" style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *action) {
        [store setDisplayValues:@{ @"layoutMode" : @(CSLayoutModeHorizontal),
                                   @"idiomMode" : @(CSIdiomModePhone),
                                   @"scale" : @1.0,
                                   @"videoFill" : @YES } scope:bundleID];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
