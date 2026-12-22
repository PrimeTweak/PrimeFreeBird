// A small home screen of Twitter, laid out by hand on the card of the page that shows it.

#import "Features/Appearance/ThemeColor/PFBAccentPreviewView.h"
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Settings/Native/PFBShowcase.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Support/HookHelpers.h"
#import "Support/PFBManager.h"

// The screen's top bar and timeline tabs, the Tweet's avatar, padding and action row, and the tab
// bar that the compose button's size matches.
static const CGFloat kPFBPreviewTopBar = 44.0;
static const CGFloat kPFBPreviewTabs = 40.0;
static const CGFloat kPFBPreviewAvatar = 40.0;
static const CGFloat kPFBPreviewPadding = 12.0;
static const CGFloat kPFBPreviewActions = 20.0;
static const CGFloat kPFBPreviewActionGlyph = 18.0;
static const CGFloat kPFBPreviewBarHeight = 56.0;
static const CGFloat kPFBPreviewGlyph = 24.0;
static const CGFloat kPFBPreviewDot = 9.0;
// Between tabs too long to share the row evenly, and between the centers of the top bar's buttons.
static const CGFloat kPFBPreviewTabGap = 32.0;
static const CGFloat kPFBPreviewButtonStep = 42.0;

// A Twitter glyph in one color, or none where the app cannot draw it.
static UIImage* PFBPreviewGlyph(NSString* name, CGFloat size, UIColor* color) {
    if (![UIImage respondsToSelector:@selector(tfn_vectorImageNamed:fitsSize:fillColor:)]) {
        return nil;
    }
    return [UIImage tfn_vectorImageNamed:name fitsSize:CGSizeMake(size, size) fillColor:color];
}

// The tweak's bird, ready to take a tint; Twitter's own glyph by that name now draws the X.
static UIImage* PFBPreviewBird(CGFloat size) {
    return [PFBBundlePDFImage(@"LaunchTwitterBird.pdf", CGSizeMake(size, size), 0.86)
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

// Turns a left-to-right frame into the view's direction.
static CGRect PFBPreviewMirrored(CGRect frame, CGFloat width, BOOL rtl) {
    if (rtl) {
        frame.origin.x = width - CGRectGetMaxX(frame);
    }
    return frame;
}

// Places a part; one that had no place yet goes there at once, out of any animation around.
static void PFBPreviewPlace(UIView* part, CGRect frame) {
    if (CGRectIsEmpty(part.frame)) {
        [UIView performWithoutAnimation:^{
          part.frame = frame;
        }];
    } else {
        part.frame = frame;
    }
}

// MARK: - Tweet

// A Tweet of Twitter's account: its avatar beside the byline, the text, and the action row.
@interface PFBPreviewTweet : UIView
@property (nonatomic, copy) NSString* text;
// Reply, Retweet, Like and Views with their counts, then Share.
- (instancetype)initWithCounts:(NSArray<NSNumber*>*)numbers;
- (void)applyInk:(UIColor*)ink gray:(UIColor*)gray accent:(UIColor*)accent;
- (CGFloat)heightForWidth:(CGFloat)width;
// The height with a text of one line.
- (CGFloat)shortHeight;
@end

@implementation PFBPreviewTweet {
    UIView* _avatar;
    UIImageView* _bird;
    UILabel* _byline;
    UILabel* _words;
    NSArray<UIImageView*>* _actions;
    NSArray<UILabel*>* _counts;
}

- (instancetype)initWithCounts:(NSArray<NSNumber*>*)numbers {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _avatar = [[UIView alloc] init];
        _avatar.layer.cornerRadius = kPFBPreviewAvatar / 2.0;
        _bird = [[UIImageView alloc] init];
        _bird.contentMode = UIViewContentModeCenter;
        [_avatar addSubview:_bird];
        _byline = [[UILabel alloc] init];
        _words = [[UILabel alloc] init];
        _words.numberOfLines = 0;
        for (UIView* part in @[ _avatar, _byline, _words ]) {
            [self addSubview:part];
        }
        NSMutableArray<UIImageView*>* actions = [NSMutableArray array];
        NSMutableArray<UILabel*>* counts = [NSMutableArray array];
        for (NSUInteger i = 0; i < 5; i++) {
            UIImageView* action = [[UIImageView alloc] init];
            action.contentMode = UIViewContentModeCenter;
            UILabel* count = [[UILabel alloc] init];
            count.adjustsFontSizeToFitWidth = YES;
            count.minimumScaleFactor = 0.7;
            count.text = i < numbers.count ? [NSNumberFormatter localizedStringFromNumber:numbers[i]
                                                                              numberStyle:NSNumberFormatterDecimalStyle]
                                           : nil;
            [self addSubview:action];
            [self addSubview:count];
            [actions addObject:action];
            [counts addObject:count];
        }
        _actions = actions;
        _counts = counts;
    }
    return self;
}

// The links, mentions and hashtags of the text take the accent; its words keep the text color.
- (void)applyInk:(UIColor*)ink gray:(UIColor*)gray accent:(UIColor*)accent {
    // The avatar: the bird in white on the accent, as on the compose button.
    _avatar.backgroundColor = accent;
    _bird.image = PFBPreviewBird(24.0);
    _bird.tintColor = [UIColor whiteColor];
    UIFont* regular = PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:15]);
    NSMutableAttributedString* byline = [[NSMutableAttributedString alloc]
        initWithString:@"Twitter"
            attributes:@{
                NSFontAttributeName: PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:15]),
                NSForegroundColorAttributeName: ink,
            }];
    [byline appendAttributedString:[[NSAttributedString alloc] initWithString:@" @Twitter"
                                                                   attributes:@{
                                                                       NSFontAttributeName: regular,
                                                                       NSForegroundColorAttributeName: gray,
                                                                   }]];
    _byline.attributedText = byline;

    NSString* text = self.text ?: @"";
    NSMutableAttributedString* words =
        [[NSMutableAttributedString alloc] initWithString:text
                                               attributes:@{
                                                   NSFontAttributeName: regular,
                                                   NSForegroundColorAttributeName: ink,
                                               }];
    NSRegularExpression* entities = [NSRegularExpression regularExpressionWithPattern:@"[@#]\\w+|[\\w.-]+\\.com\\b"
                                                                              options:0
                                                                                error:nil];
    for (NSTextCheckingResult* match in [entities matchesInString:text options:0 range:NSMakeRange(0, text.length)]) {
        [words addAttribute:NSForegroundColorAttributeName value:accent range:match.range];
    }
    _words.attributedText = words;

    NSArray<NSString*>* glyphs = @[ @"reply_stroke", @"retweet_stroke", @"heart_stroke", @"bar_chart", @"share_stroke" ];
    UIFont* countFont = PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:13]);
    for (NSUInteger i = 0; i < _actions.count; i++) {
        _actions[i].image = PFBPreviewGlyph(glyphs[i], kPFBPreviewActionGlyph, gray);
        _counts[i].font = countFont;
        _counts[i].textColor = gray;
    }
    [self setNeedsLayout];
}

- (CGFloat)actionsHeight {
    return MAX(kPFBPreviewActions, ceil(_counts.firstObject.font.lineHeight));
}

- (CGFloat)textWidthForWidth:(CGFloat)width {
    return MAX(0, width - 2 * kPFBPreviewPadding - kPFBPreviewAvatar - 10.0);
}

- (CGFloat)bylineHeight {
    return ceil([_byline sizeThatFits:CGSizeMake(CGFLOAT_MAX, CGFLOAT_MAX)].height);
}

- (CGFloat)heightWithText:(CGFloat)text {
    return 2 * kPFBPreviewPadding +
           MAX(kPFBPreviewAvatar, [self bylineHeight] + 2.0 + text + 8.0 + [self actionsHeight]);
}

- (CGFloat)heightForWidth:(CGFloat)width {
    CGSize room = CGSizeMake([self textWidthForWidth:width], CGFLOAT_MAX);
    return [self heightWithText:ceil([_words sizeThatFits:room].height)];
}

- (CGFloat)shortHeight {
    return [self heightWithText:[self bylineHeight]];
}

// The actions spread under the text, Share at the end.
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = CGRectGetWidth(self.bounds);
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat top = kPFBPreviewPadding;
    CGFloat textX = kPFBPreviewPadding + kPFBPreviewAvatar + 10.0;
    CGFloat textWidth = [self textWidthForWidth:width];
    CGFloat bylineHeight = [self bylineHeight];
    CGFloat textHeight = ceil([_words sizeThatFits:CGSizeMake(textWidth, CGFLOAT_MAX)].height);
    _avatar.frame = PFBPreviewMirrored(CGRectMake(kPFBPreviewPadding, top, kPFBPreviewAvatar, kPFBPreviewAvatar),
                                       width, rtl);
    _bird.frame = _avatar.bounds;
    _byline.frame = PFBPreviewMirrored(CGRectMake(textX, top, textWidth, bylineHeight), width, rtl);
    _words.frame = PFBPreviewMirrored(CGRectMake(textX, top + bylineHeight + 2.0, textWidth, textHeight), width, rtl);
    CGFloat actionsY = top + bylineHeight + 2.0 + textHeight + 8.0;
    CGFloat actionsHeight = [self actionsHeight];
    CGFloat slot = MAX(0, textWidth - kPFBPreviewActionGlyph - 4.0) / 4.0;
    for (NSUInteger i = 0; i < _actions.count; i++) {
        BOOL share = i + 1 == _actions.count;
        CGFloat x = share ? textX + textWidth - kPFBPreviewActionGlyph : textX + slot * (CGFloat)i;
        _actions[i].frame = PFBPreviewMirrored(CGRectMake(x, actionsY, kPFBPreviewActionGlyph, actionsHeight),
                                               width, rtl);
        CGFloat countWidth = share ? 0 : MAX(0, slot - kPFBPreviewActionGlyph - 8.0);
        _counts[i].frame = PFBPreviewMirrored(
            CGRectMake(x + kPFBPreviewActionGlyph + 4.0, actionsY, countWidth, actionsHeight), width, rtl);
        _counts[i].textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    }
}

@end

// MARK: - Screen

@implementation PFBAccentPreviewView {
    UIView* _screen;
    UIView* _reader;
    UIImageView* _readerPhoto;
    UIImageView* _logo;
    NSArray<UIImageView*>* _buttons;
    NSArray<UILabel*>* _names;
    UIView* _underline;
    UIView* _divider;
    NSArray<PFBPreviewTweet*>* _tweets;
    UIView* _tweetDivider;
    PFBShowcaseSurface* _bar;
    UIView* _pill;
    NSArray<UIImageView*>* _tabs;
    UIView* _dot;
    UIView* _compose;
    UIImageView* _composeGlyph;
    NSArray<NSString*>* _shownNames;
    NSArray<NSString*>* _shownTexts;
    NSArray<NSString*>* _shownButtons;
    UIColor* _accent;
    BOOL _tintsSelectedTab;
    BOOL _tintsLogo;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        _accent = [UIColor systemBlueColor];
        _screen = [[UIView alloc] init];
        _screen.layer.cornerRadius = 20.0;
        _screen.layer.cornerCurve = kCACornerCurveContinuous;
        _screen.layer.borderWidth = 0.5;
        _screen.clipsToBounds = YES;
        [self addSubview:_screen];

        _reader = [[UIView alloc] init];
        _reader.layer.cornerRadius = 13.0;
        _reader.clipsToBounds = YES;
        _readerPhoto = [[UIImageView alloc] init];
        _readerPhoto.contentMode = UIViewContentModeScaleAspectFill;
        _readerPhoto.alpha = 0;
        _readerPhoto.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_reader addSubview:_readerPhoto];
        _logo = [[UIImageView alloc] init];
        _logo.contentMode = UIViewContentModeCenter;
        _underline = [[UIView alloc] init];
        _underline.layer.cornerRadius = 2.0;
        _divider = [[UIView alloc] init];
        _tweetDivider = [[UIView alloc] init];
        for (UIView* part in @[ _reader, _logo, _underline, _divider, _tweetDivider ]) {
            [_screen addSubview:part];
        }
        _buttons = @[ [[UIImageView alloc] init], [[UIImageView alloc] init] ];
        _names = @[ [[UILabel alloc] init], [[UILabel alloc] init], [[UILabel alloc] init] ];
        _tweets = @[
            [[PFBPreviewTweet alloc] initWithCounts:@[ @24, @112, @865, @4210 ]],
            [[PFBPreviewTweet alloc] initWithCounts:@[ @8, @41, @302, @1980 ]],
        ];
        for (UIImageView* button in _buttons) {
            button.contentMode = UIViewContentModeCenter;
            [_screen addSubview:button];
        }
        for (UILabel* name in _names) {
            name.textAlignment = NSTextAlignmentCenter;
            [_screen addSubview:name];
        }
        for (PFBPreviewTweet* tweet in _tweets) {
            [_screen addSubview:tweet];
        }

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
        [_screen addSubview:_bar];
        [_screen addSubview:_compose];
        PFBBundle* bundle = [PFBBundle sharedBundle];
        [self showTabs:@[
            [bundle localizedTwitterStringForKey:@"HOME_TIMELINE_TITLE"],
            [bundle localizedTwitterStringForKey:@"HOME_TIMELINE_LATEST_TITLE"]
        ]
                tweets:@[ [bundle localizedStringForKey:@"THEME_PREVIEW_TWEET"] ]
               buttons:@[]];
    }
    return self;
}

- (void)applyAccent:(UIColor*)accent tintsSelectedTab:(BOOL)tintsSelectedTab tintsLogo:(BOOL)tintsLogo {
    _accent = accent;
    _tintsSelectedTab = tintsSelectedTab;
    _tintsLogo = tintsLogo;
    [self applyTheme];
}

- (void)showTabs:(NSArray<NSString*>*)names tweets:(NSArray<NSString*>*)texts buttons:(NSArray<NSString*>*)glyphs {
    _shownNames = [names subarrayWithRange:NSMakeRange(0, MIN(names.count, _names.count))];
    _shownTexts = [texts subarrayWithRange:NSMakeRange(0, MIN(texts.count, _tweets.count))];
    _shownButtons = [glyphs subarrayWithRange:NSMakeRange(0, MIN(glyphs.count, _buttons.count))];
    for (NSUInteger i = 0; i < _names.count; i++) {
        _names[i].text = i < _shownNames.count ? _shownNames[i] : nil;
        _names[i].alpha = i < _shownNames.count ? 1.0 : 0.0;
    }
    for (NSUInteger i = 0; i < _tweets.count; i++) {
        _tweets[i].text = i < _shownTexts.count ? _shownTexts[i] : nil;
        _tweets[i].alpha = i < _shownTexts.count ? 1.0 : 0.0;
    }
    for (NSUInteger i = 0; i < _buttons.count; i++) {
        _buttons[i].alpha = i < _shownButtons.count ? 1.0 : 0.0;
    }
    _underline.alpha = _shownNames.count ? 1.0 : 0.0;
    [self applyTheme];
}

// Vector glyphs bake in their fill color, so they are drawn again on every change.
- (void)applyTheme {
    UITraitCollection* traits = self.traitCollection;
    UIColor* ink = [PFBSettingsTextColor() resolvedColorWithTraitCollection:traits];
    UIColor* gray = [PFBSettingsSubtitleColor() resolvedColorWithTraitCollection:traits];
    UIColor* ground = [[PFBPalette currentBackgroundColor] resolvedColorWithTraitCollection:traits];
    UIColor* line = [PFBSettingsDividerColor() resolvedColorWithTraitCollection:traits];
    UIColor* accent = [_accent resolvedColorWithTraitCollection:traits];
    UIColor* chosen = _tintsSelectedTab ? accent : ink;
    _screen.backgroundColor = ground;
    _screen.layer.borderColor = line.CGColor;
    _reader.backgroundColor = [UIColor tertiarySystemFillColor];
    _logo.image = PFBPreviewBird(28.0);
    _logo.tintColor = _tintsLogo ? accent : ink;
    for (NSUInteger i = 0; i < _shownButtons.count; i++) {
        _buttons[i].image = PFBPreviewGlyph(_shownButtons[i], kPFBPreviewGlyph, ink);
    }
    UIFont* tabFont = PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:15]);
    for (NSUInteger i = 0; i < _names.count; i++) {
        _names[i].font = tabFont;
        _names[i].textColor = i == 0 ? ink : gray;
    }
    _underline.backgroundColor = chosen;
    _divider.backgroundColor = line;
    _tweetDivider.backgroundColor = line;
    for (PFBPreviewTweet* tweet in _tweets) {
        [tweet applyInk:ink gray:gray accent:accent];
    }
    _pill.backgroundColor = [UIColor tertiarySystemFillColor];
    NSArray<NSString*>* glyphs = @[ @"home", @"search_stroke", @"notifications_stroke", @"chat_bubble_stroke" ];
    for (NSUInteger i = 0; i < _tabs.count; i++) {
        _tabs[i].image = PFBPreviewGlyph(glyphs[i], kPFBPreviewGlyph, i == 0 ? chosen : ink);
    }
    _dot.backgroundColor = accent;
    _dot.layer.borderColor = ground.CGColor;
    _compose.backgroundColor = accent;
    _compose.layer.shadowColor = accent.CGColor;
    NSString* compose = [PFBSettings boolForKey:@"restore_tweet_button"] ? @"feather" : @"compose";
    _composeGlyph.image = PFBPreviewGlyph(compose, kPFBPreviewGlyph, [UIColor whiteColor]);
    [self setNeedsLayout];
}

- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self applyTheme];
}

// The timeline tabs grow with the text size, and take no room without names.
- (CGFloat)tabsHeight {
    return _shownNames.count ? MAX(kPFBPreviewTabs, ceil(_names.firstObject.font.lineHeight) + 18.0) : 0.0;
}

- (CGFloat)screenHeightForWidth:(CGFloat)width {
    CGFloat tweets = 0;
    for (NSUInteger i = 0; i < _shownTexts.count; i++) {
        tweets += [_tweets[i] heightForWidth:width];
    }
    CGFloat content = self.keepsHeight ? 2 * [_tweets.firstObject shortHeight] : [self tabsHeight] + tweets;
    return kPFBPreviewTopBar + content + kPFBPreviewBarHeight + kPFBAccentPreviewInset;
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat screenWidth = MAX(0, size.width - 2 * kPFBAccentPreviewInset);
    return CGSizeMake(size.width, 2 * kPFBAccentPreviewInset + [self screenHeightForWidth:screenWidth]);
}

// The tabs share the row evenly while their names fit; longer ones follow each other from the leading
// edge, cut at the screen's end as Twitter's scroll there. The line sits under the first.
- (void)layoutTabsInWidth:(CGFloat)width rtl:(BOOL)rtl {
    CGFloat top = kPFBPreviewTopBar;
    CGFloat height = [self tabsHeight];
    NSUInteger count = _shownNames.count;
    if (!count) {
        return;
    }
    CGFloat widths[3] = {0};
    CGFloat slot = width / (CGFloat)count;
    BOOL even = YES;
    for (NSUInteger i = 0; i < count; i++) {
        widths[i] = ceil([_names[i] sizeThatFits:CGSizeMake(CGFLOAT_MAX, height)].width);
        even = even && (count < 3 || widths[i] <= slot - 16.0);
    }
    CGFloat x = even ? 0 : kPFBPreviewPadding;
    for (NSUInteger i = 0; i < count; i++) {
        CGFloat room = even ? slot : widths[i];
        PFBPreviewPlace(_names[i], PFBPreviewMirrored(CGRectMake(x, top, room, height - 4.0), width, rtl));
        if (i == 0) {
            CGFloat line = MIN(room, MAX(40.0, widths[0]));
            PFBPreviewPlace(_underline,
                            PFBPreviewMirrored(CGRectMake(x + (room - line) / 2.0, top + height - 4.0, line, 4.0), width, rtl));
        }
        x += even ? slot : widths[i] + kPFBPreviewTabGap;
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat width = MAX(0, CGRectGetWidth(self.bounds) - 2 * kPFBAccentPreviewInset);
    _screen.frame = CGRectMake(kPFBAccentPreviewInset, kPFBAccentPreviewInset, width, [self screenHeightForWidth:width]);

    // The top bar: the account's avatar, the bird in the middle, and the buttons, the first at the edge.
    _reader.frame = PFBPreviewMirrored(
        CGRectMake(kPFBPreviewPadding, (kPFBPreviewTopBar - 26.0) / 2.0, 26.0, 26.0), width, rtl);
    _readerPhoto.frame = _reader.bounds;
    _logo.frame = CGRectMake((width - 32.0) / 2.0, (kPFBPreviewTopBar - 32.0) / 2.0, 32.0, 32.0);
    CGFloat buttonX = width - kPFBPreviewPadding - kPFBPreviewGlyph;
    for (UIImageView* button in _buttons) {
        button.frame = PFBPreviewMirrored(CGRectMake(buttonX, (kPFBPreviewTopBar - kPFBPreviewGlyph) / 2.0,
                                                     kPFBPreviewGlyph, kPFBPreviewGlyph),
                                          width, rtl);
        buttonX -= kPFBPreviewButtonStep;
    }

    // The timeline tabs over their divider, then the Tweets, going under the bar when they are long.
    [self layoutTabsInWidth:width rtl:rtl];
    CGFloat y = kPFBPreviewTopBar + [self tabsHeight];
    _divider.frame = CGRectMake(0, y, width, 0.5);
    for (PFBPreviewTweet* tweet in _tweets) {
        CGFloat height = [tweet heightForWidth:width];
        PFBPreviewPlace(tweet, CGRectMake(0, y, width, height));
        y += height;
        if (tweet == _tweets.firstObject) {
            _tweetDivider.frame = CGRectMake(0, y, width, self.keepsHeight ? 0.5 : 0);
        }
    }

    // The bar beside the compose button, as at the bottom of the app; Home is the selected tab.
    CGFloat barY = CGRectGetHeight(_screen.bounds) - kPFBAccentPreviewInset - kPFBPreviewBarHeight;
    CGFloat barWidth = MAX(0, width - 2 * kPFBAccentPreviewInset - kPFBPreviewBarHeight - 10.0);
    _bar.frame = PFBPreviewMirrored(CGRectMake(kPFBAccentPreviewInset, barY, barWidth, kPFBPreviewBarHeight), width, rtl);
    _compose.frame = PFBPreviewMirrored(
        CGRectMake(width - kPFBAccentPreviewInset - kPFBPreviewBarHeight, barY, kPFBPreviewBarHeight, kPFBPreviewBarHeight),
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

- (void)showReaderPhoto:(UIImage*)photo {
    if (!photo) {
        return;
    }
    _readerPhoto.image = photo;
    [UIView animateWithDuration:0.2
                     animations:^{
                       self->_readerPhoto.alpha = 1.0;
                     }];
}

@end
