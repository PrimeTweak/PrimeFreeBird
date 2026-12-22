// The Tabs page of Home. One of For you and Following always stays, and the sample drops its row of
// tabs when Home does: with one of the two hidden and no pinned timeline to choose.

#import "Features/Timelines/PFBHomeTabsViewController.h"
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Features/Timelines/PFBHomePreviewView.h"
#import "Support/HookHelpers.h"

static NSString* const kPFBForYouKey = @"hide_for_you";
static NSString* const kPFBFollowingKey = @"hide_following";
static NSString* const kPFBPinnedKey = @"hide_custom_timelines";

@implementation PFBHomeTabsViewController

- (NSArray<NSString*>*)tabKeys {
    return PFBHomeTabKeys();
}

- (NSString*)nameForKey:(NSString*)key {
    PFBBundle* bundle = [PFBBundle sharedBundle];
    if ([key isEqualToString:kPFBPinnedKey]) {
        return [bundle localizedStringForKey:@"HOME_TABS_PINNED_NAME"];
    }
    return [bundle localizedTwitterStringForKey:[key isEqualToString:kPFBForYouKey] ? @"HOME_TIMELINE_TITLE"
                                                                                     : @"HOME_TIMELINE_LATEST_TITLE"];
}

- (PFBPreviewView*)makePreview {
    PFBHomePreviewView* preview = [[PFBHomePreviewView alloc] init];
    preview.showsFilters = YES;
    return preview;
}

// Snooze Topics shows as on Home: on For you, without the row.
- (void)showKept:(NSArray<NSString*>*)keys {
    BOOL row = keys.count > 1;
    BOOL forYou = [keys containsObject:kPFBForYouKey];
    NSMutableArray<NSString*>* names = [NSMutableArray array];
    for (NSString* key in row ? keys : @[]) {
        [names addObject:[self nameForKey:key]];
    }
    PFBHomePreviewView* preview = (PFBHomePreviewView*)self.preview;
    preview.tweet = [[PFBBundle sharedBundle]
        localizedStringForKey:forYou ? @"HOME_TABS_SAMPLE_FOR_YOU" : @"HOME_TABS_SAMPLE_FOLLOWING"];
    preview.showsSnooze = forYou && !row;
    [preview showTabs:names];
}

// With both stored, Following is the one Home keeps (HideForYou.x).
- (BOOL)isTabHidden:(NSString*)key {
    BOOL hidden = [super isTabHidden:key];
    return [key isEqualToString:kPFBFollowingKey] ? hidden && ![super isTabHidden:kPFBForYouKey] : hidden;
}

- (BOOL)canHideTab:(NSString*)key {
    return [key isEqualToString:kPFBPinnedKey] ||
           ![self isTabHidden:[key isEqualToString:kPFBForYouKey] ? kPFBFollowingKey : kPFBForYouKey];
}

// For you only moves while Following is kept, which is stored too.
- (void)storeTab:(NSString*)key hidden:(BOOL)hidden {
    [super storeTab:key hidden:hidden];
    if ([key isEqualToString:kPFBForYouKey]) {
        [super storeTab:kPFBFollowingKey hidden:NO];
    }
}

// Home follows at once; its row can also go or come back with the pinned timelines.
- (void)tabsChanged:(NSSet<NSString*>*)keys {
    if ([keys containsObject:kPFBPinnedKey]) {
        PFBApplyHideCustomTimelinesSetting();
    }
    PFBApplyHiddenHomeTab();
}

- (NSString*)introKey {
    return @"HOME_TABS_DETAIL";
}

- (NSString*)shownTitleKey {
    return @"HOME_TABS_SECTION_SHOWN";
}

- (NSString*)keepHintKey {
    return @"HOME_TABS_KEEP_ONE";
}

@end
