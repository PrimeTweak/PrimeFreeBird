// The Accent page's sample: Home with its tab bar, in the color being chosen.

#import "Features/Appearance/ThemeColor/PFBAccentPreviewView.h"
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Settings/Native/PFBShowcase.h"

// The tab bar, which the compose button's size matches, and Home's dot.
static const CGFloat kPFBPreviewBarHeight = 56.0;
static const CGFloat kPFBPreviewDot = 9.0;

@implementation PFBAccentPreviewView {
    PFBShowcaseSurface* _bar;
    UIView* _pill;
    NSArray<UIImageView*>* _tabs;
    UIView* _dot;
    UIView* _compose;
    UIImageView* _composeGlyph;
    UIColor* _accent;
    BOOL _tintsSelectedTab;
    BOOL _tintsLogo;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _bar = [[PFBShowcaseSurface alloc] initWithCornerRadius:-1];
        _pill = [[UIView alloc] init];
        [_bar.contentView addSubview:_pill];
        NSMutableArray<UIImageView*>* tabs = [NSMutableArray array];
        for (NSUInteger i = 0; i < 4; i++) {
            UIImageView* tab = [[UIImageView alloc] init];
            tab.contentMode = UIViewContentModeCenter;
            [_bar.contentView addSubview:tab];
            [tabs addObject:tab];
        }
        _tabs = tabs;
        _dot = [[UIView alloc] init];
        _dot.layer.borderWidth = 1.5;
        _dot.layer.cornerRadius = kPFBPreviewDot / 2.0;
        [_bar.contentView addSubview:_dot];
        _compose = [[UIView alloc] init];
        _compose.layer.cornerRadius = kPFBPreviewBarHeight / 2.0;
        _compose.layer.shadowOpacity = 0.3f;
        _compose.layer.shadowRadius = 8.0;
        _compose.layer.shadowOffset = CGSizeMake(0, 3);
        _composeGlyph = [[UIImageView alloc] init];
        _composeGlyph.contentMode = UIViewContentModeCenter;
        [_compose addSubview:_composeGlyph];
        [self.screen addSubview:_bar];
        [self.screen addSubview:_compose];
        self.showsFilters = YES;
        self.tweet = [[PFBBundle sharedBundle] localizedStringForKey:@"THEME_PREVIEW_TWEET"];
    }
    return self;
}

- (void)applyAccent:(UIColor*)accent tintsSelectedTab:(BOOL)tintsSelectedTab tintsLogo:(BOOL)tintsLogo {
    _accent = accent;
    _tintsSelectedTab = tintsSelectedTab;
    _tintsLogo = tintsLogo;
    [self applyTheme];
}

- (UIColor*)accent {
    return [_accent ?: [UIColor systemBlueColor] resolvedColorWithTraitCollection:self.traitCollection];
}

- (BOOL)tintsSelectedTab {
    return _tintsSelectedTab;
}

- (BOOL)tintsLogo {
    return _tintsLogo;
}

- (NSInteger)tweetLines {
    return 0;
}

- (void)applyTheme {
    [super applyTheme];
    UIColor* accent = self.accent;
    _pill.backgroundColor = [UIColor tertiarySystemFillColor];
    NSArray<NSString*>* glyphs = @[ @"home", @"search_stroke", @"notifications_stroke", @"chat_bubble_stroke" ];
    for (NSUInteger i = 0; i < _tabs.count; i++) {
        _tabs[i].image = PFBPreviewGlyph(glyphs[i], kPFBPreviewGlyph, i == 0 ? self.chosen : self.ink);
    }
    _dot.backgroundColor = accent;
    _dot.layer.borderColor = self.ground.CGColor;
    _compose.backgroundColor = accent;
    _compose.layer.shadowColor = accent.CGColor;
    NSString* compose = [PFBSettings boolForKey:@"restore_tweet_button"] ? @"feather" : @"compose";
    _composeGlyph.image = PFBPreviewGlyph(compose, kPFBPreviewGlyph, [UIColor whiteColor]);
}

- (CGFloat)contentHeightForWidth:(CGFloat)width {
    return [self tweetHeightForWidth:width] + kPFBPreviewBarHeight + kPFBPreviewInset;
}

- (void)layoutScreen:(CGSize)size contentTop:(CGFloat)top rtl:(BOOL)rtl {
    [super layoutScreen:size contentTop:top rtl:rtl];

    // The bar beside the compose button, as at the bottom of the app; Home is the selected tab.
    CGFloat width = size.width;
    CGFloat barY = size.height - kPFBPreviewInset - kPFBPreviewBarHeight;
    CGFloat barWidth = MAX(0, width - 2 * kPFBPreviewInset - kPFBPreviewBarHeight - 10.0);
    _bar.frame = PFBPreviewMirrored(CGRectMake(kPFBPreviewInset, barY, barWidth, kPFBPreviewBarHeight), width, rtl);
    _compose.frame = PFBPreviewMirrored(
        CGRectMake(width - kPFBPreviewInset - kPFBPreviewBarHeight, barY, kPFBPreviewBarHeight, kPFBPreviewBarHeight),
        width, rtl);
    _composeGlyph.frame = _compose.bounds;
    CGFloat tabSlot = MAX(0, (barWidth - 8.0) / (CGFloat)_tabs.count);
    for (NSUInteger i = 0; i < _tabs.count; i++) {
        _tabs[i].frame = PFBPreviewMirrored(
            CGRectMake(4.0 + tabSlot * (CGFloat)i, 4.0, tabSlot, kPFBPreviewBarHeight - 8.0), barWidth, rtl);
    }
    _pill.frame = _tabs[0].frame;
    _pill.layer.cornerRadius = CGRectGetHeight(_pill.frame) / 2.0;

    // Home's dot sits at its glyph's top trailing corner.
    CGRect home = _tabs[0].frame;
    CGFloat dotX = rtl ? CGRectGetMidX(home) - kPFBPreviewGlyph / 2.0 - kPFBPreviewDot / 2.0 + 1.0
                       : CGRectGetMidX(home) + kPFBPreviewGlyph / 2.0 - kPFBPreviewDot / 2.0 - 1.0;
    _dot.frame = CGRectMake(dotX, CGRectGetMidY(home) - kPFBPreviewGlyph / 2.0 - 2.0, kPFBPreviewDot, kPFBPreviewDot);
}

@end
