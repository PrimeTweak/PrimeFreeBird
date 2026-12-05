// History's tabs as the Menu page offers them: Videos, Articles and Likes, each in History or
// hidden. Bookmarks always stays; Videos and Articles start hidden.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, PFBHistoryTab) {
    PFBHistoryTabVideos,
    PFBHistoryTabArticles,
    PFBHistoryTabLikes,
};

@interface PFBHistoryTabs : NSObject

// The tabs the page offers, in History's order.
+ (NSArray<NSNumber*>*)tabs;
// Twitter's name and glyph for a tab, and a system symbol in case Twitter lacks the glyph.
+ (NSString*)nameForTab:(PFBHistoryTab)tab;
+ (NSString*)glyphForTab:(PFBHistoryTab)tab;
+ (NSString*)symbolForTab:(PFBHistoryTab)tab;

+ (BOOL)isHidden:(PFBHistoryTab)tab;
+ (void)setTab:(PFBHistoryTab)tab hidden:(BOOL)hidden;
// Every tab back to its default.
+ (void)resetToDefault;

// The tab one of History's pages shows, told by its class; NSNotFound for Bookmarks or any other.
+ (NSInteger)tabForPage:(id)page;

@end

NS_ASSUME_NONNULL_END
