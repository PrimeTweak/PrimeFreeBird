// The Filters button in the Home timeline's top bar, and the Snooze Topics button beside it.

#import "Support/HookHelpers.h"
#import "Features/Timelines/PFBMutedWordsViewController.h"

static const void* kPFBQuickMutedBtnKey = &kPFBQuickMutedBtnKey;
static const void* kPFBSnoozeBtnKey = &kPFBSnoozeBtnKey;
static const void* kPFBQuickMutedColorKey = &kPFBQuickMutedColorKey;
static const void* kPFBQuickMutedItemKey = &kPFBQuickMutedItemKey;

// The avatar is the square view furthest to the left of the bar. Using it as the
// reference makes the added button match Twitter's own vertical rhythm and
// horizontal margin, whatever the bar's height.
static UIView* pfbFindAvatarView(UIView* view, UIView* bar) {
    UIView* best = nil;
    CGFloat bestX = CGFLOAT_MAX;
    for (UIView* subview in view.subviews) {
        CGRect inBar = [subview convertRect:subview.bounds toView:bar];
        CGFloat w = CGRectGetWidth(inBar);
        CGFloat h = CGRectGetHeight(inBar);
        BOOL squarish = (w > 24.0 && w < 44.0 && fabs(w - h) < 2.0);
        if (squarish && CGRectGetMinX(inBar) < CGRectGetWidth(bar.bounds) * 0.25 &&
            CGRectGetMinX(inBar) < bestX) {
            bestX = CGRectGetMinX(inBar);
            best = subview;
        }
        UIView* deeper = pfbFindAvatarView(subview, bar);
        if (deeper) {
            CGRect deepRect = [deeper convertRect:deeper.bounds toView:bar];
            if (CGRectGetMinX(deepRect) < bestX) {
                bestX = CGRectGetMinX(deepRect);
                best = deeper;
            }
        }
    }
    return best;
}

static BOOL pfbControllerIsHome(UIViewController* owner) {
    if (!owner) {
        return NO;
    }
    NSString* name = NSStringFromClass([owner class]);
    // Classes with the PFB prefix, the Timelines settings among them, are never Home.
    if ([name hasPrefix:@"PFB"]) {
        return NO;
    }
    return [name containsString:@"Home"] || [name containsString:@"Timelines"] ||
           [name containsString:@"TimelineContainer"];
}

// Twitter's filter_bars geometry, drawn at the settings gear's weight: three bars
// on a 24-unit canvas, each with its margin on both sides and the height of its middle. A
// block cannot capture a local C array, so the table lives at file scope.
static const CGFloat kPFBBarGeometry[3][2] = {{3.0, 7.0}, {6.0, 12.5}, {9.0, 18.0}};

// The settings gear's side in the same bar.
static const CGFloat kPFBHomeGlyphSide = 27.33;

static CGFloat PFBWholePixels(CGFloat length) {
    CGFloat pixels = MAX(1.0, [UIGraphicsImageRendererFormat preferredFormat].scale);
    return round(length * pixels) / pixels;
}

// The thickness of the strokes, the same for the bars and the clock, on icons of that side.
static CGFloat PFBHomeStroke(CGFloat side) {
    return PFBWholePixels(side * 2.07 / 24.0);
}

// Draws an icon of that side, on whole pixels.
static UIImage* PFBHomeGlyph(CGFloat side, void (^draw)(CGContextRef context)) {
    UIGraphicsImageRendererFormat* format = [UIGraphicsImageRendererFormat preferredFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer* renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side)
                                                                               format:format];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext* context) {
      draw(context.CGContext);
    }];
}

// Every edge falls on a whole pixel, so the bars stay solid black without a gray outline.
static UIImage* PFBFilterBarsGlyph(void) {
    CGFloat scale = kPFBHomeGlyphSide / 24.0;
    CGFloat side = PFBWholePixels(kPFBHomeGlyphSide);
    CGFloat thickness = PFBHomeStroke(kPFBHomeGlyphSide);
    return PFBHomeGlyph(side, ^(CGContextRef context) {
      [[UIColor blackColor] setFill];
      for (NSInteger i = 0; i < 3; i++) {
          CGFloat inset = PFBWholePixels(kPFBBarGeometry[i][0] * scale);
          CGFloat top = PFBWholePixels(kPFBBarGeometry[i][1] * scale - thickness / 2.0);
          CGContextFillRect(context, CGRectMake(inset, top, side - 2.0 * inset, thickness));
      }
    });
}

// Twitter's clock drawn about as wide as the bars, which its own glyph is not, with their strokes. Its
// hands keep their proportions; the upright one falls on whole pixels as the ring's sides do.
UIImage* PFBHomeClockGlyph(CGFloat side, UIColor* color) {
    CGFloat box = PFBWholePixels(side);
    CGFloat stroke = PFBHomeStroke(side);
    CGFloat inset = PFBWholePixels((box - side * 17.5 / 24.0) / 2.0);
    CGFloat reach = (box - 2.0 * inset) / 20.0;
    CGFloat center = box / 2.0;
    CGFloat hand = PFBWholePixels(center - stroke / 2.0) + stroke / 2.0;
    return PFBHomeGlyph(box, ^(CGContextRef context) {
      [color setStroke];
      CGFloat ring = inset + stroke / 2.0;
      UIBezierPath* path = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(CGRectMake(0, 0, box, box), ring, ring)];
      [path moveToPoint:CGPointMake(hand, PFBWholePixels(center - 5.5 * reach))];
      [path addLineToPoint:CGPointMake(hand, center)];
      [path addLineToPoint:CGPointMake(hand + 5.0 * reach, center + 2.0 * reach)];
      path.lineWidth = stroke;
      [path stroke];
    });
}

static UIImage* PFBSnoozeGlyph(void) {
    return PFBHomeClockGlyph(kPFBHomeGlyphSide, [UIColor blackColor]);
}

static NSString* pfbFiltersLabel(void) {
    return [[PFBBundle sharedBundle] localizedStringForKey:@"FILTERS_TITLE"];
}

static NSString* pfbSnoozeLabel(void) {
    return [[PFBBundle sharedBundle] localizedTwitterStringForKey:@"HOME_TIMELINE_SNOOZE_TOPICS_SHEET_TITLE"];
}

// Whether Home shows the Snooze Topics button: while For you is on screen without its tab, whose
// menu opens the same sheet, and Twitter offers that sheet to the account.
static BOOL pfbSnoozeWanted(UIViewController* home) {
    SEL provider = NSSelectorFromString(@"filterStateProvider");
    SEL eligible = NSSelectorFromString(@"isFilterEntrypointEligible");
    if (!PFBHomeWantsSnooze(home) || ![home respondsToSelector:provider] ||
        ![home respondsToSelector:NSSelectorFromString(@"presentHomeTimelineFiltersSheet")]) {
        return NO;
    }
    id state = ((id (*)(id, SEL))objc_msgSend)(home, provider);
    return [state respondsToSelector:eligible] && ((BOOL (*)(id, SEL))objc_msgSend)(state, eligible);
}

static void pfbPresentSnooze(UIViewController* home) {
    SEL present = NSSelectorFromString(@"presentHomeTimelineFiltersSheet");
    if ([home respondsToSelector:present]) {
        ((void (*)(id, SEL))objc_msgSend)(home, present);
    }
}

// The muted words editor as a popover from `anchor`, its arrow on `rect`.
static void pfbPresentQuickMutedWords(UIViewController* owner, UIView* anchor, CGRect rect) {
    if (!owner || !anchor) {
        return;
    }
    while (owner.presentedViewController) {
        owner = owner.presentedViewController;
    }

    PFBMutedWordsViewController* editor = [[PFBMutedWordsViewController alloc] initCompact];
    editor.modalPresentationStyle = UIModalPresentationPopover;

    UIPopoverPresentationController* popover = editor.popoverPresentationController;
    popover.delegate = (id<UIPopoverPresentationControllerDelegate>)editor;
    popover.permittedArrowDirections = UIPopoverArrowDirectionUp;
    popover.sourceView = anchor;
    popover.sourceRect = rect;

    [owner presentViewController:editor animated:YES completion:nil];
}

// One of the buttons added to the classic bar, made on first use and kept in front, in the bar's
// icon color: the glyph is baked in it, so a new color (light or dark) draws it again.
static UIButton* pfbBarButton(UIView* bar, const void* key, UIImage* (*glyph)(void), NSString* label, SEL action) {
    UIButton* button = objc_getAssociatedObject(bar, key);
    if (!button) {
        button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.contentMode = UIViewContentModeCenter;
        button.accessibilityLabel = label;
        [button addTarget:bar action:action forControlEvents:UIControlEventTouchUpInside];
        objc_setAssociatedObject(bar, key, button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (button.superview != bar) {
        [bar addSubview:button];
    }
    [bar bringSubviewToFront:button];
    // Checked on every pass: on a cold launch the theme's window tint claims the icon until the
    // first tab swipe.
    UIColor* color = PFBBarIconColor(bar.traitCollection);
    if (![button.tintColor isEqual:color] || !button.currentImage) {
        button.tintColor = color;
        [button setImage:PFBFlatGlyph(glyph(), color) forState:UIControlStateNormal];
    }
    return button;
}

static void pfbDropBarButton(UIView* bar, const void* key) {
    UIButton* button = objc_getAssociatedObject(bar, key);
    if (button) {
        [button removeFromSuperview];
        objc_setAssociatedObject(bar, key, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

%hook TFNNavigationBar

%new
- (void)pfbShowQuickMutedWords:(id)sender {
    UIView* bar = (UIView*)self;
    UIView* anchor = [sender isKindOfClass:[UIView class]] ? (UIView*)sender : bar;
    pfbPresentQuickMutedWords(PFBOwningTopController(bar), anchor, anchor.bounds);
}

%new
- (void)pfbShowSnooze:(id)sender {
    pfbPresentSnooze(PFBOwningTopController((UIView*)self));
}

// Plain subviews pinned to the trailing edge, re-positioned on every layout pass.
// Bar button items do not show in this container: the bar draws its contents
// through a full-width SwiftUI platter that can cover or ignore them.
- (void)layoutSubviews {
    %orig;

    @try {
        UIView* bar = (UIView*)self;
        if (!bar.window) {
            return;
        }

        // Three states, not two, because TFNNavigationBar is reused across screens.
        // Owner known and home: create or maintain. Owner known and not home:
        // remove. Owner unknown, the chain being incomplete: change nothing.
        UIViewController* owner = PFBOwningTopController(bar);
        if (owner && !pfbControllerIsHome(owner)) {
            pfbDropBarButton(bar, kPFBQuickMutedBtnKey);
            pfbDropBarButton(bar, kPFBSnoozeBtnKey);
            return;
        }
        if (!owner && !objc_getAssociatedObject(bar, kPFBQuickMutedBtnKey)) {
            return;
        }
        UIButton* button = pfbBarButton(bar, kPFBQuickMutedBtnKey, PFBFilterBarsGlyph, pfbFiltersLabel(),
                                        @selector(pfbShowQuickMutedWords:));

        // Aligned on the avatar rather than on the bar's box: the bar is taller
        // than its content, so centering in its bounds would leave the icon high.
        CGFloat side = 34.0;
        CGFloat inset = 16.0;
        CGFloat centerY = CGRectGetMidY(bar.bounds);
        UIView* avatar = pfbFindAvatarView(bar, bar);
        if (avatar) {
            CGRect inBar = [avatar convertRect:avatar.bounds toView:bar];
            centerY = CGRectGetMidY(inBar);
            side = CGRectGetHeight(inBar);
            inset = CGRectGetMinX(inBar);   // mirrors the left margin
        }
        button.frame = CGRectMake(CGRectGetWidth(bar.bounds) - side - inset,
                                  centerY - side / 2.0, side, side);
        PFBCompatReach(PFBCompatPath_home_bar_button);

        if (owner && !pfbSnoozeWanted(owner)) {
            pfbDropBarButton(bar, kPFBSnoozeBtnKey);
        } else if (owner || objc_getAssociatedObject(bar, kPFBSnoozeBtnKey)) {
            UIButton* snooze = pfbBarButton(bar, kPFBSnoozeBtnKey, PFBSnoozeGlyph, pfbSnoozeLabel(),
                                            @selector(pfbShowSnooze:));
            snooze.frame = CGRectOffset(button.frame, -44.0, 0.0);
            PFBCompatReach(PFBCompatPath_following_snooze);
        }
    } @catch (id exception) {
    }
}

%end

@interface _TtC32TwitterHomeFeatureImplementation35HomeTimelineContainerViewController : UIViewController
- (void)pfbShowQuickMutedWordsFrom:(PFBBarGlyphButton*)sender;
- (void)pfbShowSnoozeFrom:(PFBBarGlyphButton*)sender;
@end

// One of Home's own bar items, made on first use and kept on Home. Its glyph carries its color, so
// a new color (light or dark) draws it again.
static UIBarButtonItem* pfbHomeBarItem(UIViewController* home, const void* key, UIImage* (*glyph)(void),
                                       NSString* label, SEL action) {
    UIColor* color = PFBBarIconColor(home.traitCollection);
    UIBarButtonItem* button = objc_getAssociatedObject(home, key);
    if (!button) {
        button = PFBBarGlyphItem(PFBFlatGlyph(glyph(), color), label, home, action);
        objc_setAssociatedObject(home, key, button, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    } else if (![objc_getAssociatedObject(button, kPFBQuickMutedColorKey) isEqual:color]) {
        PFBBarGlyphButton* view = (PFBBarGlyphButton*)button.customView;
        if ([view isKindOfClass:[PFBBarGlyphButton class]]) {
            view.glyph = PFBFlatGlyph(glyph(), color);
        }
    }
    objc_setAssociatedObject(button, kPFBQuickMutedColorKey, color, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return button;
}

// The items with Home's own after them, from the Filters button on: later items sit further left.
static NSArray* pfbItemsWithOurs(NSArray* items, NSArray* ours) {
    NSMutableArray* all = [NSMutableArray arrayWithArray:items ?: @[]];
    for (UIBarButtonItem* button in ours) {
        if (![all containsObject:button]) {
            [all addObject:button];
        }
    }
    return all;
}

// On Twitter's native glass stack the top bar draws the screen's navigation item, so
// there the buttons are bar items of Home, placed again once the screen is up since
// Twitter may set its own items after it appears.
static void pfbPlaceHomeBarItems(UIViewController* home) {
    if (!PFBOnNativeGlassStack(home)) {
        return;
    }
    @try {
        UINavigationItem* item = home.navigationItem;
        if (!item) {
            return;
        }
        PFBCompatReach(PFBCompatPath_home_bar_button);
        NSArray* ours = @[ pfbHomeBarItem(home, kPFBQuickMutedBtnKey, PFBFilterBarsGlyph, pfbFiltersLabel(),
                                          @selector(pfbShowQuickMutedWordsFrom:)) ];
        NSMutableArray* items = [NSMutableArray arrayWithArray:item.rightBarButtonItems ?: @[]];
        if (pfbSnoozeWanted(home)) {
            ours = [ours arrayByAddingObject:pfbHomeBarItem(home, kPFBSnoozeBtnKey, PFBSnoozeGlyph, pfbSnoozeLabel(),
                                                            @selector(pfbShowSnoozeFrom:))];
            PFBCompatReach(PFBCompatPath_following_snooze);
        } else if (objc_getAssociatedObject(home, kPFBSnoozeBtnKey)) {
            [items removeObject:objc_getAssociatedObject(home, kPFBSnoozeBtnKey)];
        }
        // The item keeps the buttons, so Twitter setting its own right items puts them back.
        objc_setAssociatedObject(item, kPFBQuickMutedItemKey, ours, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSArray* placed = pfbItemsWithOurs(items, ours);
        if (![placed isEqualToArray:item.rightBarButtonItems ?: @[]]) {
            item.rightBarButtonItems = placed;
        }
    } @catch (id exception) {
    }
}

void PFBRefreshHomeBarButtons(UIViewController* home) {
    pfbPlaceHomeBarItems(home);
    if (home.navigationController.topViewController == home) {
        [home.navigationController.navigationBar setNeedsLayout];
    }
}

// Twitter sets Home's right items as a whole once the screen is up, which drops the added
// buttons: they are kept among the items Twitter sets.
static NSArray* pfbHomeItemsKeepingOurs(UINavigationItem* item, NSArray* items) {
    NSArray* ours = objc_getAssociatedObject(item, kPFBQuickMutedItemKey);
    NSArray* kept = ours ? pfbItemsWithOurs(items, ours) : items;
    if (kept.count == items.count) {
        return items;
    }
    PFBCOMPAT_ACTION(PFBCompat_muted_words, @"Home bar button put back");
    return kept;
}

%hook UINavigationItem

- (void)setRightBarButtonItems:(NSArray*)items {
    %orig(pfbHomeItemsKeepingOurs(self, items));
}

- (void)setRightBarButtonItems:(NSArray*)items animated:(BOOL)animated {
    %orig(pfbHomeItemsKeepingOurs(self, items), animated);
}

%end

%hook _TtC32TwitterHomeFeatureImplementation35HomeTimelineContainerViewController

%new
- (void)pfbShowQuickMutedWordsFrom:(PFBBarGlyphButton*)sender {
    pfbPresentQuickMutedWords((UIViewController*)self, sender, sender.glyphFrame);
}

%new
- (void)pfbShowSnoozeFrom:(PFBBarGlyphButton*)sender {
    pfbPresentSnooze((UIViewController*)self);
}

// Twitter offers its Snooze Topics sheet once the topics are in.
- (void)filterStateProviderDidFetchOptions:(id)provider {
    %orig;
    PFBRefreshHomeBarButtons((UIViewController*)self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    pfbPlaceHomeBarItems((UIViewController*)self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    pfbPlaceHomeBarItems((UIViewController*)self);
}

%end
