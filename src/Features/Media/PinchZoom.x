// Pinch to zoom: Twitter's own zoom on photos in its lists, which it turns on account by account.

#import "Support/HookHelpers.h"

%hook TFSAccountFeatureSwitches

// Read by -[TFNDataViewController loadView] as each list is built.
+ (BOOL)isInlineZoomEnabled {
    BOOL zoom = %orig;
    if (![PFBSettings boolForKey:@"pinch_to_zoom"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_pinch_to_zoom, @"read by Twitter");
        return zoom;
    }
    if (zoom) {
        PFBCOMPAT_OBSERVE(PFBCompat_pinch_to_zoom, @"already on in Twitter");
    } else {
        PFBCOMPAT_ACTION(PFBCompat_pinch_to_zoom, @"pinch zoom given to a list");
    }
    return YES;
}

%end
