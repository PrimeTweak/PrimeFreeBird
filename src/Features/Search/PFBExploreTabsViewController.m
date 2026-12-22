// The Tabs page of Search, held while Hide all tabs takes the whole bar away.

#import "Features/Search/PFBExploreTabsViewController.h"
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Features/Search/PFBExplorePreviewView.h"

@implementation PFBExploreTabsViewController

- (NSArray<NSString*>*)tabKeys {
    return PFBExploreTabKeys();
}

- (NSString*)nameForKey:(NSString*)key {
    return [[PFBBundle sharedBundle]
        localizedStringForKey:[NSString stringWithFormat:@"%@_TAB_NAME", key.uppercaseString]];
}

- (UIView<PFBTabsPreview>*)makePreview {
    return [[PFBExplorePreviewView alloc] init];
}

- (void)showKept:(NSArray<NSString*>*)keys {
    NSMutableArray<NSString*>* names = [NSMutableArray array];
    for (NSString* key in keys) {
        [names addObject:[self nameForKey:key]];
    }
    [(PFBExplorePreviewView*)self.preview showTabs:names];
}

- (BOOL)isHeld {
    return [PFBSettings boolForKey:@"hide_explore_all"];
}

- (NSString*)introKey {
    return [self isHeld] ? @"EXPLORE_TABS_DETAIL_HELD" : @"EXPLORE_TABS_DETAIL";
}

- (NSString*)shownTitleKey {
    return @"EXPLORE_TABS_SECTION_SHOWN";
}

- (NSString*)keepHintKey {
    return @"EXPLORE_TABS_KEEP_ONE";
}

@end
