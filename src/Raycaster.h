#pragma once
#include "MathUtils.h"

namespace wdv {

struct RaycastResult {
    bool hit = false;
    vec3 worldPos;
    vec2 uv;            // 0-1 on the concave mesh
    vec2 displayPixel;  // pixel coordinate on the virtual display
};

/// Casts rays from screen pixels through the camera into a concave sphere
/// and converts hit points to virtual-display pixel coordinates.
class Raycaster {
public:
    /// @param sphereRadius  Radius of the concave sphere
    /// @param hFov, vFov    Horizontal / vertical FOV of the mesh (radians)
    /// @param displayW/H    Virtual display resolution (e.g. 7680×4320)
    Raycaster(float sphereRadius, float hFov, float vFov,
              float displayW, float displayH);

    /// @param pixel             Click position in the overlay window (pixels)
    /// @param screenW/H         Overlay window size
    /// @param invView, invProj  Inverse camera matrices
    /// @param fisheyeK          Fisheye distortion strength
    RaycastResult cast(const vec2& pixel,
                       float screenW, float screenH,
                       const mat4& invView, const mat4& invProj,
                       float fisheyeK) const;

private:
    float radius_, hFov_, vFov_, dispW_, dispH_;

    bool intersectSphere(const vec3& origin, const vec3& dir,
                         float& t, vec3& hit) const;
    vec2 hitToUV(const vec3& p) const;
};

} // namespace wdv
