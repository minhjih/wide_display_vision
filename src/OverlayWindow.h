#pragma once
#import <Cocoa/Cocoa.h>

@class ScreenCapture;
@class HeadTracker;

/// Borderless, always-on-top overlay window.
/// Hosts an MTKView, drives the render loop, and forwards raycasted clicks.
@interface OverlayWindow : NSWindow

- (instancetype)initWithScreen:(NSScreen *)screen
                        device:(id<MTLDevice>)device
                 screenCapture:(ScreenCapture *)capture
                   headTracker:(HeadTracker *)tracker;

- (void)toggleVisibility;

@end
