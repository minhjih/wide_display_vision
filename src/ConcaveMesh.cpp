#include "ConcaveMesh.h"

namespace wdv {

MeshData ConcaveMesh::generate(float radius,
                                float hFovRad, float vFovRad,
                                int hSegments, int vSegments)
{
    MeshData mesh;

    const float halfH = hFovRad * 0.5f;
    const float halfV = vFovRad * 0.5f;

    // --- vertices --------------------------------------------------------
    for (int v = 0; v <= vSegments; ++v) {
        float vt = static_cast<float>(v) / vSegments;          // 0..1
        float elevation = -halfV + vt * vFovRad;               // bottom → top

        for (int h = 0; h <= hSegments; ++h) {
            float ht = static_cast<float>(h) / hSegments;      // 0..1
            float azimuth = -halfH + ht * hFovRad;             // left → right

            float cosE = std::cos(elevation);
            vec3 pos = {
                 radius * cosE * std::sin(azimuth),
                 radius * std::sin(elevation),
                -radius * cosE * std::cos(azimuth)      // facing -Z
            };

            // Normal points inward (toward the camera at origin)
            vec3 normal = (-pos).normalized();

            // UV: left-to-right, top-to-bottom (texture origin = top-left)
            vec2 uv = { ht, 1.0f - vt };

            mesh.vertices.push_back({ pos, uv, normal });
        }
    }

    // --- indices (two triangles per quad, CCW winding for inner face) ----
    const int cols = hSegments + 1;
    for (int v = 0; v < vSegments; ++v) {
        for (int h = 0; h < hSegments; ++h) {
            uint32_t tl = v * cols + h;
            uint32_t tr = tl + 1;
            uint32_t bl = (v + 1) * cols + h;
            uint32_t br = bl + 1;

            mesh.indices.push_back(tl);
            mesh.indices.push_back(bl);
            mesh.indices.push_back(tr);

            mesh.indices.push_back(tr);
            mesh.indices.push_back(bl);
            mesh.indices.push_back(br);
        }
    }

    return mesh;
}

} // namespace wdv
