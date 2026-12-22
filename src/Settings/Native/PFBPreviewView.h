// A small screen of Twitter on the card of a settings page: the account's photo in its top bar and a
// row of tabs. Each sample adds the rest of its screen.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// The margin around the screen, its top bar, the padding of its content and the side of its icons.
static const CGFloat kPFBPreviewInset = 10.0;
static const CGFloat kPFBPreviewTopBar = 44.0;
static const CGFloat kPFBPreviewPadding = 12.0;
static const CGFloat kPFBPreviewGlyph = 24.0;
// A Tweet's avatar.
static const CGFloat kPFBPreviewAvatar = 40.0;

// A Twitter glyph in one color, or none where the app cannot draw it.
UIImage* _Nullable PFBPreviewGlyph(NSString* name, CGFloat size, UIColor* color);
// Turns a left-to-right frame into the view's direction.
CGRect PFBPreviewMirrored(CGRect frame, CGFloat width, BOOL rtl);
// Places a part; one that had no place yet goes there at once, out of any animation around.
void PFBPreviewPlace(UIView* part, CGRect frame);
// The fonts of the samples: names at 15 pt, texts at 15 pt, small lines at 13 pt.
UIFont* PFBPreviewNameFont(void);
UIFont* PFBPreviewTextFont(void);
UIFont* PFBPreviewSmallFont(void);
// The height of a Tweet around a text of the given height.
CGFloat PFBPreviewTweetHeight(CGFloat text);

@interface PFBPreviewView : UIView
// The tabs' names in their order, the first one chosen. Without names the row goes and the content
// moves up; the sample keeps its height.
- (void)showTabs:(NSArray<NSString*>*)names;
// The account's profile photo in the top bar; the gray circle stays until it comes.
- (void)showReaderPhoto:(nullable UIImage*)photo;

// The rest is for the samples. The screen holds their parts, drawn in these colors.
@property (nonatomic, readonly) UIView* screen;
@property (nonatomic, readonly) UIColor* ink;
@property (nonatomic, readonly) UIColor* gray;
@property (nonatomic, readonly) UIColor* ground;
@property (nonatomic, readonly) UIColor* line;
// The app's accent, and whether the selected tab takes it, unless a sample says otherwise.
@property (nonatomic, readonly) UIColor* accent;
@property (nonatomic, readonly) BOOL tintsSelectedTab;
@property (nonatomic, readonly) UIColor* chosen;
// Tabs that share the row evenly, as Home's, or follow each other from the leading edge.
@property (nonatomic, readonly) BOOL spreadsTabs;
// The room under the row: one short Tweet, so that every Tabs page shows a sample of one height.
- (CGFloat)contentHeightForWidth:(CGFloat)width;
// Vector glyphs bake in their color, so each sample draws its own again here, on every change.
- (void)applyTheme;
// Places the sample's parts, its content starting at top.
- (void)layoutScreen:(CGSize)size contentTop:(CGFloat)top rtl:(BOOL)rtl;
@end

NS_ASSUME_NONNULL_END
