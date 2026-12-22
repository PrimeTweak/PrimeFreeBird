// A sample of Twitter's Explore for the Tabs page: the search field beside the account's photo, the
// tabs kept in Explore with the line under the first, two trends, then the tab bar with Search chosen.

#import "Settings/Native/PFBTabsPageViewController.h"

NS_ASSUME_NONNULL_BEGIN

@interface PFBExplorePreviewView : UIView <PFBTabsPreview>
// The tabs' names as Explore shows them, in its order.
- (void)showTabs:(NSArray<NSString*>*)names;
@end

NS_ASSUME_NONNULL_END
