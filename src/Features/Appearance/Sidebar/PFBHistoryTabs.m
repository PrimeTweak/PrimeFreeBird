// History's tabs: names from Twitter's string tables, choices stored by tab, and each tab's page
// told by the end of its class name.

#import "Features/Appearance/Sidebar/PFBHistoryTabs.h"
#import "Common/PFBBundle.h"

// Each choice made on the page, in History or not, by the tab's key; a default is not kept.
static NSString* const kChoicesKey = @"pfb_history_choices";

// Per tab, in PFBHistoryTab's order: its key, Twitter's title and glyph, a system symbol, the end
// of its page's class name, and whether History shows it on a fresh install.
static const struct {
    const char* key;
    const char* title;
    const char* glyph;
    const char* symbol;
    const char* page;
    BOOL shownByDefault;
} kTabs[] = {
    {"videos", "ACTIVITY_HISTORY_CONTENT_TYPE_VIDEOS", "play_circle", "play.circle", "ActivityHistoryVideosPageViewController", NO},
    {"articles", "ACTIVITY_HISTORY_CONTENT_TYPE_ARTICLES", "article", "doc.text", "ActivityHistoryPageViewController", NO},
    {"likes", "USER_LIKE_TWEETS_COUNT_LABEL", "heart_stroke", "heart", "ActivityHistoryFavoritesPageViewController", YES},
};
static const NSInteger kTabCount = sizeof(kTabs) / sizeof(kTabs[0]);

@implementation PFBHistoryTabs

+ (NSArray<NSNumber*>*)tabs {
    return @[ @(PFBHistoryTabVideos), @(PFBHistoryTabArticles), @(PFBHistoryTabLikes) ];
}

+ (NSString*)nameForTab:(PFBHistoryTab)tab {
    return [[PFBBundle sharedBundle] localizedTwitterStringForKey:@(kTabs[tab].title)];
}

+ (NSString*)glyphForTab:(PFBHistoryTab)tab {
    return @(kTabs[tab].glyph);
}

+ (NSString*)symbolForTab:(PFBHistoryTab)tab {
    return @(kTabs[tab].symbol);
}

+ (BOOL)isHidden:(PFBHistoryTab)tab {
    id choice = [[NSUserDefaults standardUserDefaults] dictionaryForKey:kChoicesKey][@(kTabs[tab].key)];
    return !([choice isKindOfClass:[NSNumber class]] ? [choice boolValue] : kTabs[tab].shownByDefault);
}

+ (void)setTab:(PFBHistoryTab)tab hidden:(BOOL)hidden {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    NSMutableDictionary* choices = [[defaults dictionaryForKey:kChoicesKey] mutableCopy] ?: [NSMutableDictionary dictionary];
    NSString* key = @(kTabs[tab].key);
    if (hidden == !kTabs[tab].shownByDefault) {
        [choices removeObjectForKey:key];
    } else {
        choices[key] = @(!hidden);
    }
    [defaults setObject:choices forKey:kChoicesKey];
}

+ (void)resetToDefault {
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kChoicesKey];
}

// Articles' page is History's plain one; the others end with their own word before "Page".
+ (NSInteger)tabForPage:(id)page {
    NSString* name = NSStringFromClass([page class]);
    for (NSInteger tab = 0; tab < kTabCount; tab++) {
        if ([name hasSuffix:@(kTabs[tab].page)]) {
            return tab;
        }
    }
    return NSNotFound;
}

@end
