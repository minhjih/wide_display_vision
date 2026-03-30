#import "AppDelegate.h"
#import "OverlayWindow.h"
#import "ScreenCapture.h"
#import "HeadTracker.h"

#import <Metal/Metal.h>

@implementation AppDelegate {
    OverlayWindow *_window;
    ScreenCapture *_capture;
    HeadTracker   *_tracker;
}

- (void)applicationDidFinishLaunching:(NSNotification *)note {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
        NSLog(@"[App] Metal is not supported on this system.");
        [NSApp terminate:nil];
        return;
    }

    // Phase 1 — screen capture bridge (targets the largest display)
    _capture = [[ScreenCapture alloc] initWithDevice:device];
    [_capture startCapture];

    // Phase 3 — head tracking + pinch detection
    _tracker = [[HeadTracker alloc] init];
    [_tracker startTracking];

    // Phase 2/4/5 — overlay window with Metal rendering
    NSScreen *screen = [NSScreen mainScreen];
    _window = [[OverlayWindow alloc] initWithScreen:screen
                                             device:device
                                      screenCapture:_capture
                                        headTracker:_tracker];
    [_window makeKeyAndOrderFront:nil];

    NSLog(@"[App] WideDisplayVision started — ESC to quit, Cmd+Shift+O to toggle");
}

- (void)applicationWillTerminate:(NSNotification *)note {
    [_capture stopCapture];
    [_tracker stopTracking];
}

- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app {
    return YES;
}

@end
