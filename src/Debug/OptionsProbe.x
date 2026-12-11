// Probe for Twitter 12.51: whether Twitter asks its docking questions when a full-screen
// video closes, and what an empty Chat inbox shows once its suggestions count is 0.

#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"
#import "Common/PFBSettings.h"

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

// MARK: - Docking

// Each docking question, its answer and who asked: Twitter's code, or the tour itself.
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

// MARK: - Chat

// Chat's empty inbox: the switches it reads, with the values it gets.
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
    PFBCompatMeasure(@"12.51 chat", [NSString stringWithFormat:@"Chat tab with Hide suggested chats %@: %@; words: %@",
                                                               [PFBSettings boolForKey:@"hide_suggested_chats"] ? @"on" : @"off",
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
