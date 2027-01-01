#ifndef TIG_HD_SPRITES_H_
#define TIG_HD_SPRITES_H_

// Local experiment: HD (3x) versions of the game's sprites. The game keeps a
// buffer next to its frame that says, for every pixel, which texel of which
// sprite it shows; the GPU then takes the HD texel instead, lit the way the
// game-resolution frame was.

#include <stdbool.h>
#include <stdint.h>

#include <SDL3/SDL.h>

#ifdef __cplusplus
extern "C" {
#endif

// Set in a sprite texel code when the sprite is drawn mirrored; the code then
// counts down along x.
#define TIG_HD_FLIP 0x80000000u
// In the ground buffer: ground without straight edges.
#define TIG_HD_SOFT 0x40000000u
#define TIG_HD_MAX_SIDE 1022
// `world` of tig_hd_set_frame: 8 numbers; x, y, strength, 0 of each lamp; the
// number of flames that glow, how much floats in the air, night, mist; x, y, strength, reach of each flame;
// x, y of the light, y of its foot, radius (whole part) and strength / 2 of what lights the walls.
#define TIG_HD_MAX_LAMPS 16
#define TIG_HD_MAX_FLAMES 32
#define TIG_HD_FLAMES_AT (8 + TIG_HD_MAX_LAMPS * 4)
#define TIG_HD_RELIEF_AT (TIG_HD_FLAMES_AT + 4 + TIG_HD_MAX_FLAMES * 4)
#define TIG_HD_MAX_RELIEF 16
#define TIG_HD_FRAME_FLOATS (TIG_HD_RELIEF_AT + TIG_HD_MAX_RELIEF * 4)

// Stores a sprite: its original pixels (w x h, RGBA) and the HD ones (3w x 3h,
// RGBA). Returns the code of its top-left texel (+1 = next column, +1024 =
// next row), or 0 when the atlas is full.
// Characters (`moves`) fill pages of their own: a party on the move takes a new
// picture with every step and would push the walls around it out.
uint32_t tig_hd_add(int w, int h, const uint8_t* orig, const uint8_t* hd, bool moves);

// 40 MB of video memory each, at most 256.
#ifdef _WIN32
#define TIG_HD_PAGES 32
#else
#define TIG_HD_PAGES 12
#endif

// Out of room: gives up what is on this atlas page and goes on there.
void tig_hd_start_page(int page, bool moves);
// What is on the page: -1 nothing, 0 what stands still, 1 characters.
int tig_hd_page_kind(int page);
// The page being filled is not to be given up.
bool tig_hd_page_open(int page);
// The higher, the later it was begun.
unsigned int tig_hd_page_age(int page);

// Forgets all sprites.
void tig_hd_reset(void);
bool tig_hd_has_sprites(void);
// The next frame will show some.
bool tig_hd_wanted(void);

// Shows the old picture instead, or the HD one again; returns the new state.
bool tig_hd_toggle(void);

// The frame about to be shown: (texel code, depth order) pairs, w x h, kept
// until the next call. NULL when there is none. Order 0 = leave alone, 1 = floor
// (then bits 16-19 tell water, a shore, soft ground, painted water), else bit 16 = wall. `world` = what to add
// to a pixel to get its place in the world, and the time; then 4 more: the colour
// of the veil (fog, smoke) whose brightness is 1 - alpha of the lit frame, and
// how many lamps follow. Bit 31 of the order tells a room with its roof lifted.
void tig_hd_set_frame(uint32_t* ids, int w, int h, const float* world);

// Records the HD passes. `up` is the upscaled frame (3w x 3h), `lit` the frame
// at game resolution. Returns the texture to show (`up` when there is nothing
// to do).
SDL_GPUTexture* tig_hd_render(SDL_GPUDevice* device, SDL_GPUCommandBuffer* cmd, SDL_GPUTexture* up, SDL_GPUTexture* lit, int w, int h);

// Releases what was made on `device`.
void tig_hd_exit(SDL_GPUDevice* device);

#ifdef __cplusplus
}
#endif

#endif /* TIG_HD_SPRITES_H_ */
