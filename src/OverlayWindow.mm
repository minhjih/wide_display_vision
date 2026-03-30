#import "OverlayWindow.h"
#import "Renderer.h"
#import "ScreenCapture.h"
#import "HeadTracker.h"
#import "EventPassthrough.h"
#import "Camera.h"

#import <MetalKit/MetalKit.h>

// ─── Render-loop delegate that glues all subsystems together ────────
@interface _WDVViewDelegate : NSObject <MTKViewDelegate>
@property (nonatomic, strong) Renderer      *renderer;
@property (nonatomic, strong) ScreenCapture *capture;
@property (nonatomic, strong) HeadTracker   *tracker;
@property (nonatomic, assign) wdv::Camera    camera;
@end

@implementation _WDVViewDelegate {
    CFAbsoluteTime _lastTime;
}

- (instancetype)initWithView:(MTKView *)view
                     capture:(ScreenCapture *)cap
                     tracker:(HeadTracker *)trk
{
    self = [super init];
    if (!self) return nil;
    _renderer = [[Renderer alloc] initWithView:view];
    _capture  = cap;
    _tracker  = trk;
    _lastTime = CFAbsoluteTimeGetCurrent();

    // Pinch toggle → clutch toggle
    __weak typeof(self) ws = self;
    _tracker.onPinchToggle = ^{
        ws.camera.toggleClutch();
        NSLog(@"[Clutch] %s", ws.camera.isClutched() ? "LOCKED" : "UNLOCKED");
    };
    return self;
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {
    [_renderer mtkView:view drawableSizeWillChange:size];
}

- (void)drawInMTKView:(MTKView *)view {
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    float dt = (float)(now - _lastTime);
    _lastTime = now;

    // Feed head pose → camera
    _camera.setHeadPose(_tracker.yaw, _tracker.pitch, _tracker.roll);
    _camera.update(dt);

    // Push state to renderer
    [_renderer updateCamera:_camera];
    _renderer.captureTexture = _capture.latestTexture;

    // Draw
    [_renderer drawInMTKView:view];
}

@end

// ─── OverlayWindow ──────────────────────────────────────────────────
@implementation OverlayWindow {
    MTKView          *_metalView;
    _WDVViewDelegate *_viewDel;
    ScreenCapture    *_capture;
}

- (instancetype)initWithScreen:(NSScreen *)screen
                        device:(id<MTLDevice>)device
                 screenCapture:(ScreenCapture *)capture
                   headTracker:(HeadTracker *)tracker
{
    NSRect frame = screen.frame;
    self = [super initWithContentRect:frame
                            styleMask:NSWindowStyleMaskBorderless
                              backing:NSBackingStoreBuffered
                                defer:NO];
    if (!self) return nil;

    _capture = capture;

    self.level                = NSScreenSaverWindowLevel;
    self.backgroundColor      = [NSColor clearColor];
    self.opaque               = NO;
    self.hasShadow            = NO;
    self.ignoresMouseEvents   = NO;
    self.acceptsMouseMovedEvents = YES;
    self.collectionBehavior   = NSWindowCollectionBehaviorCanJoinAllSpaces
                              | NSWindowCollectionBehaviorFullScreenAuxiliary;

    _metalView = [[MTKView alloc] initWithFrame:frame device:device];
    _metalView.layer.opaque = YES;
    self.contentView = _metalView;

    _viewDel = [[_WDVViewDelegate alloc] initWithView:_metalView
                                              capture:capture
                                              tracker:tracker];
    _metalView.delegate = _viewDel;

    return self;
}

- (void)toggleVisibility {
    self.isVisible ? [self orderOut:nil] : [self makeKeyAndOrderFront:nil];
}

- (BOOL)canBecomeKeyWindow  { return YES; }
- (BOOL)canBecomeMainWindow { return YES; }

// ─── mouse event forwarding (Phase 5) ──────────────────────────────
- (void)mouseDown:(NSEvent *)event {
    if (!_viewDel.camera.isClutched()) return;   // only forward when locked

    CGPoint loc = [_metalView convertPoint:event.locationInWindow fromView:nil];
    loc.y = _metalView.bounds.size.height - loc.y;  // flip to top-left origin

    wdv::RaycastResult r = [_viewDel.renderer raycastAtScreenPoint:loc];
    if (r.hit) {
        NSLog(@"[Raycast] hit UV(%.3f,%.3f) → display(%.0f,%.0f)",
              r.uv.x, r.uv.y, r.displayPixel.x, r.displayPixel.y);
        [EventPassthrough clickAtX:r.displayPixel.x
                                 y:r.displayPixel.y
                         onDisplay:_capture.displayID];
    }
}

- (void)mouseMoved:(NSEvent *)event {
    if (!_viewDel.camera.isClutched()) return;

    CGPoint loc = [_metalView convertPoint:event.locationInWindow fromView:nil];
    loc.y = _metalView.bounds.size.height - loc.y;

    wdv::RaycastResult r = [_viewDel.renderer raycastAtScreenPoint:loc];
    if (r.hit) {
        [EventPassthrough mouseMoveToX:r.displayPixel.x
                                     y:r.displayPixel.y
                             onDisplay:_capture.displayID];
    }
}

// ─── keyboard shortcuts ─────────────────────────────────────────────
- (void)keyDown:(NSEvent *)event {
    // ESC → quit
    if (event.keyCode == 53) {
        [NSApp terminate:nil];
        return;
    }
    // Cmd+Shift+O → toggle overlay
    if ((event.modifierFlags & NSEventModifierFlagCommand) &&
        (event.modifierFlags & NSEventModifierFlagShift) &&
        [event.charactersIgnoringModifiers isEqualToString:@"o"])
    {
        [self toggleVisibility];
        return;
    }
    // +/- → adjust fisheye
    if ([event.characters isEqualToString:@"+"]) {
        _viewDel.renderer.fisheyeStrength += 0.05f;
        NSLog(@"[Fisheye] %.2f", _viewDel.renderer.fisheyeStrength);
    } else if ([event.characters isEqualToString:@"-"]) {
        _viewDel.renderer.fisheyeStrength =
            fmaxf(0.0f, _viewDel.renderer.fisheyeStrength - 0.05f);
        NSLog(@"[Fisheye] %.2f", _viewDel.renderer.fisheyeStrength);
    }
}

@end
