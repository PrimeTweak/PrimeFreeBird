// The PrimeFreeBird entry in Twitter's settings, the tab bar there, custom fonts and the Cephei opt-in.

#import "Support/HookHelpers.h"
#import "Support/TwitterChirpFont.h"
#import "Common/PFBCompatibility.h"
#import "Settings/PFBSettingsCellStyle.h"
#import "Settings/Native/PFBNativeSettingsRowCell.h"
#import "Settings/PFBModernSettingsPageViewController.h"
#import "Support/PFBTwitterPopups.h"

// MARK: - PrimeFreeBird settings entry

// The list of Twitter's settings, its root and sub-pages alike.
static BOOL isSettingsClass(UIViewController* viewController) {
    return [viewController isKindOfClass:objc_getClass("_TtC9XSettings26SettingsListViewController")];
}

// The list class backs the root and its sub-pages alike, so the root is the first list in the
// navigation stack.
static BOOL settingsVCIsRoot(UIViewController* settingsVC) {
    for (UIViewController* viewController in settingsVC.navigationController.viewControllers) {
        if (viewController == settingsVC) {
            return YES;
        }

        if (isSettingsClass(viewController)) {
            return NO;
        }
    }

    return NO;
}

// PrimeFreeBird's pages take the look New Twitter settings picks: the one of Twitter's new
// settings when on, the classic one when off.
BOOL PFBSettingsNewLook(void) {
    if ([PFBSettings boolForKey:@"new_twitter_settings"]) {
        PFBCOMPAT_ACTION(PFBCompat_new_twitter_settings, @"PrimeFreeBird opened in the new look");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_new_twitter_settings, @"PrimeFreeBird opened in the classic look");
    return NO;
}

// MARK: - Tab bar in the settings

// Twitter keeps its tab bar on screen in the settings. It is hidden with
// Twitter's own call, which selecting a tab undoes. Under Twitter's own Liquid
// Glass no tab bar controller holds the bar, so its chrome is hidden instead.
static void setSettingsTabBarHidden(UIViewController* settingsVC, BOOL hidden) {
    PFBGlassTabBarHideForSettings(hidden);
    T1TabBarViewController* tabBar = [settingsVC respondsToSelector:@selector(tfn_tabBarIntegration)]
                                         ? [settingsVC tfn_tabBarIntegration]
                                         : nil;
    if (![tabBar respondsToSelector:@selector(setTabBarHidden:withDuration:)]) {
        return;
    }
    PFBCompatReach(PFBCompatPath_settings_tab_bar);
    [tabBar setTabBarHidden:hidden withDuration:0.0];
    if (hidden) {
        PFBCOMPAT_ACTION(PFBCompat_custom_tab_bar, @"tab bar hidden in Twitter settings");
    }
}

// Leaving the settings: the page or a controller holding it is dismissed (a gear's
// settings close as a whole), or it is popped with no other settings page left in its stack.
static BOOL settingsVCLeavesSettings(UIViewController* settingsVC) {
    for (UIViewController* holder = settingsVC; holder; holder = holder.parentViewController) {
        if (holder.isBeingDismissed) {
            return YES;
        }
    }
    UINavigationController* stack = settingsVC.navigationController;
    if (!settingsVC.isMovingFromParentViewController) {
        return NO;
    }
    for (UIViewController* viewController in stack.viewControllers) {
        if (viewController != settingsVC && isSettingsClass(viewController)) {
            return NO;
        }
    }
    return YES;
}

// MARK: - Twitter's new settings

@interface _TtC9XSettings26SettingsListViewController : UIViewController
@end

// The PrimeFreeBird row on top of Twitter's new settings list. It copies the height, font,
// icon frame and chevron of the list's own rows once one is on screen, starting from their
// usual layout. Frames are kept left to right and mirrored when drawn.
@interface PFBNewSettingsRow : UIControl
@property (nonatomic, strong) UIImageView* icon;
@property (nonatomic, strong) UILabel* title;
@property (nonatomic, strong) UIImageView* chevron;
@property (nonatomic, weak) UIViewController* list;
@property (nonatomic) CGFloat rowHeight;
@property (nonatomic) CGRect iconFrame;
@property (nonatomic) CGRect titleFrame;
// Its x is counted from the row's trailing edge.
@property (nonatomic) CGRect chevronFrame;
@property (nonatomic) BOOL matched;
@property (nonatomic) BOOL chevronCopied;
@end

// Shown inside the row: neither the view nor a container up to the row is hidden.
static BOOL PFBShownInRow(UIView* view, UIView* row) {
    for (UIView* current = view; current && current != row; current = current.superview) {
        if (current.hidden || current.alpha < 0.01) {
            return NO;
        }
    }
    return YES;
}

// Turns a frame between left-to-right terms and a right-to-left row; the flip is the same
// both ways.
static CGRect PFBMirrored(CGRect frame, CGFloat width, BOOL rtl) {
    if (rtl) {
        frame.origin.x = width - CGRectGetMaxX(frame);
    }
    return frame;
}

@implementation PFBNewSettingsRow

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        PFBNativeSettingsRowStyle* style = [PFBNativeSettingsRowStyle shared];
        _rowHeight = style.rowHeight;
        _iconFrame = style.iconFrame;
        _titleFrame = style.titleFrame;
        _chevronFrame = style.chevronFrame;
        _icon = [[UIImageView alloc] init];
        _icon.contentMode = UIViewContentModeScaleAspectFit;
        _icon.image = [PFBBundlePDFImage(@"bird_stroke.pdf", CGSizeMake(24, 24), 20.0 / 24.0)
            imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
        _title = [[UILabel alloc] init];
        _title.text = @PFB_PRODUCT_NAME;
        _title.font = [TwitterChirpFont(TwitterFontStyleRegular) fontWithSize:16];
        _chevron = [[UIImageView alloc] init];
        _chevron.contentMode = UIViewContentModeCenter;
        for (UIView* part in @[ _icon, _title, _chevron ]) {
            part.userInteractionEnabled = NO;
            [self addSubview:part];
        }
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = @PFB_PRODUCT_NAME;
        self.accessibilityTraits = UIAccessibilityTraitButton;
        [self addTarget:self action:@selector(pfbOpen) forControlEvents:UIControlEventTouchUpInside];
        [self pfbApplyColors];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat width = self.bounds.size.width;
    BOOL rtl = self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
    CGRect chevron = self.chevronFrame;
    chevron.origin.x = width - chevron.origin.x;
    CGRect title = self.titleFrame;
    title.size.width = MAX(0, CGRectGetMinX(chevron) - 8 - CGRectGetMinX(title));
    self.chevron.frame = PFBMirrored(chevron, width, rtl);
    self.icon.frame = PFBMirrored(self.iconFrame, width, rtl);
    self.title.frame = PFBMirrored(title, width, rtl);
}

// UIKit's own selection gray, or the dark style's shade above its filter.
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    self.backgroundColor = highlighted ? ([PFBDarkModeStyle elevatedBackgroundColor] ?: [UIColor systemGray4Color])
                                       : nil;
}

// A copied chevron may carry the old appearance's color: it is copied again.
- (void)traitCollectionDidChange:(UITraitCollection*)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.matched = NO;
    [self pfbApplyColors];
}

- (void)pfbApplyColors {
    UIColor* ink = PFBSettingsTextColor();
    self.icon.tintColor = ink;
    self.title.textColor = ink;
    if (!self.chevronCopied && [UIImage respondsToSelector:@selector(tfn_vectorImageNamed:fitsSize:fillColor:)]) {
        self.chevron.image = [[UIImage tfn_vectorImageNamed:@"chevron_right"
                                                   fitsSize:self.chevronFrame.size
                                                  fillColor:[UIColor tertiaryLabelColor]]
            imageFlippedForRightToLeftLayoutDirection];
    }
}

// Twitter's rows put the icon at the leading edge, the title at x 64 and the chevron in
// the trailing quarter.
- (void)pfbMatchRowsOf:(UITableView*)table {
    Class rowClass = objc_getClass("_TtC13XDesignSystem7ListRow");
    if (self.matched || !rowClass) {
        return;
    }
    for (UITableViewCell* cell in table.visibleCells) {
        if (![cell isKindOfClass:rowClass]) {
            continue;
        }
        CGFloat width = cell.bounds.size.width;
        BOOL rtl = cell.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        __block UIImageView* icon = nil;
        __block UILabel* title = nil;
        __block UIImageView* chevron = nil;
        PFBWalkAllSubviews(cell, 5, ^(UIView* view) {
          if (view == cell || !PFBShownInRow(view, cell)) {
              return;
          }
          CGRect frame = PFBMirrored([view convertRect:view.bounds toView:cell], width, rtl);
          if ([view isKindOfClass:[UILabel class]]) {
              if (!title && ((UILabel*)view).text.length && CGRectGetMinX(frame) > 56 && CGRectGetMinX(frame) < 72) {
                  title = (UILabel*)view;
              }
          } else if ([view isKindOfClass:[UIImageView class]] && ((UIImageView*)view).image) {
              if (!icon && CGRectGetMinX(frame) < 40 && frame.size.width <= 40) {
                  icon = (UIImageView*)view;
              } else if (!chevron && CGRectGetMinX(frame) > width * 0.75) {
                  chevron = (UIImageView*)view;
              }
          }
        });
        if (!title.font) {
            continue;
        }
        self.title.font = title.font;
        self.titleFrame = PFBMirrored([title convertRect:title.bounds toView:cell], width, rtl);
        if (icon) {
            self.iconFrame = PFBMirrored([icon convertRect:icon.bounds toView:cell], width, rtl);
        }
        if (chevron) {
            CGRect frame = PFBMirrored([chevron convertRect:chevron.bounds toView:cell], width, rtl);
            frame.origin.x = width - frame.origin.x;
            self.chevronFrame = frame;
            self.chevron.contentMode = chevron.contentMode;
            self.chevron.tintColor = chevron.tintColor;
            self.chevron.image = chevron.image;
            self.chevronCopied = YES;
        }
        self.rowHeight = cell.bounds.size.height >= 44 ? cell.bounds.size.height : self.rowHeight;
        self.matched = YES;
        [self setNeedsLayout];
        [self pfbShareStyle];
        return;
    }
}

// PrimeFreeBird's pages in the new look draw their rows with the same values.
- (void)pfbShareStyle {
    PFBNativeSettingsRowStyle* style = [PFBNativeSettingsRowStyle shared];
    style.titleFont = self.title.font;
    style.rowHeight = self.rowHeight;
    style.iconFrame = self.iconFrame;
    style.titleFrame = self.titleFrame;
    style.chevronFrame = self.chevronFrame;
}

- (void)pfbOpen {
    UINavigationController* stack = self.list.navigationController;
    if (!stack) {
        return;
    }
    Class hostClass = objc_getClass("T1HostViewController");
    T1HostViewController* host =
        [hostClass respondsToSelector:@selector(sharedHostViewController)] ? [hostClass sharedHostViewController] : nil;
    id current = [host respondsToSelector:@selector(currentAccount)] ? [host currentAccount] : nil;
    TFNTwitterAccount* account = [current isKindOfClass:objc_getClass("TFNTwitterAccount")] ? current : nil;
    [stack pushViewController:[PFBManager PFBSettingsWithAccount:account native:PFBSettingsNewLook()] animated:YES];
}

@end

static const void* kPFBNewSettingsRowKey = &kPFBNewSettingsRowKey;

// The row is the list's table header, which Twitter leaves empty. A header Twitter sets
// itself is kept, and the report says why no row shows.
static void PFBPlaceNewSettingsRow(UIViewController* list) {
    PFBNewSettingsRow* row = objc_getAssociatedObject(list, kPFBNewSettingsRowKey);
    __block UITableView* table = (UITableView*)row.superview;
    if (![table isKindOfClass:[UITableView class]] || table.tableHeaderView != row) {
        table = nil;
        PFBWalkAllSubviews(list.view, 4, ^(UIView* view) {
          if (!table && [view isKindOfClass:[UITableView class]]) {
              table = (UITableView*)view;
          }
        });
        if (!table) {
            if (list.view.window) {
                PFBCompatMeasure(@"new settings", @"Twitter's settings list not found", 2);
            }
            return;
        }
        if (table.tableHeaderView) {
            PFBCompatMeasure(@"new settings", @"the list already has a header: no PrimeFreeBird row", 2);
            return;
        }
        if (!row) {
            row = [[PFBNewSettingsRow alloc] initWithFrame:CGRectMake(0, 0, table.bounds.size.width, 56)];
            row.list = list;
            objc_setAssociatedObject(list, kPFBNewSettingsRowKey, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        table.tableHeaderView = row;
        PFBCOMPAT_ACTION(PFBCompat_settings_entry, @"row in Twitter's new settings");
    }
    [row pfbMatchRowsOf:table];
    // The table reads its header's height only when the header is set.
    if (fabs(row.frame.size.height - row.rowHeight) > 0.5) {
        row.frame = CGRectMake(0, 0, table.bounds.size.width, row.rowHeight);
        table.tableHeaderView = row;
    }
}

// Twitter's settings hide the tab bar and count as a screen for the theme.
%hook _TtC9XSettings26SettingsListViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    PFBThemeScreenEnter(self);
    setSettingsTabBarHidden(self, YES);
}

- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    if (settingsVCLeavesSettings(self)) {
        setSettingsTabBarHidden(self, NO);
    }
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    PFBThemeScreenLeave(self);
}

// Only the first list of the stack: Twitter may build its sub-pages with the same class.
- (void)viewDidLayoutSubviews {
    %orig;
    if (settingsVCIsRoot(self)) {
        PFBPlaceNewSettingsRow(self);
    }
}
%end

// MARK: - Change font

// The fonts installed with iFont, listed in a file outside the app. A sideloaded app
// cannot read it, and the font picker then gets no Custom fonts button.
static NSString* const kPFBAddedFontsPath = @"/var/mobile/Library/Fonts/AddedFontCache.plist";

%hook UIFontPickerViewController
- (void)viewWillAppear:(BOOL)arg1 {
    %orig(arg1);
    if (![[NSFileManager defaultManager] isReadableFileAtPath:kPFBAddedFontsPath]) {
        return;
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:[[PFBBundle sharedBundle]
                          localizedStringForKey:@"CUSTOM_FONTS_NAVIGATION_BUTTON_TITLE"]
                style:UIBarButtonItemStylePlain
               target:self
               action:@selector(customFontsHandler)];
}
%new
- (void)customFontsHandler {
    NSData* data = [NSData dataWithContentsOfFile:kPFBAddedFontsPath];
    NSDictionary* plistDictionary =
        data ? [NSPropertyListSerialization propertyListWithData:data
                                                         options:NSPropertyListImmutable
                                                          format:NULL
                                                           error:nil]
             : nil;
    if (![plistDictionary isKindOfClass:[NSDictionary class]]) {
        return;
    }
    NSMutableArray* actions = [[NSMutableArray alloc] init];
    [plistDictionary enumerateKeysAndObjectsUsingBlock:^(id _Nonnull key, id _Nonnull obj,
                                                         BOOL* _Nonnull stop) {
        @try {
            NSString* fontName = ((NSArray*)[obj valueForKey:@"psNames"]).firstObject;
            if (![fontName isKindOfClass:[NSString class]] || fontName.length == 0) {
                return;
            }
            TFNActionItem* fontAction = [%c(TFNActionItem)
                actionItemWithTitle:fontName
                             action:^{
                                 if (self.configuration.includeFaces) {
                                     [self setSelectedFontDescriptor:[UIFontDescriptor
                                                                         fontDescriptorWithFontAttributes:@{
                                                                             UIFontDescriptorNameAttribute:
                                                                                 fontName
                                                                         }]];
                                 } else {
                                     [self setSelectedFontDescriptor:[UIFontDescriptor
                                                                         fontDescriptorWithFontAttributes:@{
                                                                             UIFontDescriptorFamilyAttribute:
                                                                                 fontName
                                                                         }]];
                                 }
                                 if ([self.delegate respondsToSelector:@selector(fontPickerViewControllerDidPickFont:)]) {
                                     [self.delegate fontPickerViewControllerDidPickFont:self];
                                 }
                             }];
            [actions addObject:fontAction];
        } @catch (NSException* exception) {
        }
    }];

    // The new look, whose page picks the fonts, shows them in Twitter's Tray; the classic look in
    // Twitter's older sheet, under a title row whose text starts with a line break for its spacing.
    NSString* titleText = [[PFBBundle sharedBundle] localizedStringForKey:@"CUSTOM_FONTS_MENU_TITLE"];
    NSString* trayTitle = [titleText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    id page = self.delegate;
    if ([page isKindOfClass:[PFBModernSettingsPageViewController class]] &&
        ((PFBModernSettingsPageViewController*)page).newLook && PFBPresentTray(self, trayTitle, actions)) {
        return;
    }
    NSAttributedString* AttString = [[NSAttributedString alloc]
        initWithString:titleText
            attributes:@{
                NSFontAttributeName: [PFBManager menuTitleFont],
                NSForegroundColorAttributeName: UIColor.labelColor
            }];
    TFNActiveTextItem* title =
        [[%c(TFNActiveTextItem) alloc] initWithTextModel:[[%c(TFNAttributedTextModel) alloc]
                                                                 initWithAttributedString:AttString]
                                                activeRanges:nil];
    [actions insertObject:title atIndex:0];
    TFNMenuSheetViewController* alert = [[%c(TFNMenuSheetViewController) alloc]
        initWithActionItems:[NSArray arrayWithArray:actions]];
    [alert tfnPresentedCustomPresentFromViewController:self animated:YES completion:nil];
}
%end

// Swaps an app font for the chosen custom one at the same size, keeping bold
// where the original was bold. Returns the original when the feature is off, no
// font is set, or the chosen one will not load.
static UIFont* PFBCustomFont(UIFont* original, BOOL bold) {
    if (!original) {
        return original;
    }
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"custom_fonts"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_custom_fonts, @"font request seen");
        return original;
    }
    NSString* customName = [[NSUserDefaults standardUserDefaults]
        stringForKey:bold ? @"pfb_font_2" : @"pfb_font_1"];
    if (customName.length == 0) {
        // With no font chosen at all, the option has nothing to apply: the sheet counts it as off.
        if (![[NSUserDefaults standardUserDefaults] stringForKey:bold ? @"pfb_font_1" : @"pfb_font_2"].length) {
            PFBCOMPAT_OBSERVE(PFBCompat_custom_fonts, @"font request seen");
        }
        return original;
    }
    UIFont* custom = [UIFont fontWithName:customName size:original.pointSize];
    if (custom) {
        PFBCOMPAT_ACTION(PFBCompat_custom_fonts, @"%@", customName);
    }
    return custom ?: original;
}

// Named-font construction (tweet body and most text styles) funnels through here.
%hook UIFont
+ (UIFont*)tfn_fontWithName:(NSString*)name size:(CGFloat)size {
    UIFont* original = %orig;
    BOOL bold = [name containsString:@"Bold"] || [name containsString:@"Heavy"] ||
                [name containsString:@"Black"] || [name containsString:@"Semibold"];
    return PFBCustomFont(original, bold);
}

// Twitter keeps the CoreText font behind a named font in a cache of three, as its only
// owner: with a regular and a bold custom font, a Tweet's text can outnumber it and use a
// font the cache has just released. Each custom one is kept for the life of the app.
- (id)tfn_CTFont {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults boolForKey:@"custom_fonts"]) {
        return %orig;
    }
    // The regular font is stored as a family name, the bold one as a face name.
    NSString* regular = [defaults stringForKey:@"pfb_font_1"];
    NSString* bold = [defaults stringForKey:@"pfb_font_2"];
    BOOL custom = (regular.length && ([self.familyName isEqualToString:regular] || [self.fontName isEqualToString:regular])) ||
                  (bold.length && ([self.familyName isEqualToString:bold] || [self.fontName isEqualToString:bold]));
    if (!custom) {
        return %orig;
    }
    static NSMutableDictionary* kept;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        kept = [NSMutableDictionary dictionary];
    });
    // Twitter's own key: one entry per face and size. A kept font is answered without the cache.
    NSString* key = [NSString stringWithFormat:@"%@-%@", self.fontName, @(self.pointSize)];
    @synchronized(kept) {
        if (kept[key]) {
            return kept[key];
        }
    }
    id font = %orig;
    if (!font || font == self) {
        return font;
    }
    @synchronized(kept) {
        if (!kept[key]) {
            kept[key] = font;
        }
        return kept[key];
    }
}
%end

@interface XFontCatalog : NSObject
+ (UIFont*)fontForToken:(NSInteger)token;
@end

// The interface's own text (names, buttons, titles) and the tabular counters are
// built by XFontCatalog, which never calls tfn_fontWithName, so they are covered
// here too. Boldness is read from the font the app would have used.
%hook XFontCatalog
+ (UIFont*)customFontOfSize:(CGFloat)size weight:(NSInteger)weight
      scalesWithDynamicType:(BOOL)scales {
    UIFont* original = %orig;
    PFBCompatReach(PFBCompatPath_interface_text);
    BOOL bold = (original.fontDescriptor.symbolicTraits & UIFontDescriptorTraitBold) != 0;
    return PFBCustomFont(original, bold);
}
+ (UIFont*)contentFontWithOffset:(CGFloat)offset weight:(NSInteger)weight {
    UIFont* original = %orig;
    PFBCompatReach(PFBCompatPath_interface_text);
    BOOL bold = (original.fontDescriptor.symbolicTraits & UIFontDescriptorTraitBold) != 0;
    return PFBCustomFont(original, bold);
}
// The text style tokens Twitter's SwiftUI screens read their fonts through.
+ (UIFont*)fontForToken:(NSInteger)token {
    UIFont* original = %orig;
    PFBCompatReach(PFBCompatPath_interface_text);
    BOOL bold = (original.fontDescriptor.symbolicTraits & UIFontDescriptorTraitBold) != 0;
    return PFBCustomFont(original, bold);
}
// Counters and timers ask for digits of equal width so they hold still as they change;
// the custom font keeps them where it has such digits.
+ (UIFont*)tabularDigitsFontOfSize:(CGFloat)size weight:(CGFloat)weight {
    UIFont* original = %orig;
    PFBCompatReach(PFBCompatPath_counter_digits);
    BOOL bold = (original.fontDescriptor.symbolicTraits & UIFontDescriptorTraitBold) != 0;
    UIFont* custom = PFBCustomFont(original, bold);
    return custom == original ? original : PFBTabularDigitsFont(custom);
}
%end

// Text attributes with their font in the custom one at the same size, or nil when nothing
// changes. A missing font stands for UIKit's 17 pt default.
static NSDictionary* PFBAttributesWithCustomFont(NSDictionary* attributes, BOOL bold) {
    UIFont* original = attributes[NSFontAttributeName];
    if (![original isKindOfClass:[UIFont class]]) {
        original = [UIFont systemFontOfSize:17.0 weight:bold ? UIFontWeightSemibold : UIFontWeightRegular];
    }
    UIFont* custom = PFBCustomFont(original, bold);
    if (custom == original) {
        return nil;
    }
    NSMutableDictionary* updated = attributes ? [attributes mutableCopy] : [NSMutableDictionary dictionary];
    updated[NSFontAttributeName] = custom;
    return updated;
}

// A bar button appearance whose titles use the custom font in every state, or nil.
static UIBarButtonItemAppearance* PFBButtonAppearanceWithFont(UIBarButtonItemAppearance* original, BOOL bold) {
    if (!original) {
        return nil;
    }
    UIBarButtonItemAppearance* appearance = [original copy];
    BOOL changed = NO;
    for (UIBarButtonItemStateAppearance* state in
         @[ appearance.normal, appearance.highlighted, appearance.disabled, appearance.focused ]) {
        NSDictionary* attributes = PFBAttributesWithCustomFont(state.titleTextAttributes, bold);
        if (attributes) {
            state.titleTextAttributes = attributes;
            changed = YES;
        }
    }
    return changed ? appearance : nil;
}

// A navigation bar appearance with the custom bold font on its title and Done button and
// the regular one on its other buttons, or nil when nothing changes.
static UINavigationBarAppearance* PFBBarAppearanceWithFonts(UINavigationBarAppearance* original) {
    if (!original) {
        return nil;
    }
    UINavigationBarAppearance* appearance = [original copy];
    BOOL changed = NO;
    NSDictionary* title = PFBAttributesWithCustomFont(appearance.titleTextAttributes, YES);
    if (title) {
        appearance.titleTextAttributes = title;
        changed = YES;
    }
    UIBarButtonItemAppearance* done = PFBButtonAppearanceWithFont(appearance.doneButtonAppearance, YES);
    if (done) {
        appearance.doneButtonAppearance = done;
        changed = YES;
    }
    UIBarButtonItemAppearance* buttons = PFBButtonAppearanceWithFont(appearance.buttonAppearance, NO);
    if (buttons) {
        appearance.buttonAppearance = buttons;
        changed = YES;
    }
    UIBarButtonItemAppearance* back = PFBButtonAppearanceWithFont(appearance.backButtonAppearance, NO);
    if (back) {
        appearance.backButtonAppearance = back;
        changed = YES;
    }
    return changed ? appearance : nil;
}

// Each navigation bar of Twitter's own navigation takes its title and button fonts from
// these appearances, set once its controller has loaded.
%hook XNAVNavigationController
- (void)viewDidLoad {
    %orig;
    PFBCompatReach(PFBCompatPath_navigation_bar_text);
    UINavigationBar* bar = ((UINavigationController*)self).navigationBar;
    UINavigationBarAppearance* standard = PFBBarAppearanceWithFonts(bar.standardAppearance);
    if (standard) {
        bar.standardAppearance = standard;
    }
    UINavigationBarAppearance* scrollEdge = PFBBarAppearanceWithFonts(bar.scrollEdgeAppearance);
    if (scrollEdge) {
        bar.scrollEdgeAppearance = scrollEdge;
    }
    UINavigationBarAppearance* compact = PFBBarAppearanceWithFonts(bar.compactAppearance);
    if (compact) {
        bar.compactAppearance = compact;
    }
    UINavigationBarAppearance* compactEdge = PFBBarAppearanceWithFonts(bar.compactScrollEdgeAppearance);
    if (compactEdge) {
        bar.compactScrollEdgeAppearance = compactEdge;
    }
}
%end

// Cephei blocks HBPreferences access from app processes unless this opt-in
// returns YES.
%hook HBForceCepheiPrefs
+ (BOOL)forceCepheiPrefsWhichIReallyNeedToAccessAndIKnowWhatImDoingISwear {
    return YES;
}
%end
