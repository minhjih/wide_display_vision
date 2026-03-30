#pragma once
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>

#ifdef __cplusplus
#include "Camera.h"
#include "ConcaveMesh.h"
#include "Raycaster.h"
#endif

/// Metal renderer that draws a captured virtual-display texture onto
/// a concave hemisphere mesh with dynamic fisheye distortion.
@interface Renderer : NSObject <MTKViewDelegate>

- (instancetype)initWithView:(MTKView *)view;

#ifdef __cplusplus
/// Feed the latest camera state before each frame.
- (void)updateCamera:(const wdv::Camera&)camera;

/// Look up virtual-display UV at a screen pixel (uses the analytical raycaster).
- (wdv::RaycastResult)raycastAtScreenPoint:(CGPoint)point;
#endif

/// 0 = no distortion, 0.3–0.6 = moderate fisheye
@property (nonatomic, assign) float fisheyeStrength;

/// Assign the captured texture each frame.
@property (nonatomic, strong) id<MTLTexture> captureTexture;

@end
