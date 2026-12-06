// Play videos once: Twitter starts a short video over when its player and the video both ask for
// it. The option keeps that for GIFs only.

#import "Support/HookHelpers.h"

static id PFBLoopObject(id target, NSString* name) {
    SEL selector = NSSelectorFromString(name);
    if (!target || ![target respondsToSelector:selector] ||
        [target methodSignatureForSelector:selector].methodReturnType[0] != '@') {
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)(target, selector);
}

// Twitter's own name for a GIF's video type.
static NSString* PFBGIFVideoType(void) {
    static NSString* gif;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      NSString* __unsafe_unretained* symbol = (NSString* __unsafe_unretained*)dlsym(RTLD_DEFAULT, "TAVVideoTypeGIF");
      gif = symbol && [*symbol isKindOfClass:[NSString class]] ? *symbol : @"GIF";
    });
    return gif;
}

%hook TAVPlayer

// The player's settings for its technology, rebuilt on each change: whether it loops is decided
// here from the player's looping and the current video's.
- (id)sync_createTechControlState {
    id state = %orig;
    SEL loops = NSSelectorFromString(@"shouldLoop");
    SEL setLoops = NSSelectorFromString(@"setShouldLoop:");
    id item = PFBLoopObject(PFBLoopObject(PFBLoopObject(self, @"internalState"), @"currentItem"), @"config");
    id type = PFBLoopObject(PFBLoopObject(item, @"context"), @"videoType");
    if (![state respondsToSelector:loops] || ![state respondsToSelector:setLoops] || ![type isKindOfClass:[NSString class]]) {
        return state;
    }
    BOOL looping = ((BOOL (*)(id, SEL))objc_msgSend)(state, loops);
    if (!looping || [type isEqualToString:PFBGIFVideoType()] || ![PFBSettings boolForKey:@"play_videos_once"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_play_videos_once, @"%@ video read, %@", type, looping ? @"looping" : @"played once");
        return state;
    }
    ((void (*)(id, SEL, BOOL))objc_msgSend)(state, setLoops, NO);
    PFBCOMPAT_ACTION(PFBCompat_play_videos_once, @"%@ video played once", type);
    return state;
}

%end
