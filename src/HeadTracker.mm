#import "HeadTracker.h"
#import <AVFoundation/AVFoundation.h>
#import <Vision/Vision.h>

@interface HeadTracker () <AVCaptureVideoDataOutputSampleBufferDelegate>
@end

@implementation HeadTracker {
    AVCaptureSession     *_session;
    dispatch_queue_t      _queue;
    float _yaw, _pitch, _roll;
    BOOL  _pinching, _wasPinching;
}

- (float)yaw        { return _yaw;      }
- (float)pitch      { return _pitch;    }
- (float)roll       { return _roll;     }
- (BOOL)isPinching  { return _pinching; }

// ─── start / stop ───────────────────────────────────────────────────
- (void)startTracking {
    _queue   = dispatch_queue_create("com.wdv.headtracker", DISPATCH_QUEUE_SERIAL);
    _session = [[AVCaptureSession alloc] init];
    _session.sessionPreset = AVCaptureSessionPreset640x480;

    AVCaptureDevice *cam =
        [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    if (!cam) { NSLog(@"[HeadTracker] no camera"); return; }

    NSError *err;
    AVCaptureDeviceInput *input =
        [AVCaptureDeviceInput deviceInputWithDevice:cam error:&err];
    if (err)  { NSLog(@"[HeadTracker] input error: %@", err); return; }
    [_session addInput:input];

    AVCaptureVideoDataOutput *output = [[AVCaptureVideoDataOutput alloc] init];
    output.videoSettings = @{
        (NSString *)kCVPixelBufferPixelFormatTypeKey : @(kCVPixelFormatType_32BGRA)
    };
    output.alwaysDiscardsLateVideoFrames = YES;
    [output setSampleBufferDelegate:self queue:_queue];
    [_session addOutput:output];

    [_session startRunning];
    NSLog(@"[HeadTracker] tracking started");
}

- (void)stopTracking {
    [_session stopRunning];
    _session = nil;
}

// ─── AVCaptureVideoDataOutputSampleBufferDelegate ───────────────────
- (void)captureOutput:(AVCaptureOutput *)output
didOutputSampleBuffer:(CMSampleBufferRef)buf
       fromConnection:(AVCaptureConnection *)conn
{
    CVPixelBufferRef pb = CMSampleBufferGetImageBuffer(buf);
    if (!pb) return;

    VNImageRequestHandler *handler =
        [[VNImageRequestHandler alloc] initWithCVPixelBuffer:pb options:@{}];

    // ── face pose ───────────────────────────────────────────────────
    VNDetectFaceRectanglesRequest *faceReq =
        [[VNDetectFaceRectanglesRequest alloc] init];

    // ── hand pinch ──────────────────────────────────────────────────
    VNDetectHumanHandPoseRequest *handReq =
        [[VNDetectHumanHandPoseRequest alloc] init];
    handReq.maximumHandCount = 1;

    NSError *err;
    [handler performRequests:@[faceReq, handReq] error:&err];
    if (err) return;

    // --- head pose ---------------------------------------------------
    if (faceReq.results.count > 0) {
        VNFaceObservation *face = faceReq.results.firstObject;
        if (face.yaw)   _yaw   = face.yaw.floatValue;
        if (face.pitch)  _pitch = face.pitch.floatValue;
        if (face.roll)   _roll  = face.roll.floatValue;
    }

    // --- pinch detection ---------------------------------------------
    if (handReq.results.count > 0) {
        VNHumanHandPoseObservation *hand = handReq.results.firstObject;
        NSError *pe;
        VNRecognizedPoint *thumb =
            [hand recognizedPointForJointName:VNHumanHandPoseObservationJointNameThumbTip
                                       error:&pe];
        VNRecognizedPoint *index =
            [hand recognizedPointForJointName:VNHumanHandPoseObservationJointNameIndexTip
                                       error:&pe];

        if (thumb && index &&
            thumb.confidence > 0.3f && index.confidence > 0.3f)
        {
            float dx = thumb.location.x - index.location.x;
            float dy = thumb.location.y - index.location.y;
            BOOL now = (sqrtf(dx*dx + dy*dy) < 0.05f);

            if (now && !_wasPinching) {          // rising edge → toggle
                _pinching = !_pinching;
                if (self.onPinchToggle) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        self.onPinchToggle();
                    });
                }
            }
            _wasPinching = now;
        } else {
            _wasPinching = NO;
        }
    }
}

@end
