#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <IOSurface/IOSurface.h>
#import <CoreVideo/CoreVideo.h>
#include <stdio.h>
#include <stdint.h>
#include <mach/mach_time.h>

static double now_ms(void) {
    static mach_timebase_info_data_t tb;
    if (!tb.denom) mach_timebase_info(&tb);
    return (double)mach_absolute_time() * (double)tb.numer / (double)tb.denom / 1e6;
}

static int verify_size(id<MTLDevice> dev, id<MTLCommandQueue> q,
                       id<MTLRenderPipelineState> psoPat, id<MTLRenderPipelineState> psoCopy,
                       uint32_t W, uint32_t H) {
    const uint32_t bpr = ((W * 4u + 63u) & ~63u);
    NSDictionary *props = @{
        (id)kIOSurfaceWidth: @(W),
        (id)kIOSurfaceHeight: @(H),
        (id)kIOSurfaceBytesPerElement: @4,
        (id)kIOSurfaceBytesPerRow: @(bpr),
        (id)kIOSurfacePixelFormat: @(kCVPixelFormatType_32BGRA),
    };
    IOSurfaceRef surf = IOSurfaceCreate((__bridge CFDictionaryRef)props);
    if (!surf) { fprintf(stderr, "IOSurfaceCreate failed %ux%u\n", W, H); return 1; }

    MTLTextureDescriptor *sd = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    sd.storageMode = MTLStorageModeShared;
    sd.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead | MTLTextureUsagePixelFormatView;
    id<MTLTexture> tex = [dev newTextureWithDescriptor:sd iosurface:surf plane:0];
    if (!tex) { fprintf(stderr, "newTexture failed %ux%u\n", W, H); CFRelease(surf); return 1; }

    // 1. sRGB view check
    id<MTLTexture> srgbView = [tex newTextureViewWithPixelFormat:MTLPixelFormatBGRA8Unorm_sRGB];
    if (!srgbView) { fprintf(stderr, "FAIL: sRGB view nil on %ux%u\n", W, H); CFRelease(surf); return 1; }

    // 2. Render unique per-pixel pattern into IOSurface
    {
        id<MTLCommandBuffer> cb = [q commandBuffer];
        MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
        rp.colorAttachments[0].texture = tex;
        rp.colorAttachments[0].loadAction = MTLLoadActionClear;
        rp.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1);
        rp.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
        [enc setRenderPipelineState:psoPat];
        [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [enc endEncoding];
        [cb commit];
        [cb waitUntilCompleted];
    }

    // 3. Read back via a separate reader texture (compositor sampling the same IOSurface!)
    MTLTextureDescriptor *rdDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    rdDesc.storageMode = MTLStorageModeShared;
    rdDesc.usage = MTLTextureUsageShaderRead;
    id<MTLTexture> readerTex = [dev newTextureWithDescriptor:rdDesc iosurface:surf plane:0];

    MTLTextureDescriptor *outDesc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    outDesc.storageMode = MTLStorageModeManaged;
    outDesc.usage = MTLTextureUsageRenderTarget;
    id<MTLTexture> outTex = [dev newTextureWithDescriptor:outDesc];

    {
        id<MTLCommandBuffer> cb = [q commandBuffer];
        MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
        rp.colorAttachments[0].texture = outTex;
        rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;
        rp.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:rp];
        [enc setRenderPipelineState:psoCopy];
        [enc setFragmentTexture:readerTex atIndex:0];
        [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [enc endEncoding];
        id<MTLBlitCommandEncoder> bl = [cb blitCommandEncoder];
        [bl synchronizeResource:outTex];
        [bl endEncoding];
        [cb commit];
        [cb waitUntilCompleted];
    }

    uint32_t *sampleBuf = (uint32_t *)malloc((size_t)W * H * 4);
    [outTex getBytes:sampleBuf bytesPerRow:(size_t)W * 4 fromRegion:MTLRegionMake2D(0, 0, W, H) mipmapLevel:0];
    uint64_t sampleErrs = 0;
    for (uint32_t y = 0; y < H; y++) {
        for (uint32_t x = 0; x < W; x++) {
            uint32_t exp = (0xFFu << 24) | (((x ^ y) & 0xFFu) << 16) | ((y & 0xFFu) << 8) | (x & 0xFFu);
            if (sampleBuf[(size_t)y * W + x] != exp) sampleErrs++;
        }
    }
    free(sampleBuf);

    // 4. CPU lock page-off (detile + Flat-CCS decompress)
    double t0 = now_ms();
    IOSurfaceLock(surf, kIOSurfaceLockReadOnly, NULL);
    double pageoffMs = now_ms() - t0;
    const uint8_t *base = (const uint8_t *)IOSurfaceGetBaseAddress(surf);
    uint64_t cpuErrs = 0;
    for (uint32_t y = 0; y < H; y++) {
        const uint32_t *row = (const uint32_t *)(base + (size_t)y * bpr);
        for (uint32_t x = 0; x < W; x++) {
            uint32_t exp = (0xFFu << 24) | (((x ^ y) & 0xFFu) << 16) | ((y & 0xFFu) << 8) | (x & 0xFFu);
            if (row[x] != exp) cpuErrs++;
        }
    }
    IOSurfaceUnlock(surf, kIOSurfaceLockReadOnly, NULL);

    printf("  %4ux%-4u (bpr=%u): sampleErrs=%llu cpuPageoffErrs=%llu (pageoff=%.2f ms) -> %s\n",
           W, H, bpr, (unsigned long long)sampleErrs, (unsigned long long)cpuErrs, pageoffMs,
           (sampleErrs == 0 && cpuErrs == 0) ? "PASS" : "FAIL");
    CFRelease(surf);
    return (sampleErrs || cpuErrs) ? 1 : 0;
}

static void bench_composite(id<MTLDevice> dev, id<MTLCommandQueue> q,
                            id<MTLRenderPipelineState> psoUi, id<MTLRenderPipelineState> psoCopy,
                            uint32_t W, uint32_t H, int iters) {
    const uint32_t bpr = ((W * 4u + 63u) & ~63u);
    NSDictionary *props = @{
        (id)kIOSurfaceWidth: @(W),
        (id)kIOSurfaceHeight: @(H),
        (id)kIOSurfaceBytesPerElement: @4,
        (id)kIOSurfaceBytesPerRow: @(bpr),
        (id)kIOSurfacePixelFormat: @(kCVPixelFormatType_32BGRA),
    };
    IOSurfaceRef surf = IOSurfaceCreate((__bridge CFDictionaryRef)props);
    MTLTextureDescriptor *sd = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    sd.storageMode = MTLStorageModeShared;
    sd.usage = MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead;
    id<MTLTexture> appTex = [dev newTextureWithDescriptor:sd iosurface:surf plane:0];

    MTLTextureDescriptor *rd = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    rd.storageMode = MTLStorageModeShared;
    rd.usage = MTLTextureUsageShaderRead;
    id<MTLTexture> wsRead = [dev newTextureWithDescriptor:rd iosurface:surf plane:0];

    MTLTextureDescriptor *dd = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:W height:H mipmapped:NO];
    dd.storageMode = MTLStorageModePrivate;
    dd.usage = MTLTextureUsageRenderTarget;
    id<MTLTexture> dstTex = [dev newTextureWithDescriptor:dd];

    // Warmup
    for (int i = 0; i < 10; i++) {
        id<MTLCommandBuffer> cb = [q commandBuffer];
        MTLRenderPassDescriptor *rp1 = [MTLRenderPassDescriptor renderPassDescriptor];
        rp1.colorAttachments[0].texture = appTex;
        rp1.colorAttachments[0].loadAction = MTLLoadActionClear;
        rp1.colorAttachments[0].clearColor = MTLClearColorMake(0.95, 0.95, 0.96, 1.0);
        rp1.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> e1 = [cb renderCommandEncoderWithDescriptor:rp1];
        [e1 setRenderPipelineState:psoUi];
        [e1 drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e1 endEncoding];

        MTLRenderPassDescriptor *rp2 = [MTLRenderPassDescriptor renderPassDescriptor];
        rp2.colorAttachments[0].texture = dstTex;
        rp2.colorAttachments[0].loadAction = MTLLoadActionDontCare;
        rp2.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> e2 = [cb renderCommandEncoderWithDescriptor:rp2];
        [e2 setRenderPipelineState:psoCopy];
        [e2 setFragmentTexture:wsRead atIndex:0];
        [e2 drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e2 endEncoding];
        [cb commit];
        [cb waitUntilCompleted];
    }

    // Print live surfvram_stats while this 2880x1800 IOSurface backing is active!
    system("sysctl -n debug.intelxe.surfvram_stats | grep tile4");

    // Measure GPU render + 4x compositor sample per frame (realistic multi-layer / high-refresh bandwidth stress)
    double t0 = now_ms();
    for (int i = 0; i < iters; i++) {
        id<MTLCommandBuffer> cb = [q commandBuffer];
        MTLRenderPassDescriptor *rp1 = [MTLRenderPassDescriptor renderPassDescriptor];
        rp1.colorAttachments[0].texture = appTex;
        rp1.colorAttachments[0].loadAction = MTLLoadActionClear;
        rp1.colorAttachments[0].clearColor = MTLClearColorMake(0.95, 0.95, 0.96, 1.0);
        rp1.colorAttachments[0].storeAction = MTLStoreActionStore;
        id<MTLRenderCommandEncoder> e1 = [cb renderCommandEncoderWithDescriptor:rp1];
        [e1 setRenderPipelineState:psoUi];
        [e1 drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e1 endEncoding];

        for (int k = 0; k < 4; k++) {
            MTLRenderPassDescriptor *rp2 = [MTLRenderPassDescriptor renderPassDescriptor];
            rp2.colorAttachments[0].texture = dstTex;
            rp2.colorAttachments[0].loadAction = MTLLoadActionDontCare;
            rp2.colorAttachments[0].storeAction = MTLStoreActionStore;
            id<MTLRenderCommandEncoder> e2 = [cb renderCommandEncoderWithDescriptor:rp2];
            [e2 setRenderPipelineState:psoCopy];
            [e2 setFragmentTexture:wsRead atIndex:0];
            [e2 drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
            [e2 endEncoding];
        }
        [cb commit];
        if (i == iters - 1) [cb waitUntilCompleted];
    }
    double dt = now_ms() - t0;
    double bytesPerIter = (double)W * H * 4.0 * (1.0 + 4.0 * 2.0); // 1 write to IOSurface + 4x (read IOSurface + write dst)
    double gbps = (bytesPerIter * iters) / (dt / 1000.0) / 1e9;
    printf("  bench %ux%u (%d iters, 1 UI render + 4x composite): %.2f ms total, %.3f ms/iter, %.2f GB/s effective\n",
           W, H, iters, dt, dt / iters, gbps);
    CFRelease(surf);
}

int main(void) {
    @autoreleasepool {
        id<MTLDevice> dev = MTLCreateSystemDefaultDevice();
        id<MTLCommandQueue> q = [dev newCommandQueue];
        NSString *src = @""
        "#include <metal_stdlib>\n"
        "using namespace metal;\n"
        "struct VOut { float4 pos [[position]]; float2 uv; };\n"
        "vertex VOut vs(uint vid [[vertex_id]]) {\n"
        "    float2 p[3] = { {-1,-1}, {3,-1}, {-1,3} };\n"
        "    float2 u[3] = { {0,1}, {2,1}, {0,-1} };\n"
        "    VOut o; o.pos = float4(p[vid], 0, 1); o.uv = u[vid]; return o;\n"
        "}\n"
        "fragment float4 fs_pat(VOut in [[stage_in]]) {\n"
        "    uint x = uint(in.pos.x), y = uint(in.pos.y);\n"
        "    return float4(float((x ^ y) & 0xFFu)/255.0, float(y & 0xFFu)/255.0, float(x & 0xFFu)/255.0, 1.0);\n"
        "}\n"
        "fragment float4 fs_ui(VOut in [[stage_in]]) {\n"
        "    uint x = uint(in.pos.x), y = uint(in.pos.y);\n"
        "    if (y < 64) return float4(0.15, 0.16, 0.18, 1.0);\n"
        "    if (x < 320) return float4(0.92, 0.93, 0.95, 1.0);\n"
        "    if ((y % 48) < 2) return float4(0.85, 0.86, 0.88, 1.0);\n"
        "    return float4(0.98, 0.98, 0.99, 1.0);\n"
        "}\n"
        "fragment float4 fs_copy(VOut in [[stage_in]], texture2d<float> t [[texture(0)]]) {\n"
        "    return t.read(uint2(in.pos.xy));\n"
        "}\n";
        NSError *err = nil;
        id<MTLLibrary> lib = [dev newLibraryWithSource:src options:nil error:&err];
        if (!lib) { fprintf(stderr, "lib err: %s\n", err.localizedDescription.UTF8String); return 1; }
        MTLRenderPipelineDescriptor *pd = [MTLRenderPipelineDescriptor new];
        pd.vertexFunction = [lib newFunctionWithName:@"vs"];
        pd.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
        pd.fragmentFunction = [lib newFunctionWithName:@"fs_pat"];
        id<MTLRenderPipelineState> psoPat = [dev newRenderPipelineStateWithDescriptor:pd error:&err];
        pd.fragmentFunction = [lib newFunctionWithName:@"fs_ui"];
        id<MTLRenderPipelineState> psoUi = [dev newRenderPipelineStateWithDescriptor:pd error:&err];
        pd.fragmentFunction = [lib newFunctionWithName:@"fs_copy"];
        id<MTLRenderPipelineState> psoCopy = [dev newRenderPipelineStateWithDescriptor:pd error:&err];

        int fail = 0;
        fail |= verify_size(dev, q, psoPat, psoCopy, 1280, 720);
        fail |= verify_size(dev, q, psoPat, psoCopy, 1290, 733);
        fail |= verify_size(dev, q, psoPat, psoCopy, 2880, 1800);
        bench_composite(dev, q, psoUi, psoCopy, 2880, 1800, 100);
        printf("svccs_bench: %s\n", fail ? "FAIL" : "ALL PASS");
        return fail;
    }
}
