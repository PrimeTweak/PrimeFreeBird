// Send sound: an imported sound played once for each Tweet or thread handed to the outbox.

#import "Support/HookHelpers.h"
#import "Debug/PFBDebugger.h"

// Marks a composition already handed to the outbox, so its later passes stay silent:
// the end of the undo delay, Send now and the retries.
static char kPFBSendSoundHandedKey;

// The userInfo key the outbox files the composition under.
static NSString* gPFBCompositionKey;

// Marks a composition and the rest of its thread, whose Tweets the outbox hands over one
// at a time, so a thread plays once.
static void PFBSendSoundMark(TFNTwitterComposition* composition) {
    objc_setAssociatedObject(composition, &kPFBSendSoundHandedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    TFNTwitterCompositionReplyChain* chain =
        [composition respondsToSelector:@selector(replyChain)] ? composition.replyChain : nil;
    if (![chain respondsToSelector:@selector(compositions)]) {
        return;
    }
    for (id member in chain.compositions) {
        objc_setAssociatedObject(member, &kPFBSendSoundHandedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

// The outbox posts DidAddUndoable once per batch held for Undo Tweet, with its first
// Tweet, and DidAdd for each Tweet it sends at once, a held one again when its delay ends.
// Runs on the posting thread, so the poster never waits for the main thread.
static void PFBSendSoundHanded(NSNotification* note, BOOL held) {
    TFNTwitterComposition* composition = note.userInfo[gPFBCompositionKey];
    if (!composition) {
        static BOOL said;
        if (!said) {
            said = YES;
            PFBDebugLog(@"[sendsound] %@ carries no composition", note.name);
        }
        return;
    }
    if (!held && objc_getAssociatedObject(composition, &kPFBSendSoundHandedKey)) {
        return;
    }
    PFBSendSoundMark(composition);
    dispatch_block_t sound = ^{
        if (!PFBImportedSoundIsSet(PFBSoundSlotSend)) {
            PFBCOMPAT_OBSERVE(PFBCompat_send_sound, @"Tweet handed to Twitter");
            return;
        }
        if (PFBPlayImportedSound(PFBSoundSlotSend)) {
            PFBCOMPAT_ACTION(PFBCompat_send_sound, @"send sound played");
        }
    };
    if (NSThread.isMainThread) {
        sound();
    } else {
        dispatch_async(dispatch_get_main_queue(), sound);
    }
}

// An outbox constant read from Twitter's exported symbol, or the symbol's name, which is
// also its value, when the symbol cannot be found.
static NSString* PFBOutboxName(const char* symbol) {
    NSString* const* exported = (NSString* const*)dlsym(RTLD_DEFAULT, symbol);
    return exported && *exported ? *exported : @(symbol);
}

void PFBSendSoundStart(void) {
    gPFBCompositionKey = PFBOutboxName("TFNTwitterCompositionOutboxNotificationCompositionUserInfoKey");
    NSNotificationCenter* center = [NSNotificationCenter defaultCenter];
    [center addObserverForName:PFBOutboxName("TFNTwitterCompositionOutboxDidAddUndoableCompositionNotification")
                        object:nil
                         queue:nil
                    usingBlock:^(NSNotification* note) {
                        PFBSendSoundHanded(note, YES);
                    }];
    [center addObserverForName:PFBOutboxName("TFNTwitterCompositionOutboxDidAddCompositionNotification")
                        object:nil
                         queue:nil
                    usingBlock:^(NSNotification* note) {
                        PFBSendSoundHanded(note, NO);
                    }];
}
