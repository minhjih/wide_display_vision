#include <metal_stdlib>
using namespace metal;

// ─── shared types ───────────────────────────────────────────────────
struct VertexIn {
    float3 position [[attribute(0)]];
    float2 texCoord [[attribute(1)]];
    float3 normal   [[attribute(2)]];
};

struct VertexOut {
    float4 position [[position]];
    float2 texCoord;
};

struct Uniforms {
    float4x4 mvp;
    float    fisheyeStrength;
    float    time;
    float2   _pad;
};

// ─── main pass ──────────────────────────────────────────────────────
vertex VertexOut vertex_main(VertexIn in [[stage_in]],
                             constant Uniforms& u [[buffer(1)]])
{
    VertexOut out;
    float4 clip = u.mvp * float4(in.position, 1.0);

    // Dynamic barrel-fisheye: push edges inward → magnify center
    if (u.fisheyeStrength > 0.0 && clip.w > 0.0) {
        float2 ndc = clip.xy / clip.w;
        float  r   = length(ndc);
        float  d   = 1.0 + u.fisheyeStrength * r * r;
        clip.xy   /= d;
    }

    out.position = clip;
    out.texCoord = in.texCoord;
    return out;
}

fragment float4 fragment_main(VertexOut in [[stage_in]],
                              texture2d<float> tex [[texture(0)]],
                              sampler smp [[sampler(0)]])
{
    return tex.sample(smp, in.texCoord);
}

// ─── UV-buffer pass (for GPU-side raycasting lookup) ────────────────
vertex VertexOut vertex_uv(VertexIn in [[stage_in]],
                           constant Uniforms& u [[buffer(1)]])
{
    VertexOut out;
    float4 clip = u.mvp * float4(in.position, 1.0);

    if (u.fisheyeStrength > 0.0 && clip.w > 0.0) {
        float2 ndc = clip.xy / clip.w;
        float  r   = length(ndc);
        float  d   = 1.0 + u.fisheyeStrength * r * r;
        clip.xy   /= d;
    }

    out.position = clip;
    out.texCoord = in.texCoord;
    return out;
}

fragment float4 fragment_uv(VertexOut in [[stage_in]])
{
    // RG = UV,  B = 1 marks a valid hit
    return float4(in.texCoord, 1.0, 1.0);
}
