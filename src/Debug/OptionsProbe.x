// Probe: what three candidate options rest on. Chat screens and how each was reached, what
// decides whether a video loops, and Twitter's pinch zoom in lists, turned on for this probe.

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"

// MARK: - Reading

// A getter's answer as text: "-" when the object lacks it, "?" for a type not read here.
static NSString* PFBProbeText(id target, NSString* name) {
    SEL selector = NSSelectorFromString(name);
    if (!target || ![target respondsToSelector:selector]) {
        return @"-";
    }
    const char* type = [target methodSignatureForSelector:selector].methodReturnType;
    switch (type[0]) {
        case 'B':
        case 'c':
            return ((BOOL (*)(id, SEL))objc_msgSend)(target, selector) ? @"yes" : @"no";
        case 'q':
        case 'Q':
            return [NSString stringWithFormat:@"%lld", ((long long (*)(id, SEL))objc_msgSend)(target, selector)];
        case 'i':
        case 'I':
            return [NSString stringWithFormat:@"%d", ((int (*)(id, SEL))objc_msgSend)(target, selector)];
        case '@': {
            id value = ((id (*)(id, SEL))objc_msgSend)(target, selector);
            return [value isKindOfClass:[NSString class]] ? value : (value ? NSStringFromClass([value class]) : @"nil");
        }
    }
    return @"?";
}

static id PFBProbeObject(id target, NSString* name) {
    SEL selector = NSSelectorFromString(name);
    if (!target || ![target respondsToSelector:selector] ||
        strcmp([target methodSignatureForSelector:selector].methodReturnType, "@") != 0) {
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)(target, selector);
}

static NSString* PFBProbeName(id object) {
    return object ? NSStringFromClass([object class]) : @"none";
}

// Each distinct line once per launch, and nothing more once a topic holds its cap.
static NSMutableDictionary<NSString*, NSMutableSet<NSString*>*>* gPFBProbeSeen;

static BOOL PFBProbeIsFull(NSString* topic, NSUInteger cap) {
    @synchronized([UIApplication class]) {
        return gPFBProbeSeen[topic].count >= cap;
    }
}

static void PFBProbeNote(NSString* topic, NSString* line, NSUInteger cap) {
    @synchronized([UIApplication class]) {
        gPFBProbeSeen = gPFBProbeSeen ?: [NSMutableDictionary dictionary];
        NSMutableSet<NSString*>* seen = gPFBProbeSeen[topic] ?: [NSMutableSet set];
        gPFBProbeSeen[topic] = seen;
        if (seen.count >= cap || [seen containsObject:line]) {
            return;
        }
        [seen addObject:line];
    }
    PFBCompatMeasure(topic, line, cap);
}

// MARK: - Chat screens

static NSString* gPFBProbeTapCategory;
static CFAbsoluteTime gPFBProbeTapTime;
// The screen in front, kept on the main thread for the player's queue to read.
static NSString* gPFBProbeFront = @"unknown";

// The Swift module named at the start of a class's mangled name; nil for other classes.
static NSString* PFBProbeModule(Class cls) {
    const char* name = class_getName(cls);
    if (strncmp(name, "_TtC", 4) != 0) {
        return nil;
    }
    const char* p = name + 4;
    while (*p == 'C') {
        p++;
    }
    int length = 0;
    while (*p >= '0' && *p <= '9') {
        length = length * 10 + (*p - '0');
        p++;
    }
    if (length <= 0 || (int)strlen(p) < length) {
        return nil;
    }
    return [[NSString alloc] initWithBytes:p length:(NSUInteger)length encoding:NSUTF8StringEncoding];
}

// A screen from Chat's own modules, or one whose class names Chat, such as the Messages tab's.
static BOOL PFBProbeIsChatScreen(UIViewController* controller) {
    NSString* module = PFBProbeModule([controller class]);
    return [module hasPrefix:@"Chat"] || [module hasPrefix:@"DM"] || [module hasPrefix:@"XChat"] ||
           [NSStringFromClass([controller class]) containsString:@"Chat"];
}

static NSString* PFBProbeFrontScreen(void) {
    UIWindow* window = nil;
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow* candidate in ((UIWindowScene*)scene).windows) {
                window = candidate.isKeyWindow ? candidate : window;
            }
        }
    }
    UIViewController* front = window.rootViewController;
    while (front.presentedViewController) {
        front = front.presentedViewController;
    }
    if ([front isKindOfClass:[UINavigationController class]]) {
        front = ((UINavigationController*)front).visibleViewController ?: front;
    }
    return PFBProbeName(front);
}

// The screens a chat screen holds inside it, at most eight, in the order they nest.
static NSString* PFBProbeChildren(UIViewController* controller) {
    NSMutableArray<NSString*>* names = [NSMutableArray array];
    NSMutableArray<UIViewController*>* pending = [controller.childViewControllers mutableCopy];
    while (pending.count && names.count < 8) {
        UIViewController* child = pending.firstObject;
        [pending removeObjectAtIndex:0];
        [names addObject:PFBProbeName(child)];
        [pending addObjectsFromArray:child.childViewControllers];
    }
    return names.count ? [names componentsJoinedByString:@", "] : @"none";
}

// Where a chat screen sits: its place in a stack and the stack's first screen, its parent
// when embedded, what presented it, what it holds, and a notification tapped just before.
static NSString* PFBProbeChatPlace(UIViewController* controller) {
    UINavigationController* nav = controller.navigationController;
    UIViewController* top = controller;
    while (top.parentViewController && top.parentViewController != nav) {
        top = top.parentViewController;
    }
    NSString* stack = @"no stack";
    if (nav) {
        NSUInteger index = [nav.viewControllers indexOfObject:top];
        stack = [NSString stringWithFormat:@"screen %@ of %lu on %@", index == NSNotFound ? @"?" : @(index + 1),
                                           (unsigned long)nav.viewControllers.count, PFBProbeName(nav.viewControllers.firstObject)];
    }
    NSString* parent = top != controller ? [NSString stringWithFormat:@" | inside %@", PFBProbeName(top)] : @"";
    UIViewController* presenter = (nav ?: top).presentingViewController;
    NSString* tap = CFAbsoluteTimeGetCurrent() - gPFBProbeTapTime < 20.0
                        ? [NSString stringWithFormat:@" | after a notification tap (%@)", gPFBProbeTapCategory ?: @"no category"]
                        : @"";
    return [NSString stringWithFormat:@"%@ | %@%@ | presented by %@ | holds %@%@", PFBProbeName(controller), stack, parent,
                                      PFBProbeName(presenter), PFBProbeChildren(controller), tap];
}

%hook UIViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    NSString* front = PFBProbeFrontScreen();
    @synchronized([UIApplication class]) {
        gPFBProbeFront = front;
    }
    if (PFBProbeIsChatScreen(self) && !PFBProbeIsFull(@"chat screens", 20)) {
        PFBProbeNote(@"chat screens", PFBProbeChatPlace(self), 20);
    }
}

%end

%hook _TtC14T1TwitterSwift21T1NotificationHandler

- (void)userNotificationCenter:(id)center didReceiveNotificationResponse:(id)response withCompletionHandler:(id)handler {
    id content = PFBProbeObject(PFBProbeObject(PFBProbeObject(response, @"notification"), @"request"), @"content");
    gPFBProbeTapCategory = PFBProbeObject(content, @"categoryIdentifier");
    gPFBProbeTapTime = CFAbsoluteTimeGetCurrent();
    PFBProbeNote(@"notification taps", [NSString stringWithFormat:@"category %@", gPFBProbeTapCategory ?: @"none"], 6);
    %orig;
}

%end

// MARK: - Video looping

static NSString* PFBProbeFrontNow(void) {
    @synchronized([UIApplication class]) {
        return gPFBProbeFront;
    }
}

// Twitter's own switches for looping videos, read once.
static void PFBProbeLoopSwitches(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      Class switchesClass = objc_getClass("TFSAccountFeatureSwitches");
      id provider = PFBProbeObject(PFBProbeObject((id)switchesClass, @"lastUsedAccountFeatureSwitches"), @"provider");
      SEL numberSelector = @selector(numberForKey:);
      if (![provider respondsToSelector:numberSelector]) {
          PFBProbeNote(@"video loop switches", @"switches unreadable", 1);
          return;
      }
      id cards = ((id (*)(id, SEL, NSString*))objc_msgSend)(provider, numberSelector, @"ios_looping_video_cards_enabled");
      id threshold =
          ((id (*)(id, SEL, NSString*))objc_msgSend)(provider, numberSelector, @"ios_looping_video_duration_threshold");
      PFBProbeNote(@"video loop switches",
                   [NSString stringWithFormat:@"looping video cards %@ | duration threshold %@", cards ?: @"unset",
                                              threshold ?: @"unset"],
                   1);
    });
}

%hook TAVPlayer

// Twitter loops when the player's looping is 1, or when it is 2 and the item prefers it.
- (id)sync_createTechControlState {
    id state = %orig;
    if (PFBProbeIsFull(@"video loop", 16)) {
        return state;
    }
    PFBProbeLoopSwitches();
    id internal = PFBProbeObject(self, @"internalState");
    id item = PFBProbeObject(PFBProbeObject(internal, @"currentItem"), @"config");
    NSString* line = [NSString
        stringWithFormat:@"loops %@ | player looping %@ | item prefers looping %@ | type %@ | auto-advance %@ | in front %@",
                         PFBProbeText(state, @"shouldLoop"), PFBProbeText(internal, @"loopingBehavior"),
                         PFBProbeText(item, @"prefersLooping"), PFBProbeText(PFBProbeObject(item, @"context"), @"videoType"),
                         PFBProbeText(internal, @"shouldAutoAdvance"), PFBProbeFrontNow()];
    PFBProbeNote(@"video loop", line, 16);
    return state;
}

%end

// At the end of a video Twitter starts it over when its looping says so.
%hook TAVFoundationPlayerTechnology

- (void)handleDidPlayToEnd {
    id control = PFBProbeObject(PFBProbeObject(self, @"internalState"), @"controlState");
    PFBProbeNote(@"video ends",
                 [NSString stringWithFormat:@"a video reached its end | starts over %@ | in front %@",
                                            PFBProbeText(control, @"shouldLoop"), PFBProbeFrontNow()],
                 8);
    %orig;
}

%end

// MARK: - Pinch zoom

%hook TFSAccountFeatureSwitches

+ (BOOL)isInlineZoomEnabled {
    BOOL genuine = %orig;
    PFBProbeNote(@"pinch zoom switch", genuine ? @"Twitter's own answer: on" : @"Twitter's own answer: off, turned on by the probe",
                 1);
    return YES;
}

%end

%hook TFNDataViewController

- (void)loadView {
    %orig;
    if (!PFBProbeIsFull(@"pinch zoom lists", 8)) {
        BOOL zoom = PFBProbeObject(self, @"zoomController") != nil;
        PFBProbeNote(@"pinch zoom lists",
                     [NSString stringWithFormat:@"%@ %@", PFBProbeName(self), zoom ? @"has the pinch" : @"has no pinch"], 8);
    }
}

%end

%hook TFNZoomController

- (void)_tfn_pinchAction:(UIPinchGestureRecognizer*)pinch {
    if ([pinch isKindOfClass:[UIGestureRecognizer class]] && pinch.state == UIGestureRecognizerStateBegan) {
        UIView* touched = [pinch.view hitTest:[pinch locationInView:pinch.view] withEvent:nil];
        PFBProbeNote(@"pinch zoom use", [NSString stringWithFormat:@"pinch began on %@", PFBProbeName(touched)], 6);
    }
    %orig;
}

- (void)_tfn_beginZoomTransition {
    %orig;
    PFBProbeNote(@"pinch zoom use", @"zoom opened", 6);
}

- (void)_tfn_endZoomTransition {
    %orig;
    PFBProbeNote(@"pinch zoom use", @"zoom closed", 6);
}

%end
