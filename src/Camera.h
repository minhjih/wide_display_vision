#pragma once
#include "MathUtils.h"

namespace wdv {

class Camera {
public:
    Camera();

    /// Feed raw head pose from Vision framework (radians).
    void setHeadPose(float yaw, float pitch, float roll);

    /// Toggle clutch (pinch): locks / unlocks the viewpoint.
    void toggleClutch();
    bool isClutched() const { return clutched_; }

    void setFOV(float degrees);
    void setAspect(float aspect);

    /// Smooth interpolation toward target angles. Call once per frame.
    void update(float deltaTime);

    mat4 viewMatrix()       const;
    mat4 projectionMatrix() const;
    mat4 inverseView()      const;
    mat4 inverseProjection() const;

    float yaw()   const { return currentYaw_; }
    float pitch() const { return currentPitch_; }

private:
    float targetYaw_   = 0.0f;
    float targetPitch_ = 0.0f;
    float currentYaw_  = 0.0f;
    float currentPitch_= 0.0f;
    float lockedYaw_   = 0.0f;
    float lockedPitch_ = 0.0f;
    bool  clutched_    = false;

    float fov_       = 90.0f * kDegToRad;
    float aspect_    = 16.0f / 9.0f;
    float nearZ_     = 0.01f;
    float farZ_      = 100.0f;
    float smoothing_ = 8.0f;

    float yawSens_   = 1.5f;
    float pitchSens_ = 1.0f;
    float maxYaw_    = 80.0f * kDegToRad;
    float maxPitch_  = 40.0f * kDegToRad;
};

} // namespace wdv
