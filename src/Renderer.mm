#import "Renderer.h"

// ─── constants ──────────────────────────────────────────────────────
static constexpr float kSphereRadius  = 5.0f;
static constexpr float kMeshHFov      = wdv::kPi;           // 180°
static constexpr float kMeshVFov      = wdv::kPi * 0.55f;   // ~100°
static constexpr int   kMeshHSegs     = 128;
static constexpr int   kMeshVSegs     = 72;
static constexpr float kVirtualDispW  = 7680.0f;  // 8K
static constexpr float kVirtualDispH  = 4320.0f;

// ─── uniform layout (must match Shaders.metal) ─────────────────────
struct Uniforms {
    float mvp[16];
    float fisheyeStrength;
    float time;
    float _pad[2];
};

// ─── embedded Metal shader source ───────────────────────────────────
static NSString* const kShaderSource = @R"(
#include <metal_stdlib>
using namespace metal;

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

vertex VertexOut vertex_main(VertexIn in [[stage_in]],
                             constant Uniforms& u [[buffer(1)]]) {
    VertexOut out;
    float4 clip = u.mvp * float4(in.position, 1.0);
    if (u.fisheyeStrength > 0.0 && clip.w > 0.0) {
        float2 ndc = clip.xy / clip.w;
        float  r   = length(ndc);
        clip.xy   /= (1.0 + u.fisheyeStrength * r * r);
    }
    out.position = clip;
    out.texCoord = in.texCoord;
    return out;
}

fragment float4 fragment_main(VertexOut in [[stage_in]],
                              texture2d<float> tex [[texture(0)]],
                              sampler smp [[sampler(0)]]) {
    return tex.sample(smp, in.texCoord);
}
)";

// ─── implementation ─────────────────────────────────────────────────
@implementation Renderer {
    id<MTLDevice>              _device;
    id<MTLCommandQueue>        _commandQueue;
    id<MTLRenderPipelineState> _pipeline;
    id<MTLBuffer>              _vertexBuffer;
    id<MTLBuffer>              _indexBuffer;
    id<MTLBuffer>              _uniformBuffer;
    id<MTLSamplerState>        _sampler;
    id<MTLTexture>             _placeholderTex;
    uint32_t                   _indexCount;
    wdv::Camera                _camera;
    wdv::Raycaster*            _raycaster;
    float                      _viewW, _viewH;
    CFAbsoluteTime             _startTime;
}

- (instancetype)initWithView:(MTKView *)view {
    self = [super init];
    if (!self) return nil;

    _device       = view.device;
    _commandQueue = [_device newCommandQueue];
    _startTime    = CFAbsoluteTimeGetCurrent();
    _fisheyeStrength = 0.35f;

    view.delegate           = self;
    view.colorPixelFormat   = MTLPixelFormatBGRA8Unorm;
    view.clearColor         = MTLClearColorMake(0.05, 0.05, 0.08, 1.0);
    view.preferredFramesPerSecond = 60;

    [self _buildPipeline:view];
    [self _buildMesh];
    [self _buildSampler];
    [self _buildPlaceholder];

    _raycaster = new wdv::Raycaster(kSphereRadius, kMeshHFov, kMeshVFov,
                                    kVirtualDispW, kVirtualDispH);
    return self;
}

- (void)dealloc {
    delete _raycaster;
}

// ─── public ─────────────────────────────────────────────────────────
- (void)updateCamera:(const wdv::Camera&)cam { _camera = cam; }

- (wdv::RaycastResult)raycastAtScreenPoint:(CGPoint)pt {
    wdv::vec2 pixel((float)pt.x, (float)pt.y);
    return _raycaster->cast(pixel, _viewW, _viewH,
                            _camera.inverseView(),
                            _camera.inverseProjection(),
                            _fisheyeStrength);
}

// ─── MTKViewDelegate ────────────────────────────────────────────────
- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size {
    _viewW = (float)size.width;
    _viewH = (float)size.height;
    _camera.setAspect(_viewW / _viewH);
}

- (void)drawInMTKView:(MTKView *)view {
    MTLRenderPassDescriptor *rpd = view.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = view.currentDrawable;
    if (!rpd || !drawable) return;

    // Update uniform buffer
    Uniforms u{};
    wdv::mat4 mvp = _camera.projectionMatrix() * _camera.viewMatrix();
    std::memcpy(u.mvp, mvp.m, sizeof(float) * 16);
    u.fisheyeStrength = _fisheyeStrength;
    u.time = (float)(CFAbsoluteTimeGetCurrent() - _startTime);
    std::memcpy(_uniformBuffer.contents, &u, sizeof(Uniforms));

    id<MTLTexture> tex = _captureTexture ?: _placeholderTex;

    id<MTLCommandBuffer> cmd = [_commandQueue commandBuffer];
    id<MTLRenderCommandEncoder> enc = [cmd renderCommandEncoderWithDescriptor:rpd];

    [enc setRenderPipelineState:_pipeline];
    [enc setCullMode:MTLCullModeNone];
    [enc setVertexBuffer:_vertexBuffer   offset:0 atIndex:0];
    [enc setVertexBuffer:_uniformBuffer  offset:0 atIndex:1];
    [enc setFragmentTexture:tex          atIndex:0];
    [enc setFragmentSamplerState:_sampler atIndex:0];
    [enc drawIndexedPrimitives:MTLPrimitiveTypeTriangle
                    indexCount:_indexCount
                     indexType:MTLIndexTypeUInt32
                   indexBuffer:_indexBuffer
             indexBufferOffset:0];
    [enc endEncoding];

    [cmd presentDrawable:drawable];
    [cmd commit];
}

// ─── private setup ──────────────────────────────────────────────────
- (void)_buildPipeline:(MTKView *)view {
    NSError *err = nil;
    id<MTLLibrary> lib = [_device newLibraryWithSource:kShaderSource
                                               options:nil
                                                 error:&err];
    if (!lib) {
        NSLog(@"[Renderer] Shader compile error: %@", err);
        return;
    }

    MTLVertexDescriptor *vd = [MTLVertexDescriptor new];
    // position  (vec3, offset 0)
    vd.attributes[0].format      = MTLVertexFormatFloat3;
    vd.attributes[0].offset      = 0;
    vd.attributes[0].bufferIndex = 0;
    // texCoord  (vec2, offset 12)
    vd.attributes[1].format      = MTLVertexFormatFloat2;
    vd.attributes[1].offset      = 12;
    vd.attributes[1].bufferIndex = 0;
    // normal    (vec3, offset 20)
    vd.attributes[2].format      = MTLVertexFormatFloat3;
    vd.attributes[2].offset      = 20;
    vd.attributes[2].bufferIndex = 0;
    // stride
    vd.layouts[0].stride         = 32;
    vd.layouts[0].stepFunction   = MTLVertexStepFunctionPerVertex;

    MTLRenderPipelineDescriptor *pd = [MTLRenderPipelineDescriptor new];
    pd.vertexFunction   = [lib newFunctionWithName:@"vertex_main"];
    pd.fragmentFunction = [lib newFunctionWithName:@"fragment_main"];
    pd.vertexDescriptor = vd;
    pd.colorAttachments[0].pixelFormat = view.colorPixelFormat;

    _pipeline = [_device newRenderPipelineStateWithDescriptor:pd error:&err];
    if (!_pipeline) {
        NSLog(@"[Renderer] Pipeline error: %@", err);
    }

    _uniformBuffer = [_device newBufferWithLength:sizeof(Uniforms)
                                          options:MTLResourceStorageModeShared];
}

- (void)_buildMesh {
    wdv::MeshData mesh = wdv::ConcaveMesh::generate(
        kSphereRadius, kMeshHFov, kMeshVFov, kMeshHSegs, kMeshVSegs);

    _indexCount = (uint32_t)mesh.indices.size();

    _vertexBuffer = [_device newBufferWithBytes:mesh.vertices.data()
                                         length:mesh.vertices.size() * sizeof(wdv::Vertex)
                                        options:MTLResourceStorageModeShared];
    _indexBuffer  = [_device newBufferWithBytes:mesh.indices.data()
                                         length:mesh.indices.size() * sizeof(uint32_t)
                                        options:MTLResourceStorageModeShared];
}

- (void)_buildSampler {
    MTLSamplerDescriptor *sd = [MTLSamplerDescriptor new];
    sd.minFilter    = MTLSamplerMinMagFilterLinear;
    sd.magFilter    = MTLSamplerMinMagFilterLinear;
    sd.sAddressMode = MTLSamplerAddressModeClampToEdge;
    sd.tAddressMode = MTLSamplerAddressModeClampToEdge;
    _sampler = [_device newSamplerState:sd];
}

- (void)_buildPlaceholder {
    MTLTextureDescriptor *td =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                          width:4 height:4
                                                      mipmapped:NO];
    td.usage = MTLTextureUsageShaderRead;
    _placeholderTex = [_device newTextureWithDescriptor:td];

    // Fill with a dark gradient so the mesh is visible even without capture
    uint32_t pixels[16];
    for (int i = 0; i < 16; ++i) pixels[i] = 0xFF1A1A2E;
    [_placeholderTex replaceRegion:MTLRegionMake2D(0,0,4,4)
                       mipmapLevel:0
                         withBytes:pixels
                       bytesPerRow:4*sizeof(uint32_t)];
}

@end
