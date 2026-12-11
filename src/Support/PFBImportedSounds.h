// Sounds imported from Files: the send sound and the two pull-to-refresh sounds. Each is kept as
// 16-bit PCM in the app's support folder, with the imported file's name for display.

#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PFBSoundSlot) {
    PFBSoundSlotSend,
    PFBSoundSlotRefreshPull,
    PFBSoundSlotRefreshEnd,
};

// Whether the slot holds a sound, and the name of the file it was imported from.
FOUNDATION_EXPORT BOOL PFBImportedSoundIsSet(PFBSoundSlot slot);
FOUNDATION_EXPORT NSString* PFBImportedSoundName(PFBSoundSlot slot);

// Stores an audio file of at most 7 s in the slot, off the main thread; the completion runs on
// the main thread with nil, or the string key of the reason it was refused.
FOUNDATION_EXPORT void PFBImportSound(PFBSoundSlot slot, NSURL* source, void (^completion)(NSString* failureKey));

// Deletes the slot's sound and its name.
FOUNDATION_EXPORT void PFBRemoveImportedSound(PFBSoundSlot slot);

// Plays the slot's sound; NO when it holds none or the file could not be loaded. Main thread only.
FOUNDATION_EXPORT BOOL PFBPlayImportedSound(PFBSoundSlot slot);
