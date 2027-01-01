#include "tig/hd_sprites.h"
#include "tig/parallel.h"

#include <string.h>

#include "tig/lit25d.h"
#include "tig/scalefx_gl.h"
#include "tig/window.h"

#include "lit25d_shaders.h"

#define HD_PAGE 1024
#define HD_PAGES TIG_HD_PAGES

typedef struct HdUpload {
    int page;
    int x;
    int y;
    int w;
    int h;
    uint8_t* orig;
    uint8_t* hd;
    struct HdUpload* next;
} HdUpload;

// Shelf packer, one open page for what stands still and one for characters.
typedef struct HdShelf {
    int page; // -1 = none yet
    int x;
    int y;
    int h;
} HdShelf;

static HdShelf hd_shelf[2] = { { -1, 0, 0, 0 }, { -1, 0, 0, 0 } };
static int hd_num_pages; // begun so far
static signed char hd_page_moves[HD_PAGES];
static unsigned int hd_page_begun[HD_PAGES];
static unsigned int hd_begun;
static int hd_count;
static HdUpload* hd_uploads;
static HdUpload** hd_uploads_tail = &hd_uploads;

static uint32_t* hd_ids;
static int hd_ids_w;
static int hd_ids_h;

static SDL_GPUDevice* hd_device;
static SDL_GPUGraphicsPipeline* hd_light_pipeline;
static SDL_GPUGraphicsPipeline* hd_pipeline;
static SDL_GPUSampler* hd_sampler;
static SDL_GPUTexture* hd_orig_tex;
static SDL_GPUTexture* hd_hd_tex;
static SDL_GPUTexture* hd_id_tex;
static SDL_GPUTexture* hd_below_tex; // the soft ground, also under what stands on it
static SDL_GPUTexture* hd_ratio_tex;
static SDL_GPUTexture* hd_ground_tex[2];
static SDL_GPUGraphicsPipeline* hd_ground_pipeline;
static SDL_GPUTexture* hd_glow_tex[4]; // work, close glow, work, wide glow (a quarter of the frame)
static SDL_GPUGraphicsPipeline* hd_glow_pipeline;
static int hd_pass_arg[2];
static SDL_GPUTexture* hd_out_tex;
static SDL_GPUTransferBuffer* hd_id_up;
static int hd_w;
static int hd_h;
static bool hd_failed;
static bool hd_enabled = true;

static void hd_drop_uploads(void)
{
    while (hd_uploads != NULL) {
        HdUpload* next = hd_uploads->next;
        SDL_free(hd_uploads->orig);
        SDL_free(hd_uploads->hd);
        SDL_free(hd_uploads);
        hd_uploads = next;
    }
    hd_uploads_tail = &hd_uploads;
}

void tig_hd_start_page(int page, bool moves)
{
    HdShelf* shelf = &hd_shelf[moves ? 1 : 0];
    shelf->page = page;
    shelf->x = shelf->y = shelf->h = 0;
    hd_page_moves[page] = moves ? 1 : 0;
    hd_page_begun[page] = ++hd_begun;
}

int tig_hd_page_kind(int page)
{
    return page < hd_num_pages ? hd_page_moves[page] : -1;
}

bool tig_hd_page_open(int page)
{
    return hd_shelf[0].page == page || hd_shelf[1].page == page;
}

unsigned int tig_hd_page_age(int page)
{
    return hd_page_begun[page];
}

void tig_hd_reset(void)
{
    hd_drop_uploads();
    hd_num_pages = hd_count = 0;
    hd_shelf[0].page = hd_shelf[1].page = -1;
}

bool tig_hd_has_sprites(void)
{
    return hd_count > 0;
}

bool tig_hd_wanted(void)
{
    return hd_enabled && hd_count > 0;
}

uint32_t tig_hd_add(int w, int h, const uint8_t* orig, const uint8_t* hd, bool moves)
{
    // One empty texel all around: outlines are read one game pixel past the
    // sprite's own box.
    int gw = w + 2;
    int gh = h + 2;
    HdShelf* shelf = &hd_shelf[moves ? 1 : 0];

    if (w <= 0 || h <= 0 || w > TIG_HD_MAX_SIDE || h > TIG_HD_MAX_SIDE || hd_failed) {
        return 0;
    }
    if (shelf->x + gw > HD_PAGE) {
        shelf->x = 0;
        shelf->y += shelf->h;
        shelf->h = 0;
    }
    if (shelf->page < 0 || shelf->y + gh > HD_PAGE) {
        if (hd_num_pages >= HD_PAGES) {
            return 0;
        }
        tig_hd_start_page(hd_num_pages++, moves);
    }

    HdUpload* up = (HdUpload*)SDL_calloc(1, sizeof(*up));
    if (up == NULL) {
        return 0;
    }
    up->orig = (uint8_t*)SDL_calloc((size_t)gw * (size_t)gh, 4);
    up->hd = (uint8_t*)SDL_calloc((size_t)gw * (size_t)gh * 9, 4);
    if (up->orig == NULL || up->hd == NULL) {
        SDL_free(up->orig);
        SDL_free(up->hd);
        SDL_free(up);
        return 0;
    }
    for (int y = 0; y < h; y++) {
        memcpy(up->orig + ((size_t)(y + 1) * gw + 1) * 4, orig + (size_t)y * w * 4, (size_t)w * 4);
    }
    for (int y = 0; y < h * 3; y++) {
        memcpy(up->hd + ((size_t)(y + 3) * gw * 3 + 3) * 4, hd + (size_t)y * w * 3 * 4, (size_t)w * 3 * 4);
    }
    up->page = shelf->page;
    up->x = shelf->x;
    up->y = shelf->y;
    up->w = gw;
    up->h = gh;
    *hd_uploads_tail = up;
    hd_uploads_tail = &up->next;

    shelf->x += gw;
    if (gh > shelf->h) {
        shelf->h = gh;
    }
    hd_count++;
    return (uint32_t)(up->x + 1) | ((uint32_t)(up->y + 1) << 10) | ((uint32_t)up->page << 20);
}

static float hd_world[TIG_HD_FRAME_FLOATS];

void tig_hd_set_frame(uint32_t* ids, int w, int h, const float* world)
{
    if (world != NULL) {
        memcpy(hd_world, world, sizeof(hd_world));
    }
    hd_ids = ids;
    hd_ids_w = w;
    hd_ids_h = h;
}

static SDL_GPUTexture* hd_texture(SDL_GPUTextureFormat format, int w, int h, int layers, bool target)
{
    SDL_GPUTextureCreateInfo info;

    SDL_zero(info);
    info.type = layers > 0 ? SDL_GPU_TEXTURETYPE_2D_ARRAY : SDL_GPU_TEXTURETYPE_2D;
    info.format = format;
    info.usage = SDL_GPU_TEXTUREUSAGE_SAMPLER | (target ? SDL_GPU_TEXTUREUSAGE_COLOR_TARGET : 0);
    info.width = (Uint32)w;
    info.height = (Uint32)h;
    info.layer_count_or_depth = (Uint32)(layers > 0 ? layers : 1);
    info.num_levels = 1;
    return SDL_CreateGPUTexture(hd_device, &info);
}

static SDL_GPUGraphicsPipeline* hd_make_pipeline(SDL_GPUShader* vs, SDL_GPUShader* fs, SDL_GPUTextureFormat format)
{
    SDL_GPUColorTargetDescription target;
    SDL_GPUGraphicsPipelineCreateInfo info;

    if (vs == NULL || fs == NULL) {
        return NULL;
    }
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
    return SDL_CreateGPUGraphicsPipeline(hd_device, &info);
}

static bool hd_init(SDL_GPUDevice* device)
{
    if (hd_device == device) {
        return true;
    }
    if (hd_device != NULL || hd_failed) {
        return false;
    }
    hd_device = device;

    SDL_GPUShader* vs = tig_lit25d_make_shader(device, "lit25d_vert", lit25d_vert_msl, lit25d_vert_hlsl, true, 0);
    SDL_GPUShader* light = tig_lit25d_make_shader(device, "hdsprite_light", hdsprite_light_msl, hdsprite_light_hlsl, false, 3);
    SDL_GPUShader* fs = tig_lit25d_make_shader(device, "hdsprite", hdsprite_msl, hdsprite_hlsl, false, 10);
    SDL_GPUShader* glow = tig_lit25d_make_shader(device, "hdsprite_glow", hdsprite_glow_msl, hdsprite_glow_hlsl, false, 2);
    hd_glow_pipeline = hd_make_pipeline(vs, glow, SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT);
    if (glow != NULL) SDL_ReleaseGPUShader(device, glow);
    SDL_GPUShader* ground = tig_lit25d_make_shader(device, "hdsprite_ground", hdsprite_ground_msl, hdsprite_ground_hlsl, false, 2);
    hd_ground_pipeline = hd_make_pipeline(vs, ground, SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT);
    if (ground != NULL) SDL_ReleaseGPUShader(device, ground);
    hd_light_pipeline = hd_make_pipeline(vs, light, SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT);
    hd_pipeline = hd_make_pipeline(vs, fs, SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM);
    if (vs != NULL) SDL_ReleaseGPUShader(device, vs);
    if (light != NULL) SDL_ReleaseGPUShader(device, light);
    if (fs != NULL) SDL_ReleaseGPUShader(device, fs);

    SDL_GPUSamplerCreateInfo sampler;
    SDL_zero(sampler);
    sampler.address_mode_u = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
    sampler.address_mode_v = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
    sampler.address_mode_w = SDL_GPU_SAMPLERADDRESSMODE_CLAMP_TO_EDGE;
    hd_sampler = SDL_CreateGPUSampler(device, &sampler);
    hd_orig_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM, HD_PAGE, HD_PAGE, HD_PAGES, false);
    hd_hd_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_R8G8B8A8_UNORM, HD_PAGE * 3, HD_PAGE * 3, HD_PAGES, false);

    if (hd_light_pipeline == NULL || hd_glow_pipeline == NULL || hd_ground_pipeline == NULL || hd_pipeline == NULL || hd_sampler == NULL || hd_orig_tex == NULL || hd_hd_tex == NULL) {
        SDL_Log("HD sprites: %s", SDL_GetError());
        tig_hd_exit(device);
        hd_failed = true;
        return false;
    }
    SDL_Log("HD sprites: ready (%s)", SDL_GetGPUDeviceDriver(device));
    return true;
}

void tig_hd_exit(SDL_GPUDevice* device)
{
    if (hd_device == NULL || hd_device != device) {
        return;
    }
    SDL_GPUTexture** textures[] = { &hd_orig_tex, &hd_hd_tex, &hd_id_tex, &hd_below_tex, &hd_ratio_tex, &hd_ground_tex[0], &hd_ground_tex[1], &hd_glow_tex[0], &hd_glow_tex[1], &hd_glow_tex[2], &hd_glow_tex[3], &hd_out_tex };
    for (size_t i = 0; i < SDL_arraysize(textures); i++) {
        if (*textures[i] != NULL) {
            SDL_ReleaseGPUTexture(device, *textures[i]);
            *textures[i] = NULL;
        }
    }
    if (hd_id_up != NULL) SDL_ReleaseGPUTransferBuffer(device, hd_id_up);
    if (hd_light_pipeline != NULL) SDL_ReleaseGPUGraphicsPipeline(device, hd_light_pipeline);
    if (hd_ground_pipeline != NULL) SDL_ReleaseGPUGraphicsPipeline(device, hd_ground_pipeline);
    if (hd_glow_pipeline != NULL) SDL_ReleaseGPUGraphicsPipeline(device, hd_glow_pipeline);
    if (hd_pipeline != NULL) SDL_ReleaseGPUGraphicsPipeline(device, hd_pipeline);
    if (hd_sampler != NULL) SDL_ReleaseGPUSampler(device, hd_sampler);
    hd_id_up = NULL;
    hd_light_pipeline = hd_ground_pipeline = hd_glow_pipeline = hd_pipeline = NULL;
    hd_sampler = NULL;
    hd_w = hd_h = 0;
    hd_device = NULL;
}

static bool hd_targets(int w, int h)
{
    if (w == hd_w && h == hd_h) {
        return true;
    }
    SDL_GPUTexture** textures[] = { &hd_id_tex, &hd_below_tex, &hd_ratio_tex, &hd_ground_tex[0], &hd_ground_tex[1], &hd_glow_tex[0], &hd_glow_tex[1], &hd_glow_tex[2], &hd_glow_tex[3], &hd_out_tex };
    for (size_t i = 0; i < SDL_arraysize(textures); i++) {
        if (*textures[i] != NULL) {
            SDL_ReleaseGPUTexture(hd_device, *textures[i]);
        }
    }
    if (hd_id_up != NULL) SDL_ReleaseGPUTransferBuffer(hd_device, hd_id_up);

    SDL_GPUTransferBufferCreateInfo tb;
    SDL_zero(tb);
    tb.usage = SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD;
    tb.size = (Uint32)w * (Uint32)h * 12;
    hd_id_up = SDL_CreateGPUTransferBuffer(hd_device, &tb);
    hd_id_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_R32G32_UINT, w, h, 0, false);
    hd_below_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_R32_UINT, w, h, 0, false);
    hd_ratio_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT, w, h, 0, true);
    hd_ground_tex[0] = hd_texture(SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT, w, h, 0, true);
    hd_ground_tex[1] = hd_texture(SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT, w, h, 0, true);
    for (int i = 0; i < 4; i++) {
        hd_glow_tex[i] = hd_texture(SDL_GPU_TEXTUREFORMAT_R16G16B16A16_FLOAT, (w + 3) / 4, (h + 3) / 4, 0, true);
    }
    hd_out_tex = hd_texture(SDL_GPU_TEXTUREFORMAT_B8G8R8A8_UNORM, w * 3, h * 3, 0, true);
    if (hd_id_up == NULL || hd_id_tex == NULL || hd_below_tex == NULL || hd_ratio_tex == NULL || hd_ground_tex[0] == NULL || hd_ground_tex[1] == NULL || hd_out_tex == NULL
        || hd_glow_tex[0] == NULL || hd_glow_tex[1] == NULL || hd_glow_tex[2] == NULL || hd_glow_tex[3] == NULL) {
        hd_w = hd_h = 0;
        return false;
    }
    hd_w = w;
    hd_h = h;
    return true;
}

static void hd_copy_to_texture(SDL_GPUCopyPass* copy, SDL_GPUTransferBuffer* tb, Uint32 offset, SDL_GPUTexture* tex, int layer, int x, int y, int w, int h)
{
    SDL_GPUTextureTransferInfo src;
    SDL_GPUTextureRegion dst;

    SDL_zero(src);
    src.transfer_buffer = tb;
    src.offset = offset;
    src.pixels_per_row = (Uint32)w;
    src.rows_per_layer = (Uint32)h;
    SDL_zero(dst);
    dst.texture = tex;
    dst.layer = (Uint32)layer;
    dst.x = (Uint32)x;
    dst.y = (Uint32)y;
    dst.w = (Uint32)w;
    dst.h = (Uint32)h;
    dst.d = 1;
    SDL_UploadToGPUTexture(copy, &src, &dst, false);
}

// Sends the newly stored sprites to the atlas.
// At most this much in one transfer buffer (one sprite may be larger): a 32-bit
// program may not have a bigger piece of its address space left.
#define HD_UPLOAD_BATCH (4u * 1024 * 1024)

// Sends the first of the waiting sprites. False if there was no memory for it:
// they stay in the list for the next frame. The game takes them for loaded, so
// dropping them would leave their places in the atlas empty for good.
static bool hd_flush_batch(SDL_GPUCopyPass* copy)
{
    size_t size = 0;
    HdUpload* end = hd_uploads;
    while (end != NULL) {
        size_t n = (size_t)end->w * (size_t)end->h * 40;
        if (size != 0 && size + n > HD_UPLOAD_BATCH) {
            break;
        }
        size += n;
        end = end->next;
    }

    SDL_GPUTransferBufferCreateInfo info;
    SDL_zero(info);
    info.usage = SDL_GPU_TRANSFERBUFFERUSAGE_UPLOAD;
    info.size = (Uint32)size;
    SDL_GPUTransferBuffer* tb = SDL_CreateGPUTransferBuffer(hd_device, &info);
    uint8_t* map = tb != NULL ? (uint8_t*)SDL_MapGPUTransferBuffer(hd_device, tb, false) : NULL;
    if (map == NULL) {
        if (tb != NULL) {
            SDL_ReleaseGPUTransferBuffer(hd_device, tb);
        }
        return false;
    }

    size_t at = 0;
    for (HdUpload* u = hd_uploads; u != end; u = u->next) {
        size_t n = (size_t)u->w * (size_t)u->h * 4;
        memcpy(map + at, u->orig, n);
        memcpy(map + at + n, u->hd, n * 9);
        at += n * 10;
    }
    SDL_UnmapGPUTransferBuffer(hd_device, tb);

    at = 0;
    while (hd_uploads != end) {
        HdUpload* u = hd_uploads;
        size_t n = (size_t)u->w * (size_t)u->h * 4;
        hd_copy_to_texture(copy, tb, (Uint32)at, hd_orig_tex, u->page, u->x, u->y, u->w, u->h);
        hd_copy_to_texture(copy, tb, (Uint32)(at + n), hd_hd_tex, u->page, u->x * 3, u->y * 3, u->w * 3, u->h * 3);
        at += n * 10;
        hd_uploads = u->next;
        SDL_free(u->orig);
        SDL_free(u->hd);
        SDL_free(u);
    }
    if (hd_uploads == NULL) {
        hd_uploads_tail = &hd_uploads;
    }
    SDL_ReleaseGPUTransferBuffer(hd_device, tb);
    return true;
}

static void hd_flush_uploads(SDL_GPUCopyPass* copy)
{
    static bool failed;

    while (hd_uploads != NULL) {
        if (!hd_flush_batch(copy)) {
            if (!failed) {
                failed = true;
                SDL_Log("HD sprites: no memory for an upload, trying again: %s", SDL_GetError());
            }
            return;
        }
        failed = false;
    }
}

static void hd_pass(SDL_GPUCommandBuffer* cmd, SDL_GPUGraphicsPipeline* pipeline, SDL_GPUTexture* target_tex, int target_w, int target_h, SDL_GPUTexture** textures, int num)
{
    SDL_GPUColorTargetInfo target;
    SDL_GPUTextureSamplerBinding bind[10];
    struct {
        int32_t size[4];
        float world[TIG_HD_FRAME_FLOATS];
    } uniforms = { { hd_w, hd_h, hd_pass_arg[0], hd_pass_arg[1] }, { 0 } };
    memcpy(uniforms.world, hd_world, sizeof(hd_world));

    SDL_zero(target);
    target.texture = target_tex;
    tig_gpu_prepare_target(&target);
    SDL_PushGPUFragmentUniformData(cmd, 0, &uniforms, sizeof(uniforms));
    SDL_GPURenderPass* rp = SDL_BeginGPURenderPass(cmd, &target, 1, NULL);
    SDL_BindGPUGraphicsPipeline(rp, pipeline);
    for (int i = 0; i < num; i++) {
        bind[i].texture = textures[i];
        bind[i].sampler = hd_sampler;
    }
    SDL_BindGPUFragmentSamplers(rp, 0, bind, (Uint32)num);
    tig_gpu_draw(rp, target_w, target_h);
    SDL_EndGPURenderPass(rp);
}

bool tig_hd_toggle(void)
{
    hd_enabled = !hd_enabled;
    return hd_enabled;
}

typedef struct HdIdJob {
    uint8_t* dst;
    const uint8_t* src;
    size_t size;
} HdIdJob;

static void hd_copy_ids_part(int part, void* data)
{
    HdIdJob* job = (HdIdJob*)data;
    size_t from = job->size / TIG_PARALLEL_PARTS * (size_t)part;
    size_t to = part + 1 < TIG_PARALLEL_PARTS ? job->size / TIG_PARALLEL_PARTS * (size_t)(part + 1) : job->size;
    memcpy(job->dst + from, job->src + from, to - from);
}

SDL_GPUTexture* tig_hd_render(SDL_GPUDevice* device, SDL_GPUCommandBuffer* cmd, SDL_GPUTexture* up, SDL_GPUTexture* lit, int w, int h)
{
    TigRect rects[64];

    if (!hd_enabled || hd_ids == NULL || hd_ids_w != w || hd_ids_h != h || hd_count == 0) {
        return up;
    }
    if (!hd_init(device) || !hd_targets(w, h)) {
        return up;
    }

    // Interface windows over the world are not part of it.
    int num_rects = tig_window_overlay_rects(w, h, rects, 64);
    for (int r = 0; r < num_rects; r++) {
        int x0 = SDL_max(rects[r].x, 0);
        int x1 = SDL_min(rects[r].x + rects[r].width, w);
        int y1 = SDL_min(rects[r].y + rects[r].height, h);
        for (int y = SDL_max(rects[r].y, 0); y < y1 && x0 < x1; y++) {
            memset(hd_ids + ((size_t)y * w + x0) * 2, 0, (size_t)(x1 - x0) * 8);
        }
    }

    void* map = SDL_MapGPUTransferBuffer(device, hd_id_up, true);
    if (map == NULL) {
        return up;
    }
    HdIdJob job = { (uint8_t*)map, (const uint8_t*)hd_ids, (size_t)w * (size_t)h * 12 };
    tig_parallel(TIG_PARALLEL_PARTS, hd_copy_ids_part, &job);
    SDL_UnmapGPUTransferBuffer(device, hd_id_up);

    SDL_GPUCopyPass* copy = SDL_BeginGPUCopyPass(cmd);
    hd_flush_uploads(copy);
    hd_copy_to_texture(copy, hd_id_up, 0, hd_id_tex, 0, 0, 0, w, h);
    hd_copy_to_texture(copy, hd_id_up, (Uint32)w * (Uint32)h * 8, hd_below_tex, 0, 0, 0, w, h);
    SDL_EndGPUCopyPass(copy);

    SDL_GPUTexture* light_in[] = { lit, hd_id_tex, hd_orig_tex };
    hd_pass(cmd, hd_light_pipeline, hd_ratio_tex, w, h, light_in, 3);
    SDL_GPUTexture* ground_in[] = { hd_below_tex, hd_orig_tex };
    for (int i = 0; i < 2; i++) {
        hd_world[3] = (float)i;
        hd_pass(cmd, hd_ground_pipeline, hd_ground_tex[i], w, h, ground_in, 2);
    }
    SDL_GPUTexture* in[] = { up, hd_id_tex, hd_ratio_tex, hd_hd_tex, hd_ground_tex[0], hd_ground_tex[1], lit, hd_below_tex, hd_glow_tex[1], hd_glow_tex[3] };
    // Flames, then blurred twice: close to them and wide.
    static const int glow_pass[5][4] = { // from, to, pass, radius
        { -1, 0, 0, 0 },
        { 0, 2, 1, 6 },
        { 2, 1, 2, 6 },
        { 1, 2, 1, 27 },
        { 2, 3, 2, 27 },
    };
    for (int i = 0; i < 5; i++) {
        SDL_GPUTexture* glow_in[] = { glow_pass[i][0] < 0 ? lit : hd_glow_tex[glow_pass[i][0]], hd_id_tex };
        hd_pass_arg[0] = glow_pass[i][2];
        hd_pass_arg[1] = glow_pass[i][3];
        hd_pass(cmd, hd_glow_pipeline, hd_glow_tex[glow_pass[i][1]], (w + 3) / 4, (h + 3) / 4, glow_in, 2);
    }
    hd_pass_arg[0] = hd_pass_arg[1] = 0;
    hd_pass(cmd, hd_pipeline, hd_out_tex, w * 3, h * 3, in, 10);
    return hd_out_tex;
}
