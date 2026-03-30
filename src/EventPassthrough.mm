#import "EventPassthrough.h"
#import <ApplicationServices/ApplicationServices.h>

@implementation EventPassthrough

+ (CGPoint)_pointForX:(float)x y:(float)y display:(CGDirectDisplayID)d {
    CGRect bounds = CGDisplayBounds(d);
    return CGPointMake(bounds.origin.x + x, bounds.origin.y + y);
}

+ (void)clickAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)d {
    CGPoint pt = [self _pointForX:x y:y display:d];

    CGEventRef down = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown,
                                               pt, kCGMouseButtonLeft);
    CGEventRef up   = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp,
                                               pt, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, down);
    usleep(30000);
    CGEventPost(kCGHIDEventTap, up);

    CFRelease(down);
    CFRelease(up);
}

+ (void)mouseDownAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)d {
    CGPoint pt = [self _pointForX:x y:y display:d];
    CGEventRef e = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseDown,
                                            pt, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, e);
    CFRelease(e);
}

+ (void)mouseUpAtX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)d {
    CGPoint pt = [self _pointForX:x y:y display:d];
    CGEventRef e = CGEventCreateMouseEvent(NULL, kCGEventLeftMouseUp,
                                            pt, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, e);
    CFRelease(e);
}

+ (void)mouseMoveToX:(float)x y:(float)y onDisplay:(CGDirectDisplayID)d {
    CGPoint pt = [self _pointForX:x y:y display:d];
    CGEventRef e = CGEventCreateMouseEvent(NULL, kCGEventMouseMoved,
                                            pt, kCGMouseButtonLeft);
    CGEventPost(kCGHIDEventTap, e);
    CFRelease(e);
}

@end
