// A sample of Twitter's home screen, for the new look's Accent page and for the Tabs page of Home: the
// bird on top, the timeline tabs, Tweets, then the tab bar beside the compose button.

#import "Settings/Native/PFBTabsPageViewController.h"

NS_ASSUME_NONNULL_BEGIN

// The margin around the sample's screen.
static const CGFloat kPFBAccentPreviewInset = 10.0;

// It opens on For you and Following over one Tweet with a link, a mention and a hashtag.
@interface PFBAccentPreviewView : UIView <PFBTabsPreview>
// The selected tab and its underline take the accent only when Selected tab is on, and the bird on
// top only when Twitter icon is on, as in the app.
- (void)applyAccent:(UIColor*)accent tintsSelectedTab:(BOOL)tintsSelectedTab tintsLogo:(BOOL)tintsLogo;
// The tabs' names, the first one chosen, a Tweet for each text, and Twitter's glyphs for the buttons at
// the end of the top bar. Without names the row goes and the Tweets move up.
- (void)showTabs:(NSArray<NSString*>*)names tweets:(NSArray<NSString*>*)texts buttons:(NSArray<NSString*>*)glyphs;
// Keeps the height of two short Tweets without the row, whatever shows.
@property (nonatomic) BOOL keepsHeight;
@end

NS_ASSUME_NONNULL_END
