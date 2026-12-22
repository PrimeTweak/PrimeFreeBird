// The sample of Explore, on the screen every Tabs page shares.

#import "Features/Search/PFBExplorePreviewView.h"
#import "Common/PFBBundle.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Support/HookHelpers.h"

static const CGFloat kPFBExploreField = 30.0;

@implementation PFBExplorePreviewView {
    UIView* _field;
    UIImageView* _fieldGlyph;
    UILabel* _fieldText;
    UIImageView* _gear;
    NSArray<UILabel*>* _trend;
    UIImageView* _more;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        PFBBundle* bundle = [PFBBundle sharedBundle];
        _field = [[UIView alloc] init];
        _field.layer.cornerRadius = kPFBExploreField / 2.0;
        _fieldGlyph = [[UIImageView alloc] init];
        _fieldText = [[UILabel alloc] init];
        _fieldText.text = [bundle localizedTwitterStringForKey:@"TAB_BAR_SEARCH_ACCESSIBILITY_ACTION"];
        [_field addSubview:_fieldGlyph];
        [_field addSubview:_fieldText];
        _gear = [[UIImageView alloc] init];
        _more = [[UIImageView alloc] init];
        for (UIImageView* icon in @[ _fieldGlyph, _gear, _more ]) {
            icon.contentMode = UIViewContentModeCenter;
        }

        // A trend as Explore lists it: Twitter's Trending over the topic, then its post count.
        NSString* count = [NSNumberFormatter localizedStringFromNumber:@1204 numberStyle:NSNumberFormatterDecimalStyle];
        NSString* format = [bundle localizedTwitterStringForKey:@"TWEETS_COUNT_TITLE_FORMAT"];
        NSMutableArray<UILabel*>* trend = [NSMutableArray array];
        for (NSString* text in @[
                 [bundle localizedTwitterStringForKey:@"TRENDS_TITLE"], @"#PrimeFreeBird",
                 [format stringByReplacingOccurrencesOfString:@"%@" withString:count]
             ]) {
            UILabel* line = [[UILabel alloc] init];
            line.text = text;
            [trend addObject:line];
        }
        _trend = trend;
        for (UIView* part in [@[ _field, _gear, _more ] arrayByAddingObjectsFromArray:trend]) {
            [self.screen addSubview:part];
        }
        [self applyTheme];
    }
    return self;
}

- (void)applyTheme {
    [super applyTheme];
    UIColor* gray = self.gray;
    _field.backgroundColor = [PFBSettingsFaintColor() resolvedColorWithTraitCollection:self.traitCollection];
    _fieldGlyph.image = PFBPreviewGlyph(@"search_stroke", 14.0, gray);
    _fieldText.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:14]);
    _fieldText.textColor = gray;
    _gear.image = PFBPreviewGlyph(@"settings_stroke", 20.0, self.ink);
    for (UILabel* line in _trend) {
        BOOL topic = line == _trend[1];
        line.font = topic ? PFBPreviewNameFont() : PFBPreviewSmallFont();
        line.textColor = topic ? self.ink : gray;
    }
    _more.image = PFBPreviewGlyph(@"more_vertical", 16.0, gray);
}

- (void)layoutScreen:(CGSize)size contentTop:(CGFloat)top rtl:(BOOL)rtl {
    [super layoutScreen:size contentTop:top rtl:rtl];

    // The top bar: the search field between the account's photo and the settings gear.
    CGFloat width = size.width;
    CGFloat fieldX = kPFBPreviewPadding + 26.0 + 10.0;
    CGFloat gearX = width - kPFBPreviewPadding - 24.0;
    CGFloat fieldWidth = MAX(0, gearX - 10.0 - fieldX);
    _field.frame = PFBPreviewMirrored(
        CGRectMake(fieldX, (kPFBPreviewTopBar - kPFBExploreField) / 2.0, fieldWidth, kPFBExploreField), width, rtl);
    _fieldGlyph.frame = PFBPreviewMirrored(CGRectMake(10.0, 0, 16.0, kPFBExploreField), fieldWidth, rtl);
    _fieldText.frame = PFBPreviewMirrored(CGRectMake(32.0, 0, MAX(0, fieldWidth - 42.0), kPFBExploreField), fieldWidth, rtl);
    _fieldText.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    _gear.frame = PFBPreviewMirrored(CGRectMake(gearX, (kPFBPreviewTopBar - 24.0) / 2.0, 24.0, 24.0), width, rtl);

    // The trend, its dots at the trailing edge.
    CGFloat y = top + kPFBPreviewPadding;
    _more.frame = PFBPreviewMirrored(CGRectMake(width - kPFBPreviewPadding - 20.0, y, 20.0, 20.0), width, rtl);
    for (UILabel* line in _trend) {
        CGFloat height = ceil(line.font.lineHeight);
        line.frame = PFBPreviewMirrored(
            CGRectMake(kPFBPreviewPadding, y, MAX(0, width - 2 * kPFBPreviewPadding - 24.0), height), width, rtl);
        line.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
        y += height;
    }
}

@end
