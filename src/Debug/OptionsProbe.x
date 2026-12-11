// Probe: Twitter's own Undo and Redo after a Home refresh, turned on for this probe. What Twitter
// reads, whether it builds its offer, and what shows on screen after a refresh. For Twitter 12.51:
// which targets are gone, and who calls the methods that replace them.

#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"
#import "Common/PFBSettings.h"

// MARK: - Switches

static BOOL PFBProbeIsUndoSwitch(NSString* key) {
    return [key isKindOfClass:[NSString class]] &&
           ([key isEqualToString:@"ios_home_timeline_undo_enabled"] ||
            [key isEqualToString:@"ios_home_timeline_undo_redo_enabled"]);
}

// Twitter's own answer is noted, then the switch reads as on.
static BOOL PFBProbeUndoSwitch(NSString* key, BOOL answer, NSString* reader) {
    PFBCompatMeasure(@"undo switches", [NSString stringWithFormat:@"%@ read by %@, Twitter's value %@", key, reader,
                                                                  answer ? @"on" : @"off"],
                     8);
    return YES;
}

%hook TFSFeatureSwitches

- (BOOL)boolForKey:(NSString*)key {
    BOOL answer = %orig;
    return PFBProbeIsUndoSwitch(key) ? PFBProbeUndoSwitch(key, answer, @"boolForKey") : answer;
}

- (BOOL)unsafePeekBoolForKey:(NSString*)key {
    BOOL answer = %orig;
    return PFBProbeIsUndoSwitch(key) ? PFBProbeUndoSwitch(key, answer, @"unsafePeekBoolForKey") : answer;
}

%end

%hook TFSInstrumentedFeatureSwitches

- (BOOL)boolForKey:(NSString*)key {
    BOOL answer = %orig;
    return PFBProbeIsUndoSwitch(key) ? PFBProbeUndoSwitch(key, answer, @"instrumented boolForKey") : answer;
}

- (BOOL)unsafePeekBoolForKey:(NSString*)key {
    BOOL answer = %orig;
    return PFBProbeIsUndoSwitch(key) ? PFBProbeUndoSwitch(key, answer, @"instrumented unsafePeekBoolForKey") : answer;
}

%end

%hook TwitterHomeFeaturesConfiguration

- (BOOL)isHomeTimelineUndoEnabled {
    BOOL answer = %orig;
    PFBCompatMeasure(@"undo switches", [NSString stringWithFormat:@"Home configuration read, its value %@",
                                                                  answer ? @"on" : @"off"],
                     8);
    return YES;
}

%end

// MARK: - What shows on screen

static UIWindow* PFBProbeKeyWindow(void) {
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) {
            continue;
        }
        for (UIWindow* window in ((UIWindowScene*)scene).windows) {
            if (window.isKeyWindow) {
                return window;
            }
        }
    }
    return nil;
}

// The words of a view's labels and buttons, joined.
static NSString* PFBProbeWords(UIView* view) {
    NSMutableArray<NSString*>* words = [NSMutableArray array];
    NSMutableArray<UIView*>* queue = [NSMutableArray arrayWithObject:view];
    while (queue.count && words.count < 4) {
        UIView* node = queue.firstObject;
        [queue removeObjectAtIndex:0];
        NSString* text = [node isKindOfClass:[UILabel class]] ? ((UILabel*)node).text : nil;
        if (text.length) {
            [words addObject:text];
        }
        NSString* label = node.accessibilityLabel;
        if (!text.length && label.length && [node isKindOfClass:[UIControl class]]) {
            [words addObject:[@"label " stringByAppendingString:label]];
        }
        [queue addObjectsFromArray:node.subviews];
    }
    return words.count ? [words componentsJoinedByString:@" | "] : @"no words";
}

// Every visible view whose class name says undo, capsule, pill or toast, with its place and words.
static void PFBProbeScan(NSString* moment) {
    UIWindow* window = PFBProbeKeyWindow();
    NSMutableArray<UIView*>* queue = window ? [NSMutableArray arrayWithObject:window] : [NSMutableArray array];
    NSUInteger visited = 0;
    BOOL found = NO;
    while (queue.count && visited < 4000) {
        UIView* view = queue.firstObject;
        [queue removeObjectAtIndex:0];
        visited++;
        if (view.hidden || view.alpha < 0.01) {
            continue;
        }
        NSString* name = NSStringFromClass([view class]);
        NSString* lower = name.lowercaseString;
        if ([lower containsString:@"undo"] || [lower containsString:@"capsule"] || [lower containsString:@"pill"] ||
            [lower containsString:@"toast"]) {
            CGRect frame = [view convertRect:view.bounds toView:window];
            PFBCompatMeasure(@"undo views", [NSString stringWithFormat:@"%@: %@ at %.0f,%.0f %.0fx%.0f, %@", moment, name,
                                                                       frame.origin.x, frame.origin.y, frame.size.width,
                                                                       frame.size.height, PFBProbeWords(view)],
                             12);
            found = YES;
            continue;
        }
        [queue addObjectsFromArray:view.subviews];
    }
    if (!found) {
        PFBCompatMeasure(@"undo views", [NSString stringWithFormat:@"%@: nothing named undo, capsule, pill or toast", moment], 12);
    }
}

// MARK: - Twitter's offer

%hook THFHomeTimelineUndoOffer

- (id)initWithList:(id)list stream:(id)stream urtTimelineUID:(id)timelineUID settings:(id)settings {
    id offer = %orig;
    PFBCompatMeasure(@"undo offer", [NSString stringWithFormat:@"offer built for %@", timelineUID ?: @"no timeline"], 6);
    return offer;
}

- (void)streamDidUpdateFromAPI:(id)update {
    %orig;
    PFBCompatMeasure(@"undo offer", [NSString stringWithFormat:@"refresh reached the offer (%@)",
                                                               update ? NSStringFromClass([update class]) : @"nil"],
                     6);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      PFBProbeScan(@"1 s after a refresh");
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      PFBProbeScan(@"3 s after a refresh");
    });
}

%end

%hook THFHomeTimelineUndoRestoreFade

- (BOOL)claimFadeForUpdateReplacingSections:(id)oldSections
                               withSections:(id)newSections
                                   animated:(BOOL)animated
                                isScrolling:(BOOL)scrolling {
    BOOL claimed = %orig;
    PFBCompatMeasure(@"undo offer", [NSString stringWithFormat:@"timeline restored by the offer, fade %@",
                                                               claimed ? @"taken" : @"not taken"],
                     6);
    return claimed;
}

%end

// MARK: - Pills

%hook TFNPillControl

- (void)setText:(NSString*)text {
    %orig;
    if ([text isKindOfClass:[NSString class]] && text.length) {
        PFBCompatMeasure(@"undo pills", [NSString stringWithFormat:@"Twitter's pill says \"%@\"", text], 8);
    }
}

%end

%hook TUIPillView

- (void)setText:(NSString*)text {
    %orig;
    if ([text isKindOfClass:[NSString class]] && text.length) {
        PFBCompatMeasure(@"undo pills", [NSString stringWithFormat:@"pill view says \"%@\"", text], 8);
    }
}

%end

// MARK: - Twitter 12.51

// The first return address in Twitter's own code, as "binary+offset": the code that asked.
static NSString* PFBProbeCaller(void) {
    Dl_info own;
    dladdr((const void*)&PFBProbeCaller, &own);
    for (NSNumber* address in [NSThread callStackReturnAddresses]) {
        Dl_info info;
        if (!dladdr((const void*)address.unsignedLongValue, &info) || !info.dli_fname || info.dli_fbase == own.dli_fbase) {
            continue;
        }
        const char* path = info.dli_fname;
        const char* name = strrchr(path, '/') ? strrchr(path, '/') + 1 : path;
        if (!strstr(path, ".app/") || strstr(name, "ubstrate") || strstr(name, "llekit") || strstr(name, "hooker")) {
            continue;
        }
        return [NSString stringWithFormat:@"%s+0x%lx", name,
                                          (unsigned long)(address.unsignedLongValue - (uintptr_t)info.dli_fbase)];
    }
    return @"no Twitter caller";
}

// A probe on a path Twitter runs often reads the stack only for its first calls.
static BOOL PFBProbeBudget(int* left) {
    return __atomic_fetch_sub(left, 1, __ATOMIC_RELAXED) > 0;
}

// Each target of the old and the new code, present or gone on this Twitter.
static void PFBProbeTargets(void) {
    NSArray<NSArray<NSString*>*>* targets = @[
        @[ @"T1URTTimelineNotificationCell", @"-dismissButtonWasTapped" ],
        @[ @"_TtC14T1TwitterSwift27URTTimelineNotificationCell", @"-dismissButtonWasTapped" ],
        @[ @"_TtC14T1TwitterSwift27URTTimelineNotificationCell", @"$$__lazy_storage_$_dismissButton" ],
        @[ @"T1ImmersiveFullScreenViewController", @"-_canDockCurrentVideoToBottomSegment" ],
        @[ @"T1ImmersiveFullScreenViewController", @"-isCurrentCardDockEligible" ],
        @[ @"T1ImmersiveFullScreenViewController", @"-isDropToDockEnabled" ],
        @[ @"TAEDarkColorPalette", @"-navigationBarLogoColor" ],
        @[ @"TAELightColorPalette", @"-navigationBarLogoColor" ],
        @[ @"TFNUIDefaultColorPalette", @"-navigationBarLogoColor" ],
        @[ @"TAEDarkColorPalette", @"-brandLogoColor" ],
        @[ @"TAELightColorPalette", @"-destructiveOutlinedButtonBorderColor" ],
        @[ @"TAELightColorPalette", @"-primaryButtonTextColor" ],
        @[ @"T1StatusSensitiveContentView", @"-layoutSubviews" ],
        @[ @"T1StandardStatusSensitiveContentViewAdapter", @"-shouldBeVisibleForViewModel:" ],
    ];
    NSMutableArray<NSString*>* present = [NSMutableArray array];
    NSMutableArray<NSString*>* gone = [NSMutableArray array];
    for (NSArray<NSString*>* target in targets) {
        Class cls = NSClassFromString(target[0]);
        NSString* member = target[1];
        BOOL found = NO;
        if (cls && [member hasPrefix:@"$"]) {
            found = class_getInstanceVariable(cls, [member substringFromIndex:1].UTF8String) != NULL;
        } else if (cls) {
            found = class_getInstanceMethod(cls, NSSelectorFromString([member substringFromIndex:1])) != NULL;
        }
        [(found ? present : gone) addObject:[NSString stringWithFormat:@"%@ %@", target[0], member]];
    }
    PFBCompatMeasure(@"12.51 targets", [@"gone: " stringByAppendingString:[gone componentsJoinedByString:@", "]], 2);
    PFBCompatMeasure(@"12.51 targets", [@"present: " stringByAppendingString:[present componentsJoinedByString:@", "]], 2);
}

// The top bar logo's color: who asks the palette for it.
%hook TAEDarkColorPalette
- (UIColor*)brandLogoColor {
    static int left = 40;
    if (PFBProbeBudget(&left)) {
        PFBCompatMeasure(@"12.51 logo", [@"dark brandLogoColor asked by " stringByAppendingString:PFBProbeCaller()], 6);
    }
    return %orig;
}
%end

%hook TAELightColorPalette
- (UIColor*)brandLogoColor {
    static int left = 40;
    if (PFBProbeBudget(&left)) {
        PFBCompatMeasure(@"12.51 logo", [@"light brandLogoColor asked by " stringByAppendingString:PFBProbeCaller()], 6);
    }
    return %orig;
}
%end

// Docking a full-screen video into the mini player: each question, its answer and who asked.
static BOOL PFBProbeDockAnswer(NSString* question, BOOL answer) {
    PFBCompatMeasure(@"12.51 docking", [NSString stringWithFormat:@"%@ %@ with Disable mini player %@, asked by %@", question,
                                                                  answer ? @"YES" : @"NO",
                                                                  [PFBSettings boolForKey:@"disable_video_docking"] ? @"on" : @"off",
                                                                  PFBProbeCaller()],
                     8);
    return answer;
}

%hook T1ImmersiveFullScreenViewController
- (BOOL)isDropToDockEnabled {
    return PFBProbeDockAnswer(@"full screen isDropToDockEnabled", %orig);
}
- (BOOL)isCurrentCardDockEligible {
    return PFBProbeDockAnswer(@"full screen isCurrentCardDockEligible", %orig);
}
%end

%hook T1ImmersiveViewController
- (BOOL)isCurrentCardDockEligible {
    return PFBProbeDockAnswer(@"player isCurrentCardDockEligible", %orig);
}
%end

// The notification cell of 12.51: its dismiss button, what the button is wired to, and the
// view model the unified search reads.
%hook _TtC14T1TwitterSwift27URTTimelineNotificationCell

- (void)layoutSubviews {
    %orig;
    static int left = 30;
    if (!PFBProbeBudget(&left)) {
        return;
    }
    UIView* cell = (UIView*)self;
    Ivar field = class_getInstanceVariable(object_getClass(cell), "$__lazy_storage_$_dismissButton");
    id button = field ? object_getIvar(cell, field) : nil;
    NSMutableArray<NSString*>* wiring = [NSMutableArray array];
    if ([button isKindOfClass:[UIControl class]]) {
        UIControl* control = button;
        for (id target in control.allTargets) {
            for (NSNumber* event in @[ @(UIControlEventTouchUpInside), @(UIControlEventPrimaryActionTriggered) ]) {
                for (NSString* action in [control actionsForTarget:target forControlEvent:event.unsignedIntegerValue] ?: @[]) {
                    [wiring addObject:[NSString stringWithFormat:@"%@ on %@", action, target == cell ? @"the cell" : NSStringFromClass([target class])]];
                }
            }
        }
    }
    PFBCompatMeasure(@"12.51 notifications",
                     [NSString stringWithFormat:@"getter dismissButton %@, field %@%@, wired to %@",
                                                [cell respondsToSelector:NSSelectorFromString(@"dismissButton")] ? @"present" : @"absent",
                                                button ? NSStringFromClass([button class]) : @"empty",
                                                button ? ([(UIView*)button superview] ? @" in the cell" : @" not added") : @"",
                                                wiring.count ? [wiring componentsJoinedByString:@", "] : @"nothing"],
                     4);
    Ivar modelField = class_getInstanceVariable(object_getClass(cell), "viewModel");
    id model = modelField ? object_getIvar(cell, modelField) : nil;
    Ivar titleField = model ? class_getInstanceVariable(object_getClass(model), "titleTextModel") : NULL;
    id title = titleField ? object_getIvar(model, titleField) : nil;
    PFBCompatMeasure(@"12.51 notifications",
                     [NSString stringWithFormat:@"view model %@, title text %@", model ? NSStringFromClass([model class]) : @"empty",
                                                [title respondsToSelector:@selector(attributedString)] ? @"readable" : @"not readable"],
                     2);
}

- (void)dismissButtonWasTapped {
    PFBCompatMeasure(@"12.51 notifications", [@"dismiss action reached, from " stringByAppendingString:PFBProbeCaller()], 2);
    %orig;
}

%end

// Chat's empty inbox: the switches it reads, with Twitter's own values.
static BOOL PFBProbeIsInboxKey(NSString* key) {
    return [key isKindOfClass:[NSString class]] && ([key containsString:@"cold_inbox"] || [key containsString:@"inbox_suggestion"]);
}

%hook _TtC16XFeatureSwitches18FeatureSwitchStore

- (BOOL)boolForKey:(NSString*)key {
    BOOL value = %orig;
    if (PFBProbeIsInboxKey(key)) {
        PFBCompatMeasure(@"12.51 chat", [NSString stringWithFormat:@"%@ = %@ (boolForKey)", key, value ? @"YES" : @"NO"], 12);
    }
    return value;
}

- (NSInteger)integerForKey:(NSString*)key {
    NSInteger value = %orig;
    if (PFBProbeIsInboxKey(key)) {
        PFBCompatMeasure(@"12.51 chat", [NSString stringWithFormat:@"%@ = %ld (integerForKey)", key, (long)value], 12);
    }
    return value;
}

- (NSInteger)integerForKey:(NSString*)key defaultValue:(NSInteger)fallback {
    NSInteger value = %orig;
    if (PFBProbeIsInboxKey(key)) {
        PFBCompatMeasure(@"12.51 chat", [NSString stringWithFormat:@"%@ = %ld, default %ld (integerForKey:defaultValue:)", key,
                                                                    (long)value, (long)fallback],
                         12);
    }
    return value;
}

%end

// What the Chat tab shows, without the people in it: its lists with their row counts, and the
// words of its buttons and section headers.
static void PFBProbeChatScreen(UIView* root) {
    NSMutableArray<NSString*>* lists = [NSMutableArray array];
    NSMutableOrderedSet<NSString*>* words = [NSMutableOrderedSet orderedSet];
    NSMutableArray<UIView*>* queue = [NSMutableArray arrayWithObject:root];
    NSUInteger visited = 0;
    while (queue.count && visited < 3000) {
        UIView* view = queue.firstObject;
        [queue removeObjectAtIndex:0];
        visited++;
        if (view.hidden || view.alpha < 0.01) {
            continue;
        }
        if ([view isKindOfClass:[UICollectionView class]] || [view isKindOfClass:[UITableView class]]) {
            NSMutableArray<NSString*>* counts = [NSMutableArray array];
            if ([view isKindOfClass:[UICollectionView class]]) {
                UICollectionView* list = (UICollectionView*)view;
                for (NSInteger s = 0; s < list.numberOfSections && s < 8; s++) {
                    [counts addObject:@([list numberOfItemsInSection:s]).stringValue];
                }
            } else {
                UITableView* list = (UITableView*)view;
                for (NSInteger s = 0; s < list.numberOfSections && s < 8; s++) {
                    [counts addObject:@([list numberOfRowsInSection:s]).stringValue];
                }
            }
            [lists addObject:[NSString stringWithFormat:@"%@ rows %@", NSStringFromClass([view class]), [counts componentsJoinedByString:@"/"]]];
        }
        if ([view isKindOfClass:[UIButton class]]) {
            NSString* title = [(UIButton*)view titleForState:UIControlStateNormal] ?: ((UIButton*)view).configuration.title;
            if (title.length && title.length < 40) {
                [words addObject:title];
            }
        }
        if ([view isKindOfClass:[UICollectionReusableView class]] && ![view isKindOfClass:[UICollectionViewCell class]]) {
            for (UIView* sub in view.subviews) {
                if ([sub isKindOfClass:[UILabel class]] && ((UILabel*)sub).text.length && ((UILabel*)sub).text.length < 40) {
                    [words addObject:((UILabel*)sub).text];
                }
            }
        }
        if ([view isKindOfClass:[UITableViewHeaderFooterView class]] && ((UITableViewHeaderFooterView*)view).textLabel.text.length) {
            [words addObject:((UITableViewHeaderFooterView*)view).textLabel.text];
        }
        [queue addObjectsFromArray:view.subviews];
    }
    PFBCompatMeasure(@"12.51 chat", [NSString stringWithFormat:@"Chat tab: %@; words: %@",
                                                               lists.count ? [lists componentsJoinedByString:@", "] : @"no list",
                                                               words.count ? [words.array componentsJoinedByString:@" | "] : @"none"],
                     3);
}

%hook _TtC14T1TwitterSwift19XChatViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    __weak UIViewController* weakSelf = (UIViewController*)self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      if (weakSelf.viewIfLoaded.window) {
          PFBProbeChatScreen(weakSelf.view);
      }
    });
}

%end

// The sensitive box of 12.51: the view its adapter makes, and its answer to whether the box shows.
%hook T1StandardStatusSensitiveContentViewAdapter

- (id)initializeView {
    id view = %orig;
    PFBCompatMeasure(@"12.51 warnings", [@"box view made: " stringByAppendingString:view ? NSStringFromClass([view class]) : @"none"], 2);
    return view;
}

- (BOOL)shouldBeVisibleForViewModel:(id)model {
    BOOL visible = %orig;
    static int left = 60;
    if (!PFBProbeBudget(&left)) {
        return visible;
    }
    PFBCompatMeasure(@"12.51 warnings", [NSString stringWithFormat:@"box %@ with Hide warnings %@", visible ? @"shown" : @"not shown",
                                                                    [PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"] ? @"on" : @"off"],
                     4);
    return visible;
}

%end

%ctor {
    %init;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
      PFBProbeTargets();
    });
}
