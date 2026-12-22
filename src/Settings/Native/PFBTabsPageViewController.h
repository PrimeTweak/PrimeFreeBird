// A page that sets which tabs a screen shows: a sample of that screen, the tabs kept and the hidden ones
// as chips, each tapped to move it, then the hints and Restore to default.

#import <UIKit/UIKit.h>

@class TFNTwitterAccount;

NS_ASSUME_NONNULL_BEGIN

// The sample of the screen, on the page's card.
@protocol PFBTabsPreview
// The account's profile photo in the sample's top bar; the gray circle stays until it comes.
- (void)showReaderPhoto:(nullable UIImage*)photo;
@end

// What each page of tabs gives.
@protocol PFBTabsPage
// The settings that hide the tabs, one per tab, in the tabs' order.
- (NSArray<NSString*>*)tabKeys;
- (NSString*)nameForKey:(NSString*)key;
- (UIView<PFBTabsPreview>*)makePreview;
// Shows these tabs in the sample.
- (void)showKept:(NSArray<NSString*>*)keys;
// The texts of the line under the title, of the kept tabs' group and of the second hint.
- (NSString*)introKey;
- (NSString*)shownTitleKey;
- (NSString*)keepHintKey;
@end

// The base of these pages, whose subclasses are each a PFBTabsPage.
@interface PFBTabsPageViewController : UIViewController
// The signed-in account, whose profile photo the sample shows.
@property (nonatomic, strong, nullable) TFNTwitterAccount* account;
@property (nonatomic, strong, readonly) UIView<PFBTabsPreview>* preview;

// Whether a tab is hidden, whether it may be, and how the choice is stored: by its own setting, with
// at least one tab kept, unless the page says otherwise.
- (BOOL)isTabHidden:(NSString*)key;
- (BOOL)canHideTab:(NSString*)key;
- (void)storeTab:(NSString*)key hidden:(BOOL)hidden;
// Called with the tabs that were just hidden or brought back.
- (void)tabsChanged:(NSSet<NSString*>*)keys;
// YES dims the page while another setting takes over.
- (BOOL)isHeld;
@end

NS_ASSUME_NONNULL_END
