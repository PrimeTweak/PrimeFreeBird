// The download options sheet for Tweet and chat media.

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

// Presents the download options for a Tweet's media, from the media's long-press menu
// and from chat media.
@interface PFBDownloadInlineButton : NSObject

- (void)presentDownloadOptionsForMediaEntities:(NSArray*)mediaEntities;

// Saves a video's sound, copied out of its largest MP4. With several videos, the
// video is picked first.
- (void)downloadAudioForMediaEntities:(NSArray*)mediaEntities;

// Whether one of the media is a video with an MP4 to take the sound from.
+ (BOOL)hasAudioInMediaEntities:(NSArray*)mediaEntities;

// Reads a video's variants and picks the best MP4 as a download would, without
// downloading, and notes the download options as proven.
- (void)dryRunForMediaEntities:(NSArray*)mediaEntities;

@end

NS_ASSUME_NONNULL_END
