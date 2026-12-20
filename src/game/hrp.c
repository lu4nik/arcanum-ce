#include "game/hrp.h"

#include "game/highres_config.h"

static void hrp_backdrop_create(void);
static void hrp_backdrop_destroy(void);

static tig_window_handle_t hrp_iso_window_handle = TIG_WINDOW_HANDLE_INVALID;
static int hrp_iso_window_width;
static int hrp_iso_window_height;

// Local tweak: wood backdrop for the margins around centred 800x600 screens,
// like the High Resolution Patch shows. It is cut at runtime from the
// player's own MainMenuBack.ART (the inner panel of the menu plaque) and
// tiled, mirrored 2x2 so the edges meet without seams; nothing is shipped.
#define HRP_BACKDROP_ART_NUM 329
static TigRect hrp_backdrop_src_rect = { 294, 106, 212, 324 };
static TigVideoBuffer* hrp_backdrop_video_buffer;

bool hrp_init(GameInitInfo* init_info)
{
    TigWindowData window_data;

    if (tig_window_data(init_info->iso_window_handle, &window_data) != TIG_OK) {
        return false;
    }

    hrp_iso_window_width = window_data.rect.width;
    hrp_iso_window_height = window_data.rect.height;
    hrp_iso_window_handle = init_info->iso_window_handle;

    return true;
}

// The backdrop art lives in the module's data, so it is cut here rather than
// in hrp_init. Until a map is drawn the iso window is the empty view behind
// the centred menus: give it the backdrop too.
bool hrp_mod_load(void)
{
    if (highres_config_get()->backdrop) {
        hrp_backdrop_create();
        if (hrp_backdrop_video_buffer != NULL && hrp_iso_window_handle != TIG_WINDOW_HANDLE_INVALID) {
            tig_window_fill_backdrop(hrp_iso_window_handle, NULL);
        }
    }

    return true;
}

void hrp_exit(void)
{
    hrp_backdrop_destroy();
}

// The plaque is lit from above, so mirrored copies would show light and dark
// bands. Divide out the slow brightness trend along rows and columns (a box
// average over +-HRP_BACKDROP_TREND pixels), keeping the grain itself.
#define HRP_BACKDROP_TREND 48

static void hrp_backdrop_profile(const double* sums, int n, double* gains)
{
    double total = 0.0;
    double mean;
    int i;
    int j;

    for (i = 0; i < n; i++) {
        total += sums[i];
    }
    mean = total / n;

    for (i = 0; i < n; i++) {
        double local = 0.0;
        int cnt = 0;
        for (j = i - HRP_BACKDROP_TREND; j <= i + HRP_BACKDROP_TREND; j++) {
            if (j >= 0 && j < n) {
                local += sums[j];
                cnt++;
            }
        }
        local /= cnt;
        gains[i] = local > 0.0 ? SDL_clamp(mean / local, 0.5, 2.0) : 1.0;
    }
}

static void hrp_backdrop_flatten(uint8_t* pixels, int pitch, int w, int h)
{
    double* sums = (double*)SDL_calloc((size_t)(w > h ? w : h), sizeof(double));
    double* gains = (double*)SDL_calloc((size_t)(w > h ? w : h), sizeof(double));
    int pass;
    int x;
    int y;

    if (sums == NULL || gains == NULL) {
        SDL_free(sums);
        SDL_free(gains);
        return;
    }

    // Pass 0 evens out rows (top to bottom), pass 1 columns.
    for (pass = 0; pass < 2; pass++) {
        int n = pass == 0 ? h : w;

        SDL_memset(sums, 0, sizeof(double) * (size_t)n);
        for (y = 0; y < h; y++) {
            uint32_t* row = (uint32_t*)(pixels + (size_t)y * pitch);
            for (x = 0; x < w; x++) {
                uint32_t c = row[x];
                sums[pass == 0 ? y : x] += (double)(((c >> 16) & 0xFF) + ((c >> 8) & 0xFF) + (c & 0xFF));
            }
        }

        hrp_backdrop_profile(sums, n, gains);

        for (y = 0; y < h; y++) {
            uint32_t* row = (uint32_t*)(pixels + (size_t)y * pitch);
            for (x = 0; x < w; x++) {
                double g = gains[pass == 0 ? y : x];
                uint32_t c = row[x];
                int r = (int)(((c >> 16) & 0xFF) * g + 0.5);
                int gr = (int)(((c >> 8) & 0xFF) * g + 0.5);
                int b = (int)((c & 0xFF) * g + 0.5);
                row[x] = (c & 0xFF000000u)
                    | ((uint32_t)SDL_min(r, 255) << 16)
                    | ((uint32_t)SDL_min(gr, 255) << 8)
                    | (uint32_t)SDL_min(b, 255);
            }
        }
    }

    SDL_free(sums);
    SDL_free(gains);
}

static void hrp_backdrop_create(void)
{
    tig_art_id_t art_id;
    TigArtFrameData art_frame_data;
    TigVideoBufferCreateInfo vb_create_info;
    TigVideoBufferData vb_data;
    TigArtBlitInfo art_blit_info = { 0 };
    TigRect src_rect = hrp_backdrop_src_rect;
    TigRect dst_rect;
    int w = src_rect.width;
    int h = src_rect.height;
    int bytes;
    int x;
    int y;

    if (hrp_backdrop_video_buffer != NULL) {
        return;
    }

    if (tig_art_interface_id_create(HRP_BACKDROP_ART_NUM, 0, 0, 0, &art_id) != TIG_OK
        || tig_art_frame_data(art_id, &art_frame_data) != TIG_OK
        || art_frame_data.width < src_rect.x + w
        || art_frame_data.height < src_rect.y + h) {
        return;
    }

    vb_create_info.flags = TIG_VIDEO_BUFFER_CREATE_SYSTEM_MEMORY;
    vb_create_info.width = w * 2;
    vb_create_info.height = h * 2;
    vb_create_info.background_color = 0;
    vb_create_info.color_key = 0;
    if (tig_video_buffer_create(&vb_create_info, &hrp_backdrop_video_buffer) != TIG_OK) {
        hrp_backdrop_video_buffer = NULL;
        return;
    }

    dst_rect.x = 0;
    dst_rect.y = 0;
    dst_rect.width = w;
    dst_rect.height = h;
    art_blit_info.flags = 0;
    art_blit_info.art_id = art_id;
    art_blit_info.src_rect = &src_rect;
    art_blit_info.dst_video_buffer = hrp_backdrop_video_buffer;
    art_blit_info.dst_rect = &dst_rect;
    if (tig_art_blit(&art_blit_info) != TIG_OK) {
        hrp_backdrop_destroy();
        return;
    }

    // Mirror the top-left quadrant into the other three.
    if (tig_video_buffer_lock(hrp_backdrop_video_buffer) == TIG_OK) {
        if (tig_video_buffer_data(hrp_backdrop_video_buffer, &vb_data) == TIG_OK
            && vb_data.pixels != NULL) {
            uint8_t* pixels = (uint8_t*)vb_data.pixels;
            bytes = vb_data.bpp / 8;
            if (vb_data.bpp == 32) {
                hrp_backdrop_flatten(pixels, vb_data.pitch, w, h);
            }
            for (y = 0; y < h; y++) {
                uint8_t* row = pixels + (size_t)y * vb_data.pitch;
                for (x = 0; x < w; x++) {
                    memcpy(row + (size_t)(2 * w - 1 - x) * bytes, row + (size_t)x * bytes, bytes);
                }
                memcpy(pixels + (size_t)(2 * h - 1 - y) * vb_data.pitch, row, (size_t)(2 * w) * bytes);
            }
        }
        tig_video_buffer_unlock(hrp_backdrop_video_buffer);
    }

    // Darker and a little warmer than the plaque, close to the HighRes patch's
    // backdrop, so the menu stays the focus.
    dst_rect.width = w * 2;
    dst_rect.height = h * 2;
    tig_video_buffer_tint(hrp_backdrop_video_buffer, &dst_rect, tig_color_make(150, 120, 120), TIG_VIDEO_BUFFER_TINT_MODE_MUL);

    tig_window_set_backdrop(hrp_backdrop_video_buffer);
}

static void hrp_backdrop_destroy(void)
{
    if (hrp_backdrop_video_buffer != NULL) {
        tig_window_set_backdrop(NULL);
        tig_video_buffer_destroy(hrp_backdrop_video_buffer);
        hrp_backdrop_video_buffer = NULL;
    }
}

void hrp_resize(GameResizeInfo* resize_info)
{
    hrp_iso_window_width = resize_info->window_rect.width;
    hrp_iso_window_height = resize_info->window_rect.height;
    hrp_iso_window_handle = resize_info->window_handle;

    // A resize recreates the iso window black; the map, if any, is redrawn
    // over this.
    if (hrp_backdrop_video_buffer != NULL) {
        tig_window_fill_backdrop(hrp_iso_window_handle, NULL);
    }
}

void hrp_apply(TigRect* rect, Gravity gravity)
{
    int dx;
    int dy;

    if ((gravity & GRAVITY_LEFT) != 0) {
        dx = 0;
    } else if ((gravity & GRAVITY_RIGHT) != 0) {
        dx = hrp_iso_window_width - 800;
    } else if ((gravity & GRAVITY_CENTER_HORIZONTAL) != 0) {
        dx = (hrp_iso_window_width - 800) / 2;
    }

    if ((gravity & GRAVITY_TOP) != 0) {
        dy = 0;
    } else if ((gravity & GRAVITY_BOTTOM) != 0) {
        dy = hrp_iso_window_height - 600;
    } else if ((gravity & GRAVITY_CENTER_VERTICAL) != 0) {
        dy = (hrp_iso_window_height - 600) / 2;
    }

    rect->x += dx;
    rect->y += dy;
}

void hrp_center(int* x, int* y)
{
    *x += (hrp_iso_window_width - 800) / 2;
    *y += (hrp_iso_window_height - 600) / 2;
}

int hrp_iso_window_width_get(void)
{
    return hrp_iso_window_width;
}

int hrp_iso_window_height_get(void)
{
    return hrp_iso_window_height;
}
