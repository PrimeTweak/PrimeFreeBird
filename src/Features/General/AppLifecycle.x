// App lifecycle hooks: the padlock, Chat's lock, the classic launch animation and the Liquid
// Glass opt-in.

#import <LocalAuthentication/LocalAuthentication.h>
#import <ImageIO/ImageIO.h>
#import "Support/HookHelpers.h"
#import "Debug/PFBDebugger.h"
#import "Support/TwitterChirpFont.h"

// MARK: - Padlock helpers

static void askToUnlock(void);

static UIWindow* activeKeyWindow(void) {
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState == UISceneActivationStateForegroundActive &&
            [scene isKindOfClass:[UIWindowScene class]]) {
            UIWindowScene* ws = (UIWindowScene*)scene;
            for (UIWindow* w in ws.windows) {
                if (w.isKeyWindow)
                    return w;
            }
            for (UIWindow* w in ws.windows) {
                if (!w.hidden)
                    return w;
            }
        }
    }
    for (UIWindow* w in UIApplication.sharedApplication.windows) {
        if (w.isKeyWindow)
            return w;
    }
    for (UIWindow* w in UIApplication.sharedApplication.windows) {
        if (!w.hidden)
            return w;
    }
    return nil;
}

// The lock screen: Twitter's lock glyph, Locked and an Unlock button. A tap anywhere on it
// asks again.
static UIControl* PFBLockCover(CGRect frame, void (^ask)(void)) {
    UIControl* overlay = [[UIControl alloc] initWithFrame:frame];
    overlay.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.backgroundColor = UIColor.systemBackgroundColor;
    [overlay addAction:[UIAction actionWithHandler:^(__unused UIAction* action) {
                 ask();
             }]
        forControlEvents:UIControlEventTouchUpInside];

    UIImageView* icon = [[UIImageView alloc]
        initWithImage:PFBTwitterGlyphFor(@"lock_stroke", [UIImage systemImageNamed:@"lock.fill"])];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = UIColor.labelColor;

    UILabel* label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text =
        [[PFBBundle sharedBundle] localizedStringForKey:@"PADLOCK_LOCKED_LABEL"];
    label.textColor = UIColor.labelColor;
    label.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleSemibold) fontWithSize:22]);
    label.textAlignment = NSTextAlignmentCenter;

    // Twitter's primary button: the text color filled, the background's color on it.
    UIButton* unlock = [UIButton buttonWithType:UIButtonTypeCustom];
    unlock.translatesAutoresizingMaskIntoConstraints = NO;
    [unlock setTitle:[[PFBBundle sharedBundle] localizedStringForKey:@"PADLOCK_UNLOCK_BUTTON"]
            forState:UIControlStateNormal];
    unlock.titleLabel.font = PFBScaledFont([TwitterChirpFont(TwitterFontStyleBold) fontWithSize:15]);
    unlock.titleLabel.adjustsFontForContentSizeCategory = YES;
    unlock.backgroundColor = UIColor.labelColor;
    [unlock setTitleColor:UIColor.systemBackgroundColor forState:UIControlStateNormal];
    [unlock setTitleColor:[UIColor.systemBackgroundColor colorWithAlphaComponent:0.6]
                 forState:UIControlStateHighlighted];
    unlock.contentEdgeInsets = UIEdgeInsetsMake(0, 24, 0, 24);
    unlock.layer.cornerRadius = 20;
    [unlock addAction:[UIAction actionWithHandler:^(__unused UIAction* action) {
                ask();
            }]
        forControlEvents:UIControlEventTouchUpInside];

    [overlay addSubview:icon];
    [overlay addSubview:label];
    [overlay addSubview:unlock];

    [NSLayoutConstraint activateConstraints:@[
        [icon.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:overlay.centerYAnchor
                                           constant:-40],
        [label.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [label.topAnchor constraintEqualToAnchor:icon.bottomAnchor
                                        constant:8],
        [unlock.centerXAnchor constraintEqualToAnchor:overlay.centerXAnchor],
        [unlock.topAnchor constraintEqualToAnchor:label.bottomAnchor constant:20],
        [unlock.heightAnchor constraintEqualToConstant:40]
    ]];

    return overlay;
}

// The padlock's own window, above the app with its sheets, the debugger and FLEX, so
// nothing the app presents while locked shows over it. Rebuilt only for another scene.
static UIWindow* gPadlockWindow = nil;

static UIWindow* padlockWindowForScene(UIWindowScene* scene) {
    if (gPadlockWindow.windowScene == scene) {
        return gPadlockWindow;
    }
    UIWindow* window = [[UIWindow alloc] initWithWindowScene:scene];
    window.windowLevel = UIWindowLevelAlert + 1000;
    window.rootViewController = [UIViewController new];
    UIView* root = window.rootViewController.view;
    [root addSubview:PFBLockCover(root.bounds, ^{
      askToUnlock();
    })];
    gPadlockWindow = window;
    return window;
}

// The cover over the app while it is locked.
static void showPadlockOverlay(void) {
    UIWindowScene* scene = activeKeyWindow().windowScene;
    if (!scene) {
        return;
    }
    UIWindow* window = padlockWindowForScene(scene);
    window.hidden = NO;
    [window makeKeyWindow];
}

// Hides the cover and gives the key window back to the app's own.
static void removePadlockOverlay(void) {
    if (!gPadlockWindow || gPadlockWindow.hidden) {
        return;
    }
    gPadlockWindow.hidden = YES;
    for (UIWindow* window in gPadlockWindow.windowScene.windows) {
        if (window != gPadlockWindow && !window.hidden && window.windowLevel == UIWindowLevelNormal) {
            [window makeKeyWindow];
            return;
        }
    }
}

// Deliberately in-memory only: the padlock must always re-prompt after a
// relaunch, so persisting this would only risk skipping it.
static BOOL padlockAuthenticated = NO;

// iOS's prompt can make the app inactive, then active again. While it is up, and for the
// activation it leaves behind, the padlock does not ask a second time.
static BOOL padlockAsking = NO;
static BOOL padlockSkipActivation = NO;

static BOOL isAuthenticated(void) {
    return padlockAuthenticated;
}

static void setAuthenticated(BOOL yes) {
    padlockAuthenticated = yes;
}

// MARK: - Chat lock

// Chat stays unlocked until Twitter goes to the background, in memory only like the padlock.
// A prompt turned down is not asked again on its own until then; Unlock still asks.
static BOOL gChatUnlocked = NO;
static BOOL gChatAsking = NO;
static BOOL gChatRefused = NO;
// The views that showed Chat, and the covers put on them, so one unlock takes all off.
static NSHashTable<UIView*>* gChatHosts;
static NSHashTable<UIView*>* gChatCovers;

static Class PFBChatTabClass(void) {
    static Class chatTab;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      chatTab = objc_getClass("_TtC14T1TwitterSwift19XChatViewController");
    });
    return chatTab;
}

// A class from one of Chat's Swift modules, whose names start with Chat or DM.
static BOOL PFBIsChatModuleScreen(UIViewController* screen) {
    const char* name = class_getName([screen class]);
    if (strncmp(name, "_TtC", 4) != 0) {
        return NO;
    }
    const char* module = name + 4;
    while (*module == 'C') {
        module++;
    }
    while (*module >= '0' && *module <= '9') {
        module++;
    }
    return strncmp(module, "Chat", 4) == 0 || strncmp(module, "DM", 2) == 0;
}

static void PFBRemoveChatCovers(void) {
    for (UIView* cover in gChatCovers.allObjects) {
        [cover removeFromSuperview];
    }
    [gChatCovers removeAllObjects];
}

static void PFBUnlockChat(void) {
    gChatUnlocked = YES;
    PFBRemoveChatCovers();
}

// Whether a cover is on screen: in a window, with nothing it sits in hidden.
static BOOL PFBChatCoverShown(void) {
    for (UIView* cover in gChatCovers) {
        BOOL shown = cover.window != nil;
        for (UIView* view = cover; shown && view; view = view.superview) {
            shown = !view.hidden && view.alpha > 0.01;
        }
        if (shown) {
            return YES;
        }
    }
    return NO;
}

static void askToUnlockChat(void) {
    if (gChatUnlocked || gChatAsking) {
        return;
    }
    LAContext* context = [[LAContext alloc] init];
    if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:NULL]) {
        PFBCOMPAT_OBSERVE(PFBCompat_lock_chat, @"no passcode to ask for");
        PFBUnlockChat();
        return;
    }
    gChatAsking = YES;
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication
            localizedReason:[[PFBBundle sharedBundle] localizedStringForKey:@"LOCK_CHAT_REASON"]
                      reply:^(BOOL success, NSError* error) {
                          dispatch_async(dispatch_get_main_queue(), ^{
                              gChatAsking = NO;
                              gChatRefused = !success;
                              if (success) {
                                  PFBUnlockChat();
                              }
                          });
                      }];
}

// One cover per view; a screen pushed later opens under it.
static void PFBCoverChatHost(UIView* host) {
    for (UIView* cover in gChatCovers) {
        if (cover.superview == host) {
            [host bringSubviewToFront:cover];
            return;
        }
    }
    UIControl* cover = PFBLockCover(host.bounds, ^{
      askToUnlockChat();
    });
    [host addSubview:cover];
    gChatCovers = gChatCovers ?: [NSHashTable weakObjectsHashTable];
    [gChatCovers addObject:cover];
}

// Back in Twitter: a cover left from before stays if Chat locked in the background, and asks
// on its own unless the last prompt was turned down or the padlock asks first.
static void PFBChatBecameActive(void) {
    if (![PFBSettings boolForKey:@"lock_chat"] || gChatUnlocked) {
        PFBRemoveChatCovers();
        return;
    }
    if (PFBChatCoverShown() && !gChatRefused && (![PFBSettings boolForKey:@"padlock"] || isAuthenticated())) {
        askToUnlockChat();
    }
}

// Leaving Twitter covers every view that showed Chat, the app switcher's snapshot included.
static void PFBChatResigning(void) {
    if (![PFBSettings boolForKey:@"lock_chat"] || PFBCompatTourIsRunning()) {
        return;
    }
    for (UIView* host in gChatHosts) {
        if (host.window) {
            PFBCoverChatHost(host);
        }
    }
}

static void PFBChatBackgrounded(void) {
    if ([PFBSettings boolForKey:@"lock_chat"]) {
        gChatUnlocked = NO;
        gChatRefused = NO;
        PFBCOMPAT_ACTION(PFBCompat_lock_chat, @"Chat locked in the background");
    }
}

// Face ID, Touch ID or the device passcode, whichever iOS offers. With no passcode set
// there is nothing to ask, so the app opens rather than stay locked for good.
static void askToUnlock(void) {
    if (isAuthenticated() || padlockAsking) {
        return;
    }
    LAContext* context = [[LAContext alloc] init];
    if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:NULL]) {
        PFBCOMPAT_OBSERVE(PFBCompat_padlock, @"no passcode to ask for");
        setAuthenticated(YES);
        removePadlockOverlay();
        return;
    }
    padlockAsking = YES;
    PFBCOMPAT_ACTION(PFBCompat_padlock, @"unlock asked");
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication
            localizedReason:[[PFBBundle sharedBundle] localizedStringForKey:@"PADLOCK_REASON"]
                      reply:^(BOOL success, NSError* error) {
                          dispatch_async(dispatch_get_main_queue(), ^{
                              padlockAsking = NO;
                              setAuthenticated(success);
                              if (success) {
                                  removePadlockOverlay();
                                  PFBUnlockChat();
                                  return;
                              }
                              // Turned down while the prompt still holds the app inactive: the
                              // activation that follows is the prompt's own.
                              padlockSkipActivation =
                                  UIApplication.sharedApplication.applicationState == UIApplicationStateInactive &&
                                  (error.code == LAErrorUserCancel || error.code == LAErrorAuthenticationFailed ||
                                   error.code == LAErrorUserFallback);
                          });
                      }];
}

// MARK: - App Delegate hooks

static void PFBNativeGlassSettle(void);

%hook T1AppDelegate

- (_Bool)application:(__unsafe_unretained UIApplication*)application
    didFinishLaunchingWithOptions:(__unsafe_unretained id)arg2 {
    _Bool orig = %orig;

    [PFBManager cleanCache];
    if ([PFBSettings boolForKey:@"flex_twitter"] && %c(FLEXManager)) {
        [[%c(FLEXManager) sharedManager] showExplorer];
        PFBCOMPAT_ACTION(PFBCompat_flex_twitter, @"explorer shown at launch");
    } else if (%c(FLEXManager)) {
        PFBCOMPAT_OBSERVE(PFBCompat_flex_twitter, @"explorer available");
    }
    // The floating button only comes with debug_tools on; screenshots of web pages are inspected either way.
    PFBDebuggerInstall();

    dispatch_async(dispatch_get_main_queue(), ^{
        PFBApplySelectedThemeColor();
    });

    return orig;
}

- (void)applicationDidBecomeActive:(__unsafe_unretained id)arg1 {
    %orig;

    PFBNativeGlassSettle();
    PFBInstallPasteboardObserver();

    PFBApplySelectedThemeColor();
    PFBPrewarmWebCookiesIfNeeded();

    if (![PFBSettings boolForKey:@"padlock"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_padlock, @"app activation seen");
    }
    if ([PFBSettings boolForKey:@"padlock"]) {
        if (isAuthenticated()) {
            removePadlockOverlay();
        } else if (padlockAsking || padlockSkipActivation) {
            padlockSkipActivation = NO;
            showPadlockOverlay();
        } else {
            showPadlockOverlay();
            dispatch_async(dispatch_get_main_queue(), ^{
                askToUnlock();
            });
        }
    } else {
        // Off, the app counts as unlocked: turned on later, it asks after the next departure.
        setAuthenticated(YES);
        removePadlockOverlay();
    }
    PFBChatBecameActive();
}

- (void)applicationWillResignActive:(__unsafe_unretained id)arg1 {
    %orig;
    PFBCompatReach(PFBCompatPath_leaving_app);

    // Covers the app and its app-switcher snapshot. Control Center, a call or a system
    // alert leave it active again without a prompt; only a real departure locks it.
    if ([PFBSettings boolForKey:@"padlock"]) {
        showPadlockOverlay();
        PFBCOMPAT_ACTION(PFBCompat_padlock, @"screen covered on leaving");
    }
    PFBChatResigning();

    if ([PFBSettings boolForKey:@"flex_twitter"] && %c(FLEXManager)) {
        [[%c(FLEXManager) sharedManager] showExplorer];
        PFBCOMPAT_ACTION(PFBCompat_flex_twitter, @"explorer shown on leaving");
    }
}

// Leaving for the background is what makes the next activation ask again.
- (void)applicationDidEnterBackground:(__unsafe_unretained id)arg1 {
    %orig;
    if ([PFBSettings boolForKey:@"padlock"]) {
        setAuthenticated(NO);
        PFBCOMPAT_ACTION(PFBCompat_padlock, @"locked in the background");
    }
    PFBChatBackgrounded();
}

%end

// MARK: - Chat lock hooks

// The Chat tab's screens are covered as a whole stack, so a conversation pushed later is too.
// A screen of Chat shown in another tab is covered alone, its way back left open.
%hook UIViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    Class chatTab = PFBChatTabClass();
    UINavigationController* nav = self.navigationController;
    BOOL inTab = chatTab && ([self isKindOfClass:chatTab] || [nav.viewControllers.firstObject isKindOfClass:chatTab]);
    BOOL screen = !self.parentViewController || self.parentViewController == nav;
    if (!screen || (!inTab && !PFBIsChatModuleScreen(self))) {
        return;
    }
    if (!inTab) {
        PFBCompatReach(PFBCompatPath_chat_elsewhere);
    }
    UIView* host = inTab && nav ? nav.view : self.view;
    gChatHosts = gChatHosts ?: [NSHashTable weakObjectsHashTable];
    [gChatHosts addObject:host];
    if (![PFBSettings boolForKey:@"lock_chat"]) {
        PFBRemoveChatCovers();
        PFBCOMPAT_OBSERVE(PFBCompat_lock_chat, @"Chat screen seen");
        return;
    }
    if (gChatUnlocked || PFBCompatTourIsRunning()) {
        PFBCOMPAT_OBSERVE(PFBCompat_lock_chat, @"Chat screen seen");
        return;
    }
    PFBCoverChatHost(host);
    PFBCOMPAT_ACTION(PFBCompat_lock_chat, @"Chat covered until unlocked");
    if (![PFBSettings boolForKey:@"padlock"] || isAuthenticated()) {
        dispatch_async(dispatch_get_main_queue(), ^{
          askToUnlockChat();
        });
    }
}

%end

// MARK: - Remember last screen

// Twitter's check, on a return to the app, for sending the open screen back to Home
// (after five minutes away by default). The option keeps the screen that was open.
%hook TFNTwitterAccount

- (BOOL)shouldJumpBackToHomeWithActiveTimeStamp:(double)active inactiveTimeStamp:(double)inactive {
    BOOL jump = %orig;
    if (![PFBSettings boolForKey:@"no_jump_back_home"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_no_jump_back_home, @"read by Twitter");
        return jump;
    }
    if (jump) {
        PFBCOMPAT_ACTION(PFBCompat_no_jump_back_home, @"return to Home held");
    } else {
        PFBCOMPAT_OBSERVE(PFBCompat_no_jump_back_home, @"return checked");
    }
    return NO;
}

%end

// MARK: - Classic launch screen

// The launch animation reveals the app through a growing X-shaped mask
// (revealMaskLayer / holePathInView); detach it so the logo zoom is kept but
// the splash simply fades out.

static void stripLaunchRevealMask(UIView* view) {
    // The X-shaped hole is a subview's mask; the view's own mask is cleared too, in
    // case Twitter moves the hole there.
    view.layer.mask = nil;
    for (UIView* sub in view.subviews) {
        sub.layer.mask = nil;
    }
}

// Keep the animated splash consistent with the static launch screen (white
// bird on Twitter-blue) instead of the stock second phase: tint every logo
// image view white and paint the backdrop Twitter blue.
static void applySplashBrandColors(UIView* view) {
    UIColor* twitterBlue = [UIColor colorWithRed:0x1D / 255.0
                                           green:0xA1 / 255.0
                                            blue:0xF2 / 255.0
                                           alpha:1.0];
    view.backgroundColor = twitterBlue;
    // On the very first render the backdrop comes from bare CALayers and from
    // subviews carrying no background color, which a view-only repaint never
    // reaches. The layer tree and every non-image subview are painted too.
    view.layer.backgroundColor = twitterBlue.CGColor;
    for (CALayer* layer in view.layer.sublayers) {
        layer.backgroundColor = twitterBlue.CGColor;
    }
    PFBEnumerateSubviewsRecursively(view, ^(UIView* sub) {
        if ([sub isKindOfClass:[UIImageView class]]) {
            UIImageView* imageView = (UIImageView*)sub;
            if (imageView.image &&
                imageView.image.renderingMode != UIImageRenderingModeAlwaysTemplate) {
                imageView.image =
                    [imageView.image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            }
            imageView.tintColor = [UIColor whiteColor];
        } else {
            sub.backgroundColor = twitterBlue;
            sub.layer.backgroundColor = twitterBlue.CGColor;
        }
    });
}

// Set once the splash starts its reveal.
static BOOL gPFBSplashRevealing = NO;

// Replaces Twitter's launch "xLogo" with the bundled white bird. Any other screen asking
// for it later gets the same white bird, which the report names.
%hook UIImage

+ (UIImage*)imageNamed:(NSString*)name {
    if ([name isEqualToString:@"xLogo"]) {
        UIImage* bird = PFBBundlePDFImage(@"LaunchTwitterBird.pdf", CGSizeMake(180, 180), 1.0);
        if (bird) {
            PFBCOMPAT_ACTION(PFBCompat_launch_screen, @"bird shown");
            return bird;
        }
    }
    return %orig;
}

%end

// The splash is torn down before the timeline has drawn, and a window with no
// background color is black. Painting the window fills that gap, and fading the
// splash out rather than cutting hides the seam.

static void paintWindowForSplash(UIView* view) {
    UIColor* twitterBlue = [UIColor colorWithRed:0x1D / 255.0
                                           green:0xA1 / 255.0
                                            blue:0xF2 / 255.0
                                           alpha:1.0];
    UIWindow* window = view.window;
    if (!window) {
        return;
    }
    window.backgroundColor = twitterBlue;
    // Cleared after a fixed 2 s, so nothing else inherits it.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
                       window.backgroundColor = nil;
                   });
}

%hook T1AnimatedLaunchScreenView

- (void)layoutSubviews {
    %orig;
    // layoutSubviews re-installs the mask each pass, so re-strip after %orig.
    stripLaunchRevealMask((UIView*)self);
    // Repainting during the fade would fight the animation, so it stops once
    // the reveal has begun.
    if (!gPFBSplashRevealing) {
        applySplashBrandColors((UIView*)self);
    }
}

- (void)animateRevealWithCompletion:(id)completion {
    // Strip only the X mask, then let the native zoom animation run.
    // The bundled bird is sized for this slot, so the zoom leaves it undistorted.
    stripLaunchRevealMask((UIView*)self);
    PFBCOMPAT_ACTION(PFBCompat_launch_screen, @"X reveal mask stripped");
    gPFBSplashRevealing = YES;
    paintWindowForSplash((UIView*)self);

    // Dissolve instead of cutting: the splash thins out over the blue window
    // while the timeline takes over underneath.
    UIView* splash = (UIView*)self;
    [UIView animateWithDuration:0.5
                     animations:^{
                         for (UIView* sub in splash.subviews) {
                             sub.backgroundColor = [UIColor clearColor];
                         }
                     }];

    %orig(completion);
}

%end

// iOS draws the launch screen into an image of its own when the app is installed. On the
// blue screen of the branded app, the bird's white pixels prove it reached that image.
static void PFBCheckKeptLaunchImage(void) {
    if (PFBCompatPathReached(PFBCompatPath_launch_image)) {
        return;
    }
    NSString* folder = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/SplashBoard/Snapshots"];
    for (NSString* relative in [NSFileManager.defaultManager enumeratorAtPath:folder]) {
        if (![relative containsString:@"{DEFAULT GROUP}"] || ![relative.pathExtension isEqualToString:@"ktx"]) {
            continue;
        }
        NSURL* url = [NSURL fileURLWithPath:[folder stringByAppendingPathComponent:relative]];
        CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
        CGImageRef image = source && CGImageSourceGetCount(source) ? CGImageSourceCreateImageAtIndex(source, 0, NULL) : NULL;
        if (source) {
            CFRelease(source);
        }
        if (!image) {
            continue;
        }
        // Read at a third of its size: the bird still covers thousands of pixels.
        size_t width = CGImageGetWidth(image) / 3, height = CGImageGetHeight(image) / 3;
        uint8_t* pixels = width && height ? calloc(width * height * 4, 1) : NULL;
        CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
        CGContextRef context = pixels ? CGBitmapContextCreate(pixels, width, height, 8, width * 4, space,
                                                              kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
                                      : NULL;
        CGColorSpaceRelease(space);
        if (context) {
            CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
            CGContextRelease(context);
        }
        CGImageRelease(image);
        if (!context) {
            free(pixels);
            return;
        }
        BOOL blue = pixels[0] < 60 && pixels[1] > 130 && pixels[1] < 180 && pixels[2] > 210;
        size_t white = 0;
        for (size_t i = 0; blue && i < width * height; i++) {
            const uint8_t* p = pixels + i * 4;
            white += p[0] > 200 && p[1] > 200 && p[2] > 200;
        }
        free(pixels);
        // Twitter's own launch screen is not the blue one, so it has no bird to prove.
        if (!blue) {
            return;
        }
        if (white > 0) {
            PFBCompatReach(PFBCompatPath_launch_image);
            PFBCOMPAT_ACTION(PFBCompat_launch_screen, @"bird in the launch image iOS shows");
        } else {
            PFBCompatMeasure(@"launch screen", @"no bird in the launch image iOS shows", 1);
        }
        return;
    }
}

// MARK: - Liquid Glass

// The iOS 26 design follows enable_liquid_glass through UIDesignRequiresCompatibility,
// which Twitter's own Liquid Glass also reads.
%hook NSBundle
- (id)objectForInfoDictionaryKey:(NSString*)key {
    if ([key isEqualToString:@"UIDesignRequiresCompatibility"] &&
        self == [NSBundle mainBundle]) {
        BOOL glassEnabled =
            [[NSUserDefaults standardUserDefaults] boolForKey:@"enable_liquid_glass"];
        // Read at launch from inside NSBundle: counted without loading the store.
        if (glassEnabled) {
            PFBCompatCount(PFBCompat_enable_liquid_glass);
        } else {
            PFBCOMPAT_OBSERVE(PFBCompat_enable_liquid_glass, @"system design asked");
        }
        return @(!glassEnabled);
    }
    return %orig;
}
%end

// Twitter's own Liquid Glass opens on its redesign switch. The switch is on under Liquid
// Glass, unless two launches in a row ended within 10 s; choosing Liquid Glass again in the
// settings clears that count.
static BOOL gPFBNativeGlassAsked;
static NSInteger gPFBNativeGlassExitsAtLaunch;
NSString* const PFBNativeGlassEarlyExitsKey = @"native_glass_early_exits";

// Counted when the switch is first given in a launch, which only a launch that builds
// its screens reaches, and written at once so that an exit right after keeps it.
static void PFBNativeGlassCountLaunch(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
      [defaults setInteger:gPFBNativeGlassExitsAtLaunch + 1 forKey:PFBNativeGlassEarlyExitsKey];
      [defaults synchronize];
    });
}

// The count clears 10 s after the first activation, or as soon as the app leaves the
// screen, which an exit during launch never reaches.
static void PFBNativeGlassSettle(void) {
    static dispatch_once_t once;
    if (!gPFBNativeGlassAsked) {
        return;
    }
    dispatch_once(&once, ^{
      dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[NSUserDefaults standardUserDefaults] removeObjectForKey:PFBNativeGlassEarlyExitsKey];
      });
    });
}

BOOL PFBNativeGlassAsked(void) {
    return gPFBNativeGlassAsked;
}

// The redesign switch's value: on under Liquid Glass, off under Classic and in safe mode.
BOOL PFBNativeGlassSwitchValue(void) {
    if (gPFBNativeGlassAsked) {
        PFBNativeGlassCountLaunch();
        PFBCOMPAT_ACTION(PFBCompat_enable_liquid_glass, @"native glass gate value given");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_enable_liquid_glass, @"native glass gate read");
    return NO;
}

void PFBAppLifecycleStart(void) {
    // enable_liquid_glass is read straight from NSUserDefaults, here and in the
    // NSBundle hook, so its YES default is seeded when the key is absent.
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults objectForKey:@"enable_liquid_glass"] == nil) {
        [defaults setBool:YES forKey:@"enable_liquid_glass"];
    }
    BOOL glassEnabled = [defaults boolForKey:@"enable_liquid_glass"];
    [defaults setBool:glassEnabled forKey:@"com.apple.SwiftUI.IgnoreSolariumOptOut"];

    gPFBNativeGlassExitsAtLaunch = [defaults integerForKey:PFBNativeGlassEarlyExitsKey];
    gPFBNativeGlassAsked = glassEnabled && gPFBNativeGlassExitsAtLaunch < 2;
    if (gPFBNativeGlassAsked) {
        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidEnterBackgroundNotification
                                                          object:nil
                                                           queue:nil
                                                      usingBlock:^(__unused NSNotification* note) {
                                                        [[NSUserDefaults standardUserDefaults]
                                                            removeObjectForKey:PFBNativeGlassEarlyExitsKey];
                                                      }];
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)),
                   dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
                       PFBCheckKeptLaunchImage();
                   });
}
