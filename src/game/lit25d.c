#include "game/lit25d.h"

#include <tig/hd_sprites.h>
#include <tig/lit25d.h>
#include <tig/parallel.h>

#include "game/gamelib.h"
#include "game/highres_config.h"
#include "game/light.h"
#include "game/location.h"
#include "game/map.h"
#include "game/object.h"
#include "game/roof.h"
#include "game/sector.h"
#include "game/sector_block_list.h"
#include "game/tile.h"
#include "game/timeevent.h"
#include "game/weather.h"

#include <math.h>

#define STB_IMAGE_IMPLEMENTATION
#define STB_IMAGE_STATIC
#include <SDL3/SDL_intrin.h> // stb_image.h (SDL's copy) needs it on x86
#define STBI_ONLY_JPEG
#define STBI_NO_STDIO
#define STBI_NO_HDR
#define STBI_NO_LINEAR
#define STBI_MALLOC(size) SDL_malloc(size)
#define STBI_REALLOC(p, size) SDL_realloc(p, size)
#define STBI_FREE(p) SDL_free(p)
#include "../../first_party/tig/src/stb_image.h"

// SDL_SSE2_INTRINSICS only says that the header is there: a 32-bit GCC build
// has it too, but refuses the intrinsics unless SSE2 is on for the whole file.
#if defined(_M_X64) || defined(__SSE2__) || (defined(_M_IX86_FP) && _M_IX86_FP >= 2)
#define LIT25D_SSE2 1
#include <emmintrin.h>
#endif

static tig_window_handle_t lit25d_window = TIG_WINDOW_HANDLE_INVALID;
static TigVideoBuffer* lit25d_gbuf;
// Scratch for faded roofs (see lit25d_blit_faded_roof).
static TigVideoBuffer* lit25d_roofmask;
static TigRect lit25d_window_rect;
static int lit25d_origin_y;
static TigPalette lit25d_palette;

// The G-buffer reaches this far past every screen edge, so shadows can be
// cast by things that are just out of view.
#define LIT25D_MARGIN 256
#define LIT25D_LAMP_H 55.0f
static bool lit25d_margin_dirty;
// How far the view has scrolled since the margin was last drawn: only the
// sides where something came in are drawn again.
static int lit25d_margin_dx;
static int lit25d_margin_dy;
// Things that move in the margin are redrawn this often while scrolling, and
// once more when it is over.
#define LIT25D_MARGIN_MS 150
static bool lit25d_margin_stale;
static Uint64 lit25d_margin_full_at;

// HD sprites: which texel of which one every pixel shows (tig/hd_sprites.h),
// laid out like the G-buffer. Only there when the game has a sprite pack.
static TigVideoBuffer* lit25d_hdid;
// The same for soft ground only, and nothing drawn later covers it.
static TigVideoBuffer* lit25d_hdground;
static bool lit25d_hd_open(void);
static void lit25d_hd_check_full(void);
static bool lit25d_in_margin_pass;

static bool lit25d_provide(TigLit25dFrame* frame);
static void lit25d_char_seen(const TigArtBlitInfo* blit_info);
static void lit25d_char_normals(const TigArtBlitInfo* blit_info, const TigRect* dst_rect, uint32_t code);

// Glowing overlays seen recently: each is drawn piecewise (one piece per
// dirty rect), so pieces of the same effect are merged into one box.
#define LIT25D_MAX_EMITTERS 24
#define LIT25D_EMITTER_TTL 220
typedef struct LitEmitter {
    tig_art_id_t art_id;
    TigRect box; // window coords
    Uint64 seen;
} LitEmitter;
static LitEmitter lit25d_emitters[LIT25D_MAX_EMITTERS];
static int lit25d_tile_x;
static int lit25d_tile_y;
static void lit25d_add_emitters(TigLit25dFrame* frame, int num_static);
static void lit25d_add_candles(TigLit25dFrame* frame, SectorListNode* sectors, const bool* fixed, int num_static);
static void lit25d_add_smoke(TigLit25dFrame* frame, SectorListNode* sectors);

static void lit25d_destroy_buffer(void)
{
    if (lit25d_gbuf != NULL) {
        tig_video_buffer_destroy(lit25d_gbuf);
        lit25d_gbuf = NULL;
    }
    if (lit25d_hdid != NULL) {
        tig_video_buffer_destroy(lit25d_hdid);
        lit25d_hdid = NULL;
    }
    if (lit25d_hdground != NULL) {
        tig_video_buffer_destroy(lit25d_hdground);
        lit25d_hdground = NULL;
    }
    if (lit25d_roofmask != NULL) {
        tig_video_buffer_destroy(lit25d_roofmask);
        lit25d_roofmask = NULL;
    }
}

static bool lit25d_create_buffer(tig_window_handle_t iso_window_handle)
{
    TigWindowData window_data;
    TigVideoBufferCreateInfo vb_create_info;

    lit25d_destroy_buffer();

    lit25d_window = iso_window_handle;
    if (tig_window_data(iso_window_handle, &window_data) != TIG_OK) {
        return false;
    }
    lit25d_window_rect = window_data.rect;

    vb_create_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_create_info.width = window_data.rect.width + 2 * LIT25D_MARGIN;
    vb_create_info.height = window_data.rect.height + 2 * LIT25D_MARGIN;
    vb_create_info.background_color = 0;
    vb_create_info.color_key = 0;
    if (tig_video_buffer_create(&vb_create_info, &lit25d_gbuf) != TIG_OK) {
        lit25d_gbuf = NULL;
        return false;
    }
    tig_video_buffer_fill(lit25d_gbuf, NULL, 0);
    if (tig_video_buffer_create(&vb_create_info, &lit25d_roofmask) != TIG_OK) {
        lit25d_roofmask = NULL;
    } else {
        tig_video_buffer_fill(lit25d_roofmask, NULL, 0);
    }
    if (lit25d_hd_open()) {
        if (tig_video_buffer_create(&vb_create_info, &lit25d_hdid) != TIG_OK) {
            lit25d_hdid = NULL;
        } else {
            tig_video_buffer_fill(lit25d_hdid, NULL, 0);
        }
        if (tig_video_buffer_create(&vb_create_info, &lit25d_hdground) != TIG_OK) {
            lit25d_hdground = NULL;
        } else {
            tig_video_buffer_fill(lit25d_hdground, NULL, 0);
        }
    }
    lit25d_origin_y = 0;
    lit25d_margin_dirty = true;
    return true;
}

bool lit25d_init(tig_window_handle_t iso_window_handle)
{
    const char* env;

    if (!lit25d_create_buffer(iso_window_handle)) {
        return true; // Not fatal: the experiment just stays off.
    }

    tig_lit25d_set_provider(lit25d_provide);

    // HighRes/config.ini "Lighting" (the video options), unless overridden by
    // ARCANUM_LIT25D (2 = G-buffer view).
    env = SDL_getenv("ARCANUM_LIT25D");
    if (env != NULL) {
        tig_lit25d_set_mode(SDL_atoi(env) % 3);
    } else {
        tig_lit25d_set_mode(highres_config_get()->lighting ? 1 : 0);
    }

    return true;
}

void lit25d_exit(void)
{
    tig_lit25d_set_provider(NULL);
    tig_lit25d_exit();
    lit25d_destroy_buffer();
    lit25d_window = TIG_WINDOW_HANDLE_INVALID;
}

void lit25d_resize(tig_window_handle_t iso_window_handle)
{
    lit25d_create_buffer(iso_window_handle);
}

bool lit25d_active(void)
{
    return lit25d_gbuf != NULL && tig_lit25d_mode() != 0;
}

bool lit25d_enabled(void)
{
    return tig_lit25d_mode() != 0;
}

void lit25d_set_enabled(bool enabled)
{
    if (enabled == lit25d_enabled()) {
        return;
    }
    lit25d_cycle_mode();
}

void lit25d_cycle_mode(void)
{
    static const char* names[] = { "off", "on", "G-buffer view" };
    // Shift+F9 toggles off/on (and remembers it, like the video option); the
    // G-buffer view stays reachable only through ARCANUM_LIT25D=2.
    int mode = tig_lit25d_mode() != 0 ? 0 : 1;

    tig_lit25d_set_mode(mode);
    highres_config_save_int("Lighting", mode);
    tig_debug_printf("Lit25d: %s\n", names[mode]);
    lit25d_margin_dirty = true;

    // The game's own coarse light grid is switched off while the pass runs,
    // so everything has to be redrawn (and the G-buffer refilled).
    TigRect rect = { 0, 0, lit25d_window_rect.width, lit25d_window_rect.height };
    gamelib_invalidate_rect(&rect);
}

void lit25d_clear(const TigRect* rect)
{
    if (lit25d_gbuf != NULL) {
        TigRect tmp = *rect;
        // A full-window redraw also means the off-screen margin is stale.
        if (tmp.x <= 0 && tmp.y <= 0
            && tmp.x + tmp.width >= lit25d_window_rect.width
            && tmp.y + tmp.height >= lit25d_window_rect.height) {
            lit25d_margin_dirty = true;
        }
        tmp.x += LIT25D_MARGIN;
        tmp.y += LIT25D_MARGIN;
        tig_video_buffer_fill(lit25d_gbuf, &tmp, 0);
        if (lit25d_hdid != NULL) {
            tig_video_buffer_fill(lit25d_hdid, &tmp, 0);
        }
        if (lit25d_hdground != NULL) {
            tig_video_buffer_fill(lit25d_hdground, &tmp, 0);
        }
    }
}

// Moves the pixels of `area` by dx, dy inside it.
static void lit25d_shift(TigVideoBuffer* buffer, const TigRect* area, int dx, int dy)
{
    TigVideoBufferData data;
    int w = area->width - SDL_abs(dx);
    int h = area->height - SDL_abs(dy);

    if (w <= 0 || h <= 0 || tig_video_buffer_lock(buffer) != TIG_OK) {
        return;
    }
    if (tig_video_buffer_data(buffer, &data) == TIG_OK && data.pixels != NULL) {
        uint8_t* base = (uint8_t*)data.pixels + (ptrdiff_t)area->y * data.pitch + (ptrdiff_t)area->x * 4;
        for (int i = 0; i < h; i++) {
            // Rows that are still to be read must not be overwritten.
            int y = dy > 0 ? h - 1 - i : i;
            const uint32_t* src = (const uint32_t*)(base + (ptrdiff_t)(y + SDL_max(-dy, 0)) * data.pitch) + SDL_max(-dx, 0);
            uint32_t* dst = (uint32_t*)(base + (ptrdiff_t)(y + SDL_max(dy, 0)) * data.pitch) + SDL_max(dx, 0);
            int x = 0;
#ifdef LIT25D_SSE2
            // memmove is several times slower when it copies a few bytes back.
            if (dy == 0 && dx < 0) {
                for (; x + 4 <= w; x += 4) {
                    _mm_storeu_si128((__m128i*)(dst + x), _mm_loadu_si128((const __m128i*)(src + x)));
                }
            }
#endif
            memmove(dst + x, src + x, (size_t)(w - x) * 4);
        }
    }
    tig_video_buffer_unlock(buffer);
}

typedef struct LitShiftJob {
    TigVideoBuffer* buffers[3];
    TigRect areas[3];
    int dx;
    int dy;
} LitShiftJob;

static void lit25d_shift_part(int part, void* data)
{
    LitShiftJob* job = (LitShiftJob*)data;
    if (job->buffers[part] != NULL) {
        lit25d_shift(job->buffers[part], &job->areas[part], job->dx, job->dy);
    }
}

// Mirrors tig_window_scroll for the G-buffer.
void lit25d_scroll(int dx, int dy)
{
    TigRect all = { 0, 0, lit25d_window_rect.width + 2 * LIT25D_MARGIN, lit25d_window_rect.height + 2 * LIT25D_MARGIN };
    TigRect window = { LIT25D_MARGIN, LIT25D_MARGIN, lit25d_window_rect.width, lit25d_window_rect.height };

    if (lit25d_gbuf == NULL) {
        return;
    }

    // The margin of the last two stays empty: they are read on the screen only.
    LitShiftJob job = { { lit25d_gbuf, lit25d_hdid, lit25d_hdground }, { all, window, window }, dx, dy };
    tig_parallel(3, lit25d_shift_part, &job);

    // Stored anchors are relative to this origin, so moved pixels stay right.
    lit25d_origin_y += dy;

    if ((lit25d_margin_dx > 0 && dx < 0) || (lit25d_margin_dx < 0 && dx > 0)
        || (lit25d_margin_dy > 0 && dy < 0) || (lit25d_margin_dy < 0 && dy > 0)) {
        // There and back before it was drawn.
        lit25d_margin_dirty = true;
    }
    lit25d_margin_dx += dx;
    lit25d_margin_dy += dy;
    if (SDL_abs(lit25d_margin_dx) >= LIT25D_MARGIN || SDL_abs(lit25d_margin_dy) >= LIT25D_MARGIN) {
        lit25d_margin_dirty = true;
    }
}

// Draws the same sprite into the G-buffer as one flat code: every opaque
// pixel gets the object's anchor (its foot on screen) and class.
void lit25d_blit(const TigArtBlitInfo* blit_info, int anchor_y, int cls)
{
    TigArtBlitInfo info;
    TigRect src_rect;
    TigRect dst_rect;
    uint32_t code;

    if (!lit25d_active()) {
        return;
    }

    // Additive glows and subtractive blob shadows are not solid. Neither are
    // see-through sprites (walls in front of the player are drawn as a
    // checkerboard): writing them would light the two halves of the checker
    // differently and the wall would look speckled.
    if ((blit_info->flags & (TIG_ART_BLT_BLEND_ADD | TIG_ART_BLT_BLEND_SUB | TIG_ART_BLT_BLEND_ALPHA_ANY)) != 0) {
        return;
    }

    lit25d_hd_mark(blit_info);

    // Anchors are stored in G-buffer coordinates, like the pixels themselves
    // (the buffer starts LIT25D_MARGIN above and left of the window).
    code = ((uint32_t)(anchor_y + LIT25D_MARGIN - lit25d_origin_y) & 0xFFFFu) | ((uint32_t)(cls & 511) << TIG_LIT25D_CLASS_SHIFT);
    for (int i = 0; i < 256; i++) {
        lit25d_palette.colors[i] = code;
    }

    info = *blit_info;
    src_rect = *blit_info->src_rect;
    dst_rect = *blit_info->dst_rect;
    dst_rect.x += LIT25D_MARGIN;
    dst_rect.y += LIT25D_MARGIN;
    info.flags = (blit_info->flags & (TIG_ART_BLT_FLIP_X | TIG_ART_BLT_FLIP_Y)) | TIG_ART_BLT_PALETTE_OVERRIDE;
    info.palette = &lit25d_palette;
    info.src_rect = &src_rect;
    info.dst_rect = &dst_rect;
    info.dst_video_buffer = lit25d_gbuf;
    info.scratch_video_buffer = NULL;
    tig_art_blit(&info);

    if ((cls & 15) == TIG_LIT25D_CLASS_CRITTER) {
        lit25d_char_seen(blit_info);
        lit25d_char_normals(blit_info, &dst_rect, code);
    }
}

// A roof faded or removed because the player is inside still makes the house a
// solid block for sunlight: what shows through it gets the top bit set
// (characters keep their normals there). Drawn last, over everything.
void lit25d_blit_faded_roof(const TigArtBlitInfo* blit_info)
{
    TigArtBlitInfo info;
    TigRect src_rect;
    TigRect dst_rect;
    TigVideoBufferData gb;
    TigVideoBufferData mb;

    if (!lit25d_active() || lit25d_roofmask == NULL) {
        return;
    }

    for (int i = 0; i < 256; i++) {
        lit25d_palette.colors[i] = 1;
    }

    info = *blit_info;
    src_rect = *blit_info->src_rect;
    dst_rect = *blit_info->dst_rect;
    dst_rect.x += LIT25D_MARGIN;
    dst_rect.y += LIT25D_MARGIN;
    info.flags = (blit_info->flags & (TIG_ART_BLT_FLIP_X | TIG_ART_BLT_FLIP_Y)) | TIG_ART_BLT_PALETTE_OVERRIDE;
    info.palette = &lit25d_palette;
    info.src_rect = &src_rect;
    info.dst_rect = &dst_rect;
    info.dst_video_buffer = lit25d_roofmask;
    info.scratch_video_buffer = NULL;
    tig_art_blit(&info);

    if (tig_video_buffer_lock(lit25d_gbuf) != TIG_OK) {
        return;
    }
    if (tig_video_buffer_lock(lit25d_roofmask) != TIG_OK) {
        tig_video_buffer_unlock(lit25d_gbuf);
        return;
    }
    if (tig_video_buffer_data(lit25d_gbuf, &gb) == TIG_OK && gb.pixels != NULL
        && tig_video_buffer_data(lit25d_roofmask, &mb) == TIG_OK && mb.pixels != NULL) {
        int x0 = SDL_max(dst_rect.x, 0);
        int y0 = SDL_max(dst_rect.y, 0);
        int x1 = SDL_min(dst_rect.x + dst_rect.width, gb.width);
        int y1 = SDL_min(dst_rect.y + dst_rect.height, gb.height);
        for (int y = y0; y < y1; y++) {
            uint32_t* g = (uint32_t*)((uint8_t*)gb.pixels + (size_t)y * (size_t)gb.pitch);
            uint32_t* m = (uint32_t*)((uint8_t*)mb.pixels + (size_t)y * (size_t)mb.pitch);
            for (int x = x0; x < x1; x++) {
                if (m[x] != 0) {
                    if (g[x] != 0 && ((g[x] >> 16) & 15u) != TIG_LIT25D_CLASS_CRITTER) {
                        g[x] |= 0x80000000u;
                    }
                    m[x] = 0;
                }
            }
        }
    }
    tig_video_buffer_unlock(lit25d_roofmask);
    tig_video_buffer_unlock(lit25d_gbuf);
}

static float lit25d_brightness(tig_color_t color)
{
    int r = tig_color_get_red(color);
    int g = tig_color_get_green(color);
    int b = tig_color_get_blue(color);
    return (float)(r * 30 + g * 59 + b * 11) / (255.0f * 100.0f);
}

static bool lit25d_provide(TigLit25dFrame* frame)
{
    TigVideoBufferData vb_data;
    TigWindowData window_data;
    TigRect screen_rect;
    LocRect loc_rect;
    SectorListNode* sectors;
    SectorListNode* node;
    Sector* sector;

    if (lit25d_gbuf == NULL || lit25d_window == TIG_WINDOW_HANDLE_INVALID) {
        return false;
    }

    if (tig_window_data(lit25d_window, &window_data) != TIG_OK) {
        return false;
    }

    // Pixels are only exposed while locked; system-memory surfaces keep the
    // same pointer after the unlock, so the pass can read it this frame.
    if (tig_video_buffer_lock(lit25d_gbuf) != TIG_OK) {
        return false;
    }
    int rc = tig_video_buffer_data(lit25d_gbuf, &vb_data);
    tig_video_buffer_unlock(lit25d_gbuf);
    if (rc != TIG_OK || vb_data.pixels == NULL) {
        return false;
    }

    frame->gbuf = (const uint32_t*)vb_data.pixels;
    frame->gbuf_pitch = vb_data.pitch / 4;
    if (lit25d_hdid != NULL && tig_video_buffer_lock(lit25d_hdid) == TIG_OK) {
        TigVideoBufferData id_data;
        if (tig_video_buffer_data(lit25d_hdid, &id_data) == TIG_OK && id_data.pitch == vb_data.pitch) {
            frame->hdid = (const uint32_t*)id_data.pixels;
        }
        tig_video_buffer_unlock(lit25d_hdid);
    }
    if (lit25d_hdground != NULL && tig_video_buffer_lock(lit25d_hdground) == TIG_OK) {
        TigVideoBufferData ground_data;
        if (tig_video_buffer_data(lit25d_hdground, &ground_data) == TIG_OK && ground_data.pitch == vb_data.pitch) {
            frame->hdground = (const uint32_t*)ground_data.pixels;
        }
        tig_video_buffer_unlock(lit25d_hdground);
    }
    lit25d_hd_check_full();
    frame->x = window_data.rect.x - LIT25D_MARGIN;
    frame->y = window_data.rect.y - LIT25D_MARGIN;
    frame->width = vb_data.width;
    frame->height = vb_data.height;
    frame->origin_y = lit25d_origin_y;
    frame->tile_x = lit25d_tile_x + LIT25D_MARGIN;
    frame->tile_y = lit25d_tile_y + LIT25D_MARGIN;

    frame->ambient = lit25d_brightness(light_get_outdoor_color());
    frame->tint = (float)(tig_color_get_blue(light_get_outdoor_color()) + 1) / (float)(tig_color_get_red(light_get_outdoor_color()) + 1);
    // Sun shadows fade in from dusk to full day.
    frame->sun = (frame->ambient - 0.45f) / 0.4f;
    if (frame->sun < 0.0f) frame->sun = 0.0f;
    if (frame->sun > 1.0f) frame->sun = 1.0f;

    // The sun follows the game clock: it rises on the left, crosses behind
    // the scene (so shadows fall towards the camera, where they can be seen)
    // and sets on the right; low sun = long shadows.
    {
        float t = (float)datetime_current_hour() + (float)datetime_current_minute() / 60.0f;
        float phase = (t - 6.0f) / 14.0f; // 6:00 .. 20:00
        if (phase < 0.0f) phase = 0.0f;
        if (phase > 1.0f) phase = 1.0f;
        float az = (-1.0f + 2.0f * phase) * 1.75f; // about +-100 degrees
        float el = 0.18f + 0.85f * sinf(phase * 3.14159265f); // radians above horizon
        frame->sun_dir[0] = cosf(el) * sinf(az);
        frame->sun_dir[1] = -cosf(el) * cosf(az);
        frame->sun_dir[2] = sinf(el);
        // Long enough for a ~150 px tall building at this elevation.
        float reach = 150.0f / tanf(el);
        frame->sun_reach = reach < 160.0f ? 160.0f : (reach > 520.0f ? 520.0f : reach);
        // Fade out towards sunrise and sunset.
        float edge = phase < 0.08f ? phase / 0.08f : (phase > 0.92f ? (1.0f - phase) / 0.08f : 1.0f);
        frame->sun *= edge;

        // Colour of the hour, outdoors only: golden near sunrise and
        // sunset, cool moonlight at night, neutral at midday.
        float night = 1.0f - (frame->ambient - 0.35f) / 0.45f;
        night = night < 0.0f ? 0.0f : (night > 1.0f ? 1.0f : night);
        float golden = 1.0f - (phase < 0.5f ? phase : 1.0f - phase) / 0.2f;
        golden = golden < 0.0f ? 0.0f : (golden > 1.0f ? 1.0f : golden);
        golden *= 1.0f - night;
        frame->night = night;
        frame->grade[0] = (1.0f + 0.10f * golden) * (1.0f - 0.16f * night);
        frame->grade[1] = (1.0f - 0.01f * golden) * (1.0f - 0.08f * night);
        frame->grade[2] = (1.0f - 0.15f * golden) * (1.0f + 0.08f * night);
        frame->wet = weather_wetness();
        frame->fog = weather_fog();
        frame->mist = weather_mist();
        weather_world_offset(-(float)LIT25D_MARGIN, -(float)LIT25D_MARGIN, &frame->world_x, &frame->world_y);
    }

    // Diagnostics every ~3 seconds with ARCANUM_LIT25D_LOG=1: clock, sun, how
    // much of the G-buffer is filled (on screen and in the off-screen margin).
    {
        static Uint64 last_log;
        static int log_enabled = -1;
        if (log_enabled < 0) {
            log_enabled = SDL_getenv("ARCANUM_LIT25D_LOG") != NULL;
        }
        Uint64 now = SDL_GetTicks();
        if (log_enabled && now - last_log > 3000) {
            int filled = 0;
            int filled_margin = 0;
            for (int y = 0; y < vb_data.height; y += 4) {
                const uint32_t* row = frame->gbuf + (size_t)y * frame->gbuf_pitch;
                for (int x = 0; x < vb_data.width; x += 4) {
                    if ((row[x] & 0xFFFFFFu) != 0) {
                        bool inside = x >= LIT25D_MARGIN && y >= LIT25D_MARGIN
                            && x < vb_data.width - LIT25D_MARGIN && y < vb_data.height - LIT25D_MARGIN;
                        if (inside) {
                            filled++;
                        } else {
                            filled_margin++;
                        }
                    }
                }
            }
            tig_debug_printf("Lit25d: mist %.2f %02d:%02d ambient %.2f sun %.2f dir %.2f %.2f %.2f reach %.0f gbuf %d/%d\n",
                frame->mist, datetime_current_hour(), datetime_current_minute(),
                frame->ambient, frame->sun,
                frame->sun_dir[0], frame->sun_dir[1], frame->sun_dir[2], frame->sun_reach,
                filled, filled_margin);
            last_log = now;
        }
    }

    frame->num_lights = 0;
    bool fixed[TIG_LIT25D_MAX_LIGHTS] = { false };

    screen_rect.x = -LIT25D_MARGIN - 200;
    screen_rect.y = -LIT25D_MARGIN - 200;
    screen_rect.width = frame->width + 400;
    screen_rect.height = frame->height + 400;
    if (!location_screen_rect_to_loc_rect(&screen_rect, &loc_rect)) {
        return true;
    }

    sectors = sector_list_create(&loc_rect);
    for (node = sectors; node != NULL; node = node->next) {
        if (!sector_lock(node->sec, &sector)) {
            continue;
        }

        for (SectorBlockListNode* light_node = sector->lights.head; light_node != NULL; light_node = light_node->next) {
            Light* light = (Light*)light_node->data;
            TigArtFrameData art_frame_data;
            int64_t x;
            int64_t y;

            if ((light->flags & (LF_OFF | LF_DARK)) != 0) {
                continue;
            }
            if (frame->num_lights >= TIG_LIT25D_MAX_LIGHTS) {
                break;
            }
            if (tig_art_frame_data(light->art_id, &art_frame_data) != TIG_OK) {
                continue;
            }

            location_xy(light->loc, &x, &y);
            x += light->offset_x + 40;
            y += light->offset_y + 20;
            if (x < -LIT25D_MARGIN - 300 || y < -LIT25D_MARGIN - 300
                || x > frame->width + 300 || y > frame->height + 300) {
                continue;
            }

            TigLit25dLight* l = &(frame->lights[frame->num_lights++]);
            // The light's hot spot: at the flame for some lamps, at the
            // base for others (candlesticks). z < 0 asks the pass to find the
            // flame in the frame and place the light from that.
            l->x = (float)(x + LIT25D_MARGIN);
            l->y = (float)(y + LIT25D_MARGIN);
            l->z = -1.0f;
            // The light art is the game's own falloff blob; its width is the
            // reach on screen.
            l->radius = (float)art_frame_data.width * 0.6f;
            if (l->radius < 60.0f) l->radius = 60.0f;

            int r = light->r;
            int g = light->g;
            int b = light->b;
            if (r == 0 && g == 0 && b == 0) {
                r = 255;
                g = 210;
                b = 150;
            }
            l->r = (float)r / 255.0f;
            l->g = (float)g / 255.0f;
            l->b = (float)b / 255.0f;
            // Warm lights are flames (torches, candles, gas): they breathe.
            l->flicker = r > b + 40 ? 0.09f : 0.02f;
            l->indoor = tig_art_tile_id_type_get(tile_art_id_at(light->loc)) == 0;
            fixed[frame->num_lights - 1] = true;
            // A light someone carries (a miner's helmet lamp, a lantern) is
            // no open fire: it breathes a little but gives no smoke (the
            // shader takes flicker > 0.05 for a fire).
            if (light->obj != OBJ_HANDLE_NULL
                && (obj_type_is_critter(obj_field_int32_get(light->obj, OBJ_F_TYPE))
                    || obj_type_is_item(obj_field_int32_get(light->obj, OBJ_F_TYPE)))) {
                fixed[frame->num_lights - 1] = false;
                if (l->flicker > 0.04f) {
                    l->flicker = 0.04f;
                }
            }

            // Near-white lamps read as LEDs; nudge them towards gaslight.
            {
                float mx = l->r > l->g ? (l->r > l->b ? l->r : l->b) : (l->g > l->b ? l->g : l->b);
                float mn = l->r < l->g ? (l->r < l->b ? l->r : l->b) : (l->g < l->b ? l->g : l->b);
                float sat = mx > 0.0f ? (mx - mn) / mx : 0.0f;
                float warm = sat < 0.25f ? (0.25f - sat) / 0.25f : 0.0f;
                l->g *= 1.0f - 0.12f * warm;
                l->b *= 1.0f - 0.38f * warm;
            }
        }

        sector_unlock(node->sec);
    }
    lit25d_add_candles(frame, sectors, fixed, frame->num_lights);
    lit25d_add_smoke(frame, sectors);
    sector_list_destroy(sectors);

    lit25d_add_emitters(frame, frame->num_lights);

    return true;
}

bool lit25d_margin_pass(void)
{
    return lit25d_in_margin_pass;
}

// Scrolling is over, but the margin still shows things where they were.
bool lit25d_margin_due(void)
{
    return lit25d_margin_stale && lit25d_active() && SDL_GetTicks() - lit25d_margin_full_at > LIT25D_MARGIN_MS;
}

// Draws the objects and roofs around the screen into the G-buffer only.
void lit25d_draw_margin(GameDrawInfo* draw_info)
{
    TigRectListNode* head = NULL;
    TigRectListNode* tail = NULL;
    TigRectListNode** saved_rects;
    int w = lit25d_window_rect.width;
    int h = lit25d_window_rect.height;
    int m = LIT25D_MARGIN;
    int dx = lit25d_margin_dx;
    int dy = lit25d_margin_dy;
    TigRect strips[4];
    int num_strips = 0;

    if (!lit25d_active()) {
        return;
    }

    if (lit25d_margin_dirty || lit25d_margin_due()
        || ((dx != 0 || dy != 0) && SDL_GetTicks() - lit25d_margin_full_at > LIT25D_MARGIN_MS)) {
        strips[num_strips++] = (TigRect) { -m, -m, w + 2 * m, m };
        strips[num_strips++] = (TigRect) { -m, h, w + 2 * m, m };
        strips[num_strips++] = (TigRect) { -m, 0, m, h };
        strips[num_strips++] = (TigRect) { w, 0, m, h };
        lit25d_margin_full_at = SDL_GetTicks();
        // This one may be in the middle of a scroll.
        lit25d_margin_stale = dx != 0 || dy != 0;
    } else {
        // The whole side that comes in, not just the new strip: a tall wall is
        // drawn once its foot is near enough, and by then its top is well
        // inside.
        if (dx != 0) {
            strips[num_strips++] = (TigRect) { dx > 0 ? -m : w, -m, m, h + 2 * m };
        }
        if (dy != 0) {
            // Without the corner that is in the other one.
            strips[num_strips++] = (TigRect) { dx > 0 ? 0 : -m, dy > 0 ? -m : h, dx != 0 ? w + m : w + 2 * m, m };
        }
        if (num_strips == 0) {
            return;
        }
        lit25d_margin_stale = true;
    }
    lit25d_margin_dirty = false;
    lit25d_margin_dx = 0;
    lit25d_margin_dy = 0;

    for (int i = 0; i < num_strips; i++) {
        TigRect tmp = strips[i];
        tmp.x += m;
        tmp.y += m;
        tig_video_buffer_fill(lit25d_gbuf, &tmp, 0);

        TigRectListNode* node = tig_rect_node_create();
        node->rect = strips[i];
        node->next = NULL;
        if (tail != NULL) {
            tail->next = node;
        } else {
            head = node;
        }
        tail = node;
    }

    saved_rects = draw_info->rects;
    draw_info->rects = &head;
    lit25d_in_margin_pass = true;
    object_draw(draw_info);
    roof_draw(draw_info);
    lit25d_in_margin_pass = false;
    draw_info->rects = saved_rects;

    while (head != NULL) {
        TigRectListNode* next = head->next;
        tig_rect_node_destroy(head);
        head = next;
    }
}

void lit25d_emit(const TigArtBlitInfo* blit_info)
{
    Uint64 now;
    tig_art_id_t art_id;
    const TigRect* r;
    int slot = -1;
    int oldest = 0;

    if (!lit25d_active() || lit25d_in_margin_pass) {
        return;
    }

    now = SDL_GetTicks();
    art_id = tig_art_id_frame_set(blit_info->art_id, 0);
    r = blit_info->dst_rect;

    for (int i = 0; i < LIT25D_MAX_EMITTERS; i++) {
        LitEmitter* e = &lit25d_emitters[i];
        if (e->seen != 0 && e->art_id == art_id
            && r->x < e->box.x + e->box.width + 48 && e->box.x < r->x + r->width + 48
            && r->y < e->box.y + e->box.height + 48 && e->box.y < r->y + r->height + 48) {
            slot = i;
            break;
        }
        if (lit25d_emitters[i].seen < lit25d_emitters[oldest].seen) {
            oldest = i;
        }
    }

    if (slot < 0) {
        slot = oldest;
        lit25d_emitters[slot].art_id = art_id;
        lit25d_emitters[slot].box = *r;
    } else {
        LitEmitter* e = &lit25d_emitters[slot];
        // A new animation frame starts a new box; pieces of the same frame
        // grow it.
        if (now - e->seen > 40) {
            e->box = *r;
        } else {
            int x0 = r->x < e->box.x ? r->x : e->box.x;
            int y0 = r->y < e->box.y ? r->y : e->box.y;
            int x1 = r->x + r->width > e->box.x + e->box.width ? r->x + r->width : e->box.x + e->box.width;
            int y1 = r->y + r->height > e->box.y + e->box.height ? r->y + r->height : e->box.y + e->box.height;
            e->box.x = x0;
            e->box.y = y0;
            e->box.width = x1 - x0;
            e->box.height = y1 - y0;
        }
    }
    lit25d_emitters[slot].seen = now;
}

// Candlesticks (art/scenery/candlestand1-4) are drawn without a flame, though
// a light burns next to them. Where such a light is on, the pass draws a flame
// on every wick. Wicks are relative to the sprite's hot spot.
#define LIT25D_MAX_STANDS 64
#define LIT25D_CANDLE_FIRST_NUM 2
#define LIT25D_CANDLE_REACH 45.0f
typedef struct LitCandleStand {
    int64_t loc;
    int offset_x;
    int offset_y;
    float scale;
    int kind;
} LitCandleStand;

static const struct {
    int count;
    float wicks[3][2];
} lit25d_candle_kinds[4] = {
    { 3, { { 17.0f, -78.0f }, { 2.5f, -75.0f }, { -13.0f, -61.0f } } },
    { 3, { { -15.5f, -76.0f }, { 0.0f, -73.0f }, { 17.0f, -61.0f } } },
    { 3, { { 1.5f, -73.0f }, { 23.0f, -70.0f }, { -20.5f, -66.0f } } },
    { 1, { { 0.5f, -62.0f } } },
};

// Is the candle under this wick on top in the G-buffer? A wall right in front
// of a candlestick often has the same base line as one behind it, so comparing
// bases does not tell whether the candle is hidden; its own pixels do.
static bool lit25d_candle_seen(const TigLit25dFrame* frame, int wx, int wy, int base_y)
{
    for (int y = wy + 1; y <= wy + 4; y++) {
        for (int x = wx - 1; x <= wx + 1; x++) {
            if (x < 0 || y < 0 || x >= frame->width || y >= frame->height) {
                continue;
            }
            uint32_t code = frame->gbuf[(size_t)y * (size_t)frame->gbuf_pitch + (size_t)x];
            int anchor = (int16_t)(uint16_t)((code & 0xFFFFu) + (uint32_t)frame->origin_y);
            if (((code >> 16) & 15u) == TIG_LIT25D_CLASS_OBJECT && anchor >= base_y - 1 && anchor <= base_y + 1) {
                return true;
            }
        }
    }
    return false;
}

static void lit25d_add_candles(TigLit25dFrame* frame, SectorListNode* sectors, const bool* fixed, int num_static)
{
    static LitCandleStand stands[LIT25D_MAX_STANDS];
    static int num_stands;
    static Uint64 scanned;
    static int scanned_map = -1;
    static int64_t scanned_x;
    static int64_t scanned_y;
    Uint64 now = SDL_GetTicks();
    int64_t x;
    int64_t y;

    // Walking all objects every frame is wasteful: scan a few times a second,
    // and at once when the view jumps.
    location_xy(0, &x, &y);
    if (scanned_map != map_current_map() || now - scanned > 250
        || x - scanned_x > 200 || scanned_x - x > 200
        || y - scanned_y > 200 || scanned_y - y > 200) {
        scanned_map = map_current_map();
        scanned = now;
        scanned_x = x;
        scanned_y = y;
        num_stands = 0;
        for (SectorListNode* node = sectors; node != NULL; node = node->next) {
            Sector* sector;
            if (!sector_lock(node->sec, &sector)) {
                continue;
            }
            for (int tile = 0; tile < 4096; tile++) {
                for (ObjectNode* on = sector->objects.heads[tile]; on != NULL; on = on->next) {
                    if (num_stands >= LIT25D_MAX_STANDS
                        || obj_field_int32_get(on->obj, OBJ_F_TYPE) != OBJ_TYPE_SCENERY
                        || (obj_field_int32_get(on->obj, OBJ_F_FLAGS) & (OF_DESTROYED | OF_OFF | OF_DONTDRAW | OF_SHRUNK)) != 0) {
                        continue;
                    }
                    tig_art_id_t art_id = obj_field_int32_get(on->obj, OBJ_F_CURRENT_AID);
                    if (tig_art_type(art_id) != TIG_ART_TYPE_SCENERY
                        || tig_art_scenery_id_type_get(art_id) != TIG_ART_SCENERY_TYPE_METAL_MEDIUM) {
                        continue;
                    }
                    int kind = (int)tig_art_num_get(art_id) - LIT25D_CANDLE_FIRST_NUM;
                    if (kind < 0 || kind >= 4) {
                        continue;
                    }
                    int64_t loc = obj_field_int64_get(on->obj, OBJ_F_LOCATION);
                    location_xy(loc, &x, &y);
                    if (x < -LIT25D_MARGIN || y < -LIT25D_MARGIN || x > frame->width || y > frame->height) {
                        continue;
                    }
                    LitCandleStand* s = &stands[num_stands++];
                    s->loc = loc;
                    s->offset_x = obj_field_int32_get(on->obj, OBJ_F_OFFSET_X);
                    s->offset_y = obj_field_int32_get(on->obj, OBJ_F_OFFSET_Y);
                    s->scale = (float)obj_field_int32_get(on->obj, OBJ_F_BLIT_SCALE) / 100.0f;
                    s->kind = kind;
                }
            }
            sector_unlock(node->sec);
        }
    }

    for (int i = 0; i < num_stands; i++) {
        const LitCandleStand* s = &stands[i];
        location_xy(s->loc, &x, &y);
        float bx = (float)(x + s->offset_x + 40 + LIT25D_MARGIN);
        float by = (float)(y + s->offset_y + 20 + LIT25D_MARGIN);

        // Lit when a fixed light stands with it, at its foot or at its flame
        // (a lamp someone carries past does not light it).
        float nearest = 1e9f;
        for (int k = 0; k < num_static; k++) {
            float dx = frame->lights[k].x - bx;
            float dy = frame->lights[k].y - by;
            float d_foot = dx * dx + dy * dy * 4.0f;
            float d_flame = dx * dx + (dy + 70.0f) * (dy + 70.0f);
            float d = d_foot < d_flame ? d_foot : d_flame;
            if (fixed[k] && d < nearest) {
                nearest = d;
            }
        }
        {
            static Uint64 logged;
            if (SDL_getenv("ARCANUM_LIT25D_LOG") != NULL && (now - logged > 3000 || now == logged)) {
                logged = now;
                tig_debug_printf("Lit25d: candlestick %d at %.0f,%.0f, nearest light %.0f px\n", s->kind + 1, bx - LIT25D_MARGIN, by - LIT25D_MARGIN, sqrtf(nearest));
            }
        }
        if (nearest > LIT25D_CANDLE_REACH * LIT25D_CANDLE_REACH) {
            continue;
        }

        for (int k = 0; k < lit25d_candle_kinds[s->kind].count && frame->num_candles < TIG_LIT25D_MAX_CANDLES; k++) {
            float wx = bx + lit25d_candle_kinds[s->kind].wicks[k][0] * s->scale;
            float wy = by + lit25d_candle_kinds[s->kind].wicks[k][1] * s->scale;
            if (!lit25d_candle_seen(frame, (int)wx, (int)wy, (int)by)) {
                continue;
            }
            TigLit25dCandle* c = &frame->candles[frame->num_candles++];
            c->x = wx;
            c->y = wy;
            c->ground_y = by;
            c->seed = (float)(((uint64_t)s->loc * 7u + (uint64_t)(s->loc >> 32) * 13u + (uint64_t)k * 37u) % 101u) / 101.0f;
        }
    }
}

// Brick roofs with chimneys at their corners (art/roof/roofname.mes) stand on
// factories and warehouses; BR3 is the flat one next to them.
#define LIT25D_ROOF_BR2 2
#define LIT25D_ROOF_BR3 4

// Chimneys in and just below the view smoke, and the more brick roofs stand
// around, the hazier the air: that picks out the factory quarters of Tarant
// without listing them.
static void lit25d_add_smoke(TigLit25dFrame* frame, SectorListNode* sectors)
{
    // Mouths of the chimneys in the art, by roof piece (the front corner's is
    // too close to the street to smoke).
    static const struct {
        int piece;
        int x;
        int y;
    } mouths[] = {
        { TIG_ART_ROOF_PIECE_NORTH_EAST_OUTSIDE, 139, 12 },
        { TIG_ART_ROOF_PIECE_NORTH_WEST_OUTSIDE, 25, 11 },
        { TIG_ART_ROOF_PIECE_SOUTH_EAST_OUTSIDE, 25, 11 },
    };
    static float smog;
    static Uint64 last;
    static int last_map = -1;
    float brick = 0.0f;

    frame->num_stacks = 0;
    frame->smog = 0.0f;
    if (map_current_map() != map_by_type(MAP_TYPE_START_MAP)) {
        last_map = -1;
        return;
    }

    for (SectorListNode* node = sectors; node != NULL; node = node->next) {
        Sector* sector;
        if (!sector_lock(node->sec, &sector)) {
            continue;
        }
        int64_t base = sector_loc_from_id(node->sec);
        for (int k = 0; !sector->roofs.empty && k < SECTOR_ROOF_LIST_SIZE; k++) {
            tig_art_id_t aid = sector->roofs.art_ids[k];
            if (aid == TIG_ART_ID_INVALID) {
                continue;
            }
            int num = (int)tig_art_num_get(aid);
            if (num != LIT25D_ROOF_BR2 && num != LIT25D_ROOF_BR3) {
                continue;
            }

            int64_t x;
            int64_t y;
            int64_t loc = LOCATION_MAKE(LOCATION_GET_X(base) + (k & 15) * 4 + 2, LOCATION_GET_Y(base) + (k >> 4) * 4 + 2);
            location_xy(loc, &x, &y);
            float dx = (float)(x + LIT25D_MARGIN) - frame->width * 0.5f;
            float dy = ((float)(y + LIT25D_MARGIN) - frame->height * 0.5f) * 2.0f;
            brick += expf(-(dx * dx + dy * dy) / (1300.0f * 1300.0f));

            // A roof lifted off the house the player is in, or hidden as
            // they walk behind it, takes its chimneys along.
            if (num != LIT25D_ROOF_BR2 || tig_art_roof_id_fill_get(aid) || tig_art_roof_id_fade_get(aid)) {
                continue;
            }
            for (int m = 0; m < (int)SDL_arraysize(mouths); m++) {
                TigArtFrameData fd;
                if (tig_art_roof_id_piece_get(aid) != mouths[m].piece || tig_art_frame_data(aid, &fd) != TIG_OK) {
                    continue;
                }
                uint32_t h = (uint32_t)LOCATION_GET_X(loc) * 0x9E3779B1u ^ (uint32_t)LOCATION_GET_Y(loc) * 0x85EBCA6Bu;
                h ^= h >> 15;
                h *= 0x2C1B3C6Du;
                h ^= h >> 13;
                // One chimney of a house always smokes, the others sometimes.
                if (m > 0 && h % 5 > 1) {
                    continue;
                }
                float sx = (float)(x - 120 - fd.hot_x + (mouths[m].piece >= 9 ? fd.width - mouths[m].x : mouths[m].x) + LIT25D_MARGIN);
                float sy = (float)(y - 200 - fd.hot_y + mouths[m].y + LIT25D_MARGIN);
                if (sx < -260.0f || sx > frame->width + 260.0f || sy < 0.0f || sy > frame->height + 340.0f
                    || frame->num_stacks >= TIG_LIT25D_MAX_STACKS) {
                    continue;
                }
                TigLit25dStack* s = &frame->stacks[frame->num_stacks++];
                s->x = sx;
                s->y = sy;
                s->seed = (float)(h % 997u) / 997.0f;
                s->strength = m == 0 ? 1.0f : 0.7f;
            }
        }
        sector_unlock(node->sec);
    }

    float target = (brick - 8.0f) / 38.0f;
    target = target < 0.0f ? 0.0f : (target > 1.0f ? 1.0f : target);
    // Rain washes the soot down.
    target *= weather_enabled() ? 1.0f - 0.35f * frame->wet : 0.0f;

    // Thickens and clears over some seconds while walking; at once after a
    // load or a jump.
    Uint64 now = SDL_GetTicks();
    float step = (float)(now - last) / 6000.0f;
    if (last_map != map_current_map() || now - last > 2000) {
        smog = target;
    } else if (smog < target) {
        smog = smog + step < target ? smog + step : target;
    } else {
        smog = smog - step > target ? smog - step : target;
    }
    last = now;
    last_map = map_current_map();
    frame->smog = smog;

    static Uint64 logged;
    if (SDL_getenv("ARCANUM_LIT25D_LOG") != NULL && now - logged > 3000) {
        logged = now;
        tig_debug_printf("Lit25d: brick %.1f smog %.2f chimneys %d\n", brick, smog, frame->num_stacks);
    }
}

// Turns live emitters into lights (called from the provider).
static void lit25d_add_emitters(TigLit25dFrame* frame, int num_static)
{
    Uint64 now = SDL_GetTicks();

    for (int i = 0; i < LIT25D_MAX_EMITTERS && frame->num_lights < TIG_LIT25D_MAX_LIGHTS; i++) {
        LitEmitter* e = &lit25d_emitters[i];
        TigArtFrameData fd;
        unsigned int color;
        int r = 255;
        int g = 150;
        int b = 70;

        if (e->seen == 0 || now - e->seen > LIT25D_EMITTER_TTL || e->box.width < 4 || e->box.height < 4) {
            continue;
        }

        float cx = (float)(e->box.x + e->box.width / 2 + LIT25D_MARGIN);
        float h = (float)e->box.height;
        float z = h * 0.4f;
        z = z < 10.0f ? 10.0f : (z > 80.0f ? 80.0f : z);
        float gy = (float)(e->box.y + LIT25D_MARGIN) + h * 0.5f + z;

        // Glows already attached to a lamp are covered by its light.
        bool near_lamp = false;
        for (int k = 0; k < num_static; k++) {
            float dx = frame->lights[k].x - cx;
            float dy = frame->lights[k].y - gy;
            if (dx * dx + dy * dy < 50.0f * 50.0f) {
                near_lamp = true;
                break;
            }
        }
        if (near_lamp) {
            continue;
        }

        // Colour of the effect: its centre pixel, unless that is too dark.
        if (tig_art_frame_data(e->art_id, &fd) == TIG_OK
            && sub_502E50(e->art_id, fd.width / 2, fd.height / 2, &color) == TIG_OK) {
            int cr = tig_color_get_red(color);
            int cg = tig_color_get_green(color);
            int cb = tig_color_get_blue(color);
            int mx = cr > cg ? (cr > cb ? cr : cb) : (cg > cb ? cg : cb);
            if (mx > 60) {
                r = cr * 255 / mx;
                g = cg * 255 / mx;
                b = cb * 255 / mx;
            }
        }

        TigLit25dLight* l = &frame->lights[frame->num_lights++];
        float size = (float)(e->box.width > e->box.height ? e->box.width : e->box.height);
        l->x = cx;
        l->y = gy;
        l->z = z;
        l->radius = size * 1.3f;
        l->radius = l->radius < 70.0f ? 70.0f : (l->radius > 260.0f ? 260.0f : l->radius);
        l->r = (float)r / 255.0f * 0.9f;
        l->g = (float)g / 255.0f * 0.9f;
        l->b = (float)b / 255.0f * 0.9f;
        l->flicker = 0.12f;
        int64_t loc;
        l->indoor = location_at((int64_t)cx - LIT25D_MARGIN, (int64_t)gy - LIT25D_MARGIN, &loc)
            && tig_art_tile_id_type_get(tile_art_id_at(loc)) == 0;
    }
}

// Text bubbles, floating text and dialog choices are drawn into the iso
// window on top of the world. Pixels they change are marked in the G-buffer
// (class 15) so the lighting pass leaves them alone.
static uint32_t* lit25d_ui_snapshot;
static size_t lit25d_ui_snapshot_size;

static bool lit25d_iso_pixels(TigVideoBuffer** vb, TigVideoBufferData* data)
{
    if (tig_window_vbid_get(lit25d_window, vb) != TIG_OK) {
        return false;
    }
    if (tig_video_buffer_lock(*vb) != TIG_OK) {
        return false;
    }
    if (tig_video_buffer_data(*vb, data) != TIG_OK || data->pixels == NULL || data->bpp != 32) {
        tig_video_buffer_unlock(*vb);
        return false;
    }
    return true;
}

static bool lit25d_clip(const TigRect* r, int w, int h, int* x0, int* y0, int* x1, int* y1)
{
    *x0 = r->x < 0 ? 0 : r->x;
    *y0 = r->y < 0 ? 0 : r->y;
    *x1 = r->x + r->width > w ? w : r->x + r->width;
    *y1 = r->y + r->height > h ? h : r->y + r->height;
    return *x0 < *x1 && *y0 < *y1;
}

void lit25d_ui_begin(GameDrawInfo* draw_info)
{
    TigVideoBuffer* vb;
    TigVideoBufferData data;

    if (!lit25d_active() || !lit25d_iso_pixels(&vb, &data)) {
        return;
    }

    size_t need = (size_t)data.width * (size_t)data.height;
    if (lit25d_ui_snapshot_size < need) {
        SDL_free(lit25d_ui_snapshot);
        lit25d_ui_snapshot = (uint32_t*)SDL_malloc(need * sizeof(uint32_t));
        lit25d_ui_snapshot_size = lit25d_ui_snapshot != NULL ? need : 0;
    }

    if (lit25d_ui_snapshot != NULL) {
        int pitch = data.pitch / 4;
        for (TigRectListNode* node = *draw_info->rects; node != NULL; node = node->next) {
            int x0, y0, x1, y1;
            if (!lit25d_clip(&node->rect, data.width, data.height, &x0, &y0, &x1, &y1)) {
                continue;
            }
            for (int y = y0; y < y1; y++) {
                SDL_memcpy(lit25d_ui_snapshot + (size_t)y * data.width + x0,
                    (const uint32_t*)data.pixels + (size_t)y * pitch + x0,
                    (size_t)(x1 - x0) * 4);
            }
        }
    }
    tig_video_buffer_unlock(vb);
}

void lit25d_ui_end(GameDrawInfo* draw_info)
{
    TigVideoBuffer* vb;
    TigVideoBufferData data;
    TigVideoBufferData gdata;

    if (!lit25d_active() || lit25d_ui_snapshot == NULL || !lit25d_iso_pixels(&vb, &data)) {
        return;
    }
    if (tig_video_buffer_lock(lit25d_gbuf) != TIG_OK) {
        tig_video_buffer_unlock(vb);
        return;
    }
    if (tig_video_buffer_data(lit25d_gbuf, &gdata) == TIG_OK && gdata.pixels != NULL
        && (size_t)data.width * (size_t)data.height <= lit25d_ui_snapshot_size) {
        int pitch = data.pitch / 4;
        int gpitch = gdata.pitch / 4;
        uint32_t ui_code = (uint32_t)15 << TIG_LIT25D_CLASS_SHIFT;
        for (TigRectListNode* node = *draw_info->rects; node != NULL; node = node->next) {
            int x0, y0, x1, y1;
            if (!lit25d_clip(&node->rect, data.width, data.height, &x0, &y0, &x1, &y1)) {
                continue;
            }
            for (int y = y0; y < y1; y++) {
                const uint32_t* now = (const uint32_t*)data.pixels + (size_t)y * pitch;
                const uint32_t* was = lit25d_ui_snapshot + (size_t)y * data.width;
                uint32_t* g = (uint32_t*)gdata.pixels + (size_t)(y + LIT25D_MARGIN) * gpitch + LIT25D_MARGIN;
                for (int x = x0; x < x1; x++) {
                    if (now[x] != was[x]) {
                        g[x] = ui_code;
                    }
                }
            }
        }
    }
    tig_video_buffer_unlock(lit25d_gbuf);
    tig_video_buffer_unlock(vb);
}

// Tile dump for the HD-tile experiment: if the game folder has a directory
// called lit25d_tiles, every floor tile drawn is saved there once, in its
// original colours (no light tint), as <art id>.bmp. Magenta = transparent.
void lit25d_tile_seen(tig_art_id_t art_id)
{
    static int enabled = -1;
    static tig_art_id_t seen[8192];
    TigArtFrameData fd;
    TigVideoBufferCreateInfo vb_info;
    TigVideoBuffer* vb;

    if (enabled < 0) {
        SDL_PathInfo info;
        enabled = SDL_GetPathInfo("lit25d_tiles", &info) && info.type == SDL_PATHTYPE_DIRECTORY;
        if (enabled) {
            tig_debug_printf("Lit25d: dumping floor tiles to lit25d_tiles/\n");
        }
    }
    if (!enabled || art_id == 0 || art_id == TIG_ART_ID_INVALID) {
        return;
    }

    unsigned int h = (art_id * 2654435761u) & 8191u;
    for (int i = 0; i < 8192; i++) {
        unsigned int k = (h + (unsigned int)i) & 8191u;
        if (seen[k] == art_id) {
            return;
        }
        if (seen[k] == 0) {
            seen[k] = art_id;
            break;
        }
    }

    if (tig_art_frame_data(art_id, &fd) != TIG_OK || fd.width <= 0 || fd.height <= 0) {
        return;
    }

    vb_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_info.width = fd.width;
    vb_info.height = fd.height;
    vb_info.background_color = tig_color_make(255, 0, 255);
    vb_info.color_key = 0;
    if (tig_video_buffer_create(&vb_info, &vb) != TIG_OK) {
        return;
    }
    tig_video_buffer_fill(vb, NULL, tig_color_make(255, 0, 255));

    TigRect rect = { 0, 0, fd.width, fd.height };
    TigArtBlitInfo blit;
    SDL_zero(blit);
    blit.flags = TIG_ART_BLT_PALETTE_ORIGINAL;
    blit.art_id = art_id;
    blit.src_rect = &rect;
    blit.dst_rect = &rect;
    blit.dst_video_buffer = vb;
    if (tig_art_blit(&blit) == TIG_OK) {
        TigVideoBufferSaveToBmpInfo save;
        SDL_zero(save);
        save.video_buffer = vb;
        save.rect = &rect;
        SDL_snprintf(save.path, sizeof(save.path), "lit25d_tiles/%08X.bmp", (unsigned int)art_id);
        tig_video_buffer_save_to_bmp(&save);
    }
    tig_video_buffer_destroy(vb);
}

// Floor capture for the HD-tile experiment (Shift+F10): the next full redraw
// also draws every floor tile, untinted and unclipped, into a window-sized
// buffer, saved as lit25d_ground/ground_NNN.bmp with ground_NNN.txt listing
// "art_id x y" for each tile. The upscaler cuts HD tiles back out of it.
static bool lit25d_capture_pending;
static bool lit25d_capturing;
static TigVideoBuffer* lit25d_capture_vb;
static SDL_IOStream* lit25d_capture_list;
static char lit25d_capture_name[64];

void lit25d_capture_request(void)
{
    lit25d_capture_pending = true;
    TigRect rect = { 0, 0, lit25d_window_rect.width, lit25d_window_rect.height };
    gamelib_invalidate_rect(&rect);
}

void lit25d_capture_begin(void)
{
    TigVideoBufferCreateInfo vb_info;

    if (!lit25d_capture_pending) {
        return;
    }
    lit25d_capture_pending = false;
    SDL_CreateDirectory("lit25d_ground");

    for (int n = 0; n < 1000; n++) {
        char path[96];
        SDL_PathInfo info;
        SDL_snprintf(lit25d_capture_name, sizeof(lit25d_capture_name), "lit25d_ground/ground_%03d", n);
        SDL_snprintf(path, sizeof(path), "%s.bmp", lit25d_capture_name);
        if (!SDL_GetPathInfo(path, &info)) {
            break;
        }
    }

    vb_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_info.width = lit25d_window_rect.width;
    vb_info.height = lit25d_window_rect.height;
    vb_info.background_color = tig_color_make(255, 0, 255);
    vb_info.color_key = 0;
    if (tig_video_buffer_create(&vb_info, &lit25d_capture_vb) != TIG_OK) {
        return;
    }
    tig_video_buffer_fill(lit25d_capture_vb, NULL, tig_color_make(255, 0, 255));

    char list_path[96];
    SDL_snprintf(list_path, sizeof(list_path), "%s.txt", lit25d_capture_name);
    lit25d_capture_list = SDL_IOFromFile(list_path, "w");
    lit25d_capturing = true;
}

void lit25d_tile_placed(tig_art_id_t art_id, const TigRect* rect)
{
    // Any tile's position fixes the floor lattice for the HD pass.
    lit25d_tile_x = rect->x;
    lit25d_tile_y = rect->y;

    if (!lit25d_capturing || lit25d_capture_vb == NULL) {
        return;
    }

    TigRect dst = *rect;
    TigRect src = { 0, 0, rect->width, rect->height };
    TigArtBlitInfo blit;
    SDL_zero(blit);
    blit.flags = TIG_ART_BLT_PALETTE_ORIGINAL;
    blit.art_id = art_id;
    blit.src_rect = &src;
    blit.dst_rect = &dst;
    blit.dst_video_buffer = lit25d_capture_vb;
    tig_art_blit(&blit);

    if (lit25d_capture_list != NULL) {
        SDL_IOprintf(lit25d_capture_list, "%08X %d %d\n", (unsigned int)art_id, rect->x, rect->y);
    }
}

void lit25d_capture_end(void)
{
    if (!lit25d_capturing) {
        return;
    }
    lit25d_capturing = false;

    if (lit25d_capture_vb != NULL) {
        TigVideoBufferSaveToBmpInfo save;
        SDL_zero(save);
        save.video_buffer = lit25d_capture_vb;
        SDL_snprintf(save.path, sizeof(save.path), "%s.bmp", lit25d_capture_name);
        tig_video_buffer_save_to_bmp(&save);
        tig_video_buffer_destroy(lit25d_capture_vb);
        lit25d_capture_vb = NULL;
        tig_debug_printf("Lit25d: floor saved to %s.bmp\n", lit25d_capture_name);
    }
    if (lit25d_capture_list != NULL) {
        SDL_CloseIO(lit25d_capture_list);
        lit25d_capture_list = NULL;
    }
}

// HD floor tiles (lit25d_hd/atlas.bin, made by the upscaler): sorted art ids
// and their images. A tile's slot + 1 goes into its floor pixels' G-buffer
// code, the HD pass on the upscaled frame draws the HD image there.
static uint32_t* lit25d_hd_ids;
static int lit25d_hd_count;

static void lit25d_hd_load(void)
{
    static bool tried;
    SDL_IOStream* io;
    uint32_t head[4];

    if (tried) {
        return;
    }
    tried = true;

    io = SDL_IOFromFile("lit25d_hd/atlas.bin", "rb");
    if (io == NULL) {
        return;
    }
    if (SDL_ReadIO(io, head, sizeof(head)) == sizeof(head) && head[0] == 0x4135324Cu /* L25A */
        && head[3] > 0 && head[3] < 65535) {
        int w = (int)head[1];
        int h = (int)head[2];
        int n = (int)head[3];
        size_t pixels = (size_t)w * (size_t)h * 4 * (size_t)n;
        uint32_t* ids = (uint32_t*)SDL_malloc(sizeof(uint32_t) * (size_t)n);
        uint8_t* rgba = (uint8_t*)SDL_malloc(pixels);
        if (ids != NULL && rgba != NULL
            && SDL_ReadIO(io, ids, sizeof(uint32_t) * (size_t)n) == sizeof(uint32_t) * (size_t)n
            && SDL_ReadIO(io, rgba, pixels) == pixels) {
            tig_lit25d_set_hd_atlas(rgba, w, h, n);
            lit25d_hd_ids = ids;
            lit25d_hd_count = n;
            ids = NULL;
            tig_debug_printf("Lit25d: %d HD floor tiles\n", n);
        }
        SDL_free(ids);
        SDL_free(rgba);
    }
    SDL_CloseIO(io);
}

int lit25d_hd_slot(tig_art_id_t art_id)
{
    lit25d_hd_load();
    int lo = 0;
    int hi = lit25d_hd_count - 1;
    while (lo <= hi) {
        int mid = (lo + hi) / 2;
        if (lit25d_hd_ids[mid] == (uint32_t)art_id) {
            return mid;
        }
        if (lit25d_hd_ids[mid] < (uint32_t)art_id) {
            lo = mid + 1;
        } else {
            hi = mid - 1;
        }
    }
    return -1;
}

// Floor tile into the G-buffer: class 0 (ground), the indoor flag and the HD
// slot (+1) in the low 16 bits.
void lit25d_blit_floor(const TigArtBlitInfo* blit_info, bool indoor, int slot, int water)
{
    TigArtBlitInfo info;
    TigRect src_rect;
    TigRect dst_rect;
    uint32_t code;

    if (!lit25d_active()) {
        return;
    }

    code = (uint32_t)(slot + 1) & 0xFFFFu;
    if (indoor) {
        code |= (uint32_t)TIG_LIT25D_INDOOR << TIG_LIT25D_CLASS_SHIFT;
    }
    // Water: the whole tile, or an edge tile that is partly water (the shader
    // then tells its water pixels by their look).
    if ((water & 3) == 3) {
        code |= TIG_LIT25D_WATER_ALL;
    } else if ((water & 3) != 0) {
        code |= TIG_LIT25D_WATER_EDGE;
    }
    if ((water & 4) != 0) {
        code |= TIG_LIT25D_NATURAL;
    }
    if ((water & 8) != 0) {
        code |= TIG_LIT25D_SOFT;
    }
    if ((water & 16) != 0) {
        code |= TIG_LIT25D_PAINTED;
    }
    if (code == 0) {
        return;
    }
    for (int i = 0; i < 256; i++) {
        lit25d_palette.colors[i] = code;
    }

    info = *blit_info;
    src_rect = *blit_info->src_rect;
    dst_rect = *blit_info->dst_rect;
    dst_rect.x += LIT25D_MARGIN;
    dst_rect.y += LIT25D_MARGIN;
    info.flags = (blit_info->flags & (TIG_ART_BLT_FLIP_X | TIG_ART_BLT_FLIP_Y)) | TIG_ART_BLT_PALETTE_OVERRIDE;
    info.palette = &lit25d_palette;
    info.src_rect = &src_rect;
    info.dst_rect = &dst_rect;
    info.dst_video_buffer = lit25d_gbuf;
    info.scratch_video_buffer = NULL;
    tig_art_blit(&info);
}

// Character normals (offline Marigold, see ~/Games/lit25d-ai). Frames are
// keyed by art id without palette plus the horizontal flip, and stored as
// they appear on screen, so a blit's src_rect indexes them directly.
static uint32_t lit25d_char_key_art(const TigArtBlitInfo* blit_info)
{
    return (uint32_t)tig_art_id_palette_set(blit_info->art_id, 0);
}

static int lit25d_char_key_flip(const TigArtBlitInfo* blit_info)
{
    return (blit_info->flags & TIG_ART_BLT_FLIP_X) != 0 ? 1 : 0;
}

// With a lit25d_chars folder next to the game, every character frame drawn
// is saved once as <art>_<flip>.bmp (magenta = transparent).
static void lit25d_char_seen(const TigArtBlitInfo* blit_info)
{
    static int enabled = -1;
    static uint32_t seen[16384];
    TigArtFrameData fd;
    TigVideoBufferCreateInfo vb_info;
    TigVideoBuffer* vb;

    if (enabled < 0) {
        SDL_PathInfo pi;
        enabled = SDL_GetPathInfo("lit25d_chars", &pi) && pi.type == SDL_PATHTYPE_DIRECTORY;
        if (enabled) {
            tig_debug_printf("Lit25d: dumping character frames to lit25d_chars/\n");
        }
    }
    if (!enabled || lit25d_in_margin_pass) {
        return;
    }

    tig_art_id_t art_id = (tig_art_id_t)lit25d_char_key_art(blit_info);
    int flip = lit25d_char_key_flip(blit_info);
    // Low bit of the stored value carries the flip; art ids keep it clear
    // in the hash only, the file name has both.
    uint32_t key = (uint32_t)art_id * 2u + (uint32_t)flip + 1u;
    unsigned int h = (key * 2654435761u) & 16383u;
    for (int i = 0; i < 16384; i++) {
        unsigned int k = (h + (unsigned int)i) & 16383u;
        if (seen[k] == key) {
            return;
        }
        if (seen[k] == 0) {
            seen[k] = key;
            break;
        }
    }

    if (tig_art_frame_data(blit_info->art_id, &fd) != TIG_OK || fd.width <= 0 || fd.height <= 0) {
        return;
    }

    vb_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_info.width = fd.width;
    vb_info.height = fd.height;
    vb_info.background_color = tig_color_make(255, 0, 255);
    vb_info.color_key = 0;
    if (tig_video_buffer_create(&vb_info, &vb) != TIG_OK) {
        return;
    }
    tig_video_buffer_fill(vb, NULL, tig_color_make(255, 0, 255));

    TigRect rect = { 0, 0, fd.width, fd.height };
    TigArtBlitInfo blit;
    SDL_zero(blit);
    blit.flags = TIG_ART_BLT_PALETTE_ORIGINAL | (flip ? TIG_ART_BLT_FLIP_X : 0);
    blit.art_id = blit_info->art_id;
    blit.src_rect = &rect;
    blit.dst_rect = &rect;
    blit.dst_video_buffer = vb;
    if (tig_art_blit(&blit) == TIG_OK) {
        TigVideoBufferSaveToBmpInfo save;
        SDL_zero(save);
        save.video_buffer = vb;
        save.rect = &rect;
        SDL_snprintf(save.path, sizeof(save.path), "lit25d_chars/%08X_%d.bmp", (unsigned int)art_id, flip);
        tig_video_buffer_save_to_bmp(&save);
    }
    tig_video_buffer_destroy(vb);
}

// lit25d_hd/chars.bin: "L25N", count, then count entries {art, flip, w, h,
// offset} sorted by (art, flip), then one byte per pixel: high nibble the
// screen-space normal's x, low nibble its y (up), each 1..14; 0 = none.
typedef struct LitCharNormals {
    uint32_t art;
    uint32_t flip;
    uint32_t width;
    uint32_t height;
    uint32_t offset;
} LitCharNormals;
static LitCharNormals* lit25d_cn_entries;
static uint8_t* lit25d_cn_data;
static uint32_t lit25d_cn_count;
static bool lit25d_cn_loaded;

static void lit25d_cn_load(void)
{
    size_t size;
    uint8_t* buf;

    lit25d_cn_loaded = true;
    buf = (uint8_t*)SDL_LoadFile("lit25d_hd/chars.bin", &size);
    if (buf == NULL) {
        return;
    }
    if (size < 8 || SDL_memcmp(buf, "L25N", 4) != 0) {
        SDL_free(buf);
        return;
    }
    uint32_t n;
    SDL_memcpy(&n, buf + 4, 4);
    if (size < 8 + (size_t)n * sizeof(LitCharNormals)) {
        SDL_free(buf);
        return;
    }
    lit25d_cn_entries = (LitCharNormals*)(buf + 8);
    lit25d_cn_data = buf + 8 + (size_t)n * sizeof(LitCharNormals);
    lit25d_cn_count = n;
    tig_debug_printf("Lit25d: %u character frames with normals\n", (unsigned int)n);
}

static const LitCharNormals* lit25d_cn_find(uint32_t art, uint32_t flip)
{
    uint32_t lo = 0;
    uint32_t hi = lit25d_cn_count;
    while (lo < hi) {
        uint32_t mid = (lo + hi) / 2;
        const LitCharNormals* e = &lit25d_cn_entries[mid];
        if (e->art < art || (e->art == art && e->flip < flip)) {
            lo = mid + 1;
        } else {
            hi = mid;
        }
    }
    if (lo < lit25d_cn_count && lit25d_cn_entries[lo].art == art && lit25d_cn_entries[lo].flip == flip) {
        return &lit25d_cn_entries[lo];
    }
    return NULL;
}

// Puts the frame's normals into the top byte of the G-buffer pixels this
// blit just wrote (those still holding its code).
static void lit25d_char_normals(const TigArtBlitInfo* blit_info, const TigRect* dst_rect, uint32_t code)
{
    TigVideoBufferData vb_data;

    if (!lit25d_cn_loaded) {
        lit25d_cn_load();
    }
    if (lit25d_cn_count == 0 || tig_art_between_exists(blit_info->art_id)) {
        // None for the poses in between, and the light must not flicker.
        return;
    }
    const LitCharNormals* e = lit25d_cn_find(lit25d_char_key_art(blit_info), (uint32_t)lit25d_char_key_flip(blit_info));
    if (e == NULL) {
        return;
    }
    if (tig_video_buffer_lock(lit25d_gbuf) != TIG_OK) {
        return;
    }
    if (tig_video_buffer_data(lit25d_gbuf, &vb_data) == TIG_OK && vb_data.pixels != NULL) {
        const uint8_t* nm = lit25d_cn_data + e->offset;
        const TigRect* src = blit_info->src_rect;
        int w = SDL_min(dst_rect->width, src->width);
        int h = SDL_min(dst_rect->height, src->height);
        for (int y = 0; y < h; y++) {
            int gy = dst_rect->y + y;
            int sy = src->y + y;
            if (gy < 0 || gy >= vb_data.height || sy < 0 || sy >= (int)e->height) {
                continue;
            }
            uint32_t* row = (uint32_t*)((uint8_t*)vb_data.pixels + (size_t)gy * (size_t)vb_data.pitch);
            for (int x = 0; x < w; x++) {
                int gx = dst_rect->x + x;
                int sx = src->x + x;
                if (gx < 0 || gx >= vb_data.width || sx < 0 || sx >= (int)e->width) {
                    continue;
                }
                if ((row[gx] & 0xFFFFFFu) != (code & 0xFFFFFFu)) {
                    continue;
                }
                uint8_t v = nm[(size_t)sy * e->width + (size_t)sx];
                if (v != 0) {
                    row[gx] = (row[gx] & 0xFFFFFFu) | ((uint32_t)v << 24);
                }
            }
        }
    }
    tig_video_buffer_unlock(lit25d_gbuf);
}

// With a lit25d_sprites folder next to the game, every solid sprite drawn is
// saved once as <art>.bmp (magenta = transparent), for the upscaler.
static void lit25d_sprite_seen(tig_art_id_t art_id)
{
    static int enabled = -1;
    static uint32_t seen[65536];
    TigArtFrameData fd;
    TigVideoBufferCreateInfo vb_info;
    TigVideoBuffer* vb;
    char path[64];
    SDL_PathInfo pi;

    if (enabled < 0) {
        enabled = SDL_GetPathInfo("lit25d_sprites", &pi) && pi.type == SDL_PATHTYPE_DIRECTORY;
    }
    if (!enabled || art_id == 0 || art_id == TIG_ART_ID_INVALID) {
        return;
    }
    unsigned int k = ((uint32_t)art_id * 2654435761u) >> 16;
    for (int i = 0; seen[k] != 0 && i < 65536; i++) {
        if (seen[k] == (uint32_t)art_id) {
            return;
        }
        k = (k + 1) & 65535u;
    }
    seen[k] = (uint32_t)art_id;

    SDL_snprintf(path, sizeof(path), "lit25d_sprites/%08X.bmp", (unsigned int)art_id);
    if (SDL_GetPathInfo(path, &pi)
        || tig_art_frame_data(art_id, &fd) != TIG_OK || fd.width <= 0 || fd.height <= 0) {
        return;
    }
    vb_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_info.width = fd.width;
    vb_info.height = fd.height;
    vb_info.background_color = tig_color_make(255, 0, 255);
    vb_info.color_key = 0;
    if (tig_video_buffer_create(&vb_info, &vb) != TIG_OK) {
        return;
    }
    tig_video_buffer_fill(vb, NULL, tig_color_make(255, 0, 255));

    TigRect rect = { 0, 0, fd.width, fd.height };
    TigArtBlitInfo blit;
    SDL_zero(blit);
    blit.flags = TIG_ART_BLT_PALETTE_ORIGINAL;
    blit.art_id = art_id;
    blit.src_rect = &rect;
    blit.dst_rect = &rect;
    blit.dst_video_buffer = vb;
    if (tig_art_blit(&blit) == TIG_OK) {
        TigVideoBufferSaveToBmpInfo save;
        SDL_zero(save);
        save.video_buffer = vb;
        save.rect = &rect;
        SDL_snprintf(save.path, sizeof(save.path), "%s", path);
        tig_video_buffer_save_to_bmp(&save);
    }
    tig_video_buffer_destroy(vb);
}

// lit25d_hd/sprites.idx + sprites.dat (made by the upscaler): JPEGs of
// the game's sprites at 3x, found by a hash of the original frame. The index is
// "L253", count, then the entries sorted by key. A pack can come in two files
// (GitHub takes at most 2 GB each): sprites2.dat goes on where sprites.dat ends.
typedef struct LitHdEntry {
    uint64_t key;
    uint64_t offset;
    uint32_t size;
    uint16_t width;
    uint16_t height;
} LitHdEntry;

typedef enum LitHdState {
    LIT_HD_NONE, // Not asked for (or its atlas page was given up).
    LIT_HD_LOADING,
    LIT_HD_READY,
    LIT_HD_MISSING,
} LitHdState;

// Sprites in use: where they are in the atlas and which of their pixels are
// solid.
typedef struct LitHdSprite {
    uint32_t art;
    uint8_t between; // See tig_art_between_set.
    uint32_t code;
    short width;
    short height;
    uint8_t state;
    bool ahead; // The next poses were asked for too.
    uint8_t* mask;
    // Where it was wanted on the screen while it was loading, less the view
    // origin (so scrolling does not matter); empty if nowhere.
    TigRect rect;
} LitHdSprite;

// One sprite on its way through the loader threads.
typedef struct LitHdJob {
    struct LitHdJob* next;
    int slot;
    int generation;
    int width;
    int height;
    bool floor;
    bool flip;
    uint64_t offset;
    uint32_t size;
    uint8_t* index;
    uint8_t base[768];
    uint8_t palette[768];
    uint8_t* orig;
    uint8_t* hd;
    uint8_t* mask;
    bool ok;
} LitHdJob;

#define LIT25D_HD_SLOTS 65536
#define LIT25D_HD_THREADS 4

static LitHdEntry* lit25d_hd_entries;
static uint32_t lit25d_hd_num_entries;
static LitHdSprite* lit25d_hd_sprites;
static int lit25d_hd_num_sprites;
static int lit25d_hd_generation;
static SDL_Mutex* lit25d_hd_mutex;
static SDL_Condition* lit25d_hd_wake;
static LitHdJob* lit25d_hd_todo;
static LitHdJob** lit25d_hd_todo_tail = &lit25d_hd_todo;
static LitHdJob* lit25d_hd_done;
static bool lit25d_hd_redraw;

static void lit25d_hd_job_free(LitHdJob* job)
{
    SDL_free(job->index);
    SDL_free(job->orig);
    SDL_free(job->hd);
    SDL_free(job->mask);
    SDL_free(job);
}

// Outline at 3x from the original's own: floor pieces grow a little so that
// neighbours meet, everything else gets its staircase rounded off.
static bool lit25d_hd_opaque(const LitHdJob* job, int x, int y)
{
    return x >= 0 && y >= 0 && x < job->width && y < job->height && job->index[y * job->width + x] != 0;
}

// Rounding an outline eats what is one pixel thin: a candlestick's bar, a
// lantern's hook, a chair's rungs. Those pixels (in no 2x2 block of the
// sprite) are drawn as strokes from one to the next.
static void lit25d_hd_thin(LitHdJob* job)
{
    int w = job->width * 3;
    int h = job->height * 3;

    for (int y = 0; y < job->height; y++) {
        for (int x = 0; x < job->width; x++) {
            bool thin = lit25d_hd_opaque(job, x, y);
            for (int k = 0; k < 4 && thin; k++) {
                int ox = (k & 1) != 0 ? 1 : -1;
                int oy = (k & 2) != 0 ? 1 : -1;
                thin = !(lit25d_hd_opaque(job, x + ox, y) && lit25d_hd_opaque(job, x, y + oy) && lit25d_hd_opaque(job, x + ox, y + oy));
            }
            if (!thin) {
                continue;
            }
            bool alone = true;
            for (int k = 0; k < 9; k++) {
                int ox = k % 3 - 1;
                int oy = k / 3 - 1;
                if (k == 4) {
                    if (!alone) {
                        continue;
                    }
                } else if (!lit25d_hd_opaque(job, x + ox, y + oy)
                    || (ox != 0 && oy != 0 && (lit25d_hd_opaque(job, x + ox, y) || lit25d_hd_opaque(job, x, y + oy)))) {
                    continue;
                }
                alone = false;
                // The stroke from this pixel's middle to the neighbour's.
                float len2 = 9.0f * (float)(ox * ox + oy * oy);
                for (int py = SDL_max(0, y * 3 - 3); py < SDL_min(h, y * 3 + 6); py++) {
                    for (int px = SDL_max(0, x * 3 - 3); px < SDL_min(w, x * 3 + 6); px++) {
                        float dx = (float)(px - (x * 3 + 1));
                        float dy = (float)(py - (y * 3 + 1));
                        float t = len2 > 0.0f ? SDL_clamp((dx * (float)ox + dy * (float)oy) * 3.0f / len2, 0.0f, 1.0f) : 0.0f;
                        dx -= t * 3.0f * (float)ox;
                        dy -= t * 3.0f * (float)oy;
                        float v = SDL_clamp(1.8f - SDL_sqrtf(dx * dx + dy * dy), 0.0f, 1.0f);
                        uint8_t* a = &(job->hd[((size_t)py * w + px) * 4 + 3]);
                        *a = SDL_max(*a, (uint8_t)(v * 255.0f + 0.5f));
                    }
                }
            }
        }
    }
}

static bool lit25d_hd_alpha(LitHdJob* job)
{
    enum { R = 5 };
    static const float kernel[R + 1] = { 0.2111f, 0.1838f, 0.1213f, 0.0607f, 0.0230f, 0.0066f }; // sigma 1.9
    int w = job->width * 3;
    int h = job->height * 3;
    float* tmp = (float*)SDL_malloc(sizeof(float) * (size_t)w * (size_t)h);
    if (tmp == NULL) {
        return false;
    }
    for (int y = 0; y < h; y++) {
        const uint8_t* row = job->index + (size_t)(y / 3) * job->width;
        for (int x = 0; x < w; x++) {
            float v = 0.0f;
            if (job->floor) {
                for (int i = -2; i <= 2; i++) {
                    if (x + i >= 0 && x + i < w && row[(x + i) / 3] != 0) {
                        v = 1.0f;
                    }
                }
            } else {
                for (int i = -R; i <= R; i++) {
                    if (x + i >= 0 && x + i < w && row[(x + i) / 3] != 0) {
                        v += kernel[i < 0 ? -i : i];
                    }
                }
            }
            tmp[(size_t)y * w + x] = v;
        }
    }
    for (int y = 0; y < h; y++) {
        for (int x = 0; x < w; x++) {
            float v = 0.0f;
            if (job->floor) {
                for (int i = -2; i <= 2; i++) {
                    if (y + i >= 0 && y + i < h) {
                        v = SDL_max(v, tmp[(size_t)(y + i) * w + x]);
                    }
                }
            } else {
                for (int i = -R; i <= R; i++) {
                    if (y + i >= 0 && y + i < h) {
                        v += kernel[i < 0 ? -i : i] * tmp[(size_t)(y + i) * w + x];
                    }
                }
                v = SDL_clamp((v - 0.46f) * 2.6f + 0.5f, 0.0f, 1.0f);
            }
            job->hd[((size_t)y * w + x) * 4 + 3] = (uint8_t)(v * 255.0f + 0.5f);
        }
    }
    SDL_free(tmp);
    if (!job->floor) {
        lit25d_hd_thin(job);
    }
    return true;
}

// The pack holds the colours of the art's first palette. For another one the
// picture is shifted by how the original's pixels differ between the two.
static bool lit25d_hd_recolor(LitHdJob* job)
{
    int w = job->width;
    int h = job->height;
    float* ratio = (float*)SDL_malloc(sizeof(float) * 3 * (size_t)w * (size_t)h);
    if (ratio == NULL) {
        return false;
    }
    for (int i = 0; i < w * h; i++) {
        for (int c = 0; c < 3; c++) {
            int k = job->index[i] * 3 + c;
            ratio[i * 3 + c] = SDL_min((job->palette[k] + 5.0f) / (job->base[k] + 5.0f), 4.0f);
        }
    }
    for (int y = 0; y < h * 3; y++) {
        float fy = ((float)y + 0.5f) / 3.0f - 0.5f;
        int y0 = (int)SDL_floorf(fy);
        fy -= (float)y0;
        for (int x = 0; x < w * 3; x++) {
            float fx = ((float)x + 0.5f) / 3.0f - 0.5f;
            int x0 = (int)SDL_floorf(fx);
            fx -= (float)x0;
            float sum[3] = { 0.0f, 0.0f, 0.0f };
            float n = 0.0f;
            for (int k = 0; k < 4; k++) {
                int px = x0 + (k & 1);
                int py = y0 + (k >> 1);
                if (px < 0 || py < 0 || px >= w || py >= h || job->index[(size_t)py * w + px] == 0) {
                    continue;
                }
                float weight = ((k & 1) != 0 ? fx : 1.0f - fx) * ((k >> 1) != 0 ? fy : 1.0f - fy);
                const float* r = ratio + ((size_t)py * w + px) * 3;
                sum[0] += weight * r[0];
                sum[1] += weight * r[1];
                sum[2] += weight * r[2];
                n += weight;
            }
            if (n > 0.0f) {
                uint8_t* p = job->hd + ((size_t)y * w * 3 + x) * 4;
                for (int c = 0; c < 3; c++) {
                    p[c] = (uint8_t)SDL_min((float)p[c] * sum[c] / n + 0.5f, 255.0f);
                }
            }
        }
    }
    SDL_free(ratio);
    return true;
}

static void lit25d_hd_flip(uint8_t* pixels, int w, int h, int size)
{
    uint8_t t[4];
    for (int y = 0; y < h; y++) {
        uint8_t* row = pixels + (size_t)y * w * size;
        for (int a = 0, b = w - 1; a < b; a++, b--) {
            memcpy(t, row + a * size, (size_t)size);
            memcpy(row + a * size, row + b * size, (size_t)size);
            memcpy(row + b * size, t, (size_t)size);
        }
    }
}

static bool lit25d_hd_run(LitHdJob* job, SDL_IOStream* file, SDL_IOStream* file2)
{
    size_t n = (size_t)job->width * (size_t)job->height;
    int w;
    int h;
    int channels;

    uint8_t* jpeg = (uint8_t*)SDL_malloc(job->size);
    if (jpeg == NULL) {
        return false;
    }
    Sint64 offset = (Sint64)job->offset;
    Sint64 first = file != NULL ? SDL_GetIOSize(file) : 0;
    if (file2 != NULL && first > 0 && offset >= first) {
        file = file2;
        offset -= first;
    }
    if (file != NULL
        && SDL_SeekIO(file, offset, SDL_IO_SEEK_SET) >= 0
        && SDL_ReadIO(file, jpeg, job->size) == job->size) {
        job->hd = stbi_load_from_memory(jpeg, (int)job->size, &w, &h, &channels, 4);
    }
    SDL_free(jpeg);
    if (job->hd == NULL || w != job->width * 3 || h != job->height * 3) {
        return false;
    }

    job->orig = (uint8_t*)SDL_malloc(n * 4);
    job->mask = (uint8_t*)SDL_malloc(n);
    if (job->orig == NULL || job->mask == NULL || !lit25d_hd_alpha(job)) {
        return false;
    }
    // The shader needs to know which game pixels the sprite really covers.
    for (int y = 0; y < job->height; y++) {
        for (int x = 0; x < job->width; x++) {
            uint8_t* a = &(job->hd[((size_t)(y * 3 + 1) * w + x * 3 + 1) * 4 + 3]);
            *a = (uint8_t)((*a & ~1) | (job->index[y * job->width + x] != 0 ? 1 : 0));
        }
    }
    if (memcmp(job->base, job->palette, sizeof(job->base)) != 0 && !lit25d_hd_recolor(job)) {
        return false;
    }
    for (size_t i = 0; i < n; i++) {
        int k = job->index[i];
        bool solid = k != 0;
        job->orig[i * 4 + 0] = solid ? job->palette[k * 3 + 0] : 0;
        job->orig[i * 4 + 1] = solid ? job->palette[k * 3 + 1] : 0;
        job->orig[i * 4 + 2] = solid ? job->palette[k * 3 + 2] : 0;
        job->orig[i * 4 + 3] = solid ? 255 : 0;
        job->mask[i] = solid;
    }
    if (job->flip) {
        lit25d_hd_flip(job->orig, job->width, job->height, 4);
        lit25d_hd_flip(job->mask, job->width, job->height, 1);
        lit25d_hd_flip(job->hd, w, h, 4);
    }
    return true;
}

static int SDLCALL lit25d_hd_thread(void* data)
{
    SDL_IOStream* file = SDL_IOFromFile("lit25d_hd/sprites.dat", "rb");
    SDL_IOStream* file2 = SDL_IOFromFile("lit25d_hd/sprites2.dat", "rb");
    (void)data;

    for (;;) {
        SDL_LockMutex(lit25d_hd_mutex);
        while (lit25d_hd_todo == NULL) {
            SDL_WaitCondition(lit25d_hd_wake, lit25d_hd_mutex);
        }
        LitHdJob* job = lit25d_hd_todo;
        lit25d_hd_todo = job->next;
        if (lit25d_hd_todo == NULL) {
            lit25d_hd_todo_tail = &lit25d_hd_todo;
        }
        SDL_UnlockMutex(lit25d_hd_mutex);

        job->ok = lit25d_hd_run(job, file, file2);

        SDL_LockMutex(lit25d_hd_mutex);
        job->next = lit25d_hd_done;
        lit25d_hd_done = job;
        SDL_UnlockMutex(lit25d_hd_mutex);
    }
    return 0;
}

static bool lit25d_hd_open(void)
{
    static bool tried;
    uint32_t head[2];
    SDL_PathInfo pi;

    if (tried) {
        return lit25d_hd_sprites != NULL;
    }
    tried = true;

    SDL_COMPILE_TIME_ASSERT(hd_entry, sizeof(LitHdEntry) == 24);
    SDL_IOStream* file = SDL_IOFromFile("lit25d_hd/sprites.idx", "rb");
    if (file != NULL) {
        if (SDL_ReadIO(file, head, 8) == 8 && head[0] == 0x3335324Cu && head[1] < 4000000) {
            size_t size = sizeof(LitHdEntry) * (size_t)head[1];
            lit25d_hd_entries = (LitHdEntry*)SDL_malloc(size + 1);
            if (lit25d_hd_entries != NULL && SDL_ReadIO(file, lit25d_hd_entries, size) == size) {
                lit25d_hd_num_entries = head[1];
            }
        }
        SDL_CloseIO(file);
    }
    if (lit25d_hd_num_entries == 0 && !SDL_GetPathInfo("lit25d_sprites", &pi)) {
        return false;
    }
    if (lit25d_hd_num_entries != 0) {
        lit25d_hd_mutex = SDL_CreateMutex();
        lit25d_hd_wake = SDL_CreateCondition();
        for (int i = 0; i < LIT25D_HD_THREADS; i++) {
            SDL_DetachThread(SDL_CreateThread(lit25d_hd_thread, "HD sprites", NULL));
        }
        tig_debug_printf("HD sprites: %u in the pack\n", (unsigned int)lit25d_hd_num_entries);
    }
    lit25d_hd_sprites = (LitHdSprite*)SDL_calloc(LIT25D_HD_SLOTS, sizeof(LitHdSprite));
    return lit25d_hd_sprites != NULL;
}

static uint64_t lit25d_hd_hash(uint64_t hash, uint64_t* part, int* have, const uint8_t* data, size_t size)
{
    for (size_t i = 0; i < size; i++) {
        *part |= (uint64_t)data[i] << (8 * *have);
        if (++*have == 8) {
            hash = (hash ^ *part) * 0x100000001B3ull;
            hash ^= hash >> 32;
            *part = 0;
            *have = 0;
        }
    }
    return hash;
}

static void lit25d_hd_request(LitHdSprite* sprite)
{
    TigArtSource source;
    uint64_t part = 0;
    int have = 0;

    sprite->state = LIT_HD_MISSING;
    if (lit25d_hd_num_entries == 0
        || tig_art_source((tig_art_id_t)sprite->art, &source) != TIG_OK
        || source.width <= 0 || source.height <= 0
        || source.width > TIG_HD_MAX_SIDE || source.height > TIG_HD_MAX_SIDE) {
        return;
    }

    LitHdJob* job = (LitHdJob*)SDL_calloc(1, sizeof(*job));
    size_t n = (size_t)source.width * (size_t)source.height;
    if (job == NULL || (job->index = (uint8_t*)SDL_malloc(n)) == NULL) {
        SDL_free(job);
        return;
    }
    memcpy(job->index, source.pixels, n);
    for (int i = 0; i < 256; i++) {
        job->base[i * 3 + 0] = (uint8_t)tig_color_get_red(source.base_palette[i]);
        job->base[i * 3 + 1] = (uint8_t)tig_color_get_green(source.base_palette[i]);
        job->base[i * 3 + 2] = (uint8_t)tig_color_get_blue(source.base_palette[i]);
        job->palette[i * 3 + 0] = (uint8_t)tig_color_get_red(source.palette[i]);
        job->palette[i * 3 + 1] = (uint8_t)tig_color_get_green(source.palette[i]);
        job->palette[i * 3 + 2] = (uint8_t)tig_color_get_blue(source.palette[i]);
    }

    uint8_t dims[8];
    for (int i = 0; i < 4; i++) {
        dims[i] = (uint8_t)((unsigned int)source.width >> (8 * i));
        dims[i + 4] = (uint8_t)((unsigned int)source.height >> (8 * i));
    }
    uint64_t key = lit25d_hd_hash(0xCBF29CE484222325ull, &part, &have, dims, 8);
    key = lit25d_hd_hash(key, &part, &have, job->base, sizeof(job->base));
    key = lit25d_hd_hash(key, &part, &have, job->index, n);
    if (have != 0) {
        key = (key ^ part) * 0x100000001B3ull;
        key ^= key >> 32;
    }

    uint32_t lo = 0;
    uint32_t hi = lit25d_hd_num_entries;
    while (lo < hi) {
        uint32_t mid = (lo + hi) / 2;
        if (lit25d_hd_entries[mid].key < key) {
            lo = mid + 1;
        } else {
            hi = mid;
        }
    }
    if (lo >= lit25d_hd_num_entries || lit25d_hd_entries[lo].key != key
        || lit25d_hd_entries[lo].width != source.width || lit25d_hd_entries[lo].height != source.height) {
        if (SDL_getenv("ARCANUM_HD_TRACE") != NULL) {
            tig_debug_printf("HD sprites: not in the pack: %08x type %d num %d %dx%d\n", sprite->art,
                tig_art_type((tig_art_id_t)sprite->art), tig_art_num_get((tig_art_id_t)sprite->art), source.width, source.height);
        }
        lit25d_hd_job_free(job);
        return;
    }

    int type = tig_art_type((tig_art_id_t)sprite->art);
    job->slot = (int)(sprite - lit25d_hd_sprites);
    job->generation = lit25d_hd_generation;
    job->width = source.width;
    job->height = source.height;
    job->floor = type == TIG_ART_TYPE_TILE || type == TIG_ART_TYPE_FACADE;
    job->flip = source.flip;
    job->offset = lit25d_hd_entries[lo].offset;
    job->size = lit25d_hd_entries[lo].size;
    sprite->width = (short)source.width;
    sprite->height = (short)source.height;
    sprite->state = LIT_HD_LOADING;
    sprite->rect.width = 0;

    SDL_LockMutex(lit25d_hd_mutex);
    *lit25d_hd_todo_tail = job;
    lit25d_hd_todo_tail = &(job->next);
    SDL_SignalCondition(lit25d_hd_wake);
    SDL_UnlockMutex(lit25d_hd_mutex);
}

static LitHdSprite* lit25d_hd_slot_of(tig_art_id_t art_id)
{
    uint8_t between = (uint8_t)tig_art_between_get();
    unsigned int k = (((uint32_t)art_id ^ ((uint32_t)between << 8)) * 2654435761u) >> 16;

    while (lit25d_hd_sprites[k].art != 0
        && (lit25d_hd_sprites[k].art != (uint32_t)art_id || lit25d_hd_sprites[k].between != between)) {
        k = (k + 1) & (LIT25D_HD_SLOTS - 1);
    }
    LitHdSprite* sprite = &lit25d_hd_sprites[k];
    if (sprite->art == 0) {
        if (lit25d_hd_num_sprites >= LIT25D_HD_SLOTS * 3 / 4) {
            return NULL;
        }
        lit25d_hd_num_sprites++;
        sprite->art = (uint32_t)art_id;
        sprite->between = between;
    }
    return sprite;
}

static bool lit25d_hd_moves(tig_art_id_t art_id)
{
    int type = tig_art_type(art_id);
    return type == TIG_ART_TYPE_CRITTER || type == TIG_ART_TYPE_MONSTER || type == TIG_ART_TYPE_UNIQUE_NPC;
}

static LitHdSprite* lit25d_hd_find(tig_art_id_t art_id, const TigRect* rect)
{
    LitHdSprite* sprite = lit25d_hd_slot_of(art_id);
    if (sprite == NULL) {
        return NULL;
    }
    if (sprite->state == LIT_HD_NONE) {
        lit25d_hd_request(sprite);
    }
    if (!sprite->ahead && sprite->state != LIT_HD_MISSING && lit25d_hd_moves(art_id)) {
        // Have the next poses ready in time.
        sprite->ahead = true;
        int between = tig_art_between_get();
        bool tweens = tig_art_between_exists(art_id);
        tig_art_id_t next = art_id;
        for (int i = 0; i < 4; i++) {
            next = tig_art_id_frame_inc(next);
            if (next == art_id) {
                break;
            }
            for (int step = 0; step <= (tweens ? TIG_ART_BETWEEN_STEPS : 0); step++) {
                tig_art_between_set(step);
                LitHdSprite* other = lit25d_hd_slot_of(next);
                if (other != NULL && other->state == LIT_HD_NONE) {
                    lit25d_hd_request(other);
                }
            }
        }
        tig_art_between_set(between);
    }
    if (sprite->state == LIT_HD_LOADING && !lit25d_in_margin_pass) {
        int64_t origin_x;
        int64_t origin_y;
        TigRect box = *rect;
        location_origin_get(&origin_x, &origin_y);
        box.x -= (int)origin_x;
        box.y -= (int)origin_y;
        if (sprite->rect.width > 0) {
            int right = SDL_max(box.x + box.width, sprite->rect.x + sprite->rect.width);
            int bottom = SDL_max(box.y + box.height, sprite->rect.y + sprite->rect.height);
            box.x = SDL_min(box.x, sprite->rect.x);
            box.y = SDL_min(box.y, sprite->rect.y);
            box.width = right - box.x;
            box.height = bottom - box.y;
        }
        sprite->rect = box;
    }
    return sprite->state == LIT_HD_READY ? sprite : NULL;
}

// Gives up the atlas page with the least of it on the screen, to be filled with
// characters (`moves`) or with what stands still.
static void lit25d_hd_free_page(bool moves)
{
    TigVideoBufferData data;
    int used[TIG_HD_PAGES] = { 0 };
    int best = -1;

    bool locked = lit25d_hdid != NULL && tig_video_buffer_lock(lit25d_hdid) == TIG_OK
        && tig_video_buffer_data(lit25d_hdid, &data) == TIG_OK && data.pixels != NULL;
    if (locked) {
        for (int y = 0; y < data.height; y++) {
            const uint32_t* row = (const uint32_t*)((const uint8_t*)data.pixels + (size_t)y * (size_t)data.pitch);
            for (int x = 0; x < data.width; x++) {
                if (row[x] != 0) {
                    used[((row[x] >> 20) & 255u) % TIG_HD_PAGES]++;
                }
            }
        }
    }
    // Characters take from their own pages once they have half of them.
    int num_moving = 0;
    for (int page = 0; page < TIG_HD_PAGES; page++) {
        num_moving += tig_hd_page_kind(page) == 1;
    }
    bool own_only = moves && num_moving >= TIG_HD_PAGES / 2;
    for (int page = 0; page < TIG_HD_PAGES; page++) {
        if (tig_hd_page_open(page) || (own_only && tig_hd_page_kind(page) != 1)) {
            continue;
        }
        // Oldest first among equals.
        if (best < 0 || used[page] < used[best]
            || (used[page] == used[best] && tig_hd_page_age(page) < tig_hd_page_age(best))) {
            best = page;
        }
    }
    if (locked) {
        for (int y = 0; y < data.height; y++) {
            uint32_t* row = (uint32_t*)((uint8_t*)data.pixels + (size_t)y * (size_t)data.pitch);
            for (int x = 0; x < data.width; x++) {
                if (row[x] != 0 && ((row[x] >> 20) & 255u) == (uint32_t)best) {
                    row[x] = 0;
                }
            }
        }
        tig_video_buffer_unlock(lit25d_hdid);
    }
    if (lit25d_hdground != NULL && tig_video_buffer_lock(lit25d_hdground) == TIG_OK) {
        if (tig_video_buffer_data(lit25d_hdground, &data) == TIG_OK && data.pixels != NULL) {
            for (int y = 0; y < data.height; y++) {
                uint32_t* row = (uint32_t*)((uint8_t*)data.pixels + (size_t)y * (size_t)data.pitch);
                for (int x = 0; x < data.width; x++) {
                    if (row[x] != 0 && ((row[x] >> 20) & 255u) == (uint32_t)best) {
                        row[x] = 0;
                    }
                }
            }
        }
        tig_video_buffer_unlock(lit25d_hdground);
    }
    for (int i = 0; i < LIT25D_HD_SLOTS; i++) {
        LitHdSprite* sprite = &lit25d_hd_sprites[i];
        if (sprite->state == LIT_HD_READY && ((sprite->code >> 20) & 255u) == (uint32_t)best) {
            SDL_free(sprite->mask);
            sprite->mask = NULL;
            sprite->state = LIT_HD_NONE;
            sprite->ahead = false;
        }
    }
    tig_debug_printf("HD sprites: atlas page %d (%s) reused, %d of its pixels were in view\n", best, tig_hd_page_kind(best) == 1 ? "characters" : "still", used[best]);
    tig_hd_start_page(best, moves);
    if (used[best] != 0) {
        lit25d_hd_redraw = true;
    }
}

#define LIT25D_HD_FRESH 64

// Takes in what the loader threads have finished. Between frames only.
static void lit25d_hd_check_full(void)
{
    static Uint64 last;
    // Where the textures that came in belong.
    static TigRect fresh[LIT25D_HD_FRESH];
    static int num_fresh;

    if (lit25d_hd_sprites == NULL || lit25d_hd_mutex == NULL) {
        return;
    }
    if (lit25d_hd_num_sprites >= LIT25D_HD_SLOTS * 3 / 4) {
        // The table is full: start over.
        for (int i = 0; i < LIT25D_HD_SLOTS; i++) {
            SDL_free(lit25d_hd_sprites[i].mask);
        }
        SDL_memset(lit25d_hd_sprites, 0, LIT25D_HD_SLOTS * sizeof(LitHdSprite));
        lit25d_hd_num_sprites = 0;
        lit25d_hd_generation++;
        tig_hd_reset();
        if (lit25d_hdid != NULL) {
            tig_video_buffer_fill(lit25d_hdid, NULL, 0);
        }
        if (lit25d_hdground != NULL) {
            tig_video_buffer_fill(lit25d_hdground, NULL, 0);
        }
        lit25d_hd_redraw = true;
    }

    SDL_LockMutex(lit25d_hd_mutex);
    LitHdJob* job = lit25d_hd_done;
    lit25d_hd_done = NULL;
    SDL_UnlockMutex(lit25d_hd_mutex);

    while (job != NULL) {
        LitHdJob* next = job->next;
        if (job->generation == lit25d_hd_generation) {
            LitHdSprite* sprite = &lit25d_hd_sprites[job->slot];
            sprite->state = LIT_HD_MISSING;
            if (job->ok) {
                bool moves = lit25d_hd_moves((tig_art_id_t)sprite->art);
                uint32_t code = tig_hd_add(job->width, job->height, job->orig, job->hd, moves);
                if (code == 0) {
                    lit25d_hd_free_page(moves);
                    code = tig_hd_add(job->width, job->height, job->orig, job->hd, moves);
                }
                if (code != 0) {
                    sprite->code = code;
                    sprite->mask = job->mask;
                    job->mask = NULL;
                    sprite->state = LIT_HD_READY;
                    if (sprite->rect.width > 0) {
                        if (num_fresh < LIT25D_HD_FRESH) {
                            fresh[num_fresh++] = sprite->rect;
                        } else {
                            lit25d_hd_redraw = true;
                        }
                        sprite->rect.width = 0;
                    }
                }
            }
        }
        lit25d_hd_job_free(job);
        job = next;
    }

    // Several at once, and only their places: redrawing the whole screen takes
    // 20 ms, which shows as a jump while scrolling.
    if ((lit25d_hd_redraw || num_fresh > 0) && SDL_GetTicks() - last > 100) {
        last = SDL_GetTicks();
        if (lit25d_hd_redraw) {
            TigRect rect = { 0, 0, lit25d_window_rect.width, lit25d_window_rect.height };
            gamelib_invalidate_rect(&rect);
        } else {
            int64_t origin_x;
            int64_t origin_y;
            location_origin_get(&origin_x, &origin_y);
            for (int i = 0; i < num_fresh; i++) {
                TigRect rect = fresh[i];
                rect.x += (int)origin_x;
                rect.y += (int)origin_y;
                gamelib_invalidate_rect(&rect);
            }
        }
        lit25d_hd_redraw = false;
        num_fresh = 0;
    }
}

// Notes the HD texels this blit's pixels come from (none if `sprite` is
// NULL).
static void lit25d_hd_write(TigVideoBuffer* buffer, LitHdSprite* sprite, const TigArtBlitInfo* blit_info, uint32_t bits)
{
    TigVideoBufferData data;
    const TigRect* src = blit_info->src_rect;
    TigRect dst = *blit_info->dst_rect;

    dst.x += LIT25D_MARGIN;
    dst.y += LIT25D_MARGIN;
    if (sprite == NULL) {
        TigArtBlitInfo info = *blit_info;
        TigRect src_rect = *src;
        for (int i = 0; i < 256; i++) {
            lit25d_palette.colors[i] = 0;
        }
        info.flags = (blit_info->flags & (TIG_ART_BLT_FLIP_X | TIG_ART_BLT_FLIP_Y)) | TIG_ART_BLT_PALETTE_OVERRIDE;
        info.palette = &lit25d_palette;
        info.src_rect = &src_rect;
        info.dst_rect = &dst;
        info.dst_video_buffer = buffer;
        info.scratch_video_buffer = NULL;
        tig_art_blit(&info);
        return;
    }

    if (tig_video_buffer_lock(buffer) != TIG_OK) {
        return;
    }
    if (tig_video_buffer_data(buffer, &data) == TIG_OK && data.pixels != NULL) {
        bool flip = (blit_info->flags & TIG_ART_BLT_FLIP_X) != 0;
        for (int y = 0; y < dst.height; y++) {
            int dy = dst.y + y;
            int sy = src->y + y;
            if (dy < 0 || dy >= data.height || sy < 0 || sy >= sprite->height) {
                continue;
            }
            uint32_t* row = (uint32_t*)((uint8_t*)data.pixels + (size_t)dy * (size_t)data.pitch);
            const uint8_t* mask = sprite->mask + (size_t)sy * (size_t)sprite->width;
            uint32_t code = sprite->code + (uint32_t)sy * 1024u;
            int x0 = SDL_max(0, SDL_max(-dst.x, -src->x));
            int x1 = SDL_min(dst.width, SDL_min(data.width - dst.x, sprite->width - src->x));
            for (int x = x0; x < x1; x++) {
                int tx = flip ? sprite->width - 1 - (src->x + x) : src->x + x;
                if (mask[tx] != 0) {
                    row[dst.x + x] = (code + (uint32_t)tx) | (flip ? TIG_HD_FLIP : 0u) | bits;
                }
            }
        }
    }
    tig_video_buffer_unlock(buffer);
}

static LitHdSprite* lit25d_hd_sprite_for(const TigArtBlitInfo* blit_info)
{
    const TigRect* src = blit_info->src_rect;
    const TigRect* dst = blit_info->dst_rect;

    lit25d_sprite_seen(blit_info->art_id);
    if (src->width != dst->width || src->height != dst->height || (blit_info->flags & TIG_ART_BLT_FLIP_Y) != 0) {
        return NULL;
    }
    return lit25d_hd_find(blit_info->art_id, blit_info->dst_rect);
}

void lit25d_hd_mark(const TigArtBlitInfo* blit_info)
{
    if (lit25d_hdid == NULL || !lit25d_active()) {
        return;
    }
    // In the margin this only has it loaded ahead.
    LitHdSprite* sprite = lit25d_hd_sprite_for(blit_info);
    if (!lit25d_in_margin_pass) {
        lit25d_hd_write(lit25d_hdid, sprite, blit_info, 0);
    }
}

// A floor tile; `soft` = natural ground without straight edges.
void lit25d_hd_mark_floor(const TigArtBlitInfo* blit_info, bool soft)
{
    if (lit25d_hdid == NULL || !lit25d_active()) {
        return;
    }
    LitHdSprite* sprite = lit25d_hd_sprite_for(blit_info);
    lit25d_hd_write(lit25d_hdid, sprite, blit_info, 0);
    if (lit25d_hdground != NULL) {
        lit25d_hd_write(lit25d_hdground, soft ? sprite : NULL, blit_info, TIG_HD_SOFT);
    }
}
