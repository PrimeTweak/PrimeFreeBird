// Temporary probe: the launch screen images iOS keeps for the app, and what LaunchScreen.nib
// draws with this build's catalog. Its lines go to the report's measurements.

#import <UIKit/UIKit.h>
#import <ImageIO/ImageIO.h>
#import "Common/PFBCompatibility.h"

static void PFBLaunchMeasure(NSString* format, ...) NS_FORMAT_FUNCTION(1, 2);
static void PFBLaunchMeasure(NSString* format, ...) {
    va_list args;
    va_start(args, format);
    NSString* line = [[NSString alloc] initWithFormat:format arguments:args];
    va_end(args);
    PFBCompatMeasure(@"launch screen", line, 60);
}

static NSString* PFBLaunchDate(NSDate* date) {
    if (!date) {
        return @"no date";
    }
    NSDateFormatter* formatter = [NSDateFormatter new];
    formatter.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    return [formatter stringFromDate:date];
}

// The image's white pixels (the bird) and their box in points, with its top-left pixel.
static NSString* PFBLaunchInk(CGImageRef image, CGFloat scale) {
    size_t width = CGImageGetWidth(image), height = CGImageGetHeight(image);
    if (!width || !height) {
        return @"empty image";
    }
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    uint8_t* pixels = calloc(width * height * 4, 1);
    CGContextRef context = pixels ? CGBitmapContextCreate(pixels, width, height, 8, width * 4, space,
                                                          kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big)
                                  : NULL;
    CGColorSpaceRelease(space);
    if (!context) {
        free(pixels);
        return @"not drawable";
    }
    CGContextDrawImage(context, CGRectMake(0, 0, width, height), image);
    CGContextRelease(context);
    size_t count = 0, minX = width, minY = height, maxX = 0, maxY = 0;
    for (size_t y = 0; y < height; y++) {
        for (size_t x = 0; x < width; x++) {
            const uint8_t* p = pixels + (y * width + x) * 4;
            if (p[3] > 200 && p[0] > 200 && p[1] > 200 && p[2] > 200) {
                count++;
                minX = MIN(minX, x);
                minY = MIN(minY, y);
                maxX = MAX(maxX, x);
                maxY = MAX(maxY, y);
            }
        }
    }
    NSString* corner = [NSString stringWithFormat:@"%d,%d,%d,%d", pixels[0], pixels[1], pixels[2], pixels[3]];
    free(pixels);
    if (!count) {
        return [NSString stringWithFormat:@"%zux%zu px, no white pixels, corner %@", width, height, corner];
    }
    return [NSString stringWithFormat:@"%zux%zu px, %zu white px in %.0f,%.0f %.0fx%.0f pt, corner %@", width,
                                      height, count, minX / scale, minY / scale, (maxX - minX + 1) / scale,
                                      (maxY - minY + 1) / scale, corner];
}

// A kept image decoded by ImageIO; one it cannot decode is named by its first bytes.
static NSString* PFBLaunchFileInk(NSString* path, CGFloat scale) {
    CGImageSourceRef source = CGImageSourceCreateWithURL((__bridge CFURLRef)[NSURL fileURLWithPath:path], NULL);
    CGImageRef image = source && CGImageSourceGetCount(source) ? CGImageSourceCreateImageAtIndex(source, 0, NULL) : NULL;
    NSString* type = source ? (__bridge NSString*)CGImageSourceGetType(source) : nil;
    if (source) {
        CFRelease(source);
    }
    if (!image) {
        NSFileHandle* file = [NSFileHandle fileHandleForReadingAtPath:path];
        NSData* head = [file readDataOfLength:48];
        [file closeFile];
        NSMutableString* hex = [NSMutableString string];
        const uint8_t* bytes = head.bytes;
        for (NSUInteger i = 0; i < head.length; i++) {
            [hex appendFormat:@"%02x", bytes[i]];
        }
        return [NSString stringWithFormat:@"not decoded (type %@), first bytes %@", type ?: @"none", hex];
    }
    NSString* ink = PFBLaunchInk(image, scale);
    CGImageRelease(image);
    return [NSString stringWithFormat:@"%@ %@", type ?: @"?", ink];
}

static void PFBLaunchScanKeptImages(CGFloat scale) {
    NSFileManager* manager = NSFileManager.defaultManager;
    NSBundle* bundle = NSBundle.mainBundle;
    NSDictionary* app = [manager attributesOfItemAtPath:bundle.bundlePath error:nil];
    PFBLaunchMeasure(@"build %@, launch nib %@, app folder made %@, changed %@", bundle.infoDictionary[@"CFBundleVersion"],
                     bundle.infoDictionary[@"UILaunchStoryboardName"], PFBLaunchDate(app.fileCreationDate),
                     PFBLaunchDate(app.fileModificationDate));
    NSString* root = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/SplashBoard"];
    if (![manager fileExistsAtPath:root]) {
        PFBLaunchMeasure(@"no Library/SplashBoard folder");
        return;
    }
    NSDirectoryEnumerator* walk = [manager enumeratorAtPath:root];
    NSUInteger files = 0;
    for (NSString* relative in walk) {
        NSDictionary* attributes = walk.fileAttributes;
        if (![attributes.fileType isEqualToString:NSFileTypeRegular]) {
            continue;
        }
        files++;
        if (files <= 16) {
            NSString* path = [root stringByAppendingPathComponent:relative];
            PFBLaunchMeasure(@"kept %@, %llu B, %@: %@", relative, attributes.fileSize,
                             PFBLaunchDate(attributes.fileModificationDate), PFBLaunchFileInk(path, scale));
        }
    }
    PFBLaunchMeasure(@"%lu files in Library/SplashBoard", (unsigned long)files);
}

static void PFBLaunchCollectImageViews(UIView* view, NSMutableArray<UIImageView*>* found) {
    if ([view isKindOfClass:[UIImageView class]]) {
        [found addObject:(UIImageView*)view];
    }
    for (UIView* sub in view.subviews) {
        PFBLaunchCollectImageViews(sub, found);
    }
}

static void PFBLaunchDrawNib(void) {
    UIImage* named = [UIImage imageNamed:@"LaunchStoryboardBackgroundImage"];
    PFBLaunchMeasure(@"catalog LaunchStoryboardBackgroundImage: %@",
                     named ? [NSString stringWithFormat:@"%.0fx%.0f pt @%.0fx, rendering mode %ld", named.size.width,
                                                        named.size.height, named.scale, (long)named.renderingMode]
                           : @"none");
    NSString* name = NSBundle.mainBundle.infoDictionary[@"UILaunchStoryboardName"];
    NSArray* objects = nil;
    @try {
        objects = name.length ? [[UINib nibWithNibName:name bundle:NSBundle.mainBundle] instantiateWithOwner:nil options:nil]
                              : nil;
    } @catch (NSException* exception) {
        PFBLaunchMeasure(@"nib %@ not loaded: %@", name, exception.reason);
        return;
    }
    UIView* root = nil;
    for (id object in objects) {
        if ([object isKindOfClass:[UIView class]]) {
            root = object;
            break;
        }
    }
    if (!root) {
        PFBLaunchMeasure(@"nib %@ gave no view", name);
        return;
    }
    CGRect bounds = UIScreen.mainScreen.bounds;
    root.frame = bounds;
    [root setNeedsLayout];
    [root layoutIfNeeded];
    NSMutableArray<UIImageView*>* imageViews = [NSMutableArray array];
    PFBLaunchCollectImageViews(root, imageViews);
    for (UIImageView* imageView in imageViews) {
        CGRect frame = [imageView convertRect:imageView.bounds toView:root];
        CGFloat tintAlpha = 0;
        [imageView.tintColor getRed:NULL green:NULL blue:NULL alpha:&tintAlpha];
        PFBLaunchMeasure(@"nib image view %.1f,%.1f %.1fx%.1f pt, image %@, hidden %d, alpha %.2f, tint alpha %.2f",
                         frame.origin.x, frame.origin.y, frame.size.width, frame.size.height,
                         imageView.image ? [NSString stringWithFormat:@"%.0fx%.0f pt @%.0fx mode %ld", imageView.image.size.width,
                                                                      imageView.image.size.height, imageView.image.scale,
                                                                      (long)imageView.image.renderingMode]
                                         : @"none",
                         imageView.hidden, imageView.alpha, tintAlpha);
    }
    UIGraphicsImageRendererFormat* format = [UIGraphicsImageRendererFormat preferredFormat];
    UIImage* drawn = [[[UIGraphicsImageRenderer alloc] initWithBounds:bounds format:format]
        imageWithActions:^(UIGraphicsImageRendererContext* context) {
            [root.layer renderInContext:context.CGContext];
        }];
    PFBLaunchMeasure(@"nib drawn by the app: %@", PFBLaunchInk(drawn.CGImage, drawn.scale));
}

void PFBLaunchScreenProbeStart(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        PFBLaunchDrawNib();
        CGFloat scale = UIScreen.mainScreen.scale;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
            PFBLaunchScanKeptImages(scale);
        });
    });
}
