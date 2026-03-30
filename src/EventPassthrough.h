#pragma once
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

/// Posts synthetic mouse events at pixel coordinates on a given display.
/// Used to forward raycasted clicks from the overlay to the virtual display.
@interface EventPassthrough : NSObject

+ (void)clickAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)displayID;
+ (void)mouseDownAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)displayID;
+ (void)mouseUpAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)displayID;
+ (void)mouseMoveToX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)displayID;

@end
