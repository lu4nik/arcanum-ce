#ifndef TIG_LIT25D_H_
#define TIG_LIT25D_H_

// Local experiment: 2.5D per-pixel lighting on top of the software-rendered
// frame. The game keeps a "G-buffer" next to the iso window: every opaque
// object pixel stores the screen Y of its object's base (its foot on the
// ground), ground pixels store 0. From that the GPU pass rebuilds a rough 3D
// position for every pixel, lights it with point lights and casts shadows by
// marching through the same buffer.

#include <stdbool.h>
#include <stdint.h>

#include "tig/rect.h"

#ifdef __cplusplus
extern "C" {
#endif

#define TIG_LIT25D_MAX_LIGHTS 64
#define TIG_LIT25D_MAX_CANDLES 64
#define TIG_LIT25D_MAX_STACKS 16

// G-buffer encoding (low 24 bits of each pixel).
#define TIG_LIT25D_CLASS_SHIFT 16
#define TIG_LIT25D_CLASS_OBJECT 1
#define TIG_LIT25D_CLASS_CRITTER 2
#define TIG_LIT25D_CLASS_WALL 3
#define TIG_LIT25D_CLASS_ROOF 4
// Added to a class: the pixel stands on an indoor tile (no sun there).
#define TIG_LIT25D_INDOOR 16
// Objects and walls inside a building with its roof lifted (bit 21; on
// floors that bit means water instead).
#define TIG_LIT25D_REVEALED 32
// Objects: how dark a shadow they cast, from their sprite height (bits
// 22-23: 0 full .. 3 faint). Walls: bit 22 marks natural rock (caves).
#define TIG_LIT25D_SHADOW_SHIFT 6
#define TIG_LIT25D_NATURAL_WALL 64
// Objects: trees and plants, which sway in the wind (bit 24; characters keep
// their normals there).
#define TIG_LIT25D_FOLIAGE 256
// Floor codes: water tile / edge tile that is partly water.
#define TIG_LIT25D_WATER_ALL (1u << 21)
#define TIG_LIT25D_WATER_EDGE (1u << 22)
// Floor codes: natural ground (grass, dirt), dull when wet.
#define TIG_LIT25D_NATURAL (1u << 23)
// Floor codes: ground without straight edges; HD bends and blends its tiles.
#define TIG_LIT25D_SOFT (1u << 24)
// Floor codes: a facade (ship, bridge pier) or the edge of a pier with water
// painted around it.
#define TIG_LIT25D_PAINTED (1u << 25)

typedef struct TigLit25dLight {
    float x; // window coords of the light's ground point
    float y;
    float z; // height above the ground, pixels
    float radius;
    float r; // 0..1
    float g;
    float b;
    float flicker; // 0 = steady, ~0.1 = flame
    bool side; // set by the pass: a lamp on a wall, whose flame is beside the light
    float side_x; // (that flame, from x, y)
    float side_y;
    bool indoor; // stands in a building: a fire there gives no smoke
} TigLit25dLight;

// A burning candle: the pass draws a small flame on its wick.
typedef struct TigLit25dCandle {
    float x; // window coords of the wick
    float y;
    float ground_y; // screen Y of the candlestick's base, for what stands in front
    float seed; // 0..1, so neighbours don't flicker together
} TigLit25dCandle;

// A smoking chimney.
typedef struct TigLit25dStack {
    float x; // window coords of its mouth
    float y;
    float seed; // 0..1
    float strength; // 0..1
} TigLit25dStack;

typedef struct TigLit25dFrame {
    const uint32_t* gbuf;
    int gbuf_pitch; // in pixels
    const uint32_t* hdid; // same layout: the HD sprite texel each pixel shows (tig/hd_sprites.h), or NULL
    const uint32_t* hdground; // same, of the soft ground there, also where something stands on it; or NULL
    int x; // where the G-buffer (iso window) sits on screen
    int y;
    int width;
    int height;
    int origin_y; // decode: anchor = (stored + origin_y) as int16
    float ambient; // 0..1, brightness of the ambient tint already in the frame
    float tint; // blue to red of that tint, 1 = neutral
    float sun; // 0..1 strength of sun shadows
    float sun_dir[3]; // towards the sun, world space (x right, y towards camera, z up)
    float sun_reach; // how far shadows are traced, world units
    float grade[3]; // outdoor colour grade for the time of day
    float night; // 0 day .. 1 night
    float wet; // 0 dry .. 1 soaked (rain on the ground)
    float fog; // 0 clear .. 1 thick ground fog
    float mist; // 0 none .. 1 thin wisps here and there (HD only)
    float world_x; // world position of the G-buffer's top-left, mod 4096
    float world_y;
    int tile_x; // G-buffer coords of some floor tile's top-left (HD tiles)
    int tile_y;
    int num_lights;
    TigLit25dLight lights[TIG_LIT25D_MAX_LIGHTS];
    int num_candles;
    TigLit25dCandle candles[TIG_LIT25D_MAX_CANDLES];
    float smog; // 0 clean air .. 1 factory quarter
    int num_stacks;
    TigLit25dStack stacks[TIG_LIT25D_MAX_STACKS];
} TigLit25dFrame;

typedef bool (*TigLit25dProvider)(TigLit25dFrame* frame);

// 0 = off, 1 = on, 2 = G-buffer debug view.
int tig_lit25d_mode(void);
void tig_lit25d_set_mode(int mode);
void tig_lit25d_set_provider(TigLit25dProvider provider);

// Lights `src` into `dst` (same size, XRGB8888). Returns false when the pass is
// unavailable; `dst` is then untouched.
bool tig_lit25d_apply(const uint32_t* src, int src_pitch_px, int w, int h, uint32_t* dst, int dst_pitch_px);

// Direct path: the lighting runs on the SDL "gpu" renderer's own device and
// the lit frame stays there, for the ScaleFX passes to read. `keep` =
// interface windows, left unlit. NULL when there is nothing to light.
struct SDL_GPUDevice;
struct SDL_GPUTexture;
void tig_lit25d_set_device(struct SDL_GPUDevice* device);
bool tig_lit25d_can_share(void);
struct SDL_GPUTexture* tig_lit25d_apply_direct(const uint32_t* src, int src_pitch_px, int w, int h, const TigRect* keep, int num_keep);

// HD floor tiles: `layers` RGBA images of w x h, one per slot (slot + 1 is
// what the game writes into the low 16 bits of a floor pixel's G-buffer code).
// The pixels are copied.
void tig_lit25d_set_hd_atlas(const uint8_t* rgba, int w, int h, int layers);

// Redraws HD floor in an upscaled copy of the last lit frame (in place).
// `scale` is the upscale factor; rects in game pixels are left alone (UI).
void tig_lit25d_hd_apply(uint32_t* frame, int pitch_px, int w, int h, int scale, const void* keep_rects, int num_keep_rects);

struct SDL_GPUDevice;
struct SDL_GPUShader;
struct SDL_GPUShader* tig_lit25d_make_shader(struct SDL_GPUDevice* device, const char* name, const char* msl, const char* hlsl, bool vertex, int num_samplers);

// Releases the GPU device and its resources.
void tig_lit25d_exit(void);

#ifdef __cplusplus
}
#endif

#endif /* TIG_LIT25D_H_ */
