// Probe: Home's new-posts pill and 12.49's scroll-back offer as Twitter drives them, written to
// the tour's journal while a tour runs.

#import <UIKit/UIKit.h>
#import "Common/PFBCompatibility.h"

// At most four lines per event, so a busy timeline leaves room for the others.
static void PFBHomeProbeLog(NSString* event, NSString* detail) {
    static NSMutableDictionary<NSString*, NSNumber*>* counts;
    if (!PFBCompatTourIsRunning()) {
        return;
    }
    @synchronized([UIApplication class]) {
        counts = counts ?: [NSMutableDictionary dictionary];
        NSInteger seen = counts[event].integerValue;
        counts[event] = @(seen + 1);
        if (seen >= 4) {
            return;
        }
    }
    PFBCompatTourLog(@"[probe] Home %@: %@", event, detail);
}

%hook THFHomeTimelineItemsViewController

- (BOOL)canShowUpdateIndicator:(id)indicator withContentNotification:(id)notification {
    BOOL allowed = %orig;
    PFBHomeProbeLog(@"pill asked", [NSString stringWithFormat:@"classic timeline %@ it for %@", allowed ? @"allows" : @"refuses",
                                                                NSStringFromClass([notification class])]);
    return allowed;
}

- (void)_showNewTweetsPillIfNeeded {
    PFBHomeProbeLog(@"pill check", @"classic timeline");
    %orig;
}

- (void)_streamDidUpdateFromAPI:(id)notification {
    %orig;
    PFBHomeProbeLog(@"server update", @"classic timeline");
}

%end

%hook _TtC32TwitterHomeFeatureImplementation28TimelineEngineViewController

- (BOOL)canShowUpdateIndicator:(id)indicator withContentNotification:(id)notification {
    BOOL allowed = %orig;
    PFBHomeProbeLog(@"pill asked", [NSString stringWithFormat:@"new engine %@ it for %@", allowed ? @"allows" : @"refuses",
                                                                NSStringFromClass([notification class])]);
    return allowed;
}

- (void)streamDidUpdateFromAPI:(id)notification {
    %orig;
    PFBHomeProbeLog(@"server update", @"new engine");
}

%end

%hook THFHomeTimelineScrollBackOffer

- (void)streamDidUpdateFromAPI:(id)update {
    PFBHomeProbeLog(@"scroll-back offer update", @"server update received");
    %orig;
}

- (void)performUnlessReaderScrollsBack:(id)work {
    PFBHomeProbeLog(@"scroll-back offer hold", @"work held until the reader scrolls back or not");
    %orig;
}

- (void)readerTappedNewPostsPill {
    PFBHomeProbeLog(@"scroll-back offer tap", @"new-posts pill tapped");
    %orig;
}

- (void)scrollViewWillScrollProgrammatically:(UIScrollView*)scrollView animated:(BOOL)animated {
    PFBHomeProbeLog(@"scroll-back offer move", [NSString stringWithFormat:@"list moved by code from %.0f pt%@",
                                                                          scrollView.contentOffset.y,
                                                                          animated ? @", animated" : @""]);
    %orig;
}

%end
