// Local experiment: 2.5D per-pixel lighting pass (see tig/lit25d.h).
//
// Two fragment passes through the SDL GPU API (Metal on macOS, Direct3D 12 on
// Windows) on a private GPU device, like scalefx_gpu.c:
//   1. geometry: per pixel, the ground position of its base and its height,
//      with wall bases interpolated across each wall piece;
//   2. lighting: point lights, sun, shadows, ambient occlusion, glow.
// The lit frame is read back into memory and presented by the game as usual.
//
// Shader sources live in shaders/lit25d/ (Vulkan GLSL); gen.py cross-compiles
// them into lit25d_shaders.h.

#include "tig/lit25d.h"
#include "tig/hd_sprites.h"
#include "tig/parallel.h"
#include "tig/scalefx_gl.h"
#include "tig/mouse.h"
#include "tig/video.h"
#include "tig/window.h"

#include <SDL3/SDL.h>
#include <stdlib.h>
#include <string.h>

#if defined(_WIN32)
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <d3dcompiler.h>
#endif

#if defined(_M_X64) || defined(__SSE2__) || (defined(_M_IX86_FP) && _M_IX86_FP >= 2)
#define LIT_SSE2 1
#include <emmintrin.h>
#endif

#include "lit25d_shaders.h"

static int lit_mode;
static TigLit25dProvider lit_provider;

int tig_lit25d_mode(void)
{
    return lit_mode;
}

void tig_lit25d_set_mode(int mode)
{
    lit_mode = mode;
}

void tig_lit25d_set_provider(TigLit25dProvider provider)
{
    lit_provider = provider;
}

// Matches the std140 LitUniforms block in the shaders.
typedef struct LitUniforms {
    int32_t rect[4];
    float sundir[4];
    float grade[4];
    float params[4]; // ambient, sun, time, night
    int32_t iparams[4]; // origin, mode, number of lights
    float hd[4]; // tile top-left x, y (G-buffer), scale, layers
    float lpos[TIG_LIT25D_MAX_LIGHTS * 4];
    float lcol[TIG_LIT25D_MAX_LIGHTS * 4];
    float weather[4]; // fog, world offset x, y (mod 4096), number of candles
    float candle[TIG_LIT25D_MAX_CANDLES * 4];
    float air[4]; // smog, number of chimneys
    float stack[TIG_LIT25D_MAX_STACKS * 4];
} LitUniforms;

static SDL_GPUDevice* lit_device;
// The SDL renderer's device, when it has one we can use (see
// tig_lit25d_apply_direct()).
static SDL_GPUDevice* lit_shared_device;
static SDL_GPUGraphicsPipeline* lit_geo_pipeline;
static SDL_GPUGraphicsPipeline* lit_light_pipeline;
static SDL_GPUGraphicsPipeline* lit_hd_pipeline;
static SDL_GPUSampler* lit_linear;
static SDL_GPUTexture* lit_atlas;
static uint8_t* lit_atlas_pending;
static int lit_atlas_w, lit_atlas_h, lit_atlas_layers;
static SDL_GPUTexture* lit_up_tex;
static SDL_GPUTexture* lit_hd_out;
static SDL_GPUTransferBuffer* lit_hd_upbuf;
static SDL_GPUTransferBuffer* lit_hd_downbuf;
static int lit_hd_w, lit_hd_h;
static uint32_t* lit_hd_tmp;
static SDL_GPUSampler* lit_sampler;
static SDL_GPUTexture* lit_color_tex;
static SDL_GPUTexture* lit_out_tex;
static SDL_GPUTexture* lit_gbuf_tex;
static SDL_GPUTexture* lit_geo_tex;
static SDL_GPUTransferBuffer* lit_color_up;
static SDL_GPUTransferBuffer* lit_gbuf_up;
static SDL_GPUTransferBuffer* lit_down;
// Lit frames are read back one frame late so the CPU never waits for the
// GPU: frame N is submitted, frame N-1 (already finished) is shown.
static SDL_GPUTransferBuffer* lit_down2;
static SDL_GPUFence* lit_fence[2];
static int lit_slot;
static bool lit_async = true;
static int lit_w;
static int lit_h;
static int lit_gw;
static int lit_gh;
static bool lit_ready;
static bool lit_failed;
static TigLit25dFrame lit_frame;
static LitUniforms lit_uniforms;

#if defined(_WIN32)
// HLSL -> DXBC (shader model 5.1) with the compiler every Windows 10+ has.
static void* lit_compile_hlsl(const char* src, const char* name, bool vertex, size_t* out_size)
{
    static pD3DCompile d3d_compile;
    static bool tried;

    if (!tried) {
        tried = true;
        HMODULE lib = LoadLibraryA("d3dcompiler_47.dll");
        if (lib != NULL) {
            d3d_compile = (pD3DCompile)(void*)GetProcAddress(lib, "D3DCompile");
        }
    }
    if (d3d_compile == NULL) {
        SDL_Log("Lit25d: d3dcompiler_47.dll not available");
        return NULL;
    }

    ID3DBlob* code = NULL;
    ID3DBlob* errors = NULL;
    HRESULT hr = d3d_compile(src, strlen(src), name, NULL, NULL, "main",
        vertex ? "vs_5_1" : "ps_5_1", D3DCOMPILE_OPTIMIZATION_LEVEL3, 0, &code, &errors);
    if (FAILED(hr)) {
        SDL_Log("Lit25d: %s: %s", name,
            errors != NULL ? (const char*)errors->lpVtbl->GetBufferPointer(errors) : "compile failed");
        if (errors != NULL) errors->lpVtbl->Release(errors);
        if (code != NULL) code->lpVtbl->Release(code);
        return NULL;
    }
    if (errors != NULL) errors->lpVtbl->Release(errors);

    *out_size = code->lpVtbl->GetBufferSize(code);
    void* out = malloc(*out_size);
    if (out != NULL) {
        memcpy(out, code->lpVtbl->GetBufferPointer(code), *out_size);
    }
    code->lpVtbl->Release(code);
    return out;
}
#endif

SDL_GPUShader* tig_lit25d_make_shader(SDL_GPUDevice* device, const char* name, const char* msl, const char* hlsl, bool vertex, int num_samplers)
{
    SDL_GPUShaderFormat formats = SDL_GetGPUShaderFormats(device);
    SDL_GPUShaderCreateInfo info;
    void* owned = NULL;

    (void)hlsl;

    SDL_zero(info);
    info.stage = vertex ? SDL_GPU_SHADERSTAGE_VERTEX : SDL_GPU_SHADERSTAGE_FRAGMENT;
    info.num_samplers = (Uint32)num_samplers;
    info.num_uniform_buffers = vertex ? 0 : 1;

    if ((formats & SDL_GPU_SHADERFORMAT_MSL) != 0) {
        info.format = SDL_GPU_SHADERFORMAT_MSL;
        info.entrypoint = "main0";
        info.code = (const Uint8*)msl;
        info.code_size = strlen(msl);
#if defined(_WIN32)
    } else if ((formats & SDL_GPU_SHADERFORMAT_DXBC) != 0) {
        size_t size = 0;
        owned = lit_compile_hlsl(hlsl, name, vertex, &size);
        if (owned == NULL) {
            return NULL;
        }
        info.format = SDL_GPU_SHADERFORMAT_DXBC;
        info.entrypoint = "main";
        info.code = (const Uint8*)owned;
        info.code_size = size;
#endif
    } else {
        SDL_Log("Lit25d: no usable shader format (0x%x)", (unsigned)formats);
        return NULL;
    }

    SDL_GPUShader* shader = SDL_CreateGPUShader(device, &info);
    free(owned);
    if (shader == NULL) {
        SDL_Log("Lit25d: %s: %s", name, SDL_GetError());
    }
    return shader;
}

static SDL_GPUShader* lit_shader(const char* name, const char* msl, const char* hlsl, bool vertex, int num_samplers)
{
    return tig_lit25d_make_shader(lit_device, name, msl, hlsl, vertex, num_samplers);
}

static SDL_GPUGraphicsPipeline* lit_pipeline(SDL_GPUShader* vs, SDL_GPUShader* fs, SDL_GPUTextureFormat format)
{
    SDL_GPUColorTargetDescription target;
    SDL_GPUGraphicsPipelineCreateInfo info;

    SDL_zero(target);
    target.format = format;

    SDL_zero(info);
    info.vertex_shader = vs;
    info.fragment_shader = fs;
    info.primitive_type = SDL_GPU_PRIMITIVETYPE_TRIANGLELIST;
    info.rasterizer_state.fill_mode = SDL_GPU_FILLMODE_FILL;
    info.rasterizer_state.cull_mode = SDL_GPU_CULLMODE_NONE;
    info.target_info.color_target_descriptions = &target;
    info.target_info.num_color_targets = 1;
    return SDL_CreateGPUGraphicsPipeline(lit_device, &info);
}

static bool lit_snap_ready[2]; // lit_snap (below) is filled for that frame

// Frames still on their way back to memory.
static void lit_drop_fences(void)
{
    for (int i = 0; i < 2; i++) {
        if (lit_fence[i] != NULL) {
            SDL_WaitForGPUFences(lit_device, true, &lit_fence[i], 1);
            SDL_ReleaseGPUFence(lit_device, lit_fence[i]);
            lit_fence[i] = NULL;
        }
    }
}

static void lit_release(void)
{
    if (lit_device == NULL) {
        return;
    }
    lit_drop_fences();
    SDL_GPUTexture** textures[] = { &lit_color_tex, &lit_out_tex, &lit_gbuf_tex, &lit_geo_tex };
    for (size_t i = 0; i < SDL_arraysize(textures); i++) {
        if (*textures[i] != NULL) {
            SDL_ReleaseGPUTexture(lit_device, *textures[i]);
            *textures[i] = NULL;
        }
    }
    SDL_GPUTransferBuffer** buffers[] = { &lit_color_up, &lit_gbuf_up, &lit_down, &lit_down2 };
    for (size_t i = 0; i < SDL_arraysize(buffers); i++) {
        if (*buffers[i] != NULL) {
            SDL_ReleaseGPUTransferBuffer(lit_device, *buffers[i]);
            *buffers[i] = NULL;
        }
    }
    lit_w = lit_h = lit_gw = lit_gh = 0;
    // Those are of the old size.
    lit_snap_ready[0] = lit_snap_ready[1] = false;
}

static SDL_GPUTexture* lit_texture(SDL_GPUTextureFormat format, int w, int h, bool target)
{
    SDL_GPUTextureCreateInfo info;

    SDL_zero(info);
    info.type = SDL_GPU_TEXTURETYPE_2D;
    info.format = format;
    info.usage = SDL_GPU_TEXTUREUSAGE_SAMPLER | (target ? SDL_GPU_TEXTUREUSAGE_COLOR_TARGET : 0);
    info.width = (Uint32)w;
    info.height = (Uint32)h;
    info.layer_count_or_depth = 1;
    info.num_levels = 1;
    return SDL_CreateGPUTexture(lit_device, &info);
}

static SDL_GPUTransferBuffer* lit_transfer(SDL_GPUTransferBufferUsage usage, int bytes)
{
    SDL_GPUTransferBufferCreateInfo info;

    SDL_zero(info);
    info.usage = usage;
    info.size = (Uint32)bytes;
    return SDL_CreateGPUTransferBuffer(lit_device, &info);
}

static bool lit_setup(void);

void tig_lit25d_set_device(SDL_GPUDevice* device)
{
    lit_shared_device = device;
}

static bool lit_init(void)
{
    if (lit_ready) {
        return true;
    }
    if (lit_failed) {
        return false;
    }
    lit_failed = true;

    if (lit_shared_device != NULL) {
        lit_device = lit_shared_device;
        if (lit_setup()) {
            lit_failed = false;
            lit_ready = true;
            SDL_Log("Lit25d: ready on the renderer's device (%s)", SDL_GetGPUDeviceDriver(lit_device));
            return true;
        }
        lit_shared_device = NULL;
    }

    lit_device = SDL_CreateGPUDevice(SDL_GPU_SHADERFORMAT_MSL
#if defined(_WIN32)
            | SDL_GPU_SHADERFORMAT_DXBC
#endif
        ,
        false,
        NULL);
    if (lit_device == NULL) {
        SDL_Log("Lit25d: no GPU device: %s", SDL_GetError());
        return false;
    }
    if (!lit_setup()) {
        return false;
    }

    lit_failed = false;
    lit_ready = true;
    SDL_Log("Lit25d: ready (%s)", SDL_GetGPUDeviceDriver(lit_device));
    return true;
}

// Pipelines and samplers on lit_device.
static bool lit_setup(void)
{
    SDL_GPUShader* vs = lit_shader("lit25d_vert", lit25d_vert_msl, lit25d_vert_hlsl, true, 0);
    SDL_GPUShader* geo = lit_shader("lit25d_geo", lit25d_geo_msl, lit25d_geo_hlsl, false, 1);
    SDL_GPUShader* light = lit_shader("lit25d_light", lit25d_light_msl, lit25d_light_hlsl, false, 3);
    SDL_GPUShader* hd = lit_shader("lit25d_hd", lit25d_hd_msl, lit25d_hd_hlsl, false, 4);
    bool ok = vs != NULL && geo != NULL && light != NULL && hd != NULL;

    if (ok) {
        lit_geo_pipeline = lit_pipeline(vs, geo, SDL_GPU_TEXTUREFORMAT_R32G32B32A32_FLOAT);
        lit_light_pipeline = lit_pipeline(vs, light, SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM);
        lit_hd_pipeline = lit_pipeline(vs, hd, SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM);
        ok = lit_geo_pipeline != NULL && lit_light_pipeline != NULL && lit_hd_pipeline != NULL;
        if (!ok) {
            SDL_Log("Lit25d: pipeline: %s", SDL_GetError());
        }
    }
    if (vs != NULL) SDL_ReleaseGPUShader(lit_device, vs);
    if (geo != NULL) SDL_ReleaseGPUShader(lit_device, geo);
    if (light != NULL) SDL_ReleaseGPUShader(lit_device, light);
    if (hd != NULL) SDL_ReleaseGPUShader(lit_device, hd);

    if (ok) {
        SDL_GPUSamplerCreateInfo sampler;
        SDL_zero(sampler);
        sampler.min_filter = SDL_GPU_FILTER_NEAREST;
        sampler.mag_filter = SDL_GPU_FILTER_NEAREST;
        sampler.mipmap_mode = SDL_GPU_SAMPLERMIPMAPMODE_NEAREST;
        sampler.address_mode_u = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
        sampler.address_mode_v = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
        sampler.address_mode_w = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
        lit_sampler = SDL_CreateGPUSampler(lit_device, &sampler);
        sampler.min_filter = SDL_GPU_FILTER_LINEAR;
        sampler.mag_filter = SDL_GPU_FILTER_LINEAR;
        lit_linear = SDL_CreateGPUSampler(lit_device, &sampler);
        ok = lit_sampler != NULL && lit_linear != NULL;
    }

    if (!ok) {
        tig_lit25d_exit();
        return false;
    }
    return true;
}

static bool lit_targets(int w, int h, int gw, int gh)
{
    if (w != lit_w || h != lit_h) {
        if (lit_color_tex != NULL) SDL_ReleaseGPUTexture(lit_device, lit_color_tex);
        if (lit_out_tex != NULL) SDL_ReleaseGPUTexture(lit_device, lit_out_tex);
        if (lit_color_up != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_color_up);
        if (lit_down != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_down);
        if (lit_down2 != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_down2);
        lit_drop_fences();
        lit_color_tex = lit_texture(SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM, w, h, false);
        lit_out_tex = lit_texture(SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM, w, h, true);
        lit_color_up = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD, w * h * 4);
        lit_down = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_DOWNLOAD, w * h * 4);
        lit_down2 = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_DOWNLOAD, w * h * 4);
        lit_w = w;
        lit_h = h;
    }
    if (gw != lit_gw || gh != lit_gh) {
        if (lit_gbuf_tex != NULL) SDL_ReleaseGPUTexture(lit_device, lit_gbuf_tex);
        if (lit_geo_tex != NULL) SDL_ReleaseGPUTexture(lit_device, lit_geo_tex);
        if (lit_gbuf_up != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_gbuf_up);
        lit_gbuf_tex = lit_texture(SDL_GPU_TEXTUREFORMAT_R32_UINT, gw, gh, false);
        lit_geo_tex = lit_texture(SDL_GPU_TEXTUREFORMAT_R32G32B32A32_FLOAT, gw, gh, true);
        lit_gbuf_up = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD, gw * gh * 4);
        lit_gw = gw;
        lit_gh = gh;
    }
    if (lit_color_tex == NULL || lit_out_tex == NULL || lit_color_up == NULL || lit_down == NULL || lit_down2 == NULL
        || lit_gbuf_tex == NULL || lit_geo_tex == NULL || lit_gbuf_up == NULL) {
        SDL_Log("Lit25d: targets: %s", SDL_GetError());
        lit_release();
        return false;
    }
    return true;
}

// Copies the G-buffer for upload and adds where each wall pixel meets the
// floor, for the geometry pass: the number of pixels straight down through
// wall to the first floor pixel (1..200), or 0 when something else
// (furniture, a critter, the edge) is in the way. Stored in the top byte of
// wall pixels in the uploaded copy only (the game's G-buffer keeps its own
// top byte, which carries character normals). The shader used to walk down
// up to 100 texels per wall pixel, and repeat that for up to 48 neighbouring
// columns when the walk failed: ~9 ms of GPU time on an M4 Max in a cave.
// Here it is one bottom-up sweep that keeps the distances of a single row.
//
// One row: `down` holds the distances of the row below (255 = unknown) and
// gets those of this one.
static void lit_wall_base_row(uint32_t* SDL_RESTRICT d, const uint32_t* SDL_RESTRICT s, uint8_t* SDL_RESTRICT down, int w)
{
    int x = 0;

#ifdef LIT_SSE2
    const __m128i ones = _mm_set1_epi8(1);
    const __m128i unknown = _mm_set1_epi8(-1);
    const __m128i zero = _mm_setzero_si128();
    const __m128i low4 = _mm_set1_epi32(15);
    const __m128i wall = _mm_set1_epi8(3);
    const __m128i far_most = _mm_set1_epi32((int)0xC7C7C7C7u); // 199 in every byte
    const __m128i keep = _mm_set1_epi32((int)0x80FFFFFFu);

    for (; x + 16 <= w; x += 16) {
        __m128i p[4];
        __m128i c[4];
        for (int i = 0; i < 4; i++) {
            p[i] = _mm_loadu_si128((const __m128i*)(s + x + i * 4));
            c[i] = _mm_and_si128(_mm_srli_epi32(p[i], 16), low4);
        }
        __m128i cls = _mm_packus_epi16(_mm_packs_epi32(c[0], c[1]), _mm_packs_epi32(c[2], c[3]));
        __m128i is_wall = _mm_cmpeq_epi8(cls, wall);
        __m128i below = _mm_loadu_si128((const __m128i*)(down + x));
        __m128i known = _mm_and_si128(is_wall, _mm_cmpeq_epi8(_mm_min_epu8(below, far_most), below));
        __m128i dist = _mm_or_si128(_mm_and_si128(known, _mm_add_epi8(below, ones)), _mm_andnot_si128(known, unknown));
        dist = _mm_andnot_si128(_mm_cmpeq_epi8(cls, zero), dist);
        _mm_storeu_si128((__m128i*)(down + x), dist);

        // (dist + 1) / 2 of the walls that know it, 0 elsewhere.
        __m128i dn = _mm_and_si128(known, _mm_avg_epu8(dist, zero));
        __m128i dn_lo = _mm_unpacklo_epi8(zero, dn);
        __m128i dn_hi = _mm_unpackhi_epi8(zero, dn);
        __m128i m_lo = _mm_unpacklo_epi8(is_wall, is_wall);
        __m128i m_hi = _mm_unpackhi_epi8(is_wall, is_wall);
        __m128i top[4] = {
            _mm_unpacklo_epi16(zero, dn_lo),
            _mm_unpackhi_epi16(zero, dn_lo),
            _mm_unpacklo_epi16(zero, dn_hi),
            _mm_unpackhi_epi16(zero, dn_hi),
        };
        __m128i mask[4] = {
            _mm_unpacklo_epi16(m_lo, m_lo),
            _mm_unpackhi_epi16(m_lo, m_lo),
            _mm_unpacklo_epi16(m_hi, m_hi),
            _mm_unpackhi_epi16(m_hi, m_hi),
        };
        for (int i = 0; i < 4; i++) {
            __m128i q = _mm_andnot_si128(_mm_andnot_si128(keep, mask[i]), p[i]);
            _mm_storeu_si128((__m128i*)(d + x + i * 4), _mm_or_si128(q, top[i]));
        }
    }
#endif

    // Two plain loops, so that clang vectorizes them on arm64 (as one loop it
    // does not, and the sweep takes 2.5 times as long).
    int first = x;
    for (; x < w; x++) {
        uint32_t cls = (s[x] >> 16) & 15u;
        down[x] = cls == 0u ? 0 : (cls == 3u && down[x] < 200 ? (uint8_t)(down[x] + 1) : 255);
    }
    for (x = first; x < w; x++) {
        uint32_t p = s[x];
        // Top byte of wall pixels: bit 7 = under a faded roof (kept),
        // bits 0-6 = how far down the floor is, in steps of 2 px.
        uint32_t dn = down[x] == 255 ? 0u : ((uint32_t)down[x] + 1u) / 2u;
        uint32_t q = (p & 0x80FFFFFFu) | (dn << 24);
        d[x] = ((p >> 16) & 15u) == 3u ? q : p;
    }
}

typedef struct LitCopyJob {
    uint32_t* dst;
    const uint32_t* src;
    int pitch_px;
    int w;
    int h;
    uint8_t* down;
} LitCopyJob;

// Every row needs the one below it, so the parts are columns.
static void lit_wall_base_part(int part, void* data)
{
    LitCopyJob* job = (LitCopyJob*)data;
    int x0 = (job->w * part / TIG_PARALLEL_PARTS) & ~15;
    int x1 = part + 1 < TIG_PARALLEL_PARTS ? (job->w * (part + 1) / TIG_PARALLEL_PARTS) & ~15 : job->w;
    for (int y = job->h - 1; y >= 0; y--) {
        lit_wall_base_row(job->dst + (size_t)y * (size_t)job->w + x0, job->src + (size_t)y * (size_t)job->pitch_px + x0, job->down + x0, x1 - x0);
    }
}

static void lit_copy_part(int part, void* data)
{
    LitCopyJob* job = (LitCopyJob*)data;
    for (int y = job->h * part / TIG_PARALLEL_PARTS; y < job->h * (part + 1) / TIG_PARALLEL_PARTS; y++) {
        memcpy(job->dst + (size_t)y * (size_t)job->w, job->src + (size_t)y * (size_t)job->pitch_px, (size_t)job->w * 4);
    }
}

static void lit_wall_base(uint32_t* dst, const uint32_t* src, int pitch_px, int w, int h)
{
    static uint8_t* down;
    static size_t down_size;

    if (down_size < (size_t)w) {
        uint8_t* p = (uint8_t*)SDL_realloc(down, (size_t)w);
        if (p == NULL) {
            return;
        }
        down = p;
        down_size = (size_t)w;
    }

    // Nothing is known below the bottom row.
    memset(down, 255, (size_t)w);
    LitCopyJob job = { dst, src, pitch_px, w, h, down };
    tig_parallel(TIG_PARALLEL_PARTS, lit_wall_base_part, &job);
}

static void lit_upload(SDL_GPUCopyPass* copy, SDL_GPUTransferBuffer* tb, SDL_GPUTexture* tex,
    const uint32_t* src, int pitch_px, int w, int h, bool wall_base)
{
    uint8_t* up = (uint8_t*)SDL_MapGPUTransferBuffer(lit_device, tb, true);
    if (up == NULL) {
        return;
    }
    if (wall_base) {
        lit_wall_base((uint32_t*)up, src, pitch_px, w, h);
    } else {
        LitCopyJob job = { (uint32_t*)up, src, pitch_px, w, h, NULL };
        tig_parallel(TIG_PARALLEL_PARTS, lit_copy_part, &job);
    }
    SDL_UnmapGPUTransferBuffer(lit_device, tb);

    SDL_GPUTextureTransferInfo src_info;
    SDL_GPUTextureRegion region;
    SDL_zero(src_info);
    src_info.transfer_buffer = tb;
    src_info.pixels_per_row = (Uint32)w;
    src_info.rows_per_layer = (Uint32)h;
    SDL_zero(region);
    region.texture = tex;
    region.w = (Uint32)w;
    region.h = (Uint32)h;
    region.d = 1;
    SDL_UploadToGPUTexture(copy, &src_info, &region, true);
}

// Lamps whose height is unknown (z < 0): look for the flame in the frame,
// straight above the light's hot spot. Found close to the hot spot = the hot
// spot is the flame, and the lamp stands ~55 px lower; found higher up = the
// hot spot is the lamp's base. Only lamps with a visible flame get a halo.
// What the flame search found for a lamp, remembered by the lamp's place in
// the world: when the top of the lamp is scrolled off the screen the search
// cannot see the flame, and guessing anew moved the light down onto the
// ground (hard railing shadows, a light that jumps while scrolling).
typedef struct LitLampMemo {
    float wx;
    float wy;
    float z;
    Uint64 seen; // when the flame was last bright enough
    Uint64 at; // when it was last looked for
    bool flame;
    bool used;
    bool side; // see lit_side_flame
    float side_x;
    float side_y;
} LitLampMemo;

#define LIT_LAMP_MEMOS 128

static LitLampMemo lit_lamp_memos[LIT_LAMP_MEMOS];
static int lit_lamp_memo_next;

static float lit_wrap4096(float v)
{
    v = SDL_fmodf(v, 4096.0f);
    return v < 0.0f ? v + 4096.0f : v;
}

static LitLampMemo* lit_lamp_memo_find(float wx, float wy)
{
    for (int i = 0; i < LIT_LAMP_MEMOS; i++) {
        LitLampMemo* m = &lit_lamp_memos[i];
        if (m->used && SDL_fabsf(m->wx - wx) < 3.0f && SDL_fabsf(m->wy - wy) < 3.0f) {
            return m;
        }
    }
    return NULL;
}

// Is this G-buffer pixel a drawn roof?
static bool lit_roof_at(int x, int y)
{
    if (lit_frame.gbuf == NULL || x < 0 || y < 0 || x >= lit_frame.width || y >= lit_frame.height) {
        return false;
    }
    uint32_t code = lit_frame.gbuf[(size_t)y * (size_t)lit_frame.gbuf_pitch + (size_t)x];
    return ((code >> 16) & 15u) == TIG_LIT25D_CLASS_ROOF;
}

// Does a wall nearer to the viewer hide this G-buffer pixel of a lamp that
// stands at ground_y? (See-through walls are not in the G-buffer.)
static bool lit_wall_hides(int x, int y, float ground_y)
{
    if (lit_frame.gbuf == NULL || x < 0 || y < 0 || x >= lit_frame.width || y >= lit_frame.height) {
        return false;
    }
    uint32_t code = lit_frame.gbuf[(size_t)y * (size_t)lit_frame.gbuf_pitch + (size_t)x];
    if (((code >> 16) & 15u) != TIG_LIT25D_CLASS_WALL) {
        return false;
    }
    int anchor = (int16_t)(uint16_t)((code & 0xFFFFu) + (uint32_t)lit_frame.origin_y);
    return (float)anchor > ground_y + 24.0f;
}

// What is drawn over the world and is no part of it: the cursor and the
// windows. A bright blade or a white letter is not a flame.
static TigRect lit_covers[65];
static int lit_num_covers;

static void lit_find_covers(int w, int h)
{
    lit_num_covers = tig_window_overlay_rects(w, h, lit_covers, 64);
    if (tig_mouse_drawn_rect(&lit_covers[lit_num_covers])) {
        lit_num_covers++;
    }
}

static bool lit_covered(int x, int y)
{
    for (int i = 0; i < lit_num_covers; i++) {
        const TigRect* r = &lit_covers[i];
        if (x >= r->x && y >= r->y && x < r->x + r->width && y < r->y + r->height) {
            return true;
        }
    }

    // Texts and marks over the world have a class of their own.
    int gx = x - lit_frame.x;
    int gy = y - lit_frame.y;
    if (gx < 0 || gy < 0 || gx >= lit_frame.width || gy >= lit_frame.height) {
        return false;
    }
    uint32_t code = lit_frame.gbuf[(size_t)gy * (size_t)lit_frame.gbuf_pitch + (size_t)gx];
    return ((code >> TIG_LIT25D_CLASS_SHIFT) & 15u) == 15u;
}

// The light of a lantern on a wall lies on the ground in front of it, and its
// flame is up and to one side: a small, bright, yellow spot. Remembered, as
// people walk in front of it.
static void lit_side_flame(LitLampMemo* memo, const uint32_t* src, int pitch_px, int w, int h, int sx, int sy)
{
    float best = 0.72f;

    for (int k = 24; k <= 76; k++) {
        int y = sy - k;
        if (y < 0 || y >= h) {
            continue;
        }
        for (int dx = -26; dx <= 26; dx++) {
            int x = sx + dx;
            if (x < 0 || x >= w) {
                continue;
            }
            uint32_t p = src[(size_t)y * (size_t)pitch_px + (size_t)x];
            int r = (int)((p >> 16) & 0xFF);
            int g = (int)((p >> 8) & 0xFF);
            int b = (int)(p & 0xFF);
            float luma = ((float)r * 0.299f + (float)g * 0.587f + (float)b * 0.114f) / 255.0f;
            if (luma > best && r >= g && r > b + 50 && !lit_covered(x, y)) {
                best = luma;
                memo->side = true;
                memo->side_x = (float)dx;
                memo->side_y = (float)-k;
            }
        }
    }
}

static void lit_place_lamps(const uint32_t* src, int pitch_px, int w, int h)
{
    lit_find_covers(w, h);

    for (int i = 0; i < lit_frame.num_lights && i < TIG_LIT25D_MAX_LIGHTS; i++) {
        TigLit25dLight* l = &lit_frame.lights[i];
        l->side = false;
        if (l->z >= 0.0f) {
            continue;
        }

        int sx = (int)l->x + lit_frame.x;
        int sy = (int)l->y + lit_frame.y;
        float best = 0.0f;
        int best_k = 0;
        bool covered = false;
        for (int k = -6; k <= 90; k += 2) {
            int y = sy - k;
            if (y < 0 || y >= h) {
                continue;
            }
            for (int dx = -2; dx <= 2; dx++) {
                int x = sx + dx;
                if (x < 0 || x >= w) {
                    continue;
                }
                if (lit_covered(x, y)) {
                    covered = true;
                    continue;
                }
                uint32_t p = src[(size_t)y * (size_t)pitch_px + (size_t)x];
                float luma = ((float)((p >> 16) & 0xFF) * 0.299f
                                 + (float)((p >> 8) & 0xFF) * 0.587f
                                 + (float)(p & 0xFF) * 0.114f)
                    / 255.0f;
                if (luma > best) {
                    best = luma;
                    best_k = k;
                }
            }
        }

        bool flame = best > 0.72f;
        float wx = lit_wrap4096(l->x + lit_frame.world_x);
        float wy = lit_wrap4096(l->y + lit_frame.world_y);
        LitLampMemo* memo = lit_lamp_memo_find(wx, wy);
        float place = -100.0f;
        if (sy - 90 < 0 && !flame) {
            // The flame may be above the screen: trust what was seen before.
            if (memo != NULL) {
                flame = memo->flame;
                best_k = (int)memo->z;
            } else {
                // Never seen whole: a lamp post's flame stands above the
                // screen's top edge.
                flame = true;
                best_k = sy + 20 > 60 ? sy + 20 : 60;
                if (best_k > 90) best_k = 90;
            }
            // A lamp inside a house, under its roof, shows no flame.
            if (flame
                && lit_roof_at((int)l->x, (int)l->y)
                && lit_roof_at((int)l->x, (int)l->y - best_k)) {
                flame = false;
            }
        } else if (covered && memo != NULL && (memo->flame || !flame)) {
            // The flame may be under the cursor, a window or a text: trust
            // what was seen before.
            flame = memo->flame;
            place = memo->z;
            memo->at = SDL_GetTicks();
            if (flame) {
                memo->seen = memo->at;
            }
        } else {
            if (memo == NULL) {
                memo = &lit_lamp_memos[lit_lamp_memo_next];
                lit_lamp_memo_next = (lit_lamp_memo_next + 1) % LIT_LAMP_MEMOS;
                SDL_zerop(memo);
            }
            // The brightest spot of a burning fire is somewhere else in every
            // frame of it; its light and smoke must not hop after it.
            Uint64 now = SDL_GetTicks();
            if (flame) {
                float k = memo->seen != 0 && now - memo->at < 1000 ? (float)(now - memo->at) / 2500.0f : 1.0f;
                memo->z += ((float)best_k - memo->z) * k;
                memo->seen = now;
            } else if (memo->seen != 0 && now - memo->seen < 700) {
                flame = true;
            } else {
                memo->seen = 0;
                memo->z = (float)best_k;
            }
            memo->at = now;
            place = memo->z;
            memo->wx = wx;
            memo->wy = wy;
            memo->flame = flame;
            memo->used = true;
        }
        if (memo != NULL && !flame && l->indoor && l->radius < 150.0f && l->flicker > 0.05f) {
            if (!memo->side) {
                lit_side_flame(memo, src, pitch_px, w, h, sx, sy);
            }
            l->side = memo->side;
            l->side_x = l->x + memo->side_x;
            l->side_y = l->y + memo->side_y;
        }
        if (place < -99.0f) {
            place = (float)best_k;
        }
        bool hidden = flame && lit_wall_hides((int)l->x, (int)l->y - (int)place, l->y);
        if (flame && place >= 13.5f) {
            l->z = place;
        } else {
            l->z = 55.0f;
            l->y += 55.0f;
        }
        if (flame && !hidden) {
            l->flicker += 1.0f; // halo flag, bit 0 of alpha's whole part
        }
    }
}

// Light budget. Every light costs a little per pixel; a shadowed one costs two
// ray marches per pixel it reaches, which is what made busy scenes (lava,
// spell effects, many torches) slow. Lights are ranked by how much they can
// show on screen; only the best LIT_MAX_ACTIVE are used and only the first
// LIT_MAX_SHADOWED cast shadows. ARCANUM_LIT25D_LIGHTS=<active>,<shadowed>
// overrides both (benchmarks).
#define LIT_MAX_ACTIVE 32
#define LIT_MAX_SHADOWED 8

static int lit_max_active = -1;
static int lit_max_shadowed = -1;

static float lit_importance(const TigLit25dLight* l)
{
    float cx = (float)lit_frame.width * 0.5f;
    float cy = (float)lit_frame.height * 0.5f;
    float dx = SDL_fabsf(l->x - cx) - cx;
    float dy = SDL_fabsf(l->y - cy) - cy;
    float off = (dx > 0.0f ? dx : 0.0f) + (dy > 0.0f ? dy : 0.0f);
    float strength = (l->r + l->g + l->b) * (1.0f / 3.0f);
    // Lamps with a flame read as the scene's real light sources.
    float lamp = l->flicker >= 1.0f ? 1.5f : 1.0f;
    // A light mostly off screen shows little of its pool.
    float vis = l->radius > off ? (l->radius - off) / l->radius : 0.0f;
    return strength * l->radius * vis * lamp;
}

static int lit_compare_importance(const void* a, const void* b)
{
    float ia = lit_importance((const TigLit25dLight*)a);
    float ib = lit_importance((const TigLit25dLight*)b);
    return ia < ib ? 1 : (ia > ib ? -1 : 0);
}

static void lit_budget_lights(void)
{
    if (lit_max_active < 0) {
        const char* e = SDL_getenv("ARCANUM_LIT25D_LIGHTS");
        lit_max_active = LIT_MAX_ACTIVE;
        lit_max_shadowed = LIT_MAX_SHADOWED;
        if (e != NULL) {
            const char* comma = SDL_strchr(e, ',');
            lit_max_active = SDL_atoi(e);
            if (comma != NULL) lit_max_shadowed = SDL_atoi(comma + 1);
        }
        if (lit_max_active < 0 || lit_max_active > TIG_LIT25D_MAX_LIGHTS) lit_max_active = TIG_LIT25D_MAX_LIGHTS;
        if (lit_max_shadowed < 0) lit_max_shadowed = 0;
        if (lit_max_shadowed > 255) lit_max_shadowed = 255;
    }

    if (lit_frame.num_lights > TIG_LIT25D_MAX_LIGHTS) lit_frame.num_lights = TIG_LIT25D_MAX_LIGHTS;
    SDL_qsort(lit_frame.lights, (size_t)lit_frame.num_lights, sizeof(lit_frame.lights[0]), lit_compare_importance);
    if (lit_frame.num_lights > lit_max_active) lit_frame.num_lights = lit_max_active;
}

static void lit_fill_uniforms(void)
{
    LitUniforms* u = &lit_uniforms;
    int n = lit_frame.num_lights;

    if (n > TIG_LIT25D_MAX_LIGHTS) n = TIG_LIT25D_MAX_LIGHTS;

    memset(u, 0, sizeof(*u));
    u->rect[0] = lit_frame.x;
    u->rect[1] = lit_frame.y;
    u->rect[2] = lit_frame.width;
    u->rect[3] = lit_frame.height;
    u->sundir[0] = lit_frame.sun_dir[0];
    u->sundir[1] = lit_frame.sun_dir[1];
    u->sundir[2] = lit_frame.sun_dir[2];
    u->sundir[3] = lit_frame.sun_reach;
    u->grade[0] = lit_frame.grade[0];
    u->grade[1] = lit_frame.grade[1];
    u->grade[2] = lit_frame.grade[2];
    u->grade[3] = lit_frame.wet;
    u->params[0] = lit_frame.ambient;
    u->params[1] = lit_frame.sun;
    u->params[2] = (float)(SDL_GetTicks() % 3600000) / 1000.0f;
    u->params[3] = lit_frame.night;
    u->iparams[0] = lit_frame.origin_y;
    u->iparams[1] = lit_mode;
    u->iparams[2] = n | ((n < lit_max_shadowed ? n : lit_max_shadowed) << 8);
    { const char* e = SDL_getenv("ARCANUM_LIT25D_SKIP"); u->iparams[3] = e ? SDL_atoi(e) : 0; }
    // The HD pass moves the water itself, from a still picture.
    if (lit_frame.hdid != NULL && tig_hd_wanted() && tig_video_get_smooth() == 3) u->iparams[3] |= 131072;
    u->hd[0] = (float)lit_frame.tile_x;
    u->hd[1] = (float)lit_frame.tile_y;
    u->hd[2] = 3.0f;
    u->hd[3] = (float)lit_atlas_layers;
    u->weather[0] = lit_frame.fog;
    u->weather[1] = lit_frame.world_x;
    u->weather[2] = lit_frame.world_y;
    u->weather[3] = (float)lit_frame.num_candles;
    for (int i = 0; i < lit_frame.num_candles; i++) {
        const TigLit25dCandle* c = &lit_frame.candles[i];
        u->candle[i * 4 + 0] = c->x;
        u->candle[i * 4 + 1] = c->y;
        u->candle[i * 4 + 2] = c->ground_y;
        u->candle[i * 4 + 3] = c->seed;
    }
    u->air[0] = lit_frame.smog;
    u->air[1] = (float)lit_frame.num_stacks;
    u->air[2] = lit_frame.tint;
    for (int i = 0; i < lit_frame.num_stacks; i++) {
        const TigLit25dStack* s = &lit_frame.stacks[i];
        u->stack[i * 4 + 0] = s->x;
        u->stack[i * 4 + 1] = s->y;
        u->stack[i * 4 + 2] = s->seed;
        u->stack[i * 4 + 3] = s->strength;
    }
    for (int i = 0; i < n; i++) {
        const TigLit25dLight* l = &lit_frame.lights[i];
        u->lpos[i * 4 + 0] = l->x;
        u->lpos[i * 4 + 1] = l->y;
        u->lpos[i * 4 + 2] = l->z;
        u->lpos[i * 4 + 3] = l->radius;
        u->lcol[i * 4 + 0] = l->r;
        u->lcol[i * 4 + 1] = l->g;
        u->lcol[i * 4 + 2] = l->b;
        u->lcol[i * 4 + 3] = l->flicker + (l->indoor ? 2.0f : 0.0f);
    }
}

// Which HD sprite texel each pixel of a frame shows, kept with the frame: lit
// frames are shown one late. Pairs of (texel, depth order), then the ground
// texel of every pixel (see TigLit25dFrame.hdground).
static uint32_t* lit_snap[2];
static size_t lit_snap_size[2];
static float lit_snap_world[2][TIG_HD_FRAME_FLOATS];

// One row of (texel, depth order) pairs. Bodies and other things that lie flat
// count as floor, but what the floor under them is made of (`below`, its texel)
// is not theirs: they would be drawn as the grass they lie on.
static void lit_snapshot_row(uint32_t* d, const uint32_t* g, const uint32_t* id, const uint32_t* below, int n, int origin_y)
{
    int x = 0;

#ifdef LIT_SSE2
    const __m128i zero = _mm_setzero_si128();
    const __m128i one = _mm_set1_epi32(1);
    const __m128i low4 = _mm_set1_epi32(15);
    const __m128i roof = _mm_set1_epi32(TIG_LIT25D_CLASS_ROOF);
    const __m128i wall = _mm_set1_epi32(TIG_LIT25D_CLASS_WALL);
    const __m128i wall_bit = _mm_set1_epi32(1 << 16);
    const __m128i roof_order = _mm_set1_epi32(60000);
    const __m128i origin = _mm_set1_epi16((short)(uint16_t)(uint32_t)origin_y);
    const __m128i anchor_min = _mm_set1_epi16(-16000);
    const __m128i anchor_max = _mm_set1_epi16(16000);
    const __m128i anchor_add = _mm_set1_epi16(16002);
    const __m128i low16 = _mm_set1_epi32(0xFFFF);
    const __m128i water = _mm_set1_epi32(3 << 16);
    const __m128i soft = _mm_set1_epi32(3 << 18); // soft ground, painted water
    const __m128i top = _mm_set1_epi32((int)0x80000000u);
    const __m128i not_soft = _mm_set1_epi32((int)~TIG_HD_SOFT);

    for (; x + 4 <= n; x += 4) {
        __m128i p = _mm_loadu_si128((const __m128i*)(g + x));
        __m128i cls = _mm_and_si128(_mm_srli_epi32(p, TIG_LIT25D_CLASS_SHIFT), low4);
        __m128i is_floor = _mm_cmpeq_epi32(cls, zero);
        __m128i is_roof = _mm_cmpeq_epi32(cls, roof);
        __m128i is_none = _mm_cmpeq_epi32(cls, low4);

        __m128i anchor = _mm_add_epi16(p, origin);
        anchor = _mm_min_epi16(_mm_max_epi16(anchor, anchor_min), anchor_max);
        __m128i order = _mm_and_si128(_mm_add_epi16(anchor, anchor_add), low16);
        order = _mm_or_si128(order, _mm_and_si128(_mm_cmpeq_epi32(cls, wall), wall_bit));

        __m128i floor_order = _mm_or_si128(one,
            _mm_or_si128(_mm_and_si128(_mm_srli_epi32(p, 5), water),
                _mm_and_si128(_mm_srli_epi32(p, 6), soft)));

        __m128i texel = _mm_loadu_si128((const __m128i*)(id + x));
        __m128i under = _mm_loadu_si128((const __m128i*)(below + x));
        __m128i is_ground = _mm_or_si128(_mm_cmpeq_epi32(under, zero),
            _mm_cmpeq_epi32(texel, _mm_and_si128(under, not_soft)));
        floor_order = _mm_and_si128(floor_order, _mm_or_si128(is_ground, one));

        // Inside a room with its roof lifted: bit 20 of floors, 21 of the rest.
        __m128i lifted = _mm_or_si128(_mm_and_si128(is_floor, _mm_slli_epi32(p, 11)),
            _mm_andnot_si128(is_floor, _mm_slli_epi32(p, 10)));
        lifted = _mm_and_si128(lifted, top);

        order = _mm_or_si128(_mm_and_si128(is_floor, floor_order), _mm_andnot_si128(is_floor, order));
        order = _mm_or_si128(order, lifted);
        order = _mm_or_si128(_mm_and_si128(is_roof, roof_order), _mm_andnot_si128(is_roof, order));
        order = _mm_andnot_si128(is_none, order);
        __m128i code = _mm_andnot_si128(is_none, texel);

        _mm_storeu_si128((__m128i*)(d + x * 2), _mm_unpacklo_epi32(code, order));
        _mm_storeu_si128((__m128i*)(d + x * 2 + 4), _mm_unpackhi_epi32(code, order));
    }
#endif

    for (; x < n; x++) {
        uint32_t order = 0;
        uint32_t cls = (g[x] >> TIG_LIT25D_CLASS_SHIFT) & 15u;
        if (cls == 0) {
            order = 1;
            if (below[x] == 0 || id[x] == (below[x] & ~TIG_HD_SOFT)) {
                order |= (((g[x] >> 21) & 3u) << 16) | (((g[x] >> 24) & 3u) << 18);
            }
        } else if (cls == TIG_LIT25D_CLASS_ROOF) {
            order = 60000;
        } else if (cls != 15) {
            int anchor = (int16_t)(uint16_t)((g[x] & 0xFFFFu) + (uint32_t)origin_y);
            order = (uint32_t)(SDL_clamp(anchor, -16000, 16000) + 16002) | (cls == TIG_LIT25D_CLASS_WALL ? 1u << 16 : 0);
        }
        uint32_t code = order != 0 ? id[x] : 0;
        // Inside a room with its roof lifted.
        if (cls != 15 && cls != TIG_LIT25D_CLASS_ROOF && ((g[x] >> (cls == 0 ? 20 : 21)) & 1u) != 0) {
            order |= 0x80000000u;
        }
        d[x * 2] = code;
        d[x * 2 + 1] = order;
    }
}

typedef struct LitSnapJob {
    uint32_t* out;
    int w;
    int h;
} LitSnapJob;

static void lit_snapshot_part(int part, void* data)
{
    LitSnapJob* job = (LitSnapJob*)data;
    int w = job->w;
    int h = job->h;

    for (int y = h * part / TIG_PARALLEL_PARTS; y < h * (part + 1) / TIG_PARALLEL_PARTS; y++) {
        uint32_t* d = job->out + (size_t)y * (size_t)w * 2;
        uint32_t* ground = job->out + (size_t)w * (size_t)h * 2 + (size_t)y * (size_t)w;
        int gy = y - lit_frame.y;
        if (gy < 0 || gy >= lit_frame.height) {
            SDL_memset(d, 0, (size_t)w * 8);
            SDL_memset(ground, 0, (size_t)w * 4);
            continue;
        }
        const uint32_t* g = lit_frame.gbuf + (size_t)gy * (size_t)lit_frame.gbuf_pitch;
        const uint32_t* id = lit_frame.hdid + (size_t)gy * (size_t)lit_frame.gbuf_pitch;
        const uint32_t* below = lit_frame.hdground != NULL ? lit_frame.hdground + (size_t)gy * (size_t)lit_frame.gbuf_pitch : NULL;
        // The part of the row the G-buffer covers.
        int x0 = SDL_clamp(lit_frame.x, 0, w);
        int x1 = SDL_clamp(lit_frame.x + lit_frame.width, x0, w);
        SDL_memset(d, 0, (size_t)x0 * 8);
        SDL_memset(ground, 0, (size_t)x0 * 4);
        SDL_memset(d + (size_t)x1 * 2, 0, (size_t)(w - x1) * 8);
        SDL_memset(ground + x1, 0, (size_t)(w - x1) * 4);
        if (x0 == x1) {
            continue;
        }
        int gx = x0 - lit_frame.x;
        if (below != NULL) {
            memcpy(ground + x0, below + gx, (size_t)(x1 - x0) * 4);
        } else {
            SDL_memset(ground + x0, 0, (size_t)(x1 - x0) * 4);
        }
        lit_snapshot_row(d + (size_t)x0 * 2, g + gx, id + gx, ground + x0, x1 - x0, lit_frame.origin_y);
    }
}

static void lit_snapshot(int slot, int w, int h)
{
    size_t need = (size_t)w * (size_t)h * 12;

    lit_snap_world[slot][0] = lit_frame.world_x - (float)lit_frame.x;
    lit_snap_world[slot][1] = lit_frame.world_y - (float)lit_frame.y;
    lit_snap_world[slot][2] = (float)(SDL_GetTicks() % 3600000) / 1000.0f;
    // The hue of fogc in lit25d-light.frag.
    float vr = 0.60f * lit_frame.grade[0];
    float vg = 0.64f * lit_frame.grade[1];
    float vb = 0.68f * lit_frame.grade[2];
    float vm = SDL_max((vr + vg + vb) / 3.0f, 0.001f);
    lit_snap_world[slot][4] = vr / vm;
    lit_snap_world[slot][5] = vg / vm;
    lit_snap_world[slot][6] = vb / vm;
    // The lamps indoors, for the dust in their light
    // (ARCANUM_LIT25D_SKIP bit 16384 off).
    int lamps = 0;
    static int no_dust = -1;
    static int no_glow = -1;
    static int no_air = -1;
    static int no_relief = -1;
    if (no_dust < 0) {
        const char* e = SDL_getenv("ARCANUM_LIT25D_SKIP");
        no_dust = e != NULL && (SDL_atoi(e) & 16384) != 0;
        no_glow = e != NULL && (SDL_atoi(e) & 32768) != 0;
        no_air = e != NULL && (SDL_atoi(e) & 65536) != 0;
        no_relief = e != NULL && (SDL_atoi(e) & 262144) != 0;
    }
    for (int i = 0; i < lit_frame.num_lights && lamps < TIG_HD_MAX_LAMPS && !no_dust; i++) {
        const TigLit25dLight* l = &lit_frame.lights[i];
        // Only lamps one can see (flicker + 1).
        if ((l->flicker < 1.0f && !l->side) || !l->indoor) {
            continue;
        }
        float* o = &lit_snap_world[slot][8 + lamps * 4];
        o[0] = (l->side ? l->side_x : l->x) + (float)lit_frame.x;
        o[1] = (l->side ? l->side_y : l->y - l->z) + (float)lit_frame.y;
        o[2] = SDL_min((l->r + l->g + l->b) * 0.5f, 1.0f) * (l->side ? 0.75f : 1.0f);
        o[3] = 0.0f;
        lamps++;
    }
    lit_snap_world[slot][7] = (float)lamps;
    // What burns and glows (ARCANUM_LIT25D_SKIP bit 32768 off): lamps with a
    // flame, fires and spells, candles. Less by day, out of doors.
    float* flame = &lit_snap_world[slot][TIG_HD_FLAMES_AT + 4];
    float day = 0.50f + 0.50f * lit_frame.night;
    int flames = 0;
    for (int i = 0; i < lit_frame.num_lights && flames < TIG_HD_MAX_FLAMES && !no_glow; i++) {
        const TigLit25dLight* l = &lit_frame.lights[i];
        bool emitter = l->flicker > 0.10f && l->flicker < 1.0f;
        if (l->flicker < 1.0f && !l->side && !emitter) {
            continue;
        }
        flame[0] = (l->side ? l->side_x : l->x) + (float)lit_frame.x;
        flame[1] = (l->side ? l->side_y : l->y - l->z) + (float)lit_frame.y;
        flame[2] = (l->indoor ? 1.0f : day) * (l->side ? 1.6f : 1.0f);
        flame[3] = emitter ? SDL_clamp(l->radius * 0.6f, 40.0f, 120.0f) : 44.0f;
        flame += 4;
        flames++;
    }
    for (int i = 0; i < lit_frame.num_candles && flames < TIG_HD_MAX_FLAMES && !no_glow; i++) {
        flame[0] = lit_frame.candles[i].x + (float)lit_frame.x;
        flame[1] = lit_frame.candles[i].y - 3.0f + (float)lit_frame.y;
        flame[2] = 1.0f;
        flame[3] = 12.0f;
        flame += 4;
        flames++;
    }
    lit_snap_world[slot][TIG_HD_FLAMES_AT] = (float)flames;
    // What floats in the air (ARCANUM_LIT25D_SKIP bit 65536 off): rain washes
    // it out, fog hides it.
    lit_snap_world[slot][TIG_HD_FLAMES_AT + 1] = no_air ? 0.0f : (1.0f - SDL_min(lit_frame.wet * 1.5f, 1.0f)) * (1.0f - 0.7f * lit_frame.fog);
    lit_snap_world[slot][TIG_HD_FLAMES_AT + 2] = lit_frame.night;
    // Mist; the factory quarter always has a little.
    lit_snap_world[slot][TIG_HD_FLAMES_AT + 3] = lit_snap_world[slot][TIG_HD_FLAMES_AT + 1] * SDL_max(lit_frame.mist, 0.3f * lit_frame.smog);

    // What lights the walls, for the relief of their stones
    // (ARCANUM_LIT25D_SKIP bit 262144 off).
    float* relief = &lit_snap_world[slot][TIG_HD_RELIEF_AT];
    memset(relief, 0, sizeof(float) * TIG_HD_MAX_RELIEF * 4);
    for (int i = 0; i < lit_frame.num_lights && i < TIG_HD_MAX_RELIEF && !no_relief; i++) {
        const TigLit25dLight* l = &lit_frame.lights[i];
        relief[i * 4 + 0] = l->x + (float)lit_frame.x;
        relief[i * 4 + 1] = l->y - l->z + (float)lit_frame.y;
        relief[i * 4 + 2] = l->y; // compared with the depth order, which counts the same way
        relief[i * 4 + 3] = SDL_floorf(l->radius) + SDL_clamp((l->r + l->g + l->b) / 6.0f, 0.01f, 0.98f);
    }

    // Nobody looks at it while the HD picture is off.
    lit_snap_ready[slot] = false;
    if (lit_frame.hdid == NULL || !tig_hd_wanted() || tig_video_get_smooth() != 3) {
        return;
    }

    if (lit_snap_size[slot] != need) {
        SDL_free(lit_snap[slot]);
        lit_snap[slot] = (uint32_t*)SDL_malloc(need);
        lit_snap_size[slot] = lit_snap[slot] != NULL ? need : 0;
    }
    if (lit_snap[slot] == NULL) {
        return;
    }
    LitSnapJob job = { lit_snap[slot], w, h };
    tig_parallel(TIG_PARALLEL_PARTS, lit_snapshot_part, &job);
    lit_snap_ready[slot] = true;
}

static Uint64 lit_bench_gbuf;

// Lights the frame into lit_out_tex. Returns the command buffer (not submitted
// yet), or NULL when there is nothing to light.
static SDL_GPUCommandBuffer* lit_encode(const uint32_t* src, int src_pitch_px, int w, int h)
{
    if (lit_mode == 0 || lit_provider == NULL) {
        return NULL;
    }

    memset(&lit_frame, 0, sizeof(lit_frame));
    if (!lit_provider(&lit_frame) || lit_frame.gbuf == NULL || lit_frame.width <= 0 || lit_frame.height <= 0) {
        return NULL;
    }

    if (!lit_init()) {
        lit_mode = 0;
        return NULL;
    }

    if (!lit_targets(w, h, lit_frame.width, lit_frame.height)) {
        return NULL;
    }
    lit_place_lamps(src, src_pitch_px, w, h);
    lit_budget_lights();
    lit_fill_uniforms();

    SDL_GPUCommandBuffer* cmd = SDL_AcquireGPUCommandBuffer(lit_device);
    if (cmd == NULL) {
        return NULL;
    }

    SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
    lit_upload(copy, lit_color_up, lit_color_tex, src, src_pitch_px, w, h, false);
    Uint64 tg = SDL_GetTicksNS();
    lit_upload(copy, lit_gbuf_up, lit_gbuf_tex, lit_frame.gbuf, lit_frame.gbuf_pitch, lit_frame.width, lit_frame.height, true);
    lit_bench_gbuf += SDL_GetTicksNS() - tg;
    SDL_EndGPUCopyPass(copy);

    // Pass 1: geometry.
    {
        SDL_GPUColorTargetInfo target;
        SDL_zero(target);
        target.texture = lit_geo_tex;
        target.load_op = SDL_GPU_LOADOP_DONT_CARE;
        target.store_op = SDL_GPU_STOREOP_STORE;
        SDL_PushGPUFragmentUniformData(cmd, 0, &lit_uniforms, sizeof(lit_uniforms));
        SDL_GPURenderPass* rp = SDL_BeginGPURenderPass(cmd, &target, 1, NULL);
        SDL_BindGPUGraphicsPipeline(rp, lit_geo_pipeline);
        SDL_GPUTextureSamplerBinding bind = { lit_gbuf_tex, lit_sampler };
        SDL_BindGPUFragmentSamplers(rp, 0, &bind, 1);
        SDL_DrawGPUPrimitives(rp, 3, 1, 0, 0);
        SDL_EndGPURenderPass(rp);
    }

    // Pass 2: lighting.
    {
        SDL_GPUColorTargetInfo target;
        SDL_zero(target);
        target.texture = lit_out_tex;
        tig_gpu_prepare_target(&target);
        SDL_PushGPUFragmentUniformData(cmd, 0, &lit_uniforms, sizeof(lit_uniforms));
        SDL_GPURenderPass* rp = SDL_BeginGPURenderPass(cmd, &target, 1, NULL);
        SDL_BindGPUGraphicsPipeline(rp, lit_light_pipeline);
        SDL_GPUTextureSamplerBinding bind[3] = {
            { lit_color_tex, lit_sampler },
            { lit_gbuf_tex, lit_sampler },
            { lit_geo_tex, lit_sampler },
        };
        SDL_BindGPUFragmentSamplers(rp, 0, bind, 3);
        tig_gpu_draw(rp, w, h);
        SDL_EndGPURenderPass(rp);
    }

    return cmd;
}

// Local test aid (ARCANUM_FLIP_BENCH=1): t0..t1 is work, t1..t2 waiting.
static void lit_bench(Uint64 t0, Uint64 t1, Uint64 t2)
{
    static int bench = -1;
    static Uint64 b_cpu, b_wait;
    static int b_n;
    if (bench < 0) bench = SDL_getenv("ARCANUM_FLIP_BENCH") != NULL;
    if (!bench) {
        return;
    }
    b_cpu += t1 - t0;
    b_wait += t2 - t1;
    if (++b_n == 300) {
        SDL_Log("Lit bench: cpu+upload %.2f ms (G-buffer %.2f), gpu wait %.2f ms, lights %d", b_cpu / 3e8, lit_bench_gbuf / 3e8, b_wait / 3e8, lit_frame.num_lights);
        b_cpu = b_wait = lit_bench_gbuf = 0;
        b_n = 0;
    }
}

SDL_GPUTexture* tig_lit25d_apply_direct(const uint32_t* src, int src_pitch_px, int w, int h, const TigRect* keep, int num_keep)
{
    Uint64 t0 = SDL_GetTicksNS();
    SDL_GPUCommandBuffer* cmd = lit_encode(src, src_pitch_px, w, h);
    if (cmd == NULL) {
        return NULL;
    }

    // Interface windows over the world stay as they were.
    SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
    for (int r = 0; r < num_keep; r++) {
        int x0 = SDL_max(keep[r].x, 0);
        int y0 = SDL_max(keep[r].y, 0);
        int x1 = SDL_min(keep[r].x + keep[r].width, w);
        int y1 = SDL_min(keep[r].y + keep[r].height, h);
        if (x0 >= x1 || y0 >= y1) {
            continue;
        }
        SDL_GPUTextureLocation from;
        SDL_GPUTextureLocation to;
        SDL_zero(from);
        from.texture = lit_color_tex;
        from.x = (Uint32)x0;
        from.y = (Uint32)y0;
        to = from;
        to.texture = lit_out_tex;
        SDL_CopyGPUTextureToTexture(copy, &from, &to, (Uint32)(x1 - x0), (Uint32)(y1 - y0), 1, false);
    }
    SDL_EndGPUCopyPass(copy);

    // Same queue as the passes that sample it, so there is nothing to wait for.
    if (!SDL_SubmitGPUCommandBuffer(cmd)) {
        return NULL;
    }

    lit_snapshot(0, w, h);
    tig_hd_set_frame(lit_snap_ready[0] ? lit_snap[0] : NULL, w, h, lit_snap_world[0]);
    // A frame read back earlier (other filter) is too old to show later.
    lit_drop_fences();
    Uint64 t1 = SDL_GetTicksNS();
    lit_bench(t0, t1, t1);
    return lit_out_tex;
}

bool tig_lit25d_can_share(void)
{
    return lit_mode != 0 && lit_init() && lit_device == lit_shared_device;
}

bool tig_lit25d_apply(const uint32_t* src, int src_pitch_px, int w, int h, uint32_t* dst, int dst_pitch_px)
{
    Uint64 t0 = SDL_GetTicksNS();
    SDL_GPUCommandBuffer* cmd = lit_encode(src, src_pitch_px, w, h);
    if (cmd == NULL) {
        return false;
    }

    SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
    {
        SDL_GPUTextureRegion region;
        SDL_GPUTextureTransferInfo dst_info;
        SDL_zero(region);
        region.texture = lit_out_tex;
        region.w = (Uint32)w;
        region.h = (Uint32)h;
        region.d = 1;
        SDL_zero(dst_info);
        dst_info.transfer_buffer = lit_slot == 0 ? lit_down : lit_down2;
        dst_info.pixels_per_row = (Uint32)w;
        dst_info.rows_per_layer = (Uint32)h;
        SDL_DownloadFromGPUTexture(copy, &region, &dst_info);
    }
    SDL_EndGPUCopyPass(copy);

    SDL_GPUFence* fence = SDL_SubmitGPUCommandBufferAndAcquireFence(cmd);
    if (fence == NULL) {
        return false;
    }
    Uint64 t1 = SDL_GetTicksNS();
    int cur = lit_slot;
    lit_snapshot(cur, w, h);
    int prev = 1 - cur;
    lit_fence[cur] = fence;
    lit_slot = prev;
    // Show the previous frame; the very first one has nothing to show yet
    // (the caller presents the unlit frame once). ARCANUM_LIT25D_SYNC=1
    // waits for this frame instead.
    static int sync_env = -1;
    if (sync_env < 0) {
        sync_env = SDL_getenv("ARCANUM_LIT25D_SYNC") != NULL;
        lit_async = !sync_env;
    }
    int show = cur;
    if (lit_async) {
        if (lit_fence[prev] == NULL) {
            return false;
        }
        show = prev;
    }
    tig_hd_set_frame(lit_snap_ready[show] ? lit_snap[show] : NULL, w, h, lit_snap_world[show]);
    SDL_WaitForGPUFences(lit_device, true, &lit_fence[show], 1);
    SDL_ReleaseGPUFence(lit_device, lit_fence[show]);
    lit_fence[show] = NULL;
    Uint64 t2 = SDL_GetTicksNS();
    lit_bench(t0, t1, t2);

    SDL_GPUTransferBuffer* tb = show == 0 ? lit_down : lit_down2;
    const uint8_t* down = (const uint8_t*)SDL_MapGPUTransferBuffer(lit_device, tb, false);
    if (down == NULL) {
        return false;
    }
    for (int y = 0; y < h; y++) {
        uint32_t* row = dst + (size_t)y * (size_t)dst_pitch_px;
        memcpy(row, down + (size_t)y * (size_t)w * 4, (size_t)w * 4);
        if (!tig_hd_has_sprites()) {
            for (int x = 0; x < w; x++) {
                row[x] |= 0xFF000000u;
            }
        }
    }
    SDL_UnmapGPUTransferBuffer(lit_device, tb);
    return true;
}

void tig_lit25d_exit(void)
{
    if (lit_device == NULL) {
        return;
    }
    lit_release();
    if (lit_geo_pipeline != NULL) {
        SDL_ReleaseGPUGraphicsPipeline(lit_device, lit_geo_pipeline);
        lit_geo_pipeline = NULL;
    }
    if (lit_light_pipeline != NULL) {
        SDL_ReleaseGPUGraphicsPipeline(lit_device, lit_light_pipeline);
        lit_light_pipeline = NULL;
    }
    if (lit_sampler != NULL) {
        SDL_ReleaseGPUSampler(lit_device, lit_sampler);
        lit_sampler = NULL;
    }
    if (lit_linear != NULL) {
        SDL_ReleaseGPUSampler(lit_device, lit_linear);
        lit_linear = NULL;
    }
    if (lit_hd_pipeline != NULL) {
        SDL_ReleaseGPUGraphicsPipeline(lit_device, lit_hd_pipeline);
        lit_hd_pipeline = NULL;
    }
    SDL_GPUTexture** hd_textures[] = { &lit_atlas, &lit_up_tex, &lit_hd_out };
    for (size_t i = 0; i < SDL_arraysize(hd_textures); i++) {
        if (*hd_textures[i] != NULL) {
            SDL_ReleaseGPUTexture(lit_device, *hd_textures[i]);
            *hd_textures[i] = NULL;
        }
    }
    if (lit_hd_upbuf != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_hd_upbuf);
    if (lit_hd_downbuf != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_hd_downbuf);
    lit_hd_upbuf = lit_hd_downbuf = NULL;
    lit_hd_w = lit_hd_h = 0;
    if (lit_device != lit_shared_device) {
        SDL_DestroyGPUDevice(lit_device);
    }
    lit_device = NULL;
    lit_ready = false;
}

void tig_lit25d_set_hd_atlas(const uint8_t* rgba, int w, int h, int layers)
{
    SDL_free(lit_atlas_pending);
    lit_atlas_pending = NULL;
    lit_atlas_layers = 0;
    if (rgba == NULL || w <= 0 || h <= 0 || layers <= 0) {
        return;
    }
    size_t size = (size_t)w * (size_t)h * 4 * (size_t)layers;
    lit_atlas_pending = (uint8_t*)SDL_malloc(size);
    if (lit_atlas_pending == NULL) {
        return;
    }
    SDL_memcpy(lit_atlas_pending, rgba, size);
    lit_atlas_w = w;
    lit_atlas_h = h;
    lit_atlas_layers = layers;
}

// Uploads the pending atlas (once), layer by layer.
static bool lit_hd_atlas_ready(void)
{
    if (lit_atlas != NULL) {
        return true;
    }
    if (lit_atlas_pending == NULL) {
        return false;
    }

    SDL_GPUTextureCreateInfo info;
    SDL_zero(info);
    info.type = SDL_GPU_TEXTURETYPE_2D_ARRAY;
    info.format = SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM;
    info.usage = SDL_GPU_TEXTUREUSAGE_SAMPLER;
    info.width = (Uint32)lit_atlas_w;
    info.height = (Uint32)lit_atlas_h;
    info.layer_count_or_depth = (Uint32)lit_atlas_layers;
    info.num_levels = 1;
    lit_atlas = SDL_CreateGPUTexture(lit_device, &info);
    if (lit_atlas == NULL) {
        SDL_Log("Lit25d: atlas: %s", SDL_GetError());
        return false;
    }

    size_t layer_size = (size_t)lit_atlas_w * (size_t)lit_atlas_h * 4;
    SDL_GPUTransferBuffer* tb = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD, (int)layer_size);
    if (tb == NULL) {
        return false;
    }
    for (int layer = 0; layer < lit_atlas_layers; layer++) {
        uint8_t* up = (uint8_t*)SDL_MapGPUTransferBuffer(lit_device, tb, true);
        if (up == NULL) {
            break;
        }
        SDL_memcpy(up, lit_atlas_pending + layer_size * (size_t)layer, layer_size);
        SDL_UnmapGPUTransferBuffer(lit_device, tb);

        SDL_GPUCommandBuffer* cmd = SDL_AcquireGPUCommandBuffer(lit_device);
        SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
        SDL_GPUTextureTransferInfo src;
        SDL_GPUTextureRegion region;
        SDL_zero(src);
        src.transfer_buffer = tb;
        src.pixels_per_row = (Uint32)lit_atlas_w;
        src.rows_per_layer = (Uint32)lit_atlas_h;
        SDL_zero(region);
        region.texture = lit_atlas;
        region.layer = (Uint32)layer;
        region.w = (Uint32)lit_atlas_w;
        region.h = (Uint32)lit_atlas_h;
        region.d = 1;
        SDL_UploadToGPUTexture(copy, &src, &region, false);
        SDL_EndGPUCopyPass(copy);
        SDL_GPUFence* fence = SDL_SubmitGPUCommandBufferAndAcquireFence(cmd);
        if (fence != NULL) {
            SDL_WaitForGPUFences(lit_device, true, &fence, 1);
            SDL_ReleaseGPUFence(lit_device, fence);
        }
    }
    SDL_ReleaseGPUTransferBuffer(lit_device, tb);
    SDL_free(lit_atlas_pending);
    lit_atlas_pending = NULL;
    SDL_Log("Lit25d: HD atlas %dx%d x %d tiles", lit_atlas_w, lit_atlas_h, lit_atlas_layers);
    return true;
}

typedef struct LitKeepRect {
    int x, y, width, height;
} LitKeepRect;

void tig_lit25d_hd_apply(uint32_t* frame, int pitch_px, int w, int h, int scale, const void* keep_rects, int num_keep_rects)
{
    if (!lit_ready || lit_mode == 0 || lit_atlas_layers == 0 || scale != 3
        || lit_out_tex == NULL || w != lit_w * scale || h != lit_h * scale) {
        return;
    }
    if (!lit_hd_atlas_ready()) {
        return;
    }
    // Nothing to do when no floor pixel in view has an HD tile.
    if (lit_frame.gbuf != NULL) {
        bool any = false;
        for (int y = 0; y < lit_frame.height && !any; y += 3) {
            const uint32_t* g = lit_frame.gbuf + (size_t)y * (size_t)lit_frame.gbuf_pitch;
            for (int x = 0; x < lit_frame.width; x += 3) {
                uint32_t c = g[x];
                if (((c >> 16) & 15u) == 0u && (c & 0xFFFFu) != 0u) {
                    any = true;
                    break;
                }
            }
        }
        if (!any) {
            return;
        }
    }

    if (w != lit_hd_w || h != lit_hd_h) {
        if (lit_up_tex != NULL) SDL_ReleaseGPUTexture(lit_device, lit_up_tex);
        if (lit_hd_out != NULL) SDL_ReleaseGPUTexture(lit_device, lit_hd_out);
        if (lit_hd_upbuf != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_hd_upbuf);
        if (lit_hd_downbuf != NULL) SDL_ReleaseGPUTransferBuffer(lit_device, lit_hd_downbuf);
        SDL_free(lit_hd_tmp);
        lit_up_tex = lit_texture(SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM, w, h, false);
        lit_hd_out = lit_texture(SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM, w, h, true);
        lit_hd_upbuf = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD, w * h * 4);
        lit_hd_downbuf = lit_transfer(SDL_GPU_TRANSFERBUFFERUSAGE_DOWNLOAD, w * h * 4);
        lit_hd_tmp = (uint32_t*)SDL_malloc((size_t)w * (size_t)h * 4);
        lit_hd_w = w;
        lit_hd_h = h;
    }
    if (lit_up_tex == NULL || lit_hd_out == NULL || lit_hd_upbuf == NULL || lit_hd_downbuf == NULL || lit_hd_tmp == NULL) {
        return;
    }

    SDL_GPUCommandBuffer* cmd = SDL_AcquireGPUCommandBuffer(lit_device);
    if (cmd == NULL) {
        return;
    }
    SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
    lit_upload(copy, lit_hd_upbuf, lit_up_tex, frame, pitch_px, w, h, false);
    SDL_EndGPUCopyPass(copy);

    SDL_GPUColorTargetInfo target;
    SDL_zero(target);
    target.texture = lit_hd_out;
    target.load_op = SDL_GPU_LOADOP_DONT_CARE;
    target.store_op = SDL_GPU_STOREOP_STORE;
    SDL_PushGPUFragmentUniformData(cmd, 0, &lit_uniforms, sizeof(lit_uniforms));
    SDL_GPURenderPass* rp = SDL_BeginGPURenderPass(cmd, &target, 1, NULL);
    SDL_BindGPUGraphicsPipeline(rp, lit_hd_pipeline);
    SDL_GPUTextureSamplerBinding bind[4] = {
        { lit_up_tex, lit_sampler },
        { lit_out_tex, lit_linear },
        { lit_gbuf_tex, lit_sampler },
        { lit_atlas, lit_linear },
    };
    SDL_BindGPUFragmentSamplers(rp, 0, bind, 4);
    SDL_DrawGPUPrimitives(rp, 3, 1, 0, 0);
    SDL_EndGPURenderPass(rp);

    copy = SDL_BeginGPUCopyPass(cmd);
    SDL_GPUTextureRegion region;
    SDL_GPUTextureTransferInfo dst_info;
    SDL_zero(region);
    region.texture = lit_hd_out;
    region.w = (Uint32)w;
    region.h = (Uint32)h;
    region.d = 1;
    SDL_zero(dst_info);
    dst_info.transfer_buffer = lit_hd_downbuf;
    dst_info.pixels_per_row = (Uint32)w;
    dst_info.rows_per_layer = (Uint32)h;
    SDL_DownloadFromGPUTexture(copy, &region, &dst_info);
    SDL_EndGPUCopyPass(copy);

    SDL_GPUFence* fence = SDL_SubmitGPUCommandBufferAndAcquireFence(cmd);
    if (fence == NULL) {
        return;
    }
    SDL_WaitForGPUFences(lit_device, true, &fence, 1);
    SDL_ReleaseGPUFence(lit_device, fence);

    const uint32_t* down = (const uint32_t*)SDL_MapGPUTransferBuffer(lit_device, lit_hd_downbuf, false);
    if (down == NULL) {
        return;
    }

    // Keep the interface: copy each row in spans that avoid the keep rects
    // (a per-pixel rect test here cost most of the frame).
    const LitKeepRect* keep = (const LitKeepRect*)keep_rects;
    int span_x0[16];
    int span_x1[16];
    for (int y = 0; y < h; y++) {
        uint32_t* row = frame + (size_t)y * (size_t)pitch_px;
        const uint32_t* src = down + (size_t)y * (size_t)w;
        int gy = y / scale;
        int n = 0;
        for (int r = 0; r < num_keep_rects && n < 16; r++) {
            if (gy >= keep[r].y && gy < keep[r].y + keep[r].height) {
                span_x0[n] = SDL_max(keep[r].x * scale, 0);
                span_x1[n] = SDL_min((keep[r].x + keep[r].width) * scale, w);
                n++;
            }
        }
        int x = 0;
        while (x < w) {
            int nx = x;
            for (int i = 0; i < n; i++) {
                if (span_x0[i] <= x && x < span_x1[i] && span_x1[i] > nx) nx = span_x1[i];
            }
            if (nx > x) {
                x = nx;
                continue;
            }
            int end = w;
            for (int i = 0; i < n; i++) {
                if (span_x0[i] > x && span_x0[i] < end) end = span_x0[i];
            }
            for (int i = x; i < end; i++) {
                row[i] = src[i] | 0xFF000000u;
            }
            x = end;
        }
    }
    SDL_UnmapGPUTransferBuffer(lit_device, lit_hd_downbuf);
    (void)lit_hd_tmp;
}
