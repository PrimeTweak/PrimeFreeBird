// The Menu page: a bar between the account menu and History's tabs, its line, the items shown and
// the hidden ones as two groups of glass tiles, hints, and Twitter's Restore to default on a glass
// bar in the tab bar's place. A tap moves an item to the other group.

#import "Features/Appearance/Sidebar/PFBSidebarViewController.h"
#import "Common/PFBBundle.h"
#import "Features/Appearance/Sidebar/PFBHistoryTabs.h"
#import "Features/Appearance/Sidebar/PFBSidebarItems.h"
#import "Settings/Native/PFBShowcase.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Support/Helpers.h"
#import "Support/HookHelpers.h"
#import "Support/TWHeaders.h"

static const CGFloat kTileHeight = 92.0;
static const NSUInteger kTileColumns = 3;
static const CGFloat kTileGap = 10.0;
static const CGFloat kTileInset = 14.0;
static const CGFloat kCardPadding = 12.0;
static const CGFloat kMarkSize = 24.0;
static const CGFloat kTileRadius = 22.0;

// MARK: - Tile

// One item: Twitter's glyph and name on glass with a filled check while it is shown; a fine
// dashed outline over a veil of the page's ground, and a plus, once hidden.
@interface PFBSidebarTile : UIControl
@property (nonatomic, readonly) NSInteger item;  // a sidebar panel, or a History tab
@property (nonatomic) BOOL shown;
- (instancetype)initWithItem:(NSInteger)item name:(NSString*)name glyph:(NSString*)glyph symbol:(NSString*)symbol;
- (void)applyTheme;
@end

@implementation PFBSidebarTile {
    PFBShowcaseSurface* _surface;
    CAShapeLayer* _outline;
    UIImageView* _glyph;
    UIView* _mark;
    UIImageView* _sign;
    UILabel* _name;
    NSString* _glyphName;
    NSString* _symbolName;
}

- (instancetype)initWithItem:(NSInteger)item name:(NSString*)name glyph:(NSString*)glyph symbol:(NSString*)symbol {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _item = item;
        _surface = [[PFBShowcaseSurface alloc] initWithCornerRadius:kTileRadius];
        _surface.userInteractionEnabled = NO;
        [self addSubview:_surface];
        _outline = [CAShapeLayer layer];
        _outline.lineWidth = 0.75;
        _outline.lineDashPattern = @[ @4, @4 ];
        [self.layer addSublayer:_outline];
        _glyph = [[UIImageView alloc] init];
        _glyph.contentMode = UIViewContentModeScaleAspectFit;
        _mark = [[UIView alloc] init];
        _mark.layer.cornerRadius = kMarkSize / 2.0;
        _sign = [[UIImageView alloc] init];
        _sign.contentMode = UIViewContentModeCenter;
        [_mark addSubview:_sign];
        _name = [[UILabel alloc] init];
        _name.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleBold) fontWithSize:16]);
        _name.adjustsFontSizeToFitWidth = YES;
        _name.minimumScaleFactor = 0.75;
        _name.text = name;
        _glyphName = glyph;
        _symbolName = symbol;
        for (UIView* part in @[ _glyph, _mark, _name ]) {
            part.userInteractionEnabled = NO;
            [self addSubview:part];
        }
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = _name.text;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        _shown = YES;
        [self applyTheme];
    }
    return self;
}

- (void)applyTheme {
    UIImage* glyph = nil;
    if (_glyphName.length && [UIImage respondsToSelector:@selector(tfn_vectorImageNamed:fitsSize:fillColor:)]) {
        glyph = [UIImage tfn_vectorImageNamed:_glyphName fitsSize:CGSizeMake(24, 24) fillColor:[UIColor blackColor]];
    }
    _glyph.image = [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] ?: [UIImage systemImageNamed:_symbolName];
    [self applyState];
}

- (void)setShown:(BOOL)shown {
    _shown = shown;
    [self applyState];
}

// Shown: glass, ink and the check on the accent. Hidden: the dashed outline and the veil,
// ink at 65 % and a plus in a fine ring.
- (void)applyState {
    UIColor* ink = _shown ? PFBSettingsTextColor() : [PFBSettingsSubtitleColor() colorWithAlphaComponent:0.65];
    _glyph.tintColor = ink;
    _name.textColor = ink;
    _surface.alpha = _shown ? 1.0 : 0.0;
    _outline.opacity = _shown ? 0.0 : 1.0;
    _outline.strokeColor = [PFBSettingsSubtitleColor() colorWithAlphaComponent:0.3].CGColor;
    _outline.fillColor =
        [[[PFBPalette currentBackgroundColor] colorWithAlphaComponent:0.6] resolvedColorWithTraitCollection:self.traitCollection]
            .CGColor;
    _mark.backgroundColor = _shown ? PFBBrandAccentColor() : [UIColor clearColor];
    _mark.layer.borderWidth = _shown ? 0.0 : 1.0;
    _mark.layer.borderColor = [[UIColor separatorColor] resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    _sign.image = [UIImage systemImageNamed:_shown ? @"checkmark" : @"plus"
                          withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11
                                                                                            weight:UIImageSymbolWeightBold]];
    _sign.tintColor = _shown ? [UIColor whiteColor] : ink;
    self.accessibilityValue = [[PFBBundle sharedBundle] localizedStringForKey:_shown ? @"SIDEBAR_ITEM_SHOWN" : @"SIDEBAR_ITEM_HIDDEN"];
}

- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self applyTheme];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    CGFloat height = CGRectGetHeight(self.bounds);
    _surface.frame = self.bounds;
    _outline.frame = self.bounds;
    _outline.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.bounds, 0.375, 0.375) cornerRadius:kTileRadius].CGPath;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat textWidth = MAX(0, width - 2 * kTileInset);
    CGRect glyph = CGRectMake(kTileInset, kTileInset, 24, 24);
    CGRect mark = CGRectMake(width - kTileInset - kMarkSize, kTileInset, kMarkSize, kMarkSize);
    // A name of several words too wide for one line takes two; a single word shrinks instead.
    CGFloat line = ceil(_name.font.lineHeight);
    CGFloat fullWidth = ceil([_name.text sizeWithAttributes:@{NSFontAttributeName : _name.font}].width);
    BOOL wraps = fullWidth > textWidth && [_name.text containsString:@" "];
    _name.numberOfLines = wraps ? 2 : 1;
    CGFloat nameHeight = wraps ? 2 * line : line;
    CGRect name = CGRectMake(kTileInset, height - kTileInset - nameHeight, textWidth, nameHeight);
    if (rtl) {
        glyph.origin.x = width - CGRectGetMaxX(glyph);
        mark.origin.x = width - CGRectGetMaxX(mark);
    }
    _name.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    _glyph.frame = glyph;
    _mark.frame = mark;
    _sign.frame = _mark.bounds;
    _name.frame = name;
}

// A press shrinks the tile a little, as the page's capsules do.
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
@interface PFBSidebarGroup : NSObject
@property (nonatomic, strong) UILabel* title;
@property (nonatomic, strong) UILabel* count;
@property (nonatomic, strong) UIView* card;
@end

@implementation PFBSidebarGroup
@end

@interface PFBSidebarViewController ()
@property (nonatomic, strong) UIScrollView* scroll;
@property (nonatomic, strong) UISegmentedControl* modeControl;
@property (nonatomic, strong) UILabel* introLabel;
@property (nonatomic, strong) PFBSidebarGroup* shownGroup;
@property (nonatomic, strong) PFBSidebarGroup* hiddenGroup;
@property (nonatomic, strong) NSArray<PFBSidebarTile*>* tiles;
@property (nonatomic, strong) NSArray<PFBSidebarTile*>* historyTiles;
@property (nonatomic, strong) PFBShowcaseButton* resetCapsule;
@property (nonatomic, strong) UISelectionFeedbackGenerator* feedback;
@property (nonatomic, copy) NSArray<PFBShowcaseHintRow*>* hints;
@end

@implementation PFBSidebarViewController

- (PFBSidebarGroup*)groupTitled:(NSString*)key {
    PFBSidebarGroup* group = [[PFBSidebarGroup alloc] init];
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
    // No scroll indicator, as on the settings pages.
    self.scroll.showsVerticalScrollIndicator = NO;
    [self.view addSubview:self.scroll];

    // A system segment, as on the Filters page: it names a place, not a setting.
    self.modeControl = [[UISegmentedControl alloc] initWithItems:@[
        [bundle localizedStringForKey:@"SIDEBAR_EDITOR_NAVIGATION_TITLE"],
        [bundle localizedTwitterStringForKey:@"ACTIVITY_HISTORY_TITLE"]
    ]];
    self.modeControl.selectedSegmentIndex = 0;
    [self.modeControl addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    [self.scroll addSubview:self.modeControl];
    self.introLabel = PFBShowcaseIntroLabel();
    [self.scroll addSubview:self.introLabel];
    self.shownGroup = [self groupTitled:@"SIDEBAR_SECTION_SHOWN"];
    self.hiddenGroup = [self groupTitled:@"SIDEBAR_SECTION_HIDDEN"];
    // Under the tiles: a tap moves an item, and, for the menu, Grok's tile is the same choice as
    // Hide menu shortcut.
    self.hints = @[
        [[PFBShowcaseHintRow alloc] initWithSymbol:@"hand.tap" text:[bundle localizedStringForKey:@"SIDEBAR_HINT_TAP"]],
        [[PFBShowcaseHintRow alloc] initWithTwitterGlyph:[PFBSidebarItems glyphForPanel:PFBSidebarGrokPanel] ?: @"grok_stroke"
                                          fallbackSymbol:@"sparkles"
                                                    text:[bundle localizedStringForKey:@"SIDEBAR_HINT_GROK"]],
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

    [self buildTiles];
    [self buildHistoryTiles];
    [self applyMode];
    [self applyColors];
}

- (BOOL)showsHistory {
    return self.modeControl.selectedSegmentIndex == 1;
}

- (PFBSidebarTile*)tileForItem:(NSInteger)item name:(NSString*)name glyph:(NSString*)glyph symbol:(NSString*)symbol {
    PFBSidebarTile* tile = [[PFBSidebarTile alloc] initWithItem:item name:name glyph:glyph symbol:symbol];
    [tile addTarget:self action:@selector(tileTapped:) forControlEvents:UIControlEventTouchUpInside];
    [self.scroll addSubview:tile];
    return tile;
}

// The tiles are built as the page opens, in the sidebar's order; a tap moves one to the other
// group, where it keeps that order.
- (void)buildTiles {
    for (PFBSidebarTile* tile in self.tiles) {
        [tile removeFromSuperview];
    }
    // The tab bar's panels are known once the sidebar has asked for them.
    if (![PFBSidebarItems tabPanelIDs].count) {
        PFBDashRefresh();
    }
    NSMutableArray<PFBSidebarTile*>* tiles = [NSMutableArray array];
    for (NSNumber* panel in [PFBSidebarItems panelsForPage]) {
        [tiles addObject:[self tileForItem:panel.integerValue
                                      name:[PFBSidebarItems nameForPanel:panel.integerValue]
                                     glyph:[PFBSidebarItems glyphForPanel:panel.integerValue]
                                    symbol:@"circle.grid.2x2"]];
    }
    self.tiles = tiles;
    [self refreshStates];
    [self.view setNeedsLayout];
}

// History's tabs, in History's order; Bookmarks is not among them.
- (void)buildHistoryTiles {
    NSMutableArray<PFBSidebarTile*>* tiles = [NSMutableArray array];
    for (NSNumber* tab in [PFBHistoryTabs tabs]) {
        [tiles addObject:[self tileForItem:tab.integerValue
                                      name:[PFBHistoryTabs nameForTab:tab.integerValue]
                                     glyph:[PFBHistoryTabs glyphForTab:tab.integerValue]
                                    symbol:[PFBHistoryTabs symbolForTab:tab.integerValue]]];
    }
    self.historyTiles = tiles;
}

- (void)refreshStates {
    for (PFBSidebarTile* tile in self.tiles) {
        tile.shown = ![PFBSidebarItems isHidden:tile.item];
    }
    for (PFBSidebarTile* tile in self.historyTiles) {
        tile.shown = ![PFBHistoryTabs isHidden:tile.item];
    }
}

// The bar's place: its line, its group's title, its tiles and its hints.
- (void)applyMode {
    BOOL history = [self showsHistory];
    PFBBundle* bundle = [PFBBundle sharedBundle];
    self.introLabel.text = [bundle localizedStringForKey:history ? @"HISTORY_EDITOR_DETAIL" : @"SIDEBAR_EDITOR_DETAIL"];
    self.shownGroup.title.text = [bundle localizedStringForKey:history ? @"HISTORY_SECTION_SHOWN" : @"SIDEBAR_SECTION_SHOWN"];
    for (PFBSidebarTile* tile in self.tiles) {
        tile.hidden = history;
    }
    for (PFBSidebarTile* tile in self.historyTiles) {
        tile.hidden = !history;
    }
    self.hints.lastObject.hidden = history;
}

- (void)modeChanged {
    [UIView transitionWithView:self.scroll
                      duration:0.2
                       options:UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction
                    animations:^{
                      [self applyMode];
                      [self layoutPage];
                    }
                    completion:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshStates];
    [self.view setNeedsLayout];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.view setNeedsLayout];
}

- (void)moveTilesAnimated:(void (^)(void))change {
    [UIView animateWithDuration:0.5
                          delay:0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.2
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                       change();
                       [self layoutPage];
                     }
                     completion:nil];
}

- (void)tileTapped:(PFBSidebarTile*)tile {
    BOOL show = !tile.shown;
    [self.feedback selectionChanged];
    if ([self.historyTiles containsObject:tile]) {
        [PFBHistoryTabs setTab:tile.item hidden:!show];
    } else {
        [PFBSidebarItems setPanel:tile.item hidden:!show];
    }
    [self.scroll bringSubviewToFront:tile];
    [self moveTilesAnimated:^{
      tile.shown = show;
    }];
}

// Twitter's Restore to default, for the place the bar shows.
- (void)resetToDefault {
    if ([self showsHistory]) {
        [PFBHistoryTabs resetToDefault];
    } else {
        [PFBSidebarItems resetToDefault];
    }
    [self.feedback selectionChanged];
    [self moveTilesAnimated:^{
      [self refreshStates];
    }];
}

- (void)applyColors {
    self.view.backgroundColor = [PFBPalette currentBackgroundColor];
    self.introLabel.textColor = PFBSettingsSubtitleColor();
    for (PFBSidebarGroup* group in @[ self.shownGroup, self.hiddenGroup ]) {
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

// One group at the given height: its title and count, then its tiles three to a row on its card,
// mirrored right to left. An empty group folds away. Returns the height below it.
- (CGFloat)layoutGroup:(PFBSidebarGroup*)group tiles:(NSArray<PFBSidebarTile*>*)tiles top:(CGFloat)top {
    CGFloat width = CGRectGetWidth(self.scroll.bounds);
    CGFloat side = 20.0;
    CGFloat inner = MAX(0, width - 2 * side);
    BOOL rtl = self.view.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    group.count.text = [NSNumberFormatter localizedStringFromNumber:@(tiles.count) numberStyle:NSNumberFormatterNoStyle];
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

    CGFloat tileWidth = floor((inner - 2 * kCardPadding - (kTileColumns - 1) * kTileGap) / kTileColumns);
    NSUInteger rows = (tiles.count + kTileColumns - 1) / kTileColumns;
    CGFloat cardTop = top + headerHeight + 10.0;
    CGFloat cardHeight = rows ? 2 * kCardPadding + rows * kTileHeight + (rows - 1) * kTileGap : 0;
    group.card.frame = CGRectMake(side, cardTop, inner, cardHeight);
    for (NSUInteger index = 0; index < tiles.count; index++) {
        NSUInteger column = rtl ? kTileColumns - 1 - index % kTileColumns : index % kTileColumns;
        CGFloat x = side + kCardPadding + column * (tileWidth + kTileGap);
        CGFloat y = cardTop + kCardPadding + (index / kTileColumns) * (kTileHeight + kTileGap);
        tiles[index].bounds = CGRectMake(0, 0, tileWidth, kTileHeight);
        tiles[index].center = CGPointMake(x + tileWidth / 2.0, y + kTileHeight / 2.0);
    }
    CGFloat alpha = tiles.count ? 1.0 : 0.0;
    group.title.alpha = alpha;
    group.count.alpha = alpha;
    group.card.alpha = alpha;
    return tiles.count ? CGRectGetMaxY(group.card.frame) + 24.0 : top;
}

- (void)layoutPage {
    CGFloat width = CGRectGetWidth(self.scroll.bounds);
    CGFloat side = 20.0;
    CGFloat inner = MAX(0, width - 2 * side);
    self.modeControl.frame = CGRectMake(side, 12.0, inner, 32.0);
    CGFloat introHeight = ceil([self.introLabel sizeThatFits:CGSizeMake(inner, CGFLOAT_MAX)].height);
    self.introLabel.frame = CGRectMake(side, CGRectGetMaxY(self.modeControl.frame) + 14.0, inner, introHeight);
    BOOL history = [self showsHistory];
    NSMutableArray<PFBSidebarTile*>* shown = [NSMutableArray array];
    NSMutableArray<PFBSidebarTile*>* hidden = [NSMutableArray array];
    for (PFBSidebarTile* tile in history ? self.historyTiles : self.tiles) {
        if (tile.shown) {
            [shown addObject:tile];
        } else {
            [hidden addObject:tile];
        }
    }
    CGFloat bottom = [self layoutGroup:self.shownGroup tiles:shown top:CGRectGetMaxY(self.introLabel.frame) + 20.0];
    bottom = [self layoutGroup:self.hiddenGroup tiles:hidden top:bottom];
    bottom = PFBShowcaseLayoutHints(history ? @[ self.hints.firstObject ] : self.hints, bottom, width);
    self.scroll.contentSize = CGSizeMake(width, bottom + 24.0);
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self layoutPage];

    // The tiles scroll under the glass bar and stop clear of it.
    self.resetCapsule.frame = PFBShowcaseDockFrame(self.view);
    UIEdgeInsets insets = self.scroll.contentInset;
    insets.bottom = MAX(0, CGRectGetMaxY(self.view.bounds) - self.view.safeAreaInsets.bottom -
                               CGRectGetMinY(self.resetCapsule.frame) + 16.0);
    if (fabs(insets.bottom - self.scroll.contentInset.bottom) > 0.5) {
        self.scroll.contentInset = insets;
    }
}

@end
