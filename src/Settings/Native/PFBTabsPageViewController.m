// A page of tabs: its line, the sample on its card, the kept tabs and the hidden ones as two groups of
// chips, two hints, and Twitter's Restore to default on a glass bar in the tab bar's place. A tap moves
// a tab to the other group; the page says which one has to stay.

#import "Settings/Native/PFBTabsPageViewController.h"
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Settings/Native/PFBPreviewView.h"
#import "Settings/Native/PFBShowcase.h"
#import "Settings/PFBModernSettingsPageViewController.h"
#import "Settings/PFBModernSettingsSessionCardCell.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Support/HookHelpers.h"

// The chips of Filters › Languages: 36 pt capsules, 17 pt of room around the name, 8 pt apart.
static const CGFloat kChipHeight = 36.0;
static const CGFloat kChipPadding = 17.0;
static const CGFloat kChipGap = 8.0;
static const CGFloat kChipPlus = 18.0;
static const CGFloat kCardPadding = 12.0;

// MARK: - Chip

// One tab: its name on glass while it is kept; a fine dashed outline over a veil of the page's
// ground, and a plus, once hidden, as the Menu page's tiles.
@interface PFBTabChip : UIControl
@property (nonatomic, copy, readonly) NSString* key;
@property (nonatomic) BOOL shown;
- (instancetype)initWithKey:(NSString*)key name:(NSString*)name;
- (CGFloat)fittingWidth;
- (void)applyTheme;
@end

@implementation PFBTabChip {
    PFBShowcaseSurface* _surface;
    CAShapeLayer* _outline;
    UIImageView* _plus;
    UILabel* _name;
}

- (instancetype)initWithKey:(NSString*)key name:(NSString*)name {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _key = [key copy];
        _surface = [[PFBShowcaseSurface alloc] initWithCornerRadius:-1];
        _surface.userInteractionEnabled = NO;
        [self addSubview:_surface];
        _outline = [CAShapeLayer layer];
        _outline.lineWidth = 0.75;
        _outline.lineDashPattern = @[ @4, @4 ];
        [self.layer addSublayer:_outline];
        _plus = [[UIImageView alloc] init];
        _plus.contentMode = UIViewContentModeCenter;
        _name = [[UILabel alloc] init];
        _name.text = name;
        for (UIView* part in @[ _plus, _name ]) {
            part.userInteractionEnabled = NO;
            [self addSubview:part];
        }
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = name;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        _shown = YES;
        [self applyTheme];
    }
    return self;
}

- (void)setShown:(BOOL)shown {
    _shown = shown;
    [self applyTheme];
    [self setNeedsLayout];
}

- (void)applyTheme {
    UIColor* ink = _shown ? PFBSettingsTextColor() : [PFBSettingsSubtitleColor() colorWithAlphaComponent:0.65];
    _name.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:15]);
    _name.textColor = ink;
    _surface.alpha = _shown ? 1.0 : 0.0;
    _outline.opacity = _shown ? 0.0 : 1.0;
    _outline.strokeColor = [PFBSettingsSubtitleColor() colorWithAlphaComponent:0.3].CGColor;
    _outline.fillColor =
        [[[PFBPalette currentBackgroundColor] colorWithAlphaComponent:0.6] resolvedColorWithTraitCollection:self.traitCollection]
            .CGColor;
    _plus.hidden = _shown;
    _plus.image = [UIImage systemImageNamed:@"plus"
                          withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12
                                                                                            weight:UIImageSymbolWeightMedium]];
    _plus.tintColor = ink;
    self.accessibilityValue = [[PFBBundle sharedBundle] localizedStringForKey:_shown ? @"SIDEBAR_ITEM_SHOWN" : @"SIDEBAR_ITEM_HIDDEN"];
}

- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self applyTheme];
}

- (CGFloat)fittingWidth {
    CGFloat name = ceil([_name sizeThatFits:CGSizeMake(CGFLOAT_MAX, kChipHeight)].width);
    return name + 2 * kChipPadding + (_shown ? 0 : kChipPlus);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect bounds = self.bounds;
    CGFloat width = CGRectGetWidth(bounds);
    CGFloat height = CGRectGetHeight(bounds);
    _surface.frame = bounds;
    _outline.frame = bounds;
    _outline.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(bounds, 0.375, 0.375) cornerRadius:height / 2.0].CGPath;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat start = kChipPadding;
    CGRect plus = CGRectMake(start - 4.0, 0, kChipPlus, height);
    if (!_shown) {
        start += kChipPlus;
    }
    CGRect name = CGRectMake(start, 0, MAX(0, width - start - kChipPadding), height);
    if (rtl) {
        plus.origin.x = width - CGRectGetMaxX(plus);
        name.origin.x = width - CGRectGetMaxX(name);
    }
    _plus.frame = plus;
    _name.frame = name;
}

// A press shrinks the chip a little, as the page's capsules do.
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:0.15
                     animations:^{
                       self.transform = highlighted ? CGAffineTransformMakeScale(0.96, 0.96) : CGAffineTransformIdentity;
                     }];
}

@end

// MARK: - Page

// A group's title and its count, over its card.
@interface PFBTabsGroup : NSObject
@property (nonatomic, strong) UILabel* title;
@property (nonatomic, strong) UILabel* count;
@property (nonatomic, strong) UIView* card;
@end

@implementation PFBTabsGroup
@end

@interface PFBTabsPageViewController ()
@property (nonatomic, strong) UIScrollView* scroll;
@property (nonatomic, strong) UILabel* introLabel;
@property (nonatomic, strong) UIView* previewCard;
@property (nonatomic, strong) PFBPreviewView* preview;
@property (nonatomic, strong) PFBTabsGroup* shownGroup;
@property (nonatomic, strong) PFBTabsGroup* hiddenGroup;
@property (nonatomic, strong) NSArray<PFBTabChip*>* chips;
@property (nonatomic, copy) NSArray<PFBShowcaseHintRow*>* hints;
@property (nonatomic, strong) PFBShowcaseButton* resetCapsule;
@property (nonatomic, strong) UISelectionFeedbackGenerator* feedback;
@property (nonatomic, strong) UINotificationFeedbackGenerator* refusal;
@end

@implementation PFBTabsPageViewController

// The page itself, as the one that gives its tabs.
- (id<PFBTabsPage>)page {
    return (id<PFBTabsPage>)self;
}

- (PFBTabsGroup*)groupTitled:(NSString*)key {
    PFBTabsGroup* group = [[PFBTabsGroup alloc] init];
    group.title = [[UILabel alloc] init];
    group.title.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:15]);
    group.title.text = [[PFBBundle sharedBundle] localizedStringForKey:key];
    group.count = [[UILabel alloc] init];
    group.count.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:15]);
    group.card = PFBShowcaseCard();
    for (UIView* part in @[ group.card, group.title, group.count ]) {
        [self.scroll addSubview:part];
    }
    return group;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    PFBBundle* bundle = [PFBBundle sharedBundle];
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.scroll = [[UIScrollView alloc] initWithFrame:self.view.bounds];
    self.scroll.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.scroll.alwaysBounceVertical = YES;
    self.scroll.showsVerticalScrollIndicator = NO;
    [self.view addSubview:self.scroll];

    self.introLabel = PFBShowcaseIntroLabel();
    [self.scroll addSubview:self.introLabel];
    self.previewCard = PFBShowcaseCard();
    self.preview = [self.page makePreview];
    [self.previewCard addSubview:self.preview];
    [self.scroll addSubview:self.previewCard];
    __weak PFBPreviewView* preview = self.preview;
    [PFBModernSettingsSessionCardCell fetchAvatarFromURL:self.account ? PFBAccountAvatarURL(self.account) : nil
                                              completion:^(UIImage* photo) {
                                                [preview showReaderPhoto:photo];
                                              }];
    self.shownGroup = [self groupTitled:[self.page shownTitleKey]];
    self.hiddenGroup = [self groupTitled:@"SIDEBAR_SECTION_HIDDEN"];

    NSMutableArray<PFBTabChip*>* chips = [NSMutableArray array];
    for (NSString* key in [self.page tabKeys]) {
        PFBTabChip* chip = [[PFBTabChip alloc] initWithKey:key name:[self.page nameForKey:key]];
        [chip addTarget:self action:@selector(chipTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.scroll addSubview:chip];
        [chips addObject:chip];
    }
    self.chips = chips;

    self.hints = @[
        [[PFBShowcaseHintRow alloc] initWithSymbol:@"hand.tap" text:[bundle localizedStringForKey:@"EXPLORE_TABS_HINT_TAP"]],
        [[PFBShowcaseHintRow alloc] initWithSymbol:@"eye.slash" text:[bundle localizedStringForKey:[self.page keepHintKey]]],
    ];
    for (PFBShowcaseHintRow* hint in self.hints) {
        [self.scroll addSubview:hint];
    }

    self.resetCapsule = [PFBShowcaseButton buttonWithStyle:PFBShowcaseButtonStyleGlass];
    self.resetCapsule.label = [bundle localizedTwitterStringForKey:@"SUBSCRIPTION_TAB_CUSTOMIZATION_RESTORE_BUTTON_TITLE"];
    self.resetCapsule.labelFont = PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:17]);
    [self.resetCapsule addTarget:self action:@selector(resetToDefault) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.resetCapsule];
    self.feedback = [[UISelectionFeedbackGenerator alloc] init];
    self.refusal = [[UINotificationFeedbackGenerator alloc] init];

    [self refreshStates];
    [self applyColors];
}

// Each chip as stored, the sample with the tabs kept, and the page dimmed while it is held.
- (void)refreshStates {
    NSMutableArray<NSString*>* kept = [NSMutableArray array];
    for (PFBTabChip* chip in self.chips) {
        chip.shown = ![self isTabHidden:chip.key];
        if (chip.shown) {
            [kept addObject:chip.key];
        }
    }
    [self.page showKept:kept];
    BOOL held = [self isHeld];
    self.introLabel.text = [[PFBBundle sharedBundle] localizedStringForKey:[self.page introKey]];
    NSArray<UIView*>* fixedParts = @[ self.previewCard, self.resetCapsule ];
    for (UIView* part in [fixedParts arrayByAddingObjectsFromArray:self.chips]) {
        part.alpha = held ? 0.4 : 1.0;
        part.userInteractionEnabled = !held;
    }
}

- (BOOL)isTabHidden:(NSString*)key {
    return [PFBSettings boolForKey:key];
}

- (BOOL)canHideTab:(NSString*)key {
    NSUInteger kept = 0;
    for (PFBTabChip* chip in self.chips) {
        kept += chip.shown ? 1 : 0;
    }
    return kept > 1;
}

- (void)storeTab:(NSString*)key hidden:(BOOL)hidden {
    [[NSUserDefaults standardUserDefaults] setBool:hidden forKey:key];
}

- (void)tabsChanged:(NSSet<NSString*>*)keys {
}

- (BOOL)isHeld {
    return NO;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStates];
    [self.view setNeedsLayout];
}

// Twitter's tab bar settles once the page is in: the capsule is placed again then.
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.view setNeedsLayout];
}

// Runs a change of the stored tabs, tells the page which ones it moved, then slides the chips.
- (void)changeTabs:(void (^)(void))change {
    NSMutableSet<NSString*>* moved = [NSMutableSet set];
    change();
    for (PFBTabChip* chip in self.chips) {
        if (chip.shown == [self isTabHidden:chip.key]) {
            [moved addObject:chip.key];
        }
    }
    [self.feedback selectionChanged];
    [self tabsChanged:moved];
    [UIView animateWithDuration:0.5
                          delay:0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.2
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                       [self refreshStates];
                       [self layoutPage];
                       [self.preview layoutIfNeeded];
                     }
                     completion:nil];
}

// A tab that has to stay does not move: its chip shakes instead, as the hint under it says.
- (void)chipTapped:(PFBTabChip*)chip {
    if (chip.shown && ![self canHideTab:chip.key]) {
        [self.refusal notificationOccurred:UINotificationFeedbackTypeWarning];
        CAKeyframeAnimation* nudge = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
        nudge.values = @[ @0, @(-4), @4, @(-2), @0 ];
        nudge.duration = 0.32;
        [chip.layer addAnimation:nudge forKey:@"pfbRefuse"];
        return;
    }
    [self.scroll bringSubviewToFront:chip];
    [self changeTabs:^{
      [self storeTab:chip.key hidden:chip.shown];
    }];
}

// The tweak's defaults again, as on a fresh install.
- (void)resetToDefault {
    [self changeTabs:^{
      for (NSString* key in [self.page tabKeys]) {
          [[NSUserDefaults standardUserDefaults] removeObjectForKey:key];
      }
    }];
}

- (void)applyColors {
    self.view.backgroundColor = [PFBPalette currentBackgroundColor];
    self.introLabel.textColor = PFBSettingsSubtitleColor();
    for (PFBTabsGroup* group in @[ self.shownGroup, self.hiddenGroup ]) {
        group.title.textColor = PFBSettingsTextColor();
        group.count.textColor = PFBSettingsSubtitleColor();
    }
}

- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if ([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
        [self applyColors];
    }
}

// One group at the given height: its title and count, then its chips flowed from the leading edge
// on its card, mirrored right to left. An empty group folds away. Returns the height below it.
- (CGFloat)layoutGroup:(PFBTabsGroup*)group chips:(NSArray<PFBTabChip*>*)chips top:(CGFloat)top {
    CGFloat width = CGRectGetWidth(self.scroll.bounds);
    CGFloat side = 20.0;
    CGFloat inner = MAX(0, width - 2 * side);
    BOOL rtl = self.view.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    group.count.text = [NSNumberFormatter localizedStringFromNumber:@(chips.count) numberStyle:NSNumberFormatterNoStyle];
    CGFloat headerHeight = ceil(group.title.font.lineHeight);
    CGFloat countWidth = ceil([group.count sizeThatFits:CGSizeMake(inner, headerHeight)].width);
    CGRect title = CGRectMake(side + 4.0, top, MAX(0, inner - 16.0 - countWidth), headerHeight);
    CGRect count = CGRectMake(side + inner - 4.0 - countWidth, top, countWidth, headerHeight);
    if (rtl) {
        title.origin.x = width - CGRectGetMaxX(title);
        count.origin.x = width - CGRectGetMaxX(count);
    }
    group.title.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    group.title.frame = title;
    group.count.frame = count;

    CGFloat cardTop = top + headerHeight + 10.0;
    CGFloat room = MAX(0, inner - 2 * kCardPadding);
    CGFloat x = 0;
    CGFloat y = 0;
    for (PFBTabChip* chip in chips) {
        CGFloat chipWidth = MIN(room, [chip fittingWidth]);
        if (x > 0 && x + chipWidth > room) {
            x = 0;
            y += kChipHeight + kChipGap;
        }
        CGRect frame = CGRectMake(side + kCardPadding + x, cardTop + kCardPadding + y, chipWidth, kChipHeight);
        if (rtl) {
            frame.origin.x = width - CGRectGetMaxX(frame);
        }
        chip.bounds = CGRectMake(0, 0, chipWidth, kChipHeight);
        chip.center = CGPointMake(CGRectGetMidX(frame), CGRectGetMidY(frame));
        x += chipWidth + kChipGap;
    }
    CGFloat cardHeight = chips.count ? 2 * kCardPadding + y + kChipHeight : 0;
    group.card.frame = CGRectMake(side, cardTop, inner, cardHeight);
    CGFloat alpha = chips.count ? 1.0 : 0.0;
    group.title.alpha = alpha;
    group.count.alpha = alpha;
    group.card.alpha = alpha;
    return chips.count ? CGRectGetMaxY(group.card.frame) + 24.0 : top;
}

- (void)layoutPage {
    CGFloat width = CGRectGetWidth(self.scroll.bounds);
    CGFloat side = 20.0;
    CGFloat inner = MAX(0, width - 2 * side);
    CGFloat introHeight = ceil([self.introLabel sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
    self.introLabel.frame = CGRectMake(side, 12.0, inner, introHeight);
    CGFloat previewHeight = [self.preview sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height;
    self.preview.frame = CGRectMake(0, 0, inner, previewHeight);
    self.previewCard.frame = CGRectMake(side, CGRectGetMaxY(self.introLabel.frame) + 20.0, inner, previewHeight);
    NSMutableArray<PFBTabChip*>* shown = [NSMutableArray array];
    NSMutableArray<PFBTabChip*>* hidden = [NSMutableArray array];
    for (PFBTabChip* chip in self.chips) {
        [(chip.shown ? shown : hidden) addObject:chip];
    }
    CGFloat bottom = [self layoutGroup:self.shownGroup chips:shown top:CGRectGetMaxY(self.previewCard.frame) + 24.0];
    bottom = [self layoutGroup:self.hiddenGroup chips:hidden top:bottom];
    bottom = PFBShowcaseLayoutHints(self.hints, bottom, width);
    self.scroll.contentSize = CGSizeMake(width, bottom + 24.0);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutPage];

    // The page scrolls under the glass bar and stops clear of it.
    self.resetCapsule.frame = PFBShowcaseDockFrame(self.view);
    UIEdgeInsets insets = self.scroll.contentInset;
    insets.bottom = MAX(0, CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom -
                               CGRectGetMinY(self.resetCapsule.frame) + 16.0);
    if (fabs(insets.bottom - self.scroll.contentInset.bottom) > 0.5) {
        self.scroll.contentInset = insets;
    }
}

@end
