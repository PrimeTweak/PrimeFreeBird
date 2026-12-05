// History's hidden tabs left out: the pages its container built come out of the container's own
// list before anything reads it, so the tabs, their titles and the opening tab all follow.

#import <dlfcn.h>
#import <malloc/malloc.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"
#import "Features/Appearance/Sidebar/PFBHistoryTabs.h"

static char kPFBHistoryLeftOutKey;

// The pages sit in a Swift array, count at +16 and pages from +32, which the container searches
// for a tab. Hidden ones come out in place when no one else holds the buffer; the pages taken out
// are returned, nil when the list could not be changed.
static NSArray* PFBHistoryTakeOutHidden(void* storage) {
    static BOOL (*unique)(const void*);
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      unique = (BOOL (*)(const void*))dlsym(RTLD_DEFAULT, "swift_isUniquelyReferenced_nonNull_native");
    });
    int64_t count = 0;
    BOOL native = storage && !((uintptr_t)storage & 0xC000000000000001ULL) && malloc_zone_from_ptr(storage);
    if (native) {
        memcpy(&count, (const uint8_t*)storage + 16, sizeof(count));
    }
    if (!native || count < 1 || count > 16 || (size_t)(32 + count * 8) > malloc_size(storage)) {
        PFBCompatNoteFailure(PFBCompat_history_tabs, @"History's list of pages unreadable");
        return nil;
    }
    if (!unique || !unique(storage)) {
        PFBCompatNoteFailure(PFBCompat_history_tabs, @"History's list of pages shared, left whole");
        return nil;
    }
    void** pages = (void**)((uint8_t*)storage + 32);
    BOOL out[16] = {NO};
    NSMutableSet<NSNumber*>* found = [NSMutableSet set];
    int64_t kept = 0;
    for (int64_t i = 0; i < count; i++) {
        NSInteger tab = [PFBHistoryTabs tabForPage:(__bridge id)pages[i]];
        if (tab != NSNotFound) {
            [found addObject:@(tab)];
        }
        out[i] = tab != NSNotFound && [PFBHistoryTabs isHidden:tab];
        kept += out[i] ? 0 : 1;
    }
    for (NSNumber* tab in [PFBHistoryTabs tabs]) {
        if ([PFBHistoryTabs isHidden:tab.integerValue] && ![found containsObject:tab]) {
            PFBCompatNoteFailure(PFBCompat_history_tabs, [NSString stringWithFormat:@"%@ page not found in History",
                                                                                    [PFBHistoryTabs nameForTab:tab.integerValue]]);
        }
    }
    if (!kept) {
        return @[];
    }
    // The array's own hold on a page taken out passes to the list returned.
    NSMutableArray* takenOut = [NSMutableArray array];
    int64_t next = 0;
    for (int64_t i = 0; i < count; i++) {
        if (out[i]) {
            [takenOut addObject:(__bridge_transfer id)pages[i]];
        } else {
            pages[next++] = pages[i];
        }
    }
    for (int64_t i = next; i < count; i++) {
        pages[i] = NULL;
    }
    memcpy((uint8_t*)storage + 16, &next, sizeof(next));
    return takenOut;
}

static void PFBHistoryLeaveOutHidden(id container) {
    if (objc_getAssociatedObject(container, &kPFBHistoryLeftOutKey)) {
        return;
    }
    objc_setAssociatedObject(container, &kPFBHistoryLeftOutKey, @[], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    Ivar ivar = class_getInstanceVariable(object_getClass(container), "pageViewControllers");
    if (!ivar) {
        PFBCompatNoteFailure(PFBCompat_history_tabs, @"History's list of pages not found");
        return;
    }
    void* storage = NULL;
    memcpy(&storage, (const uint8_t*)(__bridge void*)container + ivar_getOffset(ivar), sizeof(storage));
    NSArray* takenOut = PFBHistoryTakeOutHidden(storage);
    if (!takenOut) {
        return;
    }
    if (!takenOut.count) {
        PFBCOMPAT_OBSERVE(PFBCompat_history_tabs, @"History's pages read");
        return;
    }
    objc_setAssociatedObject(container, &kPFBHistoryLeftOutKey, takenOut, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSMutableArray<NSString*>* names = [NSMutableArray array];
    for (id page in takenOut) {
        [names addObject:[PFBHistoryTabs nameForTab:[PFBHistoryTabs tabForPage:page]]];
    }
    PFBCOMPAT_ACTION(PFBCompat_history_tabs, @"%@ left out of History", [names componentsJoinedByString:@", "]);
}

%hook _TtC16XActivityHistory38ActivityHistoryContainerViewController

- (void)viewDidLoad {
    PFBHistoryLeaveOutHidden(self);
    %orig;
}

// The tab bar can ask before the page has loaded.
- (NSInteger)numberOfTabsIn:(id)segmentedViewController {
    PFBHistoryLeaveOutHidden(self);
    return %orig;
}

%end
