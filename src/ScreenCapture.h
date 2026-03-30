#pragma once
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>

/// Captures a virtual display (the largest available, e.g. an 8K BetterDisplay dummy)
/// at 60 fps via ScreenCaptureKit and exposes each frame as an MTLTexture.
@interface ScreenCapture : NSObject

- (instancetype)initWithDevice:(id<MTLDevice>)device;

- (void)startCapture;
- (void)stopCapture;

/// Latest frame as a Metal texture (BGRA8Unorm, may be nil before first frame).
@property (nonatomic, readonly) id<MTLTexture> latestTexture;

/// Dimensions of the captured virtual display.
@property (nonatomic, readonly) NSUInteger displayWidth;
@property (nonatomic, readonly) NSUInteger displayHeight;

/// CoreGraphics display ID of the captured display.
@property (nonatomic, readonly) CGDirectDisplayID displayID;

@end
