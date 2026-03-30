#include "Raycaster.h"

namespace wdv {

Raycaster::Raycaster(float r, float hFov, float vFov, float dw, float dh)
    : radius_(r), hFov_(hFov), vFov_(vFov), dispW_(dw), dispH_(dh) {}

RaycastResult Raycaster::cast(const vec2& pixel,
                               float screenW, float screenH,
                               const mat4& invView, const mat4& invProj,
                               float fisheyeK) const
{
    RaycastResult res{};

    // Screen pixel → NDC  (-1..1)
    float nx = (2.0f * pixel.x / screenW)  - 1.0f;
    float ny = 1.0f - (2.0f * pixel.y / screenH);

    // Undo fisheye barrel distortion  (Newton's method)
    if (fisheyeK > 1e-6f) {
        float dr = std::sqrt(nx * nx + ny * ny);   // distorted radius
        float ur = dr;                               // undistorted estimate
        for (int i = 0; i < 8; ++i) {
            float denom = 1.0f + fisheyeK * ur * ur;
            float f  = ur / denom - dr;
            float df = (1.0f - fisheyeK * ur * ur) / (denom * denom);
            if (std::abs(df) < 1e-12f) break;
            ur -= f / df;
        }
        if (dr > 1e-6f) {
            float s = ur / dr;
            nx *= s;
            ny *= s;
        }
    }

    // NDC → view-space ray direction
    vec4 clip = { nx, ny, -1.0f, 1.0f };
    vec4 eye  = invProj * clip;
    vec3 dirView = vec3(eye.x, eye.y, eye.z).normalized();

    // View → world
    vec4 wd = invView * vec4(dirView, 0.0f);
    vec3 rayDir = vec3(wd.x, wd.y, wd.z).normalized();
    vec3 rayOri = { 0, 0, 0 };

    float t;
    vec3 hit;
    if (intersectSphere(rayOri, rayDir, t, hit)) {
        res.hit      = true;
        res.worldPos = hit;
        res.uv       = hitToUV(hit);
        res.displayPixel = {
            res.uv.x * dispW_,
            (1.0f - res.uv.y) * dispH_
        };
    }
    return res;
}

bool Raycaster::intersectSphere(const vec3& o, const vec3& d,
                                 float& t, vec3& hit) const
{
    float a = d.dot(d);
    float b = 2.0f * o.dot(d);
    float c = o.dot(o) - radius_ * radius_;
    float disc = b * b - 4.0f * a * c;
    if (disc < 0.0f) return false;

    float sq = std::sqrt(disc);
    float t1 = (-b - sq) / (2.0f * a);
    float t2 = (-b + sq) / (2.0f * a);
    t = (t1 > 0.001f) ? t1 : t2;
    if (t < 0.001f) return false;

    hit = o + d * t;

    // Reject if outside the mesh FOV bounds
    float az = std::atan2(hit.x, -hit.z);
    float el = std::asin(clampf(hit.y / radius_, -1.0f, 1.0f));
    if (std::abs(az) > hFov_ * 0.5f || std::abs(el) > vFov_ * 0.5f)
        return false;

    return true;
}

vec2 Raycaster::hitToUV(const vec3& p) const {
    float az = std::atan2(p.x, -p.z);
    float el = std::asin(clampf(p.y / radius_, -1.0f, 1.0f));
    float u  = (az + hFov_ * 0.5f) / hFov_;
    float v  = (el + vFov_ * 0.5f) / vFov_;
    return { clampf(u, 0, 1), clampf(v, 0, 1) };
}

} // namespace wdv
