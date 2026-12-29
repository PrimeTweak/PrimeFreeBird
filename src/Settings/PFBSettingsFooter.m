// The foot of the settings root: the How it works link, the name and version, then the credit.

#import "Settings/PFBSettingsFooter.h"
#import "Common/PFBBundle.h"
#import "Settings/PFBModernSettingsTableViewCell.h"
#import "Support/HookHelpers.h"
#import "Support/TwitterChirpFont.h"

// Shared by the Prime tweaks: the link's height, the middle of its line, and the room around
// the name and the credit.
static const CGFloat kPFBFooterLinkHeight = 44;
static const CGFloat kPFBFooterLinkCenter = 25;
static const CGFloat kPFBFooterGap = 8;
static const CGFloat kPFBFooterBottom = 24;
static const CGFloat kPFBFooterMargin = 14;

@interface PFBFooterLink : UIControl
@end

@implementation PFBFooterLink

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.alpha = highlighted ? 0.5 : 1.0;
}

@end

@implementation PFBSettingsFooterView {
    CGFloat _iconCenter;
    CGFloat _titleStart;
    UIImageView* _linkIcon;
    UILabel* _linkTitle;
    UILabel* _credit;
}

- (instancetype)initWithIconCenter:(CGFloat)iconCenter titleStart:(CGFloat)titleStart {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _iconCenter = iconCenter;
        _titleStart = titleStart;
        UIColor* gray = [UIColor tertiaryLabelColor];

        _howItWorks = [[PFBFooterLink alloc] init];
        UIImageSymbolConfiguration* size =
            [UIImageSymbolConfiguration configurationWithPointSize:15
                                                            weight:UIImageSymbolWeightRegular];
        _linkIcon = [[UIImageView alloc]
            initWithImage:PFBTwitterGlyphFor(@"information_circle",
                                             [UIImage systemImageNamed:@"info.circle"
                                                     withConfiguration:size])];
        _linkIcon.tintColor = gray;
        _linkTitle = [[UILabel alloc] init];
        _linkTitle.text = [[PFBBundle sharedBundle] localizedStringForKey:@"HOW_IT_WORKS_TITLE"];
        _linkTitle.font = [TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:15];
        _linkTitle.textColor = gray;
        [_howItWorks addSubview:_linkIcon];
        [_howItWorks addSubview:_linkTitle];
        _howItWorks.isAccessibilityElement = YES;
        _howItWorks.accessibilityLabel = _linkTitle.text;
        _howItWorks.accessibilityTraits = UIAccessibilityTraitButton;
        [self addSubview:_howItWorks];

        NSString* product = @PFB_VERSION_STRING;
        NSMutableAttributedString* text = [[NSMutableAttributedString alloc]
            initWithString:[product stringByAppendingString:
                                        @"\nBased on NeoFreeBird — original work by @nyaathea & @BandarHL"]
                attributes:@{NSFontAttributeName: [TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:12]}];
        [text addAttribute:NSFontAttributeName
                     value:[TwitterChirpFont(TwitterFontStyleBold) fontWithSize:14]
                     range:NSMakeRange(0, product.length)];
        _credit = [[UILabel alloc] init];
        _credit.numberOfLines = 0;
        _credit.attributedText = text;
        _credit.textAlignment = NSTextAlignmentCenter;
        _credit.textColor = gray;
        [self addSubview:_credit];
    }
    return self;
}

- (CGFloat)creditHeightForWidth:(CGFloat)width {
    return ceil([_credit sizeThatFits:CGSizeMake(MAX(0, width - 2 * kPFBFooterMargin), CGFLOAT_MAX)].height);
}

- (CGFloat)heightForWidth:(CGFloat)width {
    return kPFBFooterLinkHeight + kPFBFooterGap + [self creditHeightForWidth:width] + kPFBFooterBottom;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    self.howItWorks.frame = CGRectMake(0, 0, width, kPFBFooterLinkHeight);
    CGSize icon = _linkIcon.image.size;
    _linkIcon.bounds = CGRectMake(0, 0, icon.width, icon.height);
    _linkIcon.center = CGPointMake(rtl ? width - _iconCenter : _iconCenter, kPFBFooterLinkCenter);
    CGFloat titleHeight = ceil(_linkTitle.font.lineHeight);
    CGFloat titleWidth = MAX(0, width - _titleStart - kPFBFooterMargin);
    _linkTitle.frame = CGRectMake(rtl ? kPFBFooterMargin : _titleStart, kPFBFooterLinkCenter - titleHeight / 2,
                                  titleWidth, titleHeight);
    _credit.frame = CGRectMake(kPFBFooterMargin, kPFBFooterLinkHeight + kPFBFooterGap,
                               MAX(0, width - 2 * kPFBFooterMargin), [self creditHeightForWidth:width]);
}

@end

@implementation PFBHowItWorksViewController {
    // The title's key, the text's key and the symbol of each row.
    NSArray<NSArray<NSString*>*>* _entries;
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStylePlain];
    if (self) {
        _entries = @[
            @[@"HOW_IT_WORKS_SWITCHES_TITLE", @"HOW_IT_WORKS_SWITCHES_DETAIL", @"switch.2"],
            @[@"LAB_GROUP_SESSION", @"HOW_IT_WORKS_SESSION_DETAIL", @"globe"],
            @[@"HOW_IT_WORKS_RESTART_TITLE", @"HOW_IT_WORKS_RESTART_DETAIL", @"arrow.clockwise"],
        ];
    }
    return self;
}

// The rows sit on the sheet's own ground and scroll only past its height.
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.allowsSelection = NO;
    self.tableView.alwaysBounceVertical = NO;
    self.tableView.showsVerticalScrollIndicator = NO;
    self.tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.tableView.sectionHeaderTopPadding = 0;
    self.tableView.estimatedSectionHeaderHeight = 0;
    self.tableView.estimatedSectionFooterHeight = 0;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 80;
    [self.tableView registerClass:[PFBModernSettingsTableViewCell class] forCellReuseIdentifier:@"Entry"];
}

- (NSInteger)tableView:(UITableView*)tableView numberOfRowsInSection:(NSInteger)section {
    return _entries.count;
}

- (UITableViewCell*)tableView:(UITableView*)tableView cellForRowAtIndexPath:(NSIndexPath*)indexPath {
    PFBModernSettingsTableViewCell* cell = [tableView dequeueReusableCellWithIdentifier:@"Entry"
                                                                           forIndexPath:indexPath];
    NSArray<NSString*>* entry = _entries[indexPath.row];
    PFBBundle* bundle = [PFBBundle sharedBundle];
    [cell configureWithTitle:[bundle localizedStringForKey:entry[0]]
                    subtitle:[bundle localizedStringForKey:entry[1]]
                        icon:[UIImage systemImageNamed:entry[2]]];
    [cell setShowsChevron:NO];
    cell.backgroundColor = [UIColor clearColor];
    return cell;
}

@end
