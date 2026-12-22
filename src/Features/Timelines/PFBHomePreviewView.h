// A sample of Home: the bird on top, the timeline tabs, then a Tweet.

#import "Settings/Native/PFBPreviewView.h"

NS_ASSUME_NONNULL_BEGIN

// It opens on For you and Following.
@interface PFBHomePreviewView : PFBPreviewView
// The Tweet's text; its links, mentions and hashtags take the accent.
@property (nonatomic, copy) NSString* tweet;
// Home's own buttons at the end of the top bar: Filters, then Snooze Topics beside it.
@property (nonatomic) BOOL showsFilters;
@property (nonatomic) BOOL showsSnooze;

// For the samples built on this one: whether the bird takes the accent, the lines the Tweet may take
// (0 for any number), and its height.
@property (nonatomic, readonly) BOOL tintsLogo;
@property (nonatomic, readonly) NSInteger tweetLines;
- (CGFloat)tweetHeightForWidth:(CGFloat)width;
@end

NS_ASSUME_NONNULL_END
