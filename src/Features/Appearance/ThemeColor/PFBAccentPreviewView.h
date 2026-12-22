// A sample of Home in the accent color, for the new look's Accent page: a Tweet with a link, a mention
// and a hashtag, then the tab bar beside the compose button.

#import "Features/Timelines/PFBHomePreviewView.h"

NS_ASSUME_NONNULL_BEGIN

@interface PFBAccentPreviewView : PFBHomePreviewView
// The selected tab and its underline take the accent only when Selected tab is on, and the bird on
// top only when Twitter icon is on, as in the app.
- (void)applyAccent:(UIColor*)accent tintsSelectedTab:(BOOL)tintsSelectedTab tintsLogo:(BOOL)tintsLogo;
@end

NS_ASSUME_NONNULL_END
