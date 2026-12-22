// The screen the samples share, laid out by hand on the card of the page that shows it.

#import "Settings/Native/PFBPreviewView.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Support/Helpers.h"
#import "Support/HookHelpers.h"

// The row of tabs, the room between tabs that do not share it evenly, and the account's photo.
static const CGFloat kPFBPreviewTabs = 40.0;
static const CGFloat kPFBPreviewTabGap = 32.0;
static const CGFloat kPFBPreviewReader = 26.0;

UIImage* PFBPreviewGlyph(NSString* name, CGFloat size, UIColor* color) {
    if (![UIImage respondsToSelector:@selector(tfn_vectorImageNamed:fitsSize:fillColor:)]) {
        return nil;
    }
    return [UIImage tfn_vectorImageNamed:name fitsSize:CGSizeMake(size, size) fillColor:color];
}

CGRect PFBPreviewMirrored(CGRect frame, CGFloat width, BOOL rtl) {
    if (rtl) {
        frame.origin.x = width - CGRectGetMaxX(frame);
    }
    return frame;
}

void PFBPreviewPlace(UIView* part, CGRect frame) {
    if (CGRectIsEmpty(part.frame)) {
        [UIView performWithoutAnimation:^{
          part.frame = frame;
        }];
    } else {
        part.frame = frame;
    }
}

UIFont* PFBPreviewNameFont(void) {
    return PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:15]);
}

UIFont* PFBPreviewTextFont(void) {
    return PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:15]);
}

UIFont* PFBPreviewSmallFont(void) {
    return PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:13]);
}

// The avatar, or the byline, the text and the action row beside it, within the padding.
CGFloat PFBPreviewTweetHeight(CGFloat text) {
    CGFloat actions = MAX(20.0, ceil(PFBPreviewSmallFont().lineHeight));
    CGFloat lines = ceil(PFBPreviewNameFont().lineHeight) + 2.0 + text + 8.0 + actions;
    return 2 * kPFBPreviewPadding + MAX(kPFBPreviewAvatar, lines);
}

@implementation PFBPreviewView {
    UIView* _reader;
    UIImageView* _readerPhoto;
    NSMutableArray<UILabel*>* _names;
    NSUInteger _shown;
    UIView* _underline;
    UIView* _divider;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.userInteractionEnabled = NO;
        self.accessibilityElementsHidden = YES;
        _screen = [[UIView alloc] init];
        _screen.layer.cornerRadius = 20.0;
        _screen.layer.cornerCurve = kCACornerCurveContinuous;
        _screen.layer.borderWidth = 0.5;
        _screen.clipsToBounds = YES;
        [self addSubview:_screen];

        _reader = [[UIView alloc] init];
        _reader.layer.cornerRadius = kPFBPreviewReader / 2.0;
        _reader.clipsToBounds = YES;
        _readerPhoto = [[UIImageView alloc] init];
        _readerPhoto.contentMode = UIViewContentModeScaleAspectFill;
        _readerPhoto.alpha = 0;
        _readerPhoto.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_reader addSubview:_readerPhoto];
        _names = [NSMutableArray array];
        _underline = [[UIView alloc] init];
        _underline.layer.cornerRadius = 2.0;
        _divider = [[UIView alloc] init];
        for (UIView* part in @[ _reader, _underline, _divider ]) {
            [_screen addSubview:part];
        }
    }
    return self;
}

- (void)showTabs:(NSArray<NSString*>*)names {
    while (_names.count < names.count) {
        UILabel* name = [[UILabel alloc] init];
        name.textAlignment = NSTextAlignmentCenter;
        name.contentMode = UIViewContentModeCenter;
        [_screen addSubview:name];
        [_names addObject:name];
    }
    _shown = names.count;
    for (NSUInteger i = 0; i < _names.count; i++) {
        _names[i].text = i < _shown ? names[i] : nil;
        _names[i].alpha = i < _shown ? 1.0 : 0.0;
    }
    _underline.alpha = _shown ? 1.0 : 0.0;
    [self applyTheme];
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

// MARK: - Colors

- (UIColor*)ink {
    return [PFBSettingsTextColor() resolvedColorWithTraitCollection:self.traitCollection];
}

- (UIColor*)gray {
    return [PFBSettingsSubtitleColor() resolvedColorWithTraitCollection:self.traitCollection];
}

- (UIColor*)ground {
    return [[PFBPalette currentBackgroundColor] resolvedColorWithTraitCollection:self.traitCollection];
}

- (UIColor*)line {
    return [PFBSettingsDividerColor() resolvedColorWithTraitCollection:self.traitCollection];
}

- (UIColor*)accent {
    return [PFBBrandAccentColor() resolvedColorWithTraitCollection:self.traitCollection];
}

- (BOOL)tintsSelectedTab {
    return PFBThemedTabBarWanted();
}

- (UIColor*)chosen {
    return self.tintsSelectedTab ? self.accent : self.ink;
}

- (void)applyTheme {
    _screen.backgroundColor = self.ground;
    _screen.layer.borderColor = self.line.CGColor;
    _reader.backgroundColor = [UIColor tertiarySystemFillColor];
    for (UILabel* name in _names) {
        name.font = PFBPreviewNameFont();
        name.textColor = name == _names.firstObject ? self.ink : self.gray;
    }
    _underline.backgroundColor = self.chosen;
    _divider.backgroundColor = self.line;
    [self setNeedsLayout];
}

- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    [self applyTheme];
}

// MARK: - Layout

- (BOOL)spreadsTabs {
    return NO;
}

// The row grows with the text size.
- (CGFloat)rowHeight {
    return MAX(kPFBPreviewTabs, ceil(PFBPreviewNameFont().lineHeight) + 18.0);
}

- (CGFloat)contentHeightForWidth:(CGFloat)width {
    return PFBPreviewTweetHeight(ceil(PFBPreviewTextFont().lineHeight));
}

- (CGFloat)screenHeightForWidth:(CGFloat)width {
    return kPFBPreviewTopBar + [self rowHeight] + [self contentHeightForWidth:width];
}

- (CGSize)sizeThatFits:(CGSize)size {
    CGFloat width = MAX(0, size.width - 2 * kPFBPreviewInset);
    return CGSizeMake(size.width, 2 * kPFBPreviewInset + [self screenHeightForWidth:width]);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGFloat width = MAX(0, CGRectGetWidth(self.bounds) - 2 * kPFBPreviewInset);
    CGFloat height = [self screenHeightForWidth:width];
    _screen.frame = CGRectMake(kPFBPreviewInset, kPFBPreviewInset, width, height);
    _reader.frame = PFBPreviewMirrored(CGRectMake(kPFBPreviewPadding, (kPFBPreviewTopBar - kPFBPreviewReader) / 2.0,
                                                  kPFBPreviewReader, kPFBPreviewReader),
                                       width, rtl);
    _readerPhoto.frame = _reader.bounds;
    [self layoutTabsInWidth:width rtl:rtl];
    CGFloat top = kPFBPreviewTopBar + (_shown ? [self rowHeight] : 0);
    _divider.frame = CGRectMake(0, top, width, 0.5);
    [self layoutScreen:CGSizeMake(width, height) contentTop:top rtl:rtl];
}

// Names too long to share the row evenly follow each other too, cut at the screen's end as Twitter's
// scroll there. The line sits under the first.
- (void)layoutTabsInWidth:(CGFloat)width rtl:(BOOL)rtl {
    CGFloat height = [self rowHeight];
    CGFloat slot = _shown ? width / (CGFloat)_shown : 0;
    NSMutableArray<NSNumber*>* widths = [NSMutableArray array];
    BOOL even = self.spreadsTabs;
    for (NSUInteger i = 0; i < _shown; i++) {
        CGFloat name = ceil([_names[i] sizeThatFits:CGSizeMake(CGFLOAT_MAX, height)].width);
        [widths addObject:@(name)];
        even = even && name <= slot - 16.0;
    }
    CGFloat x = even ? 0 : kPFBPreviewPadding;
    for (NSUInteger i = 0; i < _shown; i++) {
        CGFloat name = widths[i].doubleValue;
        CGFloat room = even ? slot : name;
        PFBPreviewPlace(_names[i], PFBPreviewMirrored(CGRectMake(x, kPFBPreviewTopBar, room, height - 4.0), width, rtl));
        if (i == 0) {
            CGFloat line = MIN(room, MAX(40.0, name));
            CGRect under = CGRectMake(x + (room - line) / 2.0, kPFBPreviewTopBar + height - 4.0, line, 4.0);
            PFBPreviewPlace(_underline, PFBPreviewMirrored(under, width, rtl));
        }
        x += even ? slot : name + kPFBPreviewTabGap;
    }
}

- (void)layoutScreen:(CGSize)size contentTop:(CGFloat)top rtl:(BOOL)rtl {
}

@end
