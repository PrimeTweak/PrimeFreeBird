// Hide For you tab and Hide Following tab. Twitter counts Home's tabs from these two, so the
// hidden one stays in its place, out of sight and out of reach, and Home rests on the other.

#import "Support/HookHelpers.h"

static const NSInteger kPFBForYouIndex = 0;
static const NSInteger kPFBFollowingIndex = 1;
// Twitter's modes for a tab row: always shown, and never.
static const NSInteger kPFBRowShown = 0;
static const NSInteger kPFBRowHidden = 2;

// The mark on Home's tab row: the tab it leaves out.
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

// Home keeps one of the two tabs: with both settings on, Following is the one kept.
static NSInteger PFBHiddenTab(void) {
    if ([PFBSettings boolForKey:@"hide_for_you"]) {
        return kPFBForYouIndex;
    }
    return [PFBSettings boolForKey:@"hide_following"] ? kPFBFollowingIndex : NSNotFound;
}

static PFBCompatOption PFBOptionOfTab(NSInteger tab) {
    return tab == kPFBFollowingIndex ? PFBCompat_hide_following : PFBCompat_hide_for_you;
}

// The tab a timeline belongs to, by Twitter's number for it: three for For you, then Following's
// newest first, and later its popular first.
static NSInteger PFBTabOfVariant(NSInteger variant) {
    if (variant < 3) {
        return kPFBForYouIndex;
    }
    return variant == 3 || variant == 5 ? kPFBFollowingIndex : NSNotFound;
}

// MARK: - Home rests on the tab kept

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

static void PFBLeaveHiddenTab(PFBTabs* tabs) {
    NSInteger hidden = PFBHiddenTab();
    if (hidden != NSNotFound && tabs.numberOfTabs > kPFBFollowingIndex && tabs.selectedIndex == hidden) {
        [tabs setSelectedIndex:kPFBFollowingIndex - hidden animated:NO];
        PFBCOMPAT_ACTION(PFBOptionOfTab(hidden), @"Home moved to the tab kept");
    }
}

// Twitter can still move Home to the hidden tab by itself; Home leaves it once that move is done.
static void PFBLeaveHiddenTabSoon(UIViewController* home) {
    __weak UIViewController* weakHome = home;
    dispatch_async(dispatch_get_main_queue(), ^{
      if (weakHome) {
          PFBLeaveHiddenTab(PFBTabsOfHome(weakHome));
      }
    });
}

// MARK: - The tab row

// The row stays for a choice to make in it: pinned timelines, the Add button, or the menu of
// Following's order. For you's own menu does not hold it: a button of the top bar opens the same.
static BOOL PFBRowHasAChoice(UIViewController* home, PFBTabs* tabs) {
    if (gPFBRowHeld || tabs.numberOfTabs > kPFBFollowingIndex + 1 ||
        ![PFBSettings boolForKey:@"hide_custom_timelines"]) {
        return YES;
    }
    return PFBHiddenTab() == kPFBForYouIndex &&
           [(id<PFBHomeScreen>)home segmentedViewController:tabs menuForTabAtIndex:kPFBFollowingIndex] != nil;
}

static BOOL PFBRowIsAway(PFBTabs* tabs) {
    return tabs && objc_getAssociatedObject(tabs, kPFBRowModeKey) != nil;
}

BOOL PFBHomeWantsSnooze(UIViewController* home) {
    return PFBHiddenTab() == kPFBFollowingIndex && PFBRowIsAway(PFBTabsOfHome(home));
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

static void PFBSyncHiddenTab(UIViewController* home) {
    PFBTabs* tabs = PFBTabsOfHome(home);
    if (!tabs || !home.isViewLoaded) {
        return;
    }
    NSInteger hidden = PFBHiddenTab();
    PFBLeaveHiddenTab(tabs);

    UIView* row = tabs.tabBarView;
    NSNumber* mark = hidden == NSNotFound ? nil : @(hidden);
    NSNumber* marked = objc_getAssociatedObject(row, kPFBHomeRowKey);
    if (marked != mark && ![marked isEqual:mark]) {
        objc_setAssociatedObject(row, kPFBHomeRowKey, mark, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [PFBStripOfRow(row).collectionViewLayout invalidateLayout];
        [row setNeedsLayout];
    }

    BOOL away = hidden != NSNotFound && !PFBRowHasAChoice(home, tabs);
    if (away != PFBRowIsAway(tabs)) {
        tabs.tabBarHideMode = away ? kPFBRowHidden : kPFBRowShown;
        objc_setAssociatedObject(tabs, kPFBRowModeKey, away ? @YES : nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        if (away) {
            PFBCOMPAT_ACTION(PFBOptionOfTab(hidden), @"tab row hidden");
        }
    }
    PFBMeasureRoom(home);
    PFBRefreshHomeBarButtons(home);
}

void PFBApplyHiddenHomeTab(void) {
    for (UIViewController* home in gPFBTabsByHome.keyEnumerator.allObjects) {
        PFBSyncHiddenTab(home);
    }
}

void PFBHoldHomeTabRow(BOOL held) {
    gPFBRowHeld = held;
    PFBApplyHiddenHomeTab();
}

// The width at the row's end that its Add button covers.
static CGFloat PFBCoveredEnd(UIView* row) {
    SEL getter = NSSelectorFromString(@"trailingAccessoryView");
    UIView* button = [row respondsToSelector:getter] ? ((id (*)(id, SEL))objc_msgSend)(row, getter) : nil;
    return button.window && !button.hidden ? CGRectGetWidth(button.bounds) : 0.0;
}

// How Home's row closes up: the tabs past the hidden one move back by its width, then all are
// centered when they fit. A row that does not fit scrolls, shorter by that width.
typedef struct {
    NSInteger hidden;
    CGRect place;
    CGFloat gap;
    CGFloat shift;
    BOOL fits;
} PFBPacking;

// Set while Twitter's own positions are read.
static BOOL gPFBReadingRow = NO;

// Filled for Home's row alone, and only while it leaves a tab out.
static BOOL PFBPackingOf(UICollectionViewLayout* layout, PFBPacking* packing) {
    UICollectionView* strip = layout.collectionView;
    UIView* row = strip.superview.superview;
    NSNumber* mark = row && !gPFBReadingRow ? objc_getAssociatedObject(row, kPFBHomeRowKey) : nil;
    NSInteger count = mark && strip.numberOfSections > 0 ? [strip numberOfItemsInSection:0] : 0;
    if (count <= kPFBFollowingIndex) {
        return NO;
    }
    packing->hidden = mark.integerValue;
    gPFBReadingRow = YES;
    CGRect (^frameAt)(NSInteger) = ^CGRect(NSInteger item) {
      return [layout layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:item inSection:0]].frame;
    };
    CGRect place = frameAt(packing->hidden);
    CGFloat start = CGFLOAT_MAX, end = -CGFLOAT_MAX, before = -CGFLOAT_MAX, after = CGFLOAT_MAX;
    for (NSInteger item = 0; item < count; item++) {
        CGRect frame = item == packing->hidden ? CGRectNull : frameAt(item);
        if (CGRectIsNull(frame)) {
            continue;
        }
        start = MIN(start, CGRectGetMinX(frame));
        end = MAX(end, CGRectGetMaxX(frame));
        if (CGRectGetMinX(frame) > CGRectGetMinX(place)) {
            after = MIN(after, CGRectGetMinX(frame));
        } else {
            before = MAX(before, CGRectGetMaxX(frame));
        }
    }
    gPFBReadingRow = NO;
    if (CGRectIsEmpty(place) || end <= start) {
        return NO;
    }
    BOOL last = after == CGFLOAT_MAX;
    packing->place = place;
    packing->gap = last ? CGRectGetMaxX(place) - before : after - CGRectGetMinX(place);
    CGFloat width = end - start - (last || start == after ? 0.0 : packing->gap);
    CGFloat covered = PFBCoveredEnd(row);
    CGFloat room = CGRectGetWidth(strip.bounds) - covered;
    BOOL rightToLeft = strip.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    packing->fits = width <= room;
    CGFloat packed = start == after ? start - packing->gap : start;
    packing->shift = packing->fits ? (rightToLeft ? covered : 0.0) + (room - width) / 2.0 - packed : 0.0;
    return YES;
}

// The hidden tab keeps no width, where its neighbors now meet.
static UICollectionViewLayoutAttributes* PFBPackedTab(UICollectionViewLayoutAttributes* attributes,
                                                      const PFBPacking* packing) {
    UICollectionViewLayoutAttributes* packed = [attributes copy];
    CGRect frame = packed.frame;
    BOOL past = CGRectGetMinX(frame) > CGRectGetMinX(packing->place);
    frame.origin.x += packing->shift - (past ? packing->gap : 0.0);
    if (attributes.indexPath.item == packing->hidden) {
        frame.size.width = 0.0;
        packed.hidden = YES;
    }
    packed.frame = frame;
    return packed;
}

%hook _TtC10TFNUISwift27LegacySegmentedTabBarLayout

- (NSArray*)layoutAttributesForElementsInRect:(CGRect)rect {
    PFBPacking packing;
    if (!PFBPackingOf((UICollectionViewLayout*)self, &packing)) {
        return %orig;
    }
    // Twitter is asked about its own positions, on both sides as far as a tab can have moved.
    NSArray* all = %orig(CGRectInset(rect, -(packing.gap + fabs(packing.shift)), 0.0));
    NSMutableArray* packed = [NSMutableArray arrayWithCapacity:all.count];
    for (UICollectionViewLayoutAttributes* attributes in all) {
        [packed addObject:PFBPackedTab(attributes, &packing)];
    }
    return packed;
}

- (id)layoutAttributesForItemAtIndexPath:(NSIndexPath*)indexPath {
    PFBPacking packing;
    UICollectionViewLayoutAttributes* attributes = %orig;
    BOOL packs = attributes && PFBPackingOf((UICollectionViewLayout*)self, &packing);
    return packs ? PFBPackedTab(attributes, &packing) : attributes;
}

- (CGSize)collectionViewContentSize {
    PFBPacking packing;
    CGSize size = %orig;
    if (PFBPackingOf((UICollectionViewLayout*)self, &packing)) {
        CGFloat shown = CGRectGetWidth(((UICollectionViewLayout*)self).collectionView.bounds);
        size.width = packing.fits ? shown : MAX(shown, size.width - packing.gap);
    }
    return size;
}

%end

// MARK: - Swipes

// Home's tabs when the pager is theirs, else nil.
static PFBTabs* PFBTabsOfPager(UICollectionView* pager) {
    UIResponder* responder = pager.nextResponder;
    for (NSInteger step = 0; responder && step < 8; step++, responder = responder.nextResponder) {
        if (![responder respondsToSelector:@selector(dataSource)] ||
            ![responder respondsToSelector:@selector(tabBarHideMode)]) {
            continue;
        }
        id home = [(id<PFBHomeTabs>)responder dataSource];
        BOOL known = home && [gPFBTabsByHome objectForKey:home] == responder;
        return known && pager.numberOfSections > 0 ? (PFBTabs*)responder : nil;
    }
    return nil;
}

// Where a page of the pager starts, NAN when it has no such page.
static CGFloat PFBPageStart(UICollectionView* pager, NSInteger page) {
    if (page < 0 || page >= [pager numberOfItemsInSection:0]) {
        return NAN;
    }
    CGRect frame = [pager layoutAttributesForItemAtIndexPath:[NSIndexPath indexPathForItem:page inSection:0]].frame;
    return CGRectIsEmpty(frame) ? NAN : CGRectGetMinX(frame);
}

static BOOL PFBRestsOnPage(UICollectionView* pager, NSInteger page) {
    return fabs(pager.contentOffset.x - PFBPageStart(pager, page)) < 1.0;
}

%hook _TtC10TFNUISwiftP33_19E25DFCBFA569FDFA3E56F314F9A42420PagingCollectionView

// A swipe toward the hidden tab goes to the one past it, or is left to the side menu, as Twitter
// does on its first tab.
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer*)gesture {
    BOOL begins = %orig;
    UICollectionView* pager = (UICollectionView*)self;
    PFBTabs* tabs = gesture == pager.panGestureRecognizer ? PFBTabsOfPager(pager) : nil;
    if (!tabs) {
        return begins;
    }
    if (PFBRestsOnPage(pager, kPFBFollowingIndex)) {
        PFBCompatReach(PFBCompatPath_for_you_swipe);
    } else if (PFBRestsOnPage(pager, kPFBForYouIndex)) {
        PFBCompatReach(PFBCompatPath_following_swipe);
    }
    NSInteger hidden = PFBHiddenTab();
    if (!begins || hidden == NSNotFound) {
        return begins;
    }
    CGFloat speed = [pager.panGestureRecognizer velocityInView:pager].x;
    CGFloat way = PFBPageStart(pager, hidden) - pager.contentOffset.x;
    for (NSInteger side = -1; side <= 1; side += 2) {
        if (PFBRestsOnPage(pager, hidden + side) && way * speed < 0.0) {
            NSInteger past = hidden - side;
            if (past >= 0 && past < tabs.numberOfTabs) {
                dispatch_async(dispatch_get_main_queue(), ^{
                  [tabs setSelectedIndex:past animated:YES];
                });
            }
            PFBCOMPAT_ACTION(PFBOptionOfTab(hidden), @"swipe to the hidden tab stopped");
            return NO;
        }
    }
    return begins;
}

// The side menu opens only from a pager at its left end, which Following's page is without For you.
- (BOOL)tfn_isScrolledToLeft {
    UICollectionView* pager = (UICollectionView*)self;
    if (!PFBTabsOfPager(pager) || !PFBRestsOnPage(pager, kPFBFollowingIndex) ||
        !(PFBPageStart(pager, kPFBForYouIndex) < pager.contentOffset.x)) {
        return %orig;
    }
    PFBCompatReach(PFBCompatPath_for_you_side_menu);
    return PFBHiddenTab() == kPFBForYouIndex || %orig;
}

// A swipe that turns back stops at the page it left, before the hidden one shows.
- (void)setContentOffset:(CGPoint)offset {
    UICollectionView* pager = (UICollectionView*)self;
    NSInteger hidden = pager.isDragging || pager.isDecelerating ? PFBHiddenTab() : NSNotFound;
    if (hidden != NSNotFound && PFBTabsOfPager(pager)) {
        CGFloat hole = PFBPageStart(pager, hidden);
        CGFloat left = PFBPageStart(pager, hidden - 1);
        CGFloat right = PFBPageStart(pager, hidden + 1);
        CGFloat now = pager.contentOffset.x;
        CGFloat stop = isnan(left) || fabs(now - right) < fabs(now - left) ? right : left;
        if (fabs(offset.x - hole) < fabs(stop - hole)) {
            offset.x = stop;
        }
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
    PFBSyncHiddenTab((UIViewController*)self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    PFBSyncHiddenTab((UIViewController*)self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    PFBMeasureRoom((UIViewController*)self);
}

// The account, its pinned timelines and its number of follows decide whether the row stays.
- (void)accountDidUpdate:(id)account {
    %orig;
    PFBSyncHiddenTab((UIViewController*)self);
}

- (void)pinnedTimelinesRepository:(id)repository didChangeWithPinnedTimelineModels:(NSArray*)models {
    %orig;
    PFBSyncHiddenTab((UIViewController*)self);
}

- (BOOL)segmentedViewController:(id)tabs shouldSelectViewControllerAtIndex:(NSInteger)index {
    return index == PFBHiddenTab() ? NO : %orig;
}

- (id)segmentedViewController:(id)tabs pageViewControllerAtIndex:(NSInteger)index {
    if (index == PFBHiddenTab()) {
        PFBLeaveHiddenTabSoon((UIViewController*)self);
    }
    return %orig;
}

- (void)segmentedViewController:(id)tabs
       willSelectViewController:(id)controller
                        atIndex:(NSInteger)index
                   indexChanged:(BOOL)changed {
    %orig;
    if (index == PFBHiddenTab()) {
        PFBLeaveHiddenTabSoon((UIViewController*)self);
    }
}

// Home tapped again at its top picks For you for the next reload; hidden, Following stays picked.
- (void)selectTimelineVariant:(NSInteger)variant shouldRefresh:(BOOL)refresh {
    NSInteger tab = PFBTabOfVariant(variant);
    if (tab == kPFBForYouIndex) {
        PFBCompatReach(PFBCompatPath_for_you_home_tap);
    }
    if (tab != NSNotFound && tab == PFBHiddenTab()) {
        PFBCOMPAT_ACTION(PFBOptionOfTab(tab), @"Home kept on its tab when tapped again");
        return;
    }
    %orig;
}

// Links to a timeline of the hidden tab open the tab kept.
- (void)selectFilteredTimelineVariant:(NSInteger)variant shouldRefresh:(BOOL)refresh {
    NSInteger tab = PFBTabOfVariant(variant);
    PFBTabs* tabs = PFBTabsOfHome((UIViewController*)self);
    if (tabs && tab != NSNotFound && tab == PFBHiddenTab()) {
        [tabs setSelectedIndex:kPFBFollowingIndex - tab animated:NO];
        return;
    }
    %orig;
}

%end

// MARK: - The tab Home opens on

%hook TFSAccountUserDefaults

// Home reads here the tab it showed last: "home" is For you, as is nothing stored, and "latest"
// is Following.
- (id)objectForKey:(NSString*)key {
    id value = %orig;
    if (![key isKindOfClass:[NSString class]] ||
        ![key isEqualToString:@"THFHomeTimelineContainerViewController.lastSelectedTimelineTabIdentifier"]) {
        return value;
    }
    PFBCompatReach(PFBCompatPath_for_you_saved_tab);
    PFBCompatReach(PFBCompatPath_following_saved_tab);
    NSInteger stored = !value || [value isEqual:@"home"] ? kPFBForYouIndex
                       : [value isEqual:@"latest"]       ? kPFBFollowingIndex
                                                         : NSNotFound;
    if (stored == NSNotFound) {
        return value;
    }
    if (stored == PFBHiddenTab()) {
        PFBCOMPAT_ACTION(PFBOptionOfTab(stored), @"Home opened on the tab kept");
        return stored == kPFBForYouIndex ? @"latest" : @"home";
    }
    PFBCOMPAT_OBSERVE(PFBOptionOfTab(stored), @"the tab Home opens on");
    return value;
}

%end
