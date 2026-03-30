#pragma once
#import <Foundation/Foundation.h>

/// Uses the Vision framework + webcam to extract head pose (yaw / pitch / roll)
/// and detect a thumb-index pinch gesture for clutch toggling.
@interface HeadTracker : NSObject

- (void)startTracking;
- (void)stopTracking;

/// Head orientation in radians (updated every webcam frame).
@property (nonatomic, readonly) float yaw;
@property (nonatomic, readonly) float pitch;
@property (nonatomic, readonly) float roll;

/// Whether the user is currently "pinching" (thumb + index close together).
@property (nonatomic, readonly) BOOL isPinching;

/// Fires on each rising-edge pinch transition (i.e. a toggle event).
@property (nonatomic, copy) void (^onPinchToggle)(void);

@end
