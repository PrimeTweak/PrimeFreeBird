// Hide For you tab. Twitter counts Home's tabs from For you, so the tab stays in its place, out
// of sight and out of reach, and Home rests on Following.

#import "Support/HookHelpers.h"

// Twitter's numbers for the timelines of the For you tab end where Following's start.
static const NSInteger kPFBVariantFollowing = 3;
static const NSInteger kPFBForYouIndex = 0;
static const NSInteger kPFBFollowingIndex = 1;
// Twitter's modes for a tab row: always shown, and never.
static const NSInteger kPFBRowShown = 0;
static const NSInteger kPFBRowHidden = 2;

// The mark on Home's tab row: whether it leaves For you out.
static const void* kPFBHomeRowKey = &kPFBHomeRowKey;
// The mark on Home's tabs whose row was hidden here, and on Home once its bar was measured again.
static const void* kPFBRowModeKey = &kPFBRowModeKey;

@protocol PFBHomeTabs
- (id)dataSource;
- (UIView*)tabBarView;
- (NSInteger)numberOfTabs;
- (NSInteger)selectedIndex;
- (void)setSelectedIndex:(NSInteger)index animated:(BOOL)animated;
- (NSInteger)tabBarHideMode;
- (void)setTabBarHideMode:(NSInteger)mode;
@end

@protocol PFBHomeScreen
- (id)segmentedViewController:(id)tabs menuForTabAtIndex:(NSInteger)index;
@end

typedef UIViewController<PFBHomeTabs> PFBTabs;

// Each Home and the controller of its tabs, held weakly.
static NSMapTable<UIViewController*, UIViewController*>* gPFBTabsByHome;
static BOOL gPFBRowHeld = NO;

BOOL PFBForYouIsHidden(void) {
    return [PFBSettings boolForKey:@"hide_for_you"];
}

// MARK: - Home rests on Following

static void PFBNoteHomeTabs(UIViewController* home, id tabs) {
    if ([gPFBTabsByHome objectForKey:home] == tabs) {
        return;
    }
    for (NSString* name in @[ @"dataSource", @"tabBarView", @"numberOfTabs", @"selectedIndex", @"tabBarHideMode",
                              @"setTabBarHideMode:", @"setSelectedIndex:animated:" ]) {
        if (![tabs respondsToSelector:NSSelectorFromString(name)]) {
            return;
        }
    }
    gPFBTabsByHome = gPFBTabsByHome ?: [NSMapTable weakToWeakObjectsMapTable];
    [gPFBTabsByHome setObject:tabs forKey:home];
}

static PFBTabs* PFBTabsOfHome(UIViewController* home) {
    return (PFBTabs*)[gPFBTabsByHome objectForKey:home];
}

static void PFBLeaveForYou(PFBTabs* tabs) {
    if (PFBForYouIsHidden() && tabs.numberOfTabs > kPFBFollowingIndex && tabs.selectedIndex == kPFBForYouIndex) {
        [tabs setSelectedIndex:kPFBFollowingIndex animated:NO];
        PFBCOMPAT_ACTION(PFBCompat_hide_for_you, @"Home moved to Following");
    }
}

// Twitter can still move Home to For you by itself; Home leaves it once that move is done.
static void PFBLeaveForYouSoon(UIViewController* home) {
    if (!PFBForYouIsHidden()) {
        return;
    }
    __weak UIViewController* weakHome = home;
    dispatch_async(dispatch_get_main_queue(), ^{
      if (weakHome) {
          PFBLeaveForYou(PFBTabsOfHome(weakHome));
      }
    });
}

// MARK: - The tab row

// The row stays for a choice to make in it: pinned timelines, the Add button, or the menu of
// Following's order.
static BOOL PFBRowHasAChoice(UIViewController* home, PFBTabs* tabs) {
    if (gPFBRowHeld || tabs.numberOfTabs > kPFBFollowingIndex + 1 ||
        ![PFBSettings boolForKey:@"hide_custom_timelines"]) {
        return YES;
    }
    return [(id<PFBHomeScreen>)home segmentedViewController:tabs menuForTabAtIndex:kPFBFollowingIndex] != nil;
}

static UICollectionView* PFBStripOfRow(UIView* row) {
    for (UIView* content in row.subviews) {
        for (UIView* view in content.subviews) {
            if ([view isKindOfClass:[UICollectionView class]]) {
                return (UICollectionView*)view;
            }
        }
    }
    return nil;
}

// The navigation measures the row's room again after it came or went, once Home is on screen and
// the row has its new height.
static void PFBMeasureRoom(UIViewController* home) {
    PFBTabs* tabs = PFBTabsOfHome(home);
    if (!tabs) {
        return;
    }
    NSNumber* mode = @(tabs.tabBarHideMode);
    NSNumber* measured = objc_getAssociatedObject(home, kPFBRowModeKey) ?: @(kPFBRowShown);
    SEL update = NSSelectorFromString(@"xnav_setNeedsNavigationConfigurationUpdateAnimated:");
    if ([measured isEqual:mode] || !home.viewIfLoaded.window || ![home respondsToSelector:update]) {
        return;
    }
    objc_setAssociatedObject(home, kPFBRowModeKey, mode, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [tabs.viewIfLoaded layoutIfNeeded];
    ((void (*)(id, SEL, BOOL))objc_msgSend)(home, update, NO);
}

static void PFBSyncForYou(UIViewController* home) {
    PFBTabs* tabs = PFBTabsOfHome(home);
    if (!tabs || !home.isViewLoaded) {
        return;
    }
    BOOL hidden = PFBForYouIsHidden();
    PFBLeaveForYou(tabs);

    UIView* row = tabs.tabBarView;
    if ([objc_getAssociatedObject(row, kPFBHomeRowKey) boolValue] != hidden) {
        objc_setAssociatedObject(row, kPFBHomeRowKey, @(hidden), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UICollectionView* strip = PFBStripOfRow(row);
        if (!hidden) {
            strip.contentInset = UIEdgeInsetsZero;
            strip.superview.transform = CGAffineTransformIdentity;
        }
        [strip.collectionViewLayout invalidateLayout];
        [row setNeedsLayout];
    }

    BOOL ours = objc_getAssociatedObject(tabs, kPFBRowModeKey) != nil;
    BOOL away = hidden && !PFBRowHasAChoice(home, tabs);
    if (away != ours) {
        tabs.tabBarHideMode = away ? kPFBRowHidden : kPFBRowShown;
        objc_setAssociatedObject(tabs, kPFBRowModeKey, away ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (away) {
            PFBCOMPAT_ACTION(PFBCompat_hide_for_you, @"tab row hidden");
        }
    }
    PFBMeasureRoom(home);
    PFBRefreshHomeBarButtons(home);
}

void PFBApplyHideForYouSetting(void) {
    for (UIViewController* home in gPFBTabsByHome.keyEnumerator.allObjects) {
        PFBSyncForYou(home);
    }
}

void PFBHideForYouHoldRow(BOOL held) {
    gPFBRowHeld = held;
    PFBApplyHideForYouSetting();
}

// The width at the row's end that its Add button covers.
static CGFloat PFBCoveredEnd(UIView* row) {
    SEL getter = NSSelectorFromString(@"trailingAccessoryView");
    UIView* button = [row respondsToSelector:getter] ? ((id (*)(id, SEL))objc_msgSend)(row, getter) : nil;
    return button.window && !button.hidden ? CGRectGetWidth(button.bounds) : 0.0;
}

// Without For you, the tabs left are centered when they fit, by moving the view that holds them
// and their underline. When they do not fit, the row scrolls from Following on.
static void PFBPlaceTabs(UICollectionView* strip) {
    UIView* content = strip.superview;
    UIView* row = content.superview;
    NSInteger count = strip.numberOfSections > 0 ? [strip numberOfItemsInSection:0] : 0;
    if (![objc_getAssociatedObject(row, kPFBHomeRowKey) boolValue] || count <= kPFBFollowingIndex) {
        return;
    }
    UICollectionViewLayout* layout = strip.collectionViewLayout;
    CGRect (^frameAt)(NSInteger) = ^CGRect(NSInteger item) {
      return [layout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:item inSection:0]].frame;
    };
    CGRect first = frameAt(kPFBForYouIndex);
    CGRect second = frameAt(kPFBFollowingIndex);
    CGRect kept = CGRectUnion(second, frameAt(count - 1));
    CGFloat width = CGRectGetWidth(strip.bounds);
    if (CGRectIsEmpty(second) || width < 1.0) {
        return;
    }
    CGFloat room = width - PFBCoveredEnd(row);
    CGFloat range = MAX(0.0, strip.contentSize.width - width);
    BOOL fromLeft = CGRectGetMinX(first) <= CGRectGetMinX(second);
    BOOL fits = CGRectGetWidth(kept) <= room;
    // The part of the scroll that would only show For you's empty place.
    CGFloat skipped = fits ? range
                           : MIN(range, fromLeft ? CGRectGetMinX(second) - CGRectGetMinX(first)
                                                 : CGRectGetMaxX(first) - CGRectGetMaxX(second));
    UIEdgeInsets inset = UIEdgeInsetsMake(0.0, fromLeft ? -skipped : 0.0, 0.0, fromLeft ? 0.0 : -skipped);
    if (!UIEdgeInsetsEqualToEdgeInsets(strip.contentInset, inset)) {
        strip.contentInset = inset;
    }
    CGPoint offset = strip.contentOffset;
    if (!strip.isTracking && !strip.isDragging && !strip.isDecelerating) {
        CGFloat x = fromLeft ? MAX(offset.x, skipped) : MIN(offset.x, range - skipped);
        if (fabs(x - offset.x) > 0.5) {
            offset.x = x;
            strip.contentOffset = offset;
        }
    }
    CGFloat start = fromLeft ? 0.0 : width - room;
    CGFloat centered = start + (room - CGRectGetWidth(kept)) / 2.0;
    CGFloat shift = fits ? centered - (CGRectGetMinX(kept) - offset.x) : 0.0;
    if (fabs(content.transform.tx - shift) > 0.1) {
        content.transform = CGAffineTransformMakeTranslation(shift, 0.0);
    }
}

// Twitter's own attributes with For you's marked hidden, for Home's row alone.
static UICollectionViewLayoutAttributes* PFBTabAttributes(UICollectionViewLayout* layout,
                                                          UICollectionViewLayoutAttributes* attributes) {
    UIView* row = layout.collectionView.superview.superview;
    if (attributes.indexPath.item != kPFBForYouIndex || !row ||
        ![objc_getAssociatedObject(row, kPFBHomeRowKey) boolValue]) {
        return attributes;
    }
    UICollectionViewLayoutAttributes* unseen = [attributes copy];
    unseen.hidden = YES;
    return unseen;
}

%hook _TtC10TFNUISwift27LegacySegmentedTabBarLayout

- (NSArray*)layoutAttributesForElementsInRect:(CGRect)rect {
    NSArray* all = %orig;
    NSMutableArray* shown = [NSMutableArray arrayWithCapacity:all.count];
    for (UICollectionViewLayoutAttributes* attributes in all) {
        [shown addObject:PFBTabAttributes((UICollectionViewLayout*)self, attributes)];
    }
    return shown;
}

- (id)layoutAttributesForItemAtIndexPath:(NSIndexPath*)indexPath {
    return PFBTabAttributes((UICollectionViewLayout*)self, %orig);
}

%end

%hook _TtC10TFNUISwiftP33_E88B6FFE6B7C074B9E54A99468B770ED29SegmentedTabBarCollectionView

- (void)layoutSubviews {
    %orig;
    PFBPlaceTabs((UICollectionView*)self);
}

%end

// MARK: - Swipes

// Where Following's page sits in Home's pager and which side For you is on; NO for any other pager.
static BOOL PFBFollowingPage(UICollectionView* pager, CGFloat* x, BOOL* forYouLeft) {
    UIResponder* responder = pager.nextResponder;
    for (NSInteger step = 0; responder && step < 8; step++, responder = responder.nextResponder) {
        if (![responder respondsToSelector:@selector(dataSource)] ||
            ![responder respondsToSelector:@selector(tabBarHideMode)]) {
            continue;
        }
        id home = [(id<PFBHomeTabs>)responder dataSource];
        if (!home || [gPFBTabsByHome objectForKey:home] != responder || pager.numberOfSections < 1 ||
            [pager numberOfItemsInSection:0] <= kPFBFollowingIndex) {
            return NO;
        }
        CGRect (^pageAt)(NSInteger) = ^CGRect(NSInteger item) {
          return [pager layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:item inSection:0]].frame;
        };
        CGRect following = pageAt(kPFBFollowingIndex);
        *x = CGRectGetMinX(following);
        *forYouLeft = CGRectGetMinX(pageAt(kPFBForYouIndex)) < *x;
        return !CGRectIsEmpty(following);
    }
    return NO;
}

// Whether Home's pager rests on Following, with For you one swipe away on the side given.
static BOOL PFBRestsOnFollowing(UICollectionView* pager, BOOL* forYouLeft) {
    CGFloat x = 0.0;
    return PFBFollowingPage(pager, &x, forYouLeft) && fabs(pager.contentOffset.x - x) < 1.0;
}

%hook _TtC10TFNUISwiftP33_19E25DFCBFA569FDFA3E56F314F9A42420PagingCollectionView

// A swipe toward For you is left to the side menu, as Twitter does on its first tab.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer*)gesture {
    BOOL begins = %orig;
    UICollectionView* pager = (UICollectionView*)self;
    BOOL forYouLeft = YES;
    if (gesture != pager.panGestureRecognizer || !PFBRestsOnFollowing(pager, &forYouLeft)) {
        return begins;
    }
    PFBCompatReach(PFBCompatPath_for_you_swipe);
    CGFloat speed = [pager.panGestureRecognizer velocityInView:pager].x;
    if (begins && PFBForYouIsHidden() && (forYouLeft ? speed > 0.0 : speed < 0.0)) {
        PFBCOMPAT_ACTION(PFBCompat_hide_for_you, @"swipe to For you stopped");
        return NO;
    }
    return begins;
}

// The side menu opens only from a pager at its left end, which Following's page then is.
- (BOOL)tfn_isScrolledToLeft {
    BOOL forYouLeft = NO;
    if (!PFBRestsOnFollowing((UICollectionView*)self, &forYouLeft) || !forYouLeft) {
        return %orig;
    }
    PFBCompatReach(PFBCompatPath_for_you_side_menu);
    return PFBForYouIsHidden() || %orig;
}

// A swipe that turns back stops at Following's page.
- (void)setContentOffset:(CGPoint)offset {
    UICollectionView* pager = (UICollectionView*)self;
    CGFloat x = 0.0;
    BOOL forYouLeft = YES;
    if ((pager.isDragging || pager.isDecelerating) && PFBForYouIsHidden() && PFBFollowingPage(pager, &x, &forYouLeft)) {
        offset.x = forYouLeft ? MAX(offset.x, x) : MIN(offset.x, x);
    }
    %orig(offset);
}

%end

// MARK: - Home

%hook _TtC32TwitterHomeFeatureImplementation35HomeTimelineContainerViewController

- (NSInteger)numberOfTabsIn:(id)tabs {
    PFBNoteHomeTabs((UIViewController*)self, tabs);
    return %orig;
}

- (void)viewDidLoad {
    %orig;
    PFBSyncForYou((UIViewController*)self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    PFBSyncForYou((UIViewController*)self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    PFBMeasureRoom((UIViewController*)self);
}

// The account, its pinned timelines and its number of follows decide whether the row stays.
- (void)accountDidUpdate:(id)account {
    %orig;
    PFBSyncForYou((UIViewController*)self);
}

- (void)pinnedTimelinesRepository:(id)repository didChangeWithPinnedTimelineModels:(NSArray*)models {
    %orig;
    PFBSyncForYou((UIViewController*)self);
}

- (BOOL)segmentedViewController:(id)tabs shouldSelectViewControllerAtIndex:(NSInteger)index {
    return index == kPFBForYouIndex && PFBForYouIsHidden() ? NO : %orig;
}

- (id)segmentedViewController:(id)tabs pageViewControllerAtIndex:(NSInteger)index {
    if (index == kPFBForYouIndex) {
        PFBLeaveForYouSoon((UIViewController*)self);
    }
    return %orig;
}

- (void)segmentedViewController:(id)tabs
       willSelectViewController:(id)controller
                        atIndex:(NSInteger)index
                   indexChanged:(BOOL)changed {
    %orig;
    if (index == kPFBForYouIndex) {
        PFBLeaveForYouSoon((UIViewController*)self);
    }
}

// Home tapped again at its top picks For you for the next reload; hidden, Following stays picked.
- (void)selectTimelineVariant:(NSInteger)variant shouldRefresh:(BOOL)refresh {
    if (variant < kPFBVariantFollowing) {
        PFBCompatReach(PFBCompatPath_for_you_home_tap);
        if (PFBForYouIsHidden()) {
            PFBCOMPAT_ACTION(PFBCompat_hide_for_you, @"Home tapped again stays on Following");
            return;
        }
    }
    %orig;
}

// Links to a filtered timeline open For you; hidden, they open Following.
- (void)selectFilteredTimelineVariant:(NSInteger)variant shouldRefresh:(BOOL)refresh {
    PFBTabs* tabs = PFBTabsOfHome((UIViewController*)self);
    if (tabs && variant < kPFBVariantFollowing && PFBForYouIsHidden()) {
        [tabs setSelectedIndex:kPFBFollowingIndex animated:NO];
        return;
    }
    %orig;
}

%end

// MARK: - The tab Home opens on

%hook TFSAccountUserDefaults

// Home reads here the tab it showed last: "home" is For you, and so is nothing stored.
- (id)objectForKey:(NSString*)key {
    id value = %orig;
    if (![key isKindOfClass:[NSString class]] ||
        ![key isEqualToString:@"THFHomeTimelineContainerViewController.lastSelectedTimelineTabIdentifier"]) {
        return value;
    }
    PFBCompatReach(PFBCompatPath_for_you_saved_tab);
    if (!value || [value isEqual:@"home"]) {
        if (PFBForYouIsHidden()) {
            PFBCOMPAT_ACTION(PFBCompat_hide_for_you, @"Home opened on Following");
            return @"latest";
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_for_you, @"For you is the tab Home opens on");
    }
    return value;
}

%end
