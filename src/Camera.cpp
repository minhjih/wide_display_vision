#include "Camera.h"

namespace wdv {

Camera::Camera() {}

void Camera::setHeadPose(float yaw, float pitch, float /*roll*/) {
    if (!clutched_) {
        targetYaw_   = clampf(-yaw   * yawSens_,   -maxYaw_,   maxYaw_);
        targetPitch_ = clampf( pitch * pitchSens_, -maxPitch_, maxPitch_);
    }
}

void Camera::toggleClutch() {
    clutched_ = !clutched_;
    if (clutched_) {
        lockedYaw_   = currentYaw_;
        lockedPitch_ = currentPitch_;
    }
}

void Camera::setFOV(float degrees) { fov_ = degrees * kDegToRad; }
void Camera::setAspect(float a)    { aspect_ = a; }

void Camera::update(float dt) {
    float t = clampf(smoothing_ * dt, 0.0f, 1.0f);
    if (clutched_) {
        currentYaw_   = lockedYaw_;
        currentPitch_ = lockedPitch_;
    } else {
        currentYaw_   = lerpf(currentYaw_,   targetYaw_,   t);
        currentPitch_ = lerpf(currentPitch_, targetPitch_, t);
    }
}

mat4 Camera::viewMatrix() const {
    return mat4::rotationX(-currentPitch_) * mat4::rotationY(-currentYaw_);
}

mat4 Camera::projectionMatrix() const {
    return mat4::perspective(fov_, aspect_, nearZ_, farZ_);
}

mat4 Camera::inverseView() const {
    // View is pure rotation → inverse = transpose
    return viewMatrix().transposed();
}

mat4 Camera::inverseProjection() const {
    return projectionMatrix().inversed();
}

} // namespace wdv
