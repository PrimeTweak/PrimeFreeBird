// Sort replies: the order replies open in; Twitter's own sort control still changes it.
// Replies sorted by likes keep the thread above them in order.

#import <mach-o/dyld.h>
#import <mach-o/loader.h>
#import <mach/mach.h>
#import "Support/HookHelpers.h"

// Twitter's reply orders, as its sorting state and a conversation's requests store them.
enum {
    PFBReplyOrderLikes = 0,
    PFBReplyOrderRecency = 1,
    PFBReplyOrderRelevance = 2,
};

// The order Sort replies asks for; NO while it is off.
static BOOL PFBPreferredReplyOrder(uint8_t* order) {
    switch ([PFBSettings integerForKey:@"reply_sorting"]) {
        case PFBReplySortRecent:
            *order = PFBReplyOrderRecency;
            return YES;
        case PFBReplySortLiked:
            *order = PFBReplyOrderLikes;
            return YES;
        case PFBReplySortRelevant:
            *order = PFBReplyOrderRelevance;
            return YES;
        default:
            return NO;
    }
}

static NSString* PFBReplyOrderName(uint8_t order) {
    switch (order) {
        case PFBReplyOrderLikes:
            return @"Likes";
        case PFBReplyOrderRecency:
            return @"Recency";
        default:
            return @"Relevance";
    }
}

// Above zero while the action of one of Twitter's menu items runs: an order picked there
// is the one kept.
static NSInteger PFBMenuActionDepth;

// Each page of replies is requested in the order held by the conversation's timeline
// transformer: its class, the screen's slot for it and its order field. NO when Twitter
// renamed one of them, so that a sorting state changes only if the requests can follow.
static BOOL PFBRequestOrderFields(Class* transformerClass, ptrdiff_t* slot, ptrdiff_t* field) {
    static Class cls;
    static ptrdiff_t slotOffset = -1;
    static ptrdiff_t fieldOffset = -1;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        Ivar storage = class_getInstanceVariable(objc_getClass("T1ConversationContainerViewController"),
                                                 "$__lazy_storage_$_timelineTransformer");
        cls = objc_getClass("_TtC14T1TwitterSwift31ConversationTimelineTransformer");
        Ivar order = cls ? class_getInstanceVariable(cls, "rankingMode") : NULL;
        if (storage && order) {
            slotOffset = ivar_getOffset(storage);
            fieldOffset = ivar_getOffset(order);
        }
    });
    if (transformerClass) {
        *transformerClass = cls;
    }
    if (slot) {
        *slot = slotOffset;
    }
    if (field) {
        *field = fieldOffset;
    }
    return slotOffset >= 0;
}

// The order a new sorting state starts with; NO keeps Twitter's, as for a pick in its menu.
static BOOL PFBOpeningReplyOrder(uint8_t* order) {
    return PFBMenuActionDepth == 0 && PFBRequestOrderFields(NULL, NULL, NULL) && PFBPreferredReplyOrder(order);
}

%hook TFNActionItem

+ (instancetype)actionItemWithTitle:(NSString*)title
                          imageName:(NSString*)imageName
                             action:(void (^)(void))action {
    if (!action) {
        return %orig;
    }
    void (^tracked)(void) = ^{
        PFBMenuActionDepth++;
        action();
        PFBMenuActionDepth--;
    };
    return %orig(title, imageName, tracked);
}

%end

%hook TFSReplySortingState

- (instancetype)init {
    self = %orig;
    uint8_t order;
    if (!self || !PFBOpeningReplyOrder(&order)) {
        return self;
    }
    switch (order) {
        case PFBReplyOrderRecency:
            [self sortByRecency];
            break;
        case PFBReplyOrderLikes:
            [self sortByLikes];
            break;
        default:
            [self sortByRelevance];
            break;
    }
    return self;
}

%end

// Twitter builds the transformer with the conversation screen, then looks up the
// navigation controller before any request: the order is set there, once per screen.
static const void* kPFBRequestOrderSetKey = &kPFBRequestOrderSetKey;

static void PFBSetRequestOrder(id screen) {
    Class transformerClass;
    ptrdiff_t transformerOffset;
    ptrdiff_t orderOffset;
    if (!PFBRequestOrderFields(&transformerClass, &transformerOffset, &orderOffset)) {
        return;
    }
    void* transformer = *(void**)((uintptr_t)(__bridge void*)screen + (uintptr_t)transformerOffset);
    if (!transformer || objc_getAssociatedObject(screen, kPFBRequestOrderSetKey)) {
        return;
    }
    objc_setAssociatedObject(screen, kPFBRequestOrderSetKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (object_getClass((__bridge id)transformer) != transformerClass) {
        return;
    }
    PFBCompatReach(PFBCompatPath_reply_order_request);
    uint8_t order;
    if (!PFBPreferredReplyOrder(&order)) {
        PFBCOMPAT_OBSERVE(PFBCompat_reply_sorting, @"replies requested in Twitter's order");
        return;
    }
    *((uint8_t*)transformer + orderOffset) = order;
    PFBCOMPAT_ACTION(PFBCompat_reply_sorting, @"replies requested by %@", PFBReplyOrderName(order));
}

%hook T1ConversationContainerViewController

- (UINavigationController*)navigationController {
    PFBSetRequestOrder(self);
    return %orig;
}

%end

// A conversation creates its state with Swift's ReplySortingState.init(rankingMode:),
// reached from T1Twitter through a symbol pointer.
typedef void* (*PFBReplySortingInit)(uint8_t order, void* __attribute__((swift_context)) state)
    __attribute__((swiftcall));
static PFBReplySortingInit gReplySortingInit;

__attribute__((swiftcall)) static void* PFBReplySortingInitHook(uint8_t order,
                                                               void* __attribute__((swift_context)) state) {
    PFBCompatReach(PFBCompatPath_reply_order_set);
    uint8_t preferred;
    return gReplySortingInit(PFBOpeningReplyOrder(&preferred) ? preferred : order, state);
}

// Points every symbol pointer of the image that holds target at replacement. The bound
// address is matched: with chained fixups, the indirect symbol table does not name them.
static NSUInteger PFBRebindPointers(const struct mach_header_64* header, intptr_t slide, void* target,
                                    void* replacement) {
    NSUInteger rebound = 0;
    const struct load_command* cmd = (const struct load_command*)(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++) {
        if (cmd->cmd == LC_SEGMENT_64) {
            const struct segment_command_64* segment = (const struct segment_command_64*)cmd;
            const struct section_64* sections = (const struct section_64*)(segment + 1);
            // A segment made read-only after binding is written through a private copy
            // of its page, then made read-only again.
            vm_prot_t restored = (segment->flags & SG_READ_ONLY) ? VM_PROT_READ : VM_PROT_READ | VM_PROT_WRITE;
            for (uint32_t j = 0; j < segment->nsects; j++) {
                uint32_t type = sections[j].flags & SECTION_TYPE;
                if (type != S_NON_LAZY_SYMBOL_POINTERS) {
                    continue;
                }
                void** slots = (void**)((uintptr_t)slide + sections[j].addr);
                for (uint64_t k = 0; k < sections[j].size / sizeof(void*); k++) {
                    if (slots[k] != target) {
                        continue;
                    }
                    vm_address_t page = (vm_address_t)&slots[k] & ~(vm_address_t)vm_page_mask;
                    if (vm_protect(mach_task_self(), page, vm_page_size, false,
                                   VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) {
                        continue;
                    }
                    slots[k] = replacement;
                    vm_protect(mach_task_self(), page, vm_page_size, false, restored);
                    rebound++;
                }
            }
        }
        cmd = (const struct load_command*)((const char*)cmd + cmd->cmdsize);
    }
    return rebound;
}

static void PFBRebindReplySortingInit(const struct mach_header* header, intptr_t slide) {
    Dl_info info;
    if (header->magic != MH_MAGIC_64 || !dladdr(header, &info) || !info.dli_fname ||
        !strstr(info.dli_fname, "/T1Twitter.framework/T1Twitter")) {
        return;
    }
    NSUInteger rebound = PFBRebindPointers((const struct mach_header_64*)header, slide, (void*)gReplySortingInit,
                                           (void*)PFBReplySortingInitHook);
    if (rebound == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{
            PFBCompatMeasure(@"reply order", @"opening order: no call found in T1Twitter", 2);
        });
    }
}

// MARK: - Replies sorted by likes

// Sorted by likes, the Tweets above the opened one can come back out of thread order. They get
// their slots and sort indexes back oldest first, parent above reply.

static NSDictionary* PFBJSONObject(id value) {
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}

// A Tweet ID made of digits only, or nil.
static NSString* PFBDigits(id value) {
    if (![value isKindOfClass:[NSString class]] || [value length] == 0) {
        return nil;
    }
    NSString* text = value;
    if (text.length > 1 && [text hasPrefix:@"0"]) {
        return nil;
    }
    NSCharacterSet* other = [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet;
    return [text rangeOfCharacterFromSet:other].location == NSNotFound ? text : nil;
}

// Two IDs compared as numbers: the longer is larger, equal lengths compare as text.
static NSComparisonResult PFBCompareIDs(NSString* a, NSString* b) {
    if (a.length != b.length) {
        return a.length < b.length ? NSOrderedAscending : NSOrderedDescending;
    }
    return [a compare:b options:NSLiteralSearch];
}

// The ID of the Tweet an entry replies to, when the page gives it.
static NSString* PFBRepliedToID(NSDictionary* entry) {
    NSDictionary* content = PFBJSONObject(entry[@"content"]);
    NSDictionary* item = PFBJSONObject(content[@"content"] ?: content[@"itemContent"]);
    NSDictionary* results = PFBJSONObject(item[@"tweet_results"] ?: item[@"tweetResults"]);
    NSDictionary* result = PFBJSONObject(results[@"result"]);
    NSDictionary* tweet = PFBJSONObject(result[@"tweet"]) ?: result;
    return PFBDigits(PFBJSONObject(tweet[@"reply_to_results"])[@"rest_id"])
               ?: PFBDigits(PFBJSONObject(tweet[@"legacy"])[@"in_reply_to_status_id_str"]);
}

// The opened Tweet and those above it, put back oldest first in the slots they hold. Only a
// plain chain moves; YES when an entry changed.
static BOOL PFBRepairThread(NSMutableArray* entries, NSString* focalID) {
    NSMutableDictionary<NSString*, NSDictionary*>* posts = [NSMutableDictionary dictionary];
    NSMutableIndexSet* slots = [NSMutableIndexSet indexSet];
    NSMutableArray<NSString*>* sortIndexes = [NSMutableArray array];
    for (NSUInteger i = 0; i < entries.count; i++) {
        NSDictionary* entry = PFBJSONObject(entries[i]);
        id entryID = entry[@"entry_id"] ?: entry[@"entryId"];
        if (![entryID isKindOfClass:[NSString class]] || ![entryID hasPrefix:@"tweet-"]) {
            continue;
        }
        NSString* statusID = PFBDigits([entryID substringFromIndex:6]);
        if (!statusID || PFBCompareIDs(statusID, focalID) == NSOrderedDescending) {
            continue;
        }
        NSString* sortIndex = PFBDigits(entry[@"sort_index"] ?: entry[@"sortIndex"]);
        if (!sortIndex || posts[statusID]) {
            return NO;
        }
        posts[statusID] = entry;
        [slots addIndex:i];
        [sortIndexes addObject:sortIndex];
    }
    if (posts.count < 2) {
        return NO;
    }
    NSArray<NSString*>* oldestFirst = [posts.allKeys sortedArrayUsingComparator:^NSComparisonResult(NSString* a, NSString* b) {
      return PFBCompareIDs(a, b);
    }];
    for (NSUInteger i = 1; i < oldestFirst.count; i++) {
        NSString* parent = PFBRepliedToID(posts[oldestFirst[i]]);
        if (parent && ![parent isEqualToString:oldestFirst[i - 1]]) {
            return NO;
        }
    }
    // The highest sort index shows first.
    [sortIndexes sortUsingComparator:^NSComparisonResult(NSString* a, NSString* b) {
      return PFBCompareIDs(b, a);
    }];
    BOOL changed = NO;
    NSUInteger slot = slots.firstIndex;
    for (NSUInteger i = 0; i < oldestFirst.count; i++) {
        NSDictionary* post = posts[oldestFirst[i]];
        NSString* key = post[@"sort_index"] ? @"sort_index" : @"sortIndex";
        if (entries[slot] != post || ![post[key] isEqual:sortIndexes[i]]) {
            NSMutableDictionary* moved = [post mutableCopy];
            moved[key] = sortIndexes[i];
            entries[slot] = moved;
            changed = YES;
        }
        slot = [slots indexGreaterThanIndex:slot];
    }
    return changed;
}

// A GraphQL request's variables, from its address or its body.
static NSDictionary* PFBRequestVariables(NSURLRequest* request) {
    NSURLComponents* parts = [NSURLComponents componentsWithURL:request.URL resolvingAgainstBaseURL:NO];
    for (NSURLQueryItem* item in parts.queryItems) {
        NSData* data = [item.name isEqualToString:@"variables"] ? [item.value dataUsingEncoding:NSUTF8StringEncoding] : nil;
        NSDictionary* json = data.length ? PFBJSONObject([NSJSONSerialization JSONObjectWithData:data options:0 error:nil]) : nil;
        if (json) {
            return json;
        }
    }
    NSData* body = request.HTTPBody;
    NSDictionary* json = body.length ? PFBJSONObject([NSJSONSerialization JSONObjectWithData:body options:0 error:nil]) : nil;
    return PFBJSONObject(json[@"variables"]) ?: json;
}

// A conversation page sorted by likes, with its thread back in order; nil when nothing moves.
static NSData* PFBThreadInOrder(NSData* data, NSURLRequest* request) {
    NSDictionary* variables = PFBRequestVariables(request);
    id order = variables[@"ranking_mode"] ?: variables[@"rankingMode"];
    NSString* focalID = PFBDigits(variables[@"focal_tweet_id"] ?: variables[@"focalTweetId"]);
    if (![order isEqual:@"Likes"] || !focalID) {
        return nil;
    }
    PFBCompatReach(PFBCompatPath_liked_order);
    NSDictionary* response = PFBJSONObject([NSJSONSerialization JSONObjectWithData:data
                                                                           options:NSJSONReadingMutableContainers
                                                                             error:nil]);
    NSDictionary* page = PFBJSONObject(response[@"data"]);
    NSDictionary* conversation = PFBJSONObject(page[@"threaded_conversation_with_injections_v2"]
                                                   ?: page[@"threadedConversationWithInjectionsV2"]);
    NSArray* instructions = conversation[@"instructions"];
    if (![instructions isKindOfClass:[NSArray class]]) {
        NSString* keys = [[page.allKeys sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@", "];
        PFBCompatMeasure(@"reply order", [NSString stringWithFormat:@"page sorted by likes without a thread: %@", keys ?: @"no data"], 2);
        return nil;
    }
    BOOL changed = NO;
    for (id value in instructions) {
        NSDictionary* instruction = PFBJSONObject(value);
        NSMutableArray* entries = instruction[@"entries"];
        if ([(instruction[@"type"] ?: instruction[@"__typename"]) isEqual:@"TimelineAddEntries"] &&
            [entries isKindOfClass:[NSMutableArray class]]) {
            changed |= PFBRepairThread(entries, focalID);
        }
    }
    if (!changed) {
        PFBCOMPAT_OBSERVE(PFBCompat_reply_sorting, @"thread above replies by likes already in order");
        return nil;
    }
    NSData* repaired = [NSJSONSerialization dataWithJSONObject:response options:0 error:nil];
    if (repaired) {
        PFBCOMPAT_ACTION(PFBCompat_reply_sorting, @"thread above replies by likes put back in order");
    }
    return repaired;
}

%hook TNLResponseInfo

- (instancetype)initWithFinalURLRequest:(NSURLRequest*)request
                            URLResponse:(NSURLResponse*)response
                                 source:(NSInteger)source
                                   data:(NSData*)data
                     temporarySavedFile:(id)temporarySavedFile {
    NSURL* url = [request isKindOfClass:[NSURLRequest class]] ? request.URL : nil;
    BOOL graphQL = data.length && [url.path containsString:@"/graphql/"] && PFBIsXDomain(url.host);
    NSString* operation = graphQL ? url.lastPathComponent : nil;
    if (![operation isEqualToString:@"TweetDetail"] && ![operation isEqualToString:@"ConversationTimeline"]) {
        return %orig;
    }
    NSData* page = PFBThreadInOrder(data, request);
    return page ? %orig(request, response, source, page, temporarySavedFile) : %orig;
}

%end

%ctor {
    %init;
    gReplySortingInit = (PFBReplySortingInit)dlsym(
        RTLD_DEFAULT,
        "$s14TFSTwitterCore17ReplySortingStateC11rankingModeAC14GraphQLScalars015TimelineRankingG5InputO_tcfc");
    if (!gReplySortingInit) {
        dispatch_async(dispatch_get_main_queue(), ^{
            PFBCompatMeasure(@"reply order", @"opening order: Twitter's init not found", 2);
        });
        return;
    }
    _dyld_register_func_for_add_image(PFBRebindReplySortingInit);
}
