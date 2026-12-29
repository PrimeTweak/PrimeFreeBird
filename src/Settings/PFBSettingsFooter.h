// The foot of the settings root: the How it works link, the name and version, then the credit.

#import <UIKit/UIKit.h>
#import "Settings/Native/PFBNativeSettingsSheetController.h"

@interface PFBSettingsFooterView : UIView
// The link lines up with the rows above: its icon in the middle of theirs, its text where their
// titles start.
- (instancetype)initWithIconCenter:(CGFloat)iconCenter titleStart:(CGFloat)titleStart;
@property (nonatomic, strong, readonly) UIControl* howItWorks;
- (CGFloat)heightForWidth:(CGFloat)width;
@end

// The rows of the How it works sheet.
@interface PFBHowItWorksViewController : UITableViewController <PFBNativeSheetRows>
@end
