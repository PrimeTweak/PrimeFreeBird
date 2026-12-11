// Probe for Twitter 12.51: whether Twitter itself asks its docking questions when a
// full-screen video closes.

#import <UIKit/UIKit.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <objc/runtime.h>
#import "Common/PFBCompatibility.h"
#import "Common/PFBSettings.h"

// The first return address in Twitter's frameworks, as "binary+offset": the code that asked.
// The app's own binary is passed over: its main() sits under every run loop call, and the
// video player lives in the frameworks.
static NSString* PFBProbeCaller(void) {
    Dl_info own;
    dladdr((const void*)&PFBProbeCaller, &own);
    const void* app = _dyld_get_image_header(0);
    for (NSNumber* address in [NSThread callStackReturnAddresses]) {
        Dl_info info;
        if (!dladdr((const void*)address.unsignedLongValue, &info) || !info.dli_fname || info.dli_fbase == own.dli_fbase ||
            info.dli_fbase == app) {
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
    return PFBCompatTourIsRunning() ? @"the tour" : @"no Twitter caller";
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
