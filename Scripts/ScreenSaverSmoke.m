#import <AppKit/AppKit.h>
#import <ScreenSaver/ScreenSaver.h>

// Loads the actual packaged bundle without installing it or changing user settings.
// This checks construction and polling, not locked-session or ScreenSaverEngine permissions.
int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) { fprintf(stderr, "Usage: ScreenSaverSmoke bundle-path\n"); return 2; }
        [NSApplication sharedApplication];
        NSBundle *bundle = [NSBundle bundleWithPath:[NSString stringWithUTF8String:argv[1]]];
        NSError *error = nil;
        if (![bundle loadAndReturnError:&error]) {
            NSLog(@"Bundle load failed: %@", error); return 1;
        }
        Class cls = bundle.principalClass;
        if (![cls isSubclassOfClass:ScreenSaverView.class]) { return 1; }
        for (NSNumber *preview in @[@YES, @NO]) {
            NSRect frame = preview.boolValue ? NSMakeRect(0, 0, 360, 225) : NSMakeRect(0, 0, 1440, 900);
            ScreenSaverView *view = [[cls alloc] initWithFrame:frame isPreview:preview.boolValue];
            if (!view) { return 1; }
            [view startAnimation];
            for (int index = 0; index < 10; index++) { [view animateOneFrame]; }
            [view stopAnimation];
            printf("PASS: %s construction and 10 playback polls\n", preview.boolValue ? "preview" : "full-size");
        }
        return 0;
    }
}
