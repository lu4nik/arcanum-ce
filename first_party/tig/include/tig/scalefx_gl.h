#ifndef ARCANUM_TIG_SCALEFX_GL_H_
#define ARCANUM_TIG_SCALEFX_GL_H_

#include <stdbool.h>
#include <stdint.h>

#include "tig/rect.h"

#ifdef __cplusplus
extern "C" {
#endif

// Local tweak: ScaleFX 3x on the GPU (OpenGL on macOS, SDL GPU elsewhere). Pixels XRGB8888,
// pitches in pixels. shader_dir holds scalefx-pass0..4.glsl.
bool tig_scalefx_init(const char* shader_dir);
bool tig_scalefx_run(const uint32_t* src, int src_pitch_px, int w, int h, uint32_t* dst, int dst_pitch_px);
void tig_scalefx_exit(void);
// True when ScaleFX can run here (macOS OpenGL, or SDL GPU with shaders).
bool tig_scalefx_available(void);

// SDL GPU backend (scalefx_gpu.c): Direct3D 12 / Metal.
bool tig_scalefx_gpu_init(const char* shader_dir);
bool tig_scalefx_gpu_run(const uint32_t* src, int src_pitch_px, int w, int h, uint32_t* dst, int dst_pitch_px);
void tig_scalefx_gpu_exit(void);

// Direct path: run the passes on the SDL "gpu" renderer's own device and get
// the 3x result as a GPU texture (B8G8R8A8) to draw, without a readback.
// The texture stays owned by ScaleFX and changes when the frame size does.
struct SDL_GPUDevice;
struct SDL_GPUTexture;
bool tig_scalefx_gpu_attach(struct SDL_GPUDevice* device, const char* shader_dir);
// src_tex = the frame when it is already on the device (then src is not read).
struct SDL_GPUTexture* tig_scalefx_gpu_render(const uint32_t* src, int src_pitch_px, struct SDL_GPUTexture* src_tex, int w, int h);

// Parts of the frame to draw (game pixels) when the rest of the last picture
// still does; none = all of it. Every pass of the direct path goes through
// tig_gpu_draw, which keeps to them.
#define TIG_GPU_MAX_PARTS 24
struct SDL_GPURenderPass;
struct SDL_GPUColorTargetInfo;
void tig_gpu_set_parts(const TigRect* parts, int count, int w, int h);
// Before the pass begins: keep what the target holds, if only parts change.
void tig_gpu_prepare_target(struct SDL_GPUColorTargetInfo* target);
// A full-screen triangle into a target of this size that shows the frame.
void tig_gpu_draw(struct SDL_GPURenderPass* rp, int target_w, int target_h);

#ifdef __cplusplus
}
#endif

#endif /* ARCANUM_TIG_SCALEFX_GL_H_ */
