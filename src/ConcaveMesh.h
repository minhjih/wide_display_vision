#pragma once
#include "MathUtils.h"
#include <vector>
#include <cstdint>

namespace wdv {

struct Vertex {
    vec3 position;
    vec2 texCoord;
    vec3 normal;
};

struct MeshData {
    std::vector<Vertex>   vertices;
    std::vector<uint32_t> indices;
};

/// Generates the inner surface of a sphere section (concave hemisphere).
/// Camera sits at the origin and looks at the inside of the sphere.
class ConcaveMesh {
public:
    /// @param radius       Sphere radius
    /// @param hFovRad      Horizontal field-of-view in radians (e.g. pi for 180°)
    /// @param vFovRad      Vertical field-of-view in radians
    /// @param hSegments    Horizontal subdivisions
    /// @param vSegments    Vertical subdivisions
    static MeshData generate(float radius,
                             float hFovRad, float vFovRad,
                             int hSegments, int vSegments);
};

} // namespace wdv
