#import "ScreenCapture.h"
#import <ScreenCaptureKit/ScreenCaptureKit.h>
#import <CoreMedia/CoreMedia.h>
#import <CoreVideo/CoreVideo.h>

@interface ScreenCapture () <SCStreamDelegate, SCStreamOutput>
@end

@implementation ScreenCapture {
    id<MTLDevice>           _device;
    SCStream               *_stream;
    CVMetalTextureCacheRef  _textureCache;
    id<MTLTexture>          _currentTex;
    NSUInteger              _width;
    NSUInteger              _height;
    CGDirectDisplayID       _displayID;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device {
    self = [super init];
    if (!self) return nil;
    _device = device;
    CVMetalTextureCacheRef cache;
    CVMetalTextureCacheCreate(kCFAllocatorDefault, nil,
                              (__bridge id)_device, nil, &cache);
    _textureCache = cache;
    return self;
}

- (void)dealloc {
    if (_textureCache) CFRelease(_textureCache);
}

- (id<MTLTexture>)latestTexture  { return _currentTex; }
- (NSUInteger)displayWidth       { return _width;      }
- (NSUInteger)displayHeight      { return _height;     }
- (CGDirectDisplayID)displayID   { return _displayID;  }

// ─── start ──────────────────────────────────────────────────────────
- (void)startCapture {
    [SCShareableContent getShareableContentWithCompletionHandler:
     ^(SCShareableContent *content, NSError *error) {
        if (error) {
            NSLog(@"[ScreenCapture] getShareableContent error: %@", error);
            return;
        }

        // Pick the largest display (likely the 8K virtual/dummy display)
        SCDisplay *target = nil;
        for (SCDisplay *d in content.displays) {
            NSLog(@"[ScreenCapture] display %u  %zux%zu",
                  d.displayID, (size_t)d.width, (size_t)d.height);
            if (!target || d.width * d.height > target.width * target.height)
                target = d;
        }
        if (!target) { NSLog(@"[ScreenCapture] no display found"); return; }

        self->_width     = target.width;
        self->_height    = target.height;
        self->_displayID = target.displayID;

        NSLog(@"[ScreenCapture] capturing display %u (%zux%zu)",
              target.displayID, (size_t)self->_width, (size_t)self->_height);

        SCContentFilter *filter =
            [[SCContentFilter alloc] initWithDisplay:target
                              excludingApplications:@[]
                                  exceptingWindows:@[]];

        SCStreamConfiguration *cfg = [[SCStreamConfiguration alloc] init];
        cfg.width  = target.width;
        cfg.height = target.height;
        cfg.minimumFrameInterval = CMTimeMake(1, 60);
        cfg.pixelFormat = kCVPixelFormatType_32BGRA;
        cfg.queueDepth  = 3;
        cfg.showsCursor = NO;

        self->_stream = [[SCStream alloc] initWithFilter:filter
                                           configuration:cfg
                                                delegate:self];

        NSError *addErr;
        [self->_stream addStreamOutput:self
                                  type:SCStreamOutputTypeScreen
                    sampleHandlerQueue:dispatch_get_global_queue(
                                           QOS_CLASS_USER_INTERACTIVE, 0)
                                 error:&addErr];
        if (addErr) {
            NSLog(@"[ScreenCapture] addStreamOutput error: %@", addErr);
            return;
        }

        [self->_stream startCaptureWithCompletionHandler:^(NSError *e) {
            if (e) NSLog(@"[ScreenCapture] startCapture error: %@", e);
            else   NSLog(@"[ScreenCapture] capture started OK");
        }];
    }];
}

- (void)stopCapture {
    [_stream stopCaptureWithCompletionHandler:^(NSError *e) {
        if (e) NSLog(@"[ScreenCapture] stopCapture error: %@", e);
    }];
}

// ─── SCStreamOutput ─────────────────────────────────────────────────
- (void)stream:(SCStream *)stream
didOutputSampleBuffer:(CMSampleBufferRef)buf
        ofType:(SCStreamOutputType)type
{
    if (type != SCStreamOutputTypeScreen) return;
    CVPixelBufferRef pb = CMSampleBufferGetImageBuffer(buf);
    if (!pb) return;

    size_t w = CVPixelBufferGetWidth(pb);
    size_t h = CVPixelBufferGetHeight(pb);

    CVMetalTextureRef mtRef = nil;
    CVReturn st = CVMetalTextureCacheCreateTextureFromImage(
        kCFAllocatorDefault, _textureCache, pb, nil,
        MTLPixelFormatBGRA8Unorm, w, h, 0, &mtRef);

    if (st == kCVReturnSuccess && mtRef) {
        _currentTex = CVMetalTextureGetTexture(mtRef);
        CFRelease(mtRef);
    }
    CVMetalTextureCacheFlush(_textureCache, 0);
}

// ─── SCStreamDelegate ───────────────────────────────────────────────
- (void)stream:(SCStream *)stream didStopWithError:(NSError *)error {
    NSLog(@"[ScreenCapture] stream stopped: %@", error);
}

@end
