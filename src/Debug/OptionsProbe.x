// Probe: Twitter's own Undo and Redo after a Home refresh, turned on for this probe. What Twitter
// reads, whether it builds its offer, and what shows on screen after a refresh.

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"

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
