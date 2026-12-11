// Sounds imported from Files, decoded once to PCM so the system sound player can play them.

#import "Support/PFBImportedSounds.h"
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import "Support/PFBManager.h"
#import "Debug/PFBDebugger.h"

// Longest sound accepted, in seconds.
static const NSTimeInterval kPFBSoundLongest = 7.0;
enum { kPFBSlotCount = PFBSoundSlotRefreshEnd + 1 };

// Each slot's file and the defaults key of its imported name. The send sound keeps the names it
// had before the refresh sounds joined it, so a sound already imported stays.
static NSString* const kPFBSoundFiles[] = {@"send-sound.caf", @"refresh-pull-sound.caf", @"refresh-end-sound.caf"};
static NSString* const kPFBSoundNameKeys[] = {@"pfb_send_sound_name", @"pfb_refresh_pull_sound_name",
                                              @"pfb_refresh_end_sound_name"};

// Each stored file as a system sound, kept until the file changes; 0 when there is none or it
// could not be created. Used on the main thread only.
static SystemSoundID gPFBSounds[kPFBSlotCount];
static BOOL gPFBSoundLoaded[kPFBSlotCount];

static BOOL PFBSlotIsValid(PFBSoundSlot slot) {
    return slot >= 0 && slot < kPFBSlotCount;
}

static NSURL* PFBSoundFolder(void) {
    NSURL* support = [[NSFileManager defaultManager] URLsForDirectory:NSApplicationSupportDirectory
                                                            inDomains:NSUserDomainMask].firstObject;
    return [support URLByAppendingPathComponent:@PFB_PRODUCT_NAME isDirectory:YES];
}

static NSURL* PFBSoundFile(PFBSoundSlot slot) {
    return [PFBSoundFolder() URLByAppendingPathComponent:kPFBSoundFiles[slot]];
}

BOOL PFBImportedSoundIsSet(PFBSoundSlot slot) {
    return PFBSlotIsValid(slot) && [[NSFileManager defaultManager] fileExistsAtPath:PFBSoundFile(slot).path];
}

NSString* PFBImportedSoundName(PFBSoundSlot slot) {
    return PFBSlotIsValid(slot) ? [[NSUserDefaults standardUserDefaults] stringForKey:kPFBSoundNameKeys[slot]] : nil;
}

// Drops the slot's system sound and creates it again from the stored file, when there is one.
static void PFBReloadSound(PFBSoundSlot slot) {
    if (gPFBSounds[slot]) {
        AudioServicesDisposeSystemSoundID(gPFBSounds[slot]);
        gPFBSounds[slot] = 0;
    }
    gPFBSoundLoaded[slot] = YES;
    if (PFBImportedSoundIsSet(slot) &&
        AudioServicesCreateSystemSoundID((__bridge CFURLRef)PFBSoundFile(slot), &gPFBSounds[slot]) !=
            kAudioServicesNoError) {
        gPFBSounds[slot] = 0;
        PFBDebugLog(@"[sounds] the stored %@ could not be loaded", kPFBSoundFiles[slot]);
    }
}

BOOL PFBPlayImportedSound(PFBSoundSlot slot) {
    if (!PFBSlotIsValid(slot)) {
        return NO;
    }
    if (!gPFBSoundLoaded[slot]) {
        PFBReloadSound(slot);
    }
    if (gPFBSounds[slot]) {
        AudioServicesPlaySystemSound(gPFBSounds[slot]);
    }
    return gPFBSounds[slot] != 0;
}

// Every frame of the input, written as 16-bit interleaved PCM in a CAF file. AVFAudio
// reports some faults as exceptions; they count as a failure here.
static BOOL PFBDecodeSound(AVAudioFile* input, NSURL* destination) {
    AVAudioFormat* format = input.processingFormat;
    NSDictionary* settings = @{
        AVFormatIDKey: @(kAudioFormatLinearPCM),
        AVSampleRateKey: @(format.sampleRate),
        AVNumberOfChannelsKey: @(format.channelCount),
        AVLinearPCMBitDepthKey: @16,
        AVLinearPCMIsFloatKey: @NO,
        AVLinearPCMIsBigEndianKey: @NO,
        AVLinearPCMIsNonInterleaved: @NO,
    };
    AVAudioFramePosition written = 0;
    @try {
        // The writer completes its file when it is released, at the end of the pool.
        @autoreleasepool {
            AVAudioFile* output = [[AVAudioFile alloc] initForWriting:destination settings:settings error:nil];
            AVAudioPCMBuffer* buffer = [[AVAudioPCMBuffer alloc] initWithPCMFormat:format frameCapacity:4096];
            while (output && buffer && [input readIntoBuffer:buffer error:nil] && buffer.frameLength > 0) {
                if (![output writeFromBuffer:buffer error:nil]) {
                    return NO;
                }
                written += buffer.frameLength;
            }
        }
    } @catch (__unused NSException* exception) {
        return NO;
    }
    return written > 0;
}

// Nil once the sound is stored in the slot, else the string key of the reason it was refused.
static NSString* PFBStoreSound(PFBSoundSlot slot, NSURL* source) {
    AVAudioFile* input = [[AVAudioFile alloc] initForReading:source error:nil];
    AVAudioFormat* format = input.processingFormat;
    // More than two channels would need a channel layout to be written.
    if (!input || input.length <= 0 || format.sampleRate <= 0 || format.channelCount > 2) {
        return @"SEND_SOUND_UNREADABLE";
    }
    if (input.length / format.sampleRate > kPFBSoundLongest) {
        return @"SEND_SOUND_TOO_LONG";
    }
    NSFileManager* files = [NSFileManager defaultManager];
    NSURL* partial = [[PFBManager temporaryFolder]
        URLByAppendingPathComponent:[NSUUID.UUID.UUIDString stringByAppendingPathExtension:@"caf"]];
    BOOL stored = PFBDecodeSound(input, partial) &&
                  [files createDirectoryAtURL:PFBSoundFolder() withIntermediateDirectories:YES attributes:nil error:nil];
    if (stored) {
        [files removeItemAtURL:PFBSoundFile(slot) error:nil];
        stored = [files moveItemAtURL:partial toURL:PFBSoundFile(slot) error:nil];
    }
    if (!stored) {
        [files removeItemAtURL:partial error:nil];
    }
    return stored ? nil : @"SEND_SOUND_UNREADABLE";
}

void PFBImportSound(PFBSoundSlot slot, NSURL* source, void (^completion)(NSString* failureKey)) {
    if (!PFBSlotIsValid(slot)) {
        completion(@"SEND_SOUND_UNREADABLE");
        return;
    }
    NSString* name = source.lastPathComponent;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString* failureKey = PFBStoreSound(slot, source);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!failureKey) {
                [[NSUserDefaults standardUserDefaults] setObject:name forKey:kPFBSoundNameKeys[slot]];
            }
            PFBReloadSound(slot);
            completion(failureKey);
        });
    });
}

void PFBRemoveImportedSound(PFBSoundSlot slot) {
    if (!PFBSlotIsValid(slot)) {
        return;
    }
    [[NSFileManager defaultManager] removeItemAtURL:PFBSoundFile(slot) error:nil];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kPFBSoundNameKeys[slot]];
    PFBReloadSound(slot);
}
