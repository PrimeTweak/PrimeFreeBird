// The download options sheet for Tweet and chat media, and the FFmpeg downloads behind it.

#import "Features/Media/PFBDownloadInlineButton.h"
#import "Support/PFBManager.h"
#import <objc/runtime.h>
#import "Common/PFBBundle.h"
#import "Common/PFBSettings.h"
#import "Common/PFBCompatibility.h"
#import "Support/PFBTwitterPopups.h"
#import "FFmpegKitConfig.h"

#pragma mark - Helpers

// Twitter's error toast in its own words: the file could not be downloaded, or Photos refused it.
// Where the app has no toaster, an alert under Twitter's error title with the bundled message.
static void PFBShowDownloadFailure(NSString* messageKey) {
    PFBBundle* bundle = [PFBBundle sharedBundle];
    BOOL photos = [messageKey isEqualToString:@"PHOTOS_SAVE_FAILED_MESSAGE"];
    NSString* toast = [bundle localizedTwitterStringForKey:photos ? @"PHOTO_LIBRARY_EXPORT_ERROR_TOAST_MESSAGE"
                                                                  : @"DOWNLOAD_ERROR_TOAST_MESSAGE"];
    if (PFBPushTwitterToast(toast, nil, PFBToastKindError, nil, nil, NO)) {
        return;
    }
    UIAlertController* alert =
        [UIAlertController alertControllerWithTitle:[bundle localizedTwitterStringForKey:@"ERROR_ALERT_TITLE"]
                                            message:[bundle localizedStringForKey:messageKey]
                                     preferredStyle:UIAlertControllerStyleAlert];
    PFBAlertAddAction(alert, [bundle localizedTwitterStringForKey:@"OK_ACTION_LABEL"], UIAlertActionStyleDefault, YES, nil);
    PFBAlertPresent(alert, topMostController(), YES, nil);
}

// Hands the files to Photos. Once Photos has answered for all of them: the success haptic,
// Twitter's toast for videos and the proof, or the error haptic and the failure when it
// refused any.
static void PFBSaveDownloads(NSArray<NSURL*>* files, BOOL gif) {
    dispatch_group_t group = dispatch_group_create();
    __block BOOL allSaved = YES;
    for (NSURL* file in files) {
        dispatch_group_enter(group);
        [PFBManager saveToPhotos:file
                           asGIF:gif
                      completion:^(BOOL saved) {
                          allSaved = allSaved && saved;
                          dispatch_group_leave(group);
                      }];
    }
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        UINotificationFeedbackGenerator* feedback = [UINotificationFeedbackGenerator new];
        if (allSaved) {
            PFBCOMPAT_ACTION(PFBCompat_direct_save, @"saved to Photos");
            [feedback notificationOccurred:UINotificationFeedbackTypeSuccess];
            if (!gif) {
                PFBPushTwitterToast([[PFBBundle sharedBundle] localizedTwitterStringForKey:@"DOWNLOAD_TOAST_MESSAGE"],
                                    nil, PFBToastKindSuccess, nil, nil, NO);
            }
            return;
        }
        [feedback notificationOccurred:UINotificationFeedbackTypeError];
        PFBShowDownloadFailure(@"PHOTOS_SAVE_FAILED_MESSAGE");
    });
}

#pragma mark - PFBDownloadInlineButton
@interface PFBDownloadInlineButton ()
@property (nonatomic, strong) TFNHUD* hud;
@end

// The mp4 variant with the most pixels, from the WxH its URL carries.
static NSURL* PFBLargestVideo(NSArray<NSURL*>* urls) {
    NSURL* best = urls.firstObject;
    NSInteger bestPixels = -1;
    for (NSURL* url in urls) {
        NSArray<NSString*>* size =
            [[PFBManager getVideoQuality:url.absoluteString] componentsSeparatedByString:@"x"];
        NSInteger pixels = size.count == 2 ? size[0].integerValue * size[1].integerValue : 0;
        if (pixels > bestPixels) {
            bestPixels = pixels;
            best = url;
        }
    }
    return best;
}

// The largest mp4 among a video's variants, or nil when it has none.
static NSURL* PFBLargestMP4(TFSTwitterEntityMedia* media) {
    NSMutableArray<NSURL*>* urls = [NSMutableArray new];
    for (TFSTwitterEntityMediaVideoVariant* variant in media.videoInfo.variants) {
        NSURL* url = variant.url.length ? [NSURL URLWithString:variant.url] : nil;
        if (url && [variant.contentType isEqualToString:@"video/mp4"]) {
            [urls addObject:url];
        }
    }
    return urls.count ? PFBLargestVideo(urls) : nil;
}

// The sizes a stream's master playlist lists, or nil when one of its variants gives none.
static NSArray<NSString*>* PFBPlaylistSizes(NSString* playlist) {
    static NSRegularExpression* attribute;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      attribute = [NSRegularExpression
          regularExpressionWithPattern:@"^#EXT-X-STREAM-INF:(?:[A-Z0-9-]+=(?:\"[^\"]*\"|[^\",]+),)*"
                                       @"RESOLUTION=([1-9][0-9]*x[1-9][0-9]*)(?:,|$)"
                               options:0
                                 error:NULL];
    });
    NSMutableArray<NSString*>* sizes = [NSMutableArray new];
    for (NSString* line in [playlist componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        if (![line hasPrefix:@"#EXT-X-STREAM-INF:"]) {
            continue;
        }
        NSTextCheckingResult* match = [attribute firstMatchInString:line options:0 range:NSMakeRange(0, line.length)];
        if (!match) {
            return nil;
        }
        [sizes addObject:[line substringWithRange:[match rangeAtIndex:1]]];
    }
    return sizes.count ? sizes : nil;
}

// A stream's sizes, read from its master playlist within 5 seconds. FFprobe opens the stream
// only when the playlist gives none; it also gives the duration. Probed says which one answered.
static void PFBLookUpStreamSizes(NSURL* url, BOOL hasMP4,
                                 void (^done)(NSArray<NSString*>* sizes, double durationMs, BOOL probed)) {
    static NSURLSession* session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      NSURLSessionConfiguration* configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
      configuration.timeoutIntervalForRequest = 5;
      configuration.timeoutIntervalForResource = 5;
      session = [NSURLSession sessionWithConfiguration:configuration];
    });
    void (^answer)(NSData*, NSURLResponse*, NSError*) = ^(NSData* data, NSURLResponse* response, NSError* error) {
      NSString* playlist = nil;
      if (!error && [response isKindOfClass:[NSHTTPURLResponse class]] &&
          ((NSHTTPURLResponse*)response).statusCode / 100 == 2 && data.length) {
          playlist = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
      }
      BOOL received = [playlist hasPrefix:@"#EXTM3U"];
      NSArray<NSString*>* sizes = received ? PFBPlaylistSizes(playlist) : nil;
      if (sizes || (!received && hasMP4)) {
          done(sizes ?: @[], 0, NO);
          return;
      }
      dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        MediaInformation* info = [PFBManager getM3U8Information:url];
        NSMutableArray<NSString*>* probedSizes = [NSMutableArray new];
        for (StreamInformation* stream in [info getStreams]) {
            NSNumber* width = [stream getWidth];
            NSNumber* height = [stream getHeight];
            if (width != nil && height != nil) {
                [probedSizes addObject:[NSString stringWithFormat:@"%@x%@", width, height]];
            }
        }
        done(probedSizes, [info getDuration].doubleValue * 1000.0, YES);
      });
    };
    [[session dataTaskWithURL:url completionHandler:answer] resume];
}

@implementation PFBDownloadInlineButton

#pragma mark - Dry run
- (void)dryRunForMediaEntities:(NSArray*)mediaEntities {
    for (TFSTwitterEntityMedia* media in mediaEntities) {
        if (![media isKindOfClass:objc_getClass("TFSTwitterEntityMedia")] || media.mediaType != 3) {
            continue;
        }
        NSMutableArray<NSURL*>* mp4URLs = [NSMutableArray new];
        BOOL playlist = NO;
        for (TFSTwitterEntityMediaVideoVariant* variant in media.videoInfo.variants) {
            NSURL* url = variant.url.length ? [NSURL URLWithString:variant.url] : nil;
            if (url && [variant.contentType isEqualToString:@"video/mp4"]) {
                [mp4URLs addObject:url];
            } else if ([variant.contentType isEqualToString:@"application/x-mpegURL"]) {
                playlist = YES;
            }
        }
        if (mp4URLs.count == 0 && !playlist) {
            PFBCompatTourLog(@"[dlvideo] dry run: no playable variant read");
            return;
        }
        NSString* found = mp4URLs.count
                              ? [NSString stringWithFormat:@"best of %lu MP4s: %@ (dry run)", (unsigned long)mp4URLs.count,
                                                           [PFBManager getVideoQuality:PFBLargestVideo(mp4URLs).absoluteString]]
                              : @"HLS only, no MP4 (dry run)";
        PFBCOMPAT_OBSERVE(PFBCompat_download_highest_quality, @"%@", found);
        PFBCOMPAT_OBSERVE(PFBCompat_download_audio, @"%@",
                          mp4URLs.count ? @"sound source read (dry run)" : @"HLS only, no sound to copy (dry run)");
        PFBCOMPAT_OBSERVE(PFBCompat_direct_save, @"download path read (dry run)");
        return;
    }
    PFBCompatTourLog(@"[dlvideo] dry run: no video among %lu media", (unsigned long)mediaEntities.count);
}

#pragma mark - Download handler
+ (BOOL)hasAudioInMediaEntities:(NSArray*)mediaEntities {
    for (TFSTwitterEntityMedia* media in mediaEntities) {
        if ([media isKindOfClass:objc_getClass("TFSTwitterEntityMedia")] && media.mediaType == 3 &&
            PFBLargestMP4(media)) {
            return YES;
        }
    }
    return NO;
}

- (void)presentDownloadOptionsForMediaEntities:(NSArray*)mediaEntities {
    [self presentOptionsForMediaEntities:mediaEntities audio:NO];
}

- (void)downloadAudioForMediaEntities:(NSArray*)mediaEntities {
    [self presentOptionsForMediaEntities:mediaEntities audio:YES];
}

// The video's own downloads, or its sound alone.
- (void)presentOptionsForMediaEntities:(NSArray*)mediaEntities audio:(BOOL)audio {
    @try {
        // The first item of a sheet is its title; the leading line break spaces it from
        // the sheet's top edge.
        TFNActiveTextItem* (^sheetTitle)(NSString*) = ^TFNActiveTextItem*(NSString* key) {
            NSString* text = [@"\n" stringByAppendingString:[[PFBBundle sharedBundle] localizedStringForKey:key]];
            NSAttributedString* titleString = [[NSAttributedString alloc]
                initWithString:text
                    attributes:@{
                        NSFontAttributeName: [PFBManager menuTitleFont],
                        NSForegroundColorAttributeName: UIColor.labelColor
                    }];
            return [[objc_getClass("TFNActiveTextItem") alloc]
                initWithTextModel:[[objc_getClass("TFNAttributedTextModel") alloc]
                                      initWithAttributedString:titleString]
                     activeRanges:nil];
        };

        void (^showHUD)(NSString*) = ^(NSString* text) {
            self.hud = [[objc_getClass("TFNHUD") alloc] initWithText:text];
            [self.hud show];
        };
        void (^dismissHUD)(void) = ^{
            [self.hud hide];
        };

        // Every download runs through FFmpeg (mp4s copied, GIFs palette-encoded, HLS-only sizes
        // re-encoded); progress is processed time over the video's duration. A collect block gets the
        // file instead of a save, nil on failure; finished runs only after FFmpeg succeeds.
        NSString* downloadingText = [[PFBBundle sharedBundle]
            localizedTwitterStringForKey:@"DOWNLOAD_LIVE_ACTIVITY_DOWNLOADING"];
        void (^ffmpegDownload)(NSString*, NSString*, double, void (^)(NSURL*), void (^)(void)) = ^(
            NSString* args, NSString* ext, double durationMs, void (^collect)(NSURL*), void (^finished)(void)) {
            showHUD(downloadingText);
            // FFmpeg's own log lines stay out of the system log.
            [FFmpegKitConfig setLogRedirectionStrategy:LogRedirectionStrategyNeverPrintLogs];
            NSURL* outFile = [[PFBManager temporaryFolder]
                URLByAppendingPathComponent:[NSString
                                                stringWithFormat:@"%@.%@",
                                                                 NSUUID.UUID
                                                                     .UUIDString,
                                                                 ext]];
            [FFmpegKit
                executeAsync:[NSString stringWithFormat:@"%@ %@", args, outFile.path]
                withCompleteCallback:^(FFmpegSession* session) {
                    ReturnCode* returnCode = [session getReturnCode];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        dismissHUD();
                        BOOL succeeded = [ReturnCode isSuccess:returnCode];
                        if (succeeded && finished) {
                            finished();
                        }
                        if (succeeded && collect) {
                            collect(outFile);
                        } else if (succeeded) {
                            // Photos keeps no audio-only file, so a sound always goes to the save sheet.
                            BOOL audio = [ext isEqualToString:@"m4a"];
                            if (audio || ![PFBSettings boolForKey:@"direct_save"]) {
                                if (!audio) {
                                    PFBCOMPAT_OBSERVE(PFBCompat_direct_save, @"save sheet shown");
                                }
                                [PFBManager showSaveVC:outFile];
                            } else {
                                PFBSaveDownloads(@[ outFile ], [ext isEqualToString:@"gif"]);
                            }
                        } else {
                            [[UINotificationFeedbackGenerator new]
                                notificationOccurred:UINotificationFeedbackTypeError];
                            PFBShowDownloadFailure(@"UNKNOWN_ERROR");
                            if (collect) {
                                collect(nil);
                            }
                        }
                    });
                }
                withLogCallback:nil
                withStatisticsCallback:^(Statistics* statistics) {
                    NSString* detail;
                    if (durationMs > 0) {
                        detail = [PFBManager
                            getDownloadingPercent:MIN([statistics getTime] / durationMs,
                                                      1.0)];
                    } else if ([statistics getSize] > 0) {
                        detail = [NSByteCountFormatter
                            stringFromByteCount:[statistics getSize]
                                     countStyle:NSByteCountFormatterCountStyleFile];
                    } else {
                        return;
                    }
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [self.hud
                            setText:[NSString stringWithFormat:@"%@ %@", downloadingText,
                                                               detail]];
                    });
                }];
        };

        // Variant builders
        TFNActionItem* (^makeMP4Item)(NSURL*, double, NSString*) =
            ^TFNActionItem*(NSURL* url, double durationMs, NSString* itemTitle) {
                return [objc_getClass("TFNActionItem")
                    actionItemWithTitle:itemTitle
                              imageName:@"arrow_down_circle_stroke"
                                 action:^{
                                     ffmpegDownload(
                                         [NSString stringWithFormat:@"-i %@ -c copy",
                                                                    url.absoluteString],
                                         @"mp4", durationMs, nil, nil);
                                 }];
            };

        TFNActionItem* (^makeGIFItem)(NSURL*, double) = ^TFNActionItem*(
            NSURL* url, double durationMs) {
            return [objc_getClass("TFNActionItem")
                actionItemWithTitle:
                    [[PFBBundle sharedBundle]
                        localizedStringForKey:@"DOWNLOAD_AS_GIF_OPTION_TITLE"]
                          imageName:@"arrow_down_circle_stroke"
                             action:^{
                                 ffmpegDownload(
                                     [NSString
                                         stringWithFormat:@"-i %@ -an -vf "
                                                          @"split[a][b];[a]palettegen["
                                                          @"p];[b][p]paletteuse",
                                                          url.absoluteString],
                                     @"gif", durationMs, nil, nil);
                             }];
        };

        TFNActionItem* (^makeHLSItem)(NSURL*, NSString*, double) = ^TFNActionItem*(
            NSURL* url, NSString* resolution, double durationMs) {
            return [objc_getClass("TFNActionItem")
                actionItemWithTitle:resolution
                          imageName:@"arrow_down_circle_stroke"
                             action:^{
                                 ffmpegDownload(
                                     [NSString
                                         stringWithFormat:
                                             @"-i %@ -vf scale=%@:flags=lanczos -c:v "
                                             @"h264_videotoolbox -b:v 2M -c:a copy",
                                             url.absoluteString, resolution],
                                     @"mp4", durationMs, nil, nil);
                             }];
        };

        // A video's sound, copied out of its largest MP4 as is.
        void (^downloadAudio)(TFSTwitterEntityMedia*) = ^(TFSTwitterEntityMedia* media) {
            TFSTwitterEntityMediaVideoInfo* videoInfo = media.videoInfo;
            double durationMs = [videoInfo respondsToSelector:@selector(duration)] ? videoInfo.duration * 1000.0 : 0;
            ffmpegDownload([NSString stringWithFormat:@"-i %@ -map 0:a:0 -vn -c:a copy -f mp4",
                                                      PFBLargestMP4(media).absoluteString],
                           @"m4a", durationMs, nil, ^{
                               PFBCOMPAT_ACTION(PFBCompat_download_audio, @"audio downloaded");
                           });
        };

        // videoInfo.variants backs both video and GIF; photos carry none. The MP4 sizes come
        // from the Tweet, the stream's other sizes from its playlist; an MP4 wins at equal size.
        void (^buildVariantItems)(TFSTwitterEntityMedia*, void (^)(NSString*, NSArray*)) = ^(
            TFSTwitterEntityMedia* media, void (^done)(NSString*, NSArray*)) {
            TFSTwitterEntityMediaVideoInfo* videoInfo = media.videoInfo;
            double tweetDurationMs =
                [videoInfo respondsToSelector:@selector(duration)] ? videoInfo.duration * 1000.0 : 0;
            NSMutableArray<NSURL*>* mp4URLs = [NSMutableArray new];
            NSURL* m3u8URL = nil;
            for (TFSTwitterEntityMediaVideoVariant* variant in videoInfo.variants) {
                NSURL* url =
                    variant.url.length ? [NSURL URLWithString:variant.url] : nil;
                if (!url)
                    continue;

                if ([variant.contentType isEqualToString:@"video/mp4"])
                    [mp4URLs addObject:url];
                else if ([variant.contentType
                             isEqualToString:@"application/x-mpegURL"] &&
                         !m3u8URL)
                    m3u8URL = url;
            }

            // A video with best quality on skips the menu: its mp4 with the most
            // pixels is copied as is, never a re-encoded HLS stream.
            if (media.mediaType == 3 && mp4URLs.count > 0) {
                if ([PFBSettings boolForKey:@"download_highest_quality"]) {
                    ffmpegDownload([NSString stringWithFormat:@"-i %@ -c copy",
                                                              PFBLargestVideo(mp4URLs).absoluteString],
                                   @"mp4", 0, nil, ^{
                                       PFBCOMPAT_ACTION(PFBCompat_download_highest_quality, @"best quality downloaded");
                                   });
                    return;
                }
                PFBCOMPAT_OBSERVE(PFBCompat_download_highest_quality, @"quality menu built");
            } else if (media.mediaType == 3 && [PFBSettings boolForKey:@"download_highest_quality"]) {
                // No MP4 to copy: the resolutions of the stream are offered instead.
                PFBCOMPAT_OBSERVE(PFBCompat_download_highest_quality, @"HLS only, resolutions offered");
            }

            // A GIF offers two formats, a video its qualities.
            NSString* titleKey = media.mediaType == 2 ? @"DOWNLOAD_PICK_FORMAT_TITLE" : @"DOWNLOAD_MENU_TITLE";
            void (^offerVariants)(NSArray<NSString*>*, double) = ^(NSArray<NSString*>* streamSizes, double durationMs) {
                NSMutableArray* items = [NSMutableArray new];
                NSMutableSet<NSString*>* offered = [NSMutableSet new];
                BOOL isGIF = media.mediaType == 2;
                for (NSURL* url in mp4URLs) {
                    NSString* quality = [PFBManager getVideoQuality:url.absoluteString];
                    NSString* itemTitle =
                        isGIF ? [[PFBBundle sharedBundle] localizedStringForKey:@"DOWNLOAD_AS_MP4_OPTION_TITLE"] : quality;
                    [offered addObject:quality];
                    [items addObject:makeMP4Item(url, durationMs, itemTitle)];
                    if (isGIF)
                        [items addObject:makeGIFItem(url, durationMs)];
                }
                for (NSString* size in streamSizes) {
                    if ([offered containsObject:size])
                        continue;

                    [offered addObject:size];
                    [items addObject:makeHLSItem(m3u8URL, size, durationMs)];
                }
                done(titleKey, items);
            };

            if (!m3u8URL) {
                offerVariants(@[], tweetDurationMs);
                return;
            }

            // An answer that comes after its HUD was replaced opens nothing.
            showHUD([[PFBBundle sharedBundle]
                localizedStringForKey:@"FETCHING_PROGRESS_TITLE"]);
            TFNHUD* fetchingHUD = self.hud;
            PFBLookUpStreamSizes(m3u8URL, mp4URLs.count > 0, ^(NSArray<NSString*>* sizes, double durationMs, BOOL probed) {
              dispatch_async(dispatch_get_main_queue(), ^{
                [fetchingHUD hide];
                PFBCompatReach(PFBCompatPath_download_playlist);
                PFBCOMPAT_ACTION(PFBCompat_download_videos, @"%@", probed ? @"video sizes probed in the stream"
                                                                          : @"video sizes read from the playlist");
                if (self.hud == fetchingHUD) {
                    offerVariants(sizes, durationMs > 0 ? durationMs : tweetDurationMs);
                }
              });
            });
        };

        // Videos and GIFs only, so the choice of one or all counts the videos, not
        // every media of the Tweet. A sound comes only from a video with an MP4.
        NSMutableArray<TFSTwitterEntityMedia*>* videoEntities =
            [NSMutableArray new];
        for (TFSTwitterEntityMedia* media in mediaEntities) {
            BOOL offered = audio ? media.mediaType == 3 && PFBLargestMP4(media)
                                 : (media.mediaType == 2 || media.mediaType == 3) && media.videoInfo.variants.count > 0;
            if (offered) {
                [videoEntities addObject:media];
            }
        }
        if (audio && videoEntities.count == 0) {
            PFBShowDownloadFailure(@"UNKNOWN_ERROR");
            return;
        }

        // Twitter's Tray once what opened it has closed, so a video's qualities can follow the
        // list of videos; Twitter's older sheet where the app has no Tray.
        void (^presentSheet)(NSString*, NSArray*) = ^(NSString* titleKey, NSArray* items) {
            // A video with no playable file would open a title and nothing to choose.
            if (items.count == 0) {
                PFBShowDownloadFailure(@"UNKNOWN_ERROR");
                return;
            }
            PFBAfterPresentations(^{
                if (PFBPresentTray(topMostController(), [[PFBBundle sharedBundle] localizedStringForKey:titleKey],
                                   items)) {
                    return;
                }
                NSMutableArray* actions = [NSMutableArray arrayWithObject:sheetTitle(titleKey)];
                [actions addObjectsFromArray:items];
                TFNMenuSheetViewController* sheet =
                    [[objc_getClass("TFNMenuSheetViewController") alloc] initWithActionItems:actions.copy];
                [sheet tfnPresentedCustomPresentFromViewController:topMostController() animated:YES completion:nil];
            });
        };

        if (videoEntities.count > 1) {
            NSMutableArray* groups = [NSMutableArray new];
            [videoEntities enumerateObjectsUsingBlock:^(TFSTwitterEntityMedia* media,
                                                        NSUInteger idx, BOOL* stop) {
                [groups
                    addObject:[objc_getClass("TFNActionItem")
                                  actionItemWithTitle:
                                      [NSString
                                          stringWithFormat:
                                              [[PFBBundle sharedBundle]
                                                  localizedStringForKey:
                                                      @"DOWNLOAD_VIDEO_NUMBER_TITLE"],
                                              (unsigned long)idx + 1]
                                            imageName:@"arrow_down_circle_stroke"
                                               action:^{
                                                   if (audio) {
                                                       downloadAudio(media);
                                                   } else {
                                                       buildVariantItems(media, presentSheet);
                                                   }
                                               }]];
            }];

            // One entry saves the largest mp4 of every video. The downloads run one
            // after the other, as they share the HUD, then are saved together.
            BOOL allVideos = !audio;
            for (TFSTwitterEntityMedia* media in videoEntities) {
                allVideos = allVideos && media.mediaType == 3;
            }
            if (allVideos) {
                PFBCompatReach(PFBCompatPath_download_all);
                NSArray<TFSTwitterEntityMedia*>* queue = videoEntities.copy;
                void (^downloadAll)(void) = ^{
                    NSMutableArray<NSURL*>* files = [NSMutableArray new];
                    __block void (^downloadNext)(NSUInteger);
                    downloadNext = ^(NSUInteger index) {
                        if (index >= queue.count) {
                            // Releasing this block releases what it holds, so the list is
                            // taken out first.
                            NSArray<NSURL*>* finished = files.copy;
                            downloadNext = nil;
                            if (finished.count == 0) {
                                return;
                            }
                            if (![PFBSettings boolForKey:@"direct_save"]) {
                                PFBCOMPAT_OBSERVE(PFBCompat_direct_save, @"save sheet shown");
                                [PFBManager showSaveVCForItems:finished];
                                return;
                            }
                            PFBSaveDownloads(finished, NO);
                            return;
                        }
                        NSURL* url = PFBLargestMP4(queue[index]);
                        if (!url) {
                            downloadNext(index + 1);
                            return;
                        }
                        ffmpegDownload([NSString stringWithFormat:@"-i %@ -c copy", url.absoluteString], @"mp4", 0,
                                       ^(NSURL* file) {
                                           if (file) {
                                               [files addObject:file];
                                           }
                                           downloadNext(index + 1);
                                       }, nil);
                    };
                    downloadNext(0);
                };
                [groups insertObject:[objc_getClass("TFNActionItem")
                                         actionItemWithTitle:[[PFBBundle sharedBundle]
                                                                 localizedStringForKey:
                                                                     @"DOWNLOAD_ALL_VIDEOS_OPTION_TITLE"]
                                                   imageName:@"arrow_down_circle_stroke"
                                                      action:downloadAll]
                             atIndex:0];
            }
            presentSheet(@"DOWNLOAD_PICK_VIDEO_TITLE", groups);
        } else if (audio) {
            downloadAudio(videoEntities.firstObject);
        } else {
            buildVariantItems(videoEntities.firstObject, presentSheet);
        }
    } @catch (__unused NSException* ex) {
        PFBShowDownloadFailure(@"UNKNOWN_ERROR");
    }
}

@end
