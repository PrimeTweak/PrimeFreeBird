// The sample of Home, and the Tweet it shows.

#import "Features/Timelines/PFBHomePreviewView.h"
#import "Common/PFBBundle.h"
#import "Support/HookHelpers.h"

// The Tweet's action icons, and the room between the centers of the top bar's buttons.
static const CGFloat kPFBPreviewActionGlyph = 18.0;
static const CGFloat kPFBPreviewButtonStep = 42.0;

// The tweak's bird, ready to take a tint; Twitter's own glyph by that name now draws the X.
static UIImage* PFBPreviewBird(CGFloat size) {
    return [PFBBundlePDFImage(@"LaunchTwitterBird.pdf", CGSizeMake(size, size), 0.86)
        imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

@implementation PFBHomePreviewView {
    UIImageView* _logo;
    UIImageView* _filters;
    UIImageView* _snooze;
    UIView* _body;
    UIView* _avatar;
    UIImageView* _bird;
    UILabel* _byline;
    UILabel* _words;
    NSArray<UIImageView*>* _actions;
    NSArray<UILabel*>* _counts;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _logo = [[UIImageView alloc] init];
        _filters = [[UIImageView alloc] init];
        _snooze = [[UIImageView alloc] init];
        _bird = [[UIImageView alloc] init];
        for (UIImageView* icon in @[ _logo, _filters, _snooze, _bird ]) {
            icon.contentMode = UIViewContentModeCenter;
        }
        _body = [[UIView alloc] init];
        for (UIView* part in @[ _logo, _filters, _snooze, _body ]) {
            [self.screen addSubview:part];
        }
        _avatar = [[UIView alloc] init];
        _avatar.layer.cornerRadius = kPFBPreviewAvatar / 2.0;
        [_avatar addSubview:_bird];
        _byline = [[UILabel alloc] init];
        _words = [[UILabel alloc] init];
        _words.numberOfLines = self.tweetLines;
        for (UIView* part in @[ _avatar, _byline, _words ]) {
            [_body addSubview:part];
        }

        // Reply, Retweet, Like and Views with their counts, then Share.
        NSMutableArray<UIImageView*>* actions = [NSMutableArray array];
        NSMutableArray<UILabel*>* counts = [NSMutableArray array];
        NSArray<NSNumber*>* numbers = @[ @24, @112, @865, @4210 ];
        for (NSUInteger i = 0; i < 5; i++) {
            UIImageView* action = [[UIImageView alloc] init];
            action.contentMode = UIViewContentModeCenter;
            UILabel* count = [[UILabel alloc] init];
            count.adjustsFontSizeToFitWidth = YES;
            count.minimumScaleFactor = 0.7;
            count.text = i < numbers.count ? [NSNumberFormatter localizedStringFromNumber:numbers[i]
                                                                              numberStyle:NSNumberFormatterDecimalStyle]
                                           : nil;
            [_body addSubview:action];
            [_body addSubview:count];
            [actions addObject:action];
            [counts addObject:count];
        }
        _actions = actions;
        _counts = counts;
        _tweet = @"";
        PFBBundle* bundle = [PFBBundle sharedBundle];
        [self showTabs:@[
            [bundle localizedTwitterStringForKey:@"HOME_TIMELINE_TITLE"],
            [bundle localizedTwitterStringForKey:@"HOME_TIMELINE_LATEST_TITLE"]
        ]];
    }
    return self;
}

- (void)setTweet:(NSString*)tweet {
    _tweet = [tweet copy];
    [self applyTheme];
}

- (void)setShowsFilters:(BOOL)showsFilters {
    _showsFilters = showsFilters;
    [self applyTheme];
}

- (void)setShowsSnooze:(BOOL)showsSnooze {
    _showsSnooze = showsSnooze;
    [self applyTheme];
}

- (BOOL)spreadsTabs {
    return YES;
}

- (BOOL)tintsLogo {
    return PFBTintedLogoWanted();
}

- (NSInteger)tweetLines {
    return 1;
}

- (void)applyTheme {
    [super applyTheme];
    UIColor* ink = self.ink;
    UIColor* gray = self.gray;
    UIColor* accent = self.accent;
    _logo.image = PFBPreviewBird(28.0);
    _logo.tintColor = self.tintsLogo ? accent : ink;
    _filters.image = PFBPreviewGlyph(@"filter_bars", kPFBPreviewGlyph, ink);
    _filters.alpha = self.showsFilters ? 1.0 : 0.0;
    _snooze.image = PFBHomeClockGlyph(kPFBPreviewGlyph, ink);
    _snooze.alpha = self.showsSnooze ? 1.0 : 0.0;

    // The Tweet's avatar: the bird in white on the accent, as on the compose button.
    _avatar.backgroundColor = accent;
    _bird.image = PFBPreviewBird(24.0);
    _bird.tintColor = [UIColor whiteColor];
    NSMutableAttributedString* byline = [[NSMutableAttributedString alloc]
        initWithString:@"Twitter"
            attributes:@{NSFontAttributeName: PFBPreviewNameFont(), NSForegroundColorAttributeName: ink}];
    [byline appendAttributedString:[[NSAttributedString alloc] initWithString:@" @Twitter"
                                                                   attributes:@{
                                                                       NSFontAttributeName: PFBPreviewTextFont(),
                                                                       NSForegroundColorAttributeName: gray,
                                                                   }]];
    _byline.attributedText = byline;
    _words.attributedText = [self sampleText];
    NSArray<NSString*>* actions = @[ @"reply_stroke", @"retweet_stroke", @"heart_stroke", @"bar_chart", @"share_stroke" ];
    for (NSUInteger i = 0; i < _actions.count; i++) {
        _actions[i].image = PFBPreviewGlyph(actions[i], kPFBPreviewActionGlyph, gray);
        _counts[i].font = PFBPreviewSmallFont();
        _counts[i].textColor = gray;
    }
}

- (NSAttributedString*)sampleText {
    NSString* text = self.tweet;
    NSMutableAttributedString* sample = [[NSMutableAttributedString alloc]
        initWithString:text
            attributes:@{NSFontAttributeName: PFBPreviewTextFont(), NSForegroundColorAttributeName: self.ink}];
    NSRegularExpression* entities = [NSRegularExpression regularExpressionWithPattern:@"[@#]\\w+|[\\w.-]+\\.com\\b"
                                                                              options:0
                                                                                error:nil];
    for (NSTextCheckingResult* match in [entities matchesInString:text options:0 range:NSMakeRange(0, text.length)]) {
        [sample addAttribute:NSForegroundColorAttributeName value:self.accent range:match.range];
    }
    return sample;
}

- (CGFloat)textWidthForWidth:(CGFloat)width {
    return MAX(0, width - 2 * kPFBPreviewPadding - kPFBPreviewAvatar - 10.0);
}

- (CGFloat)textHeightForWidth:(CGFloat)width {
    return ceil([_words sizeThatFits:CGSizeMake([self textWidthForWidth:width], CGFLOAT_MAX)].height);
}

- (CGFloat)tweetHeightForWidth:(CGFloat)width {
    return PFBPreviewTweetHeight([self textHeightForWidth:width]);
}

- (void)layoutScreen:(CGSize)size contentTop:(CGFloat)top rtl:(BOOL)rtl {
    [super layoutScreen:size contentTop:top rtl:rtl];
    CGFloat width = size.width;
    _logo.frame = CGRectMake((width - 32.0) / 2.0, (kPFBPreviewTopBar - 32.0) / 2.0, 32.0, 32.0);
    CGRect button = CGRectMake(width - kPFBPreviewPadding - kPFBPreviewGlyph, (kPFBPreviewTopBar - kPFBPreviewGlyph) / 2.0,
                               kPFBPreviewGlyph, kPFBPreviewGlyph);
    _filters.frame = PFBPreviewMirrored(button, width, rtl);
    _snooze.frame = PFBPreviewMirrored(CGRectOffset(button, -kPFBPreviewButtonStep, 0), width, rtl);
    PFBPreviewPlace(_body, CGRectMake(0, top, width, [self tweetHeightForWidth:width]));

    // The avatar, then the byline, the text and the actions beside it, Share at the end.
    CGFloat y = kPFBPreviewPadding;
    CGFloat x = kPFBPreviewPadding + kPFBPreviewAvatar + 10.0;
    CGFloat room = [self textWidthForWidth:width];
    CGFloat byline = ceil(PFBPreviewNameFont().lineHeight);
    CGFloat text = [self textHeightForWidth:width];
    _avatar.frame = PFBPreviewMirrored(CGRectMake(kPFBPreviewPadding, y, kPFBPreviewAvatar, kPFBPreviewAvatar), width, rtl);
    _bird.frame = _avatar.bounds;
    _byline.frame = PFBPreviewMirrored(CGRectMake(x, y, room, byline), width, rtl);
    _words.frame = PFBPreviewMirrored(CGRectMake(x, y + byline + 2.0, room, text), width, rtl);
    y += byline + 2.0 + text + 8.0;
    CGFloat actions = MAX(20.0, ceil(PFBPreviewSmallFont().lineHeight));
    CGFloat slot = MAX(0, room - kPFBPreviewActionGlyph - 4.0) / 4.0;
    for (NSUInteger i = 0; i < _actions.count; i++) {
        BOOL share = i + 1 == _actions.count;
        CGFloat start = share ? x + room - kPFBPreviewActionGlyph : x + slot * (CGFloat)i;
        _actions[i].frame = PFBPreviewMirrored(CGRectMake(start, y, kPFBPreviewActionGlyph, actions), width, rtl);
        CGFloat count = share ? 0 : MAX(0, slot - kPFBPreviewActionGlyph - 8.0);
        _counts[i].frame =
            PFBPreviewMirrored(CGRectMake(start + kPFBPreviewActionGlyph + 4.0, y, count, actions), width, rtl);
        _counts[i].textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    }
}

@end
