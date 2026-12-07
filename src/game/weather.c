#include "game/weather.h"

#include <tig/art.h>
#include <tig/debug.h>
#include <tig/video.h>
#include <tig/window.h>

#include "game/highres_config.h"
#include "game/light.h"
#include "game/location.h"
#include "game/map.h"
#include "game/roof.h"
#include "game/tile.h"
#include "game/timeevent.h"

#include <math.h>

// Local experiment: rain prototype. Drops live in world space (they scroll
// with the map), fall to a ground point picked when they spawn, and splash
// there. A drop is only drawn if its ground point is outdoors or on a
// visible roof, so it never rains inside houses.

#define WEATHER_MAX_DROPS 4000
#define WEATHER_SPLASH_TIME 0.12f

typedef struct WeatherDrop {
    double gx; // ground point, world pixels
    double gy;
    float height; // above the ground point, pixels
    float speed; // pixels per second
    float length;
    int alpha; // 0..256
    float splash; // > 0 while splashing (seconds left)
    bool visible;
} WeatherDrop;

static tig_window_handle_t weather_window = TIG_WINDOW_HANDLE_INVALID;
static WeatherDrop weather_drops[WEATHER_MAX_DROPS];
static int weather_num_drops;
static float weather_intensity; // 0..1, follows the target smoothly
static Uint64 weather_last_ns;
static uint32_t weather_rng = 0x9E3779B9u;
static int weather_dim = -1;
static float weather_wet;
static float weather_fog_amount; // 0..1, follows the target smoothly
static int weather_mode = -1; // config value, or set by weather_cycle

// Wind: horizontal drift per pixel of fall.
static const float weather_slant = -0.14f;

static bool weather_overlay(uint32_t* pixels, int pitch, int width, int height);

static float weather_rand(void)
{
    weather_rng ^= weather_rng << 13;
    weather_rng ^= weather_rng >> 17;
    weather_rng ^= weather_rng << 5;
    return (float)(weather_rng & 0xFFFFFF) / (float)0x1000000;
}

bool weather_init(tig_window_handle_t iso_window_handle)
{
    weather_window = iso_window_handle;
    weather_num_drops = 0;
    weather_intensity = 0.0f;
    weather_last_ns = 0;
    tig_video_set_world_overlay(weather_overlay);
    return true;
}

void weather_exit(void)
{
    tig_video_set_world_overlay(NULL);
    weather_window = TIG_WINDOW_HANDLE_INVALID;
    weather_num_drops = 0;
}

void weather_resize(tig_window_handle_t iso_window_handle)
{
    weather_window = iso_window_handle;
    weather_num_drops = 0;
}

// Rain amount for a 4-hour block of game time: about one block in four is
// rainy, with its own strength.
static float weather_block(int index)
{
    uint32_t h = (uint32_t)index * 2654435761u;
    h ^= h >> 15;
    h *= 0x2C1B3C6Du;
    h ^= h >> 12;
    h *= 0x297A2D39u;
    h ^= h >> 15;

    float u = (float)(h & 0xFFFF) / 65535.0f;
    if (u < 0.75f) {
        return 0.0f;
    }
    return 0.45f + (u - 0.75f) / 0.25f * 0.55f;
}

static float weather_forecast(void)
{
    int day = datetime_get_day_since_reference_date();
    int hour = datetime_current_hour();
    int minute = datetime_current_minute();
    int index = day * 6 + hour / 4;
    float p = (float)((hour % 4) * 60 + minute) / 240.0f;

    // Blend into the next block over its last quarter.
    float t = p < 0.75f ? 0.0f : (p - 0.75f) / 0.25f;
    t = t * t * (3.0f - 2.0f * t);

    float a = weather_block(index);
    float b = weather_block(index + 1);
    return a + (b - a) * t;
}

static int weather_get_mode(void)
{
    if (weather_mode < 0) {
        weather_mode = highres_config_get()->weather;
    }
    return weather_mode;
}

static float weather_target(void)
{
    switch (weather_get_mode()) {
    case 1:
        return weather_forecast();
    case 2:
        return 1.0f;
    default:
        return 0.0f;
    }
}

// Morning fog on about one day in three: it gathers after 2:00, is thickest
// around dawn and lifts by 10:00. Not while it rains.
static float weather_fog_forecast(void)
{
    int day = datetime_get_day_since_reference_date();
    float t = (float)datetime_current_hour() + (float)datetime_current_minute() / 60.0f;

    uint32_t h = (uint32_t)day * 0x9E3779B1u + 0x7F4A7C15u;
    h ^= h >> 16;
    h *= 0x85EBCA6Bu;
    h ^= h >> 13;
    float u = (float)(h & 0xFFFF) / 65535.0f;
    if (u > 0.33f) {
        return 0.0f;
    }

    float amount = 0.6f + u / 0.33f * 0.4f;
    float k;
    if (t < 2.0f || t > 10.0f) {
        k = 0.0f;
    } else if (t < 5.0f) {
        k = (t - 2.0f) / 3.0f;
    } else if (t < 7.5f) {
        k = 1.0f;
    } else {
        k = 1.0f - (t - 7.5f) / 2.5f;
    }
    k = k * k * (3.0f - 2.0f * k);

    float rain = weather_forecast();
    return amount * k * (rain > 0.0f ? 0.0f : 1.0f);
}

static float weather_fog_target(void)
{
    switch (weather_get_mode()) {
    case 1:
        return weather_fog_forecast();
    case 3:
        return 1.0f;
    default:
        return 0.0f;
    }
}

static void weather_set_dim(int dim)
{
    if (dim != weather_dim) {
        weather_dim = dim;
        light_set_weather_dim(dim);
    }
}

// Screen position of the world origin (window coords).
static void weather_origin(double* ox, double* oy)
{
    int64_t sx;
    int64_t sy;

    location_xy(location_make(0, 0), &sx, &sy);
    *ox = (double)sx;
    *oy = (double)sy;
}

static bool weather_outdoor(int64_t wx, int64_t wy)
{
    int64_t loc;

    if (!location_at(wx, wy, &loc)) {
        return false;
    }

    if (tig_art_tile_id_type_get(tile_art_id_at(loc)) != 0) {
        return true;
    }

    // Indoor tile: rain only lands on its roof while the roof is shown.
    return roof_is_covered_loc(loc, false);
}

static void weather_spawn(WeatherDrop* drop, double ox, double oy, int width, int height, bool initial)
{
    float top = (float)height * 0.35f + weather_rand() * (float)height * 0.25f;
    float sx = -48.0f + weather_rand() * (float)(width + 96);
    float sy = weather_rand() * ((float)height + top);
    float near = weather_rand();

    drop->gx = (double)sx - ox;
    drop->gy = (double)sy - oy;
    drop->height = initial ? weather_rand() * top : top;
    drop->speed = 950.0f + near * 550.0f;
    drop->length = 10.0f + near * 16.0f;
    drop->alpha = 60 + (int)(near * 70.0f);
    drop->splash = 0.0f;
    drop->visible = weather_outdoor((int64_t)sx, (int64_t)sy);
}

static inline void weather_blend(uint32_t* p, uint32_t r, uint32_t g, uint32_t b, int a)
{
    uint32_t c = *p;
    uint32_t cr = (c >> 16) & 0xFF;
    uint32_t cg = (c >> 8) & 0xFF;
    uint32_t cb = c & 0xFF;
    cr += (uint32_t)(((int)r - (int)cr) * a / 256);
    cg += (uint32_t)(((int)g - (int)cg) * a / 256);
    cb += (uint32_t)(((int)b - (int)cb) * a / 256);
    *p = (cr << 16) | (cg << 8) | cb;
}

static bool weather_query(int width, int height)
{
    TigWindowData window_data;

    if (weather_window == TIG_WINDOW_HANDLE_INVALID || weather_get_mode() == 0) {
        weather_set_dim(0);
        return false;
    }

    if (!map_is_valid() || map_current_map() != map_by_type(MAP_TYPE_START_MAP)) {
        weather_intensity = 0.0f;
        weather_wet = 0.0f;
        weather_fog_amount = 0.0f;
        weather_num_drops = 0;
        weather_set_dim(0);
        return false;
    }

    // A full-screen interface window (inventory, menus) hides the world.
    if (tig_window_top_fullscreen(width, height) != weather_window
        || tig_window_data(weather_window, &window_data) != TIG_OK) {
        weather_last_ns = 0;
        return false;
    }

    Uint64 now = SDL_GetTicksNS();
    float dt = weather_last_ns != 0 ? (float)(now - weather_last_ns) / 1e9f : 0.0f;
    if (dt > 0.05f) {
        dt = 0.05f;
    }

    // Ease towards the forecast over ~10 seconds.
    float target = weather_target();
    float step = dt * 0.1f;
    if (weather_intensity < target) {
        weather_intensity = weather_intensity + step < target ? weather_intensity + step : target;
    } else if (weather_intensity > target) {
        weather_intensity = weather_intensity - step > target ? weather_intensity - step : target;
    }

    // Fog rolls in and lifts over ~20 seconds.
    float fog_target = weather_fog_target();
    float fog_step = dt * 0.05f;
    if (weather_fog_amount < fog_target) {
        weather_fog_amount = weather_fog_amount + fog_step < fog_target ? weather_fog_amount + fog_step : fog_target;
    } else if (weather_fog_amount > fog_target) {
        weather_fog_amount = weather_fog_amount - fog_step > fog_target ? weather_fog_amount - fog_step : fog_target;
    }

    // The ground soaks in ~20 s of real rain and dries over a few minutes.
    if (weather_intensity > 0.1f) {
        weather_wet += dt * 0.05f * weather_intensity;
    } else {
        weather_wet -= dt * 0.006f;
    }
    if (weather_wet < 0.0f) {
        weather_wet = 0.0f;
    } else if (weather_wet > 1.0f) {
        weather_wet = 1.0f;
    }

    // Clouds come before the rain; steps of 10 keep ambient redraws rare.
    float cloud = weather_intensity * 1.4f;
    if (cloud < weather_fog_amount * 0.5f) {
        cloud = weather_fog_amount * 0.5f;
    }
    weather_set_dim(((int)((cloud > 1.0f ? 1.0f : cloud) * 10.0f + 0.5f)) * 10);

    if (weather_intensity < 0.02f) {
        weather_num_drops = 0;
        weather_last_ns = now;
        return false;
    }

    return true;
}

static bool weather_overlay(uint32_t* pixels, int pitch, int width, int height)
{
    TigWindowData window_data;

    if (pixels == NULL) {
        return weather_query(width, height);
    }

    if (tig_window_data(weather_window, &window_data) != TIG_OK) {
        return false;
    }

    Uint64 now = SDL_GetTicksNS();
    float dt = weather_last_ns != 0 ? (float)(now - weather_last_ns) / 1e9f : 0.0f;
    if (dt > 0.05f) {
        dt = 0.05f;
    }
    weather_last_ns = now;

    int view_x = window_data.rect.x;
    int view_y = window_data.rect.y;
    int view_w = window_data.rect.width;
    int view_h = window_data.rect.height;
    int clip_x0 = view_x < 0 ? 0 : view_x;
    int clip_y0 = view_y < 0 ? 0 : view_y;
    int clip_x1 = view_x + view_w < width ? view_x + view_w : width;
    int clip_y1 = view_y + view_h < height ? view_y + view_h : height;

    double ox;
    double oy;
    weather_origin(&ox, &oy);

    int wanted = (int)((float)view_w * (float)view_h / 700.0f * weather_intensity);
    if (wanted > WEATHER_MAX_DROPS) {
        wanted = WEATHER_MAX_DROPS;
    }
    while (weather_num_drops < wanted) {
        weather_spawn(&(weather_drops[weather_num_drops++]), ox, oy, view_w, view_h, true);
    }
    if (weather_num_drops > wanted) {
        weather_num_drops = wanted;
    }

    // Drops pick up the outdoor light, so night rain is dark.
    tig_color_t ambient = light_get_outdoor_color();
    uint32_t rr = (uint32_t)(205 * tig_color_get_red(ambient) / 255);
    uint32_t rg = (uint32_t)(215 * tig_color_get_green(ambient) / 255);
    uint32_t rb = (uint32_t)(230 * tig_color_get_blue(ambient) / 255);

    for (int index = 0; index < weather_num_drops; index++) {
        WeatherDrop* drop = &(weather_drops[index]);
        double sx = drop->gx + ox;
        double sy = drop->gy + oy;

        // Scrolled out of view: start again somewhere on screen.
        if (sx < -96.0 || sx > (double)(view_w + 96) || sy < -32.0 || sy > (double)view_h * 1.7) {
            weather_spawn(drop, ox, oy, view_w, view_h, true);
            continue;
        }

        if (drop->splash > 0.0f) {
            drop->splash -= dt;
            if (drop->splash <= 0.0f) {
                weather_spawn(drop, ox, oy, view_w, view_h, false);
                continue;
            }
        } else {
            drop->height -= drop->speed * dt;
            if (drop->height <= 0.0f) {
                drop->height = 0.0f;
                drop->splash = WEATHER_SPLASH_TIME;
            }
        }

        if (!drop->visible) {
            continue;
        }

        int gx = view_x + (int)sx;
        int gy = view_y + (int)sy;

        if (drop->splash > 0.0f) {
            // A small ring of spray flattening out.
            int a = (int)((float)drop->alpha * drop->splash / WEATHER_SPLASH_TIME);
            int spread = 1 + (int)((1.0f - drop->splash / WEATHER_SPLASH_TIME) * 3.0f);
            int pts[4][2] = { { -spread, 0 }, { spread, 0 }, { 0, -1 }, { -spread / 2, -1 } };
            for (int k = 0; k < 4; k++) {
                int px = gx + pts[k][0];
                int py = gy + pts[k][1];
                if (px >= clip_x0 && px < clip_x1 && py >= clip_y0 && py < clip_y1) {
                    weather_blend(&pixels[py * pitch + px], rr, rg, rb, a);
                }
            }
            continue;
        }

        // Streak from the tail (up the path) to the head.
        float hx = (float)gx + weather_slant * drop->height;
        float hy = (float)gy - drop->height;
        int steps = (int)drop->length;
        for (int k = 0; k <= steps; k++) {
            float t = (float)k / (float)steps; // 0 tail .. 1 head
            int px = (int)(hx + weather_slant * drop->length * (1.0f - t));
            int py = (int)(hy - drop->length * (1.0f - t));
            if (px < clip_x0 || px >= clip_x1 || py < clip_y0 || py >= clip_y1) {
                continue;
            }
            weather_blend(&pixels[py * pitch + px], rr, rg, rb, (int)((float)drop->alpha * (0.25f + 0.75f * t)));
        }
    }

    return true;
}

float weather_wetness(void)
{
    if (weather_get_mode() == 0) {
        return 0.0f;
    }
    return weather_wet;
}

float weather_fog(void)
{
    if (weather_get_mode() == 0) {
        return 0.0f;
    }
    return weather_fog_amount;
}

void weather_world_offset(float wx, float wy, float* x, float* y)
{
    double ox;
    double oy;

    weather_origin(&ox, &oy);
    double fx = fmod((double)wx - ox, 4096.0);
    double fy = fmod((double)wy - oy, 4096.0);
    *x = (float)(fx < 0.0 ? fx + 4096.0 : fx);
    *y = (float)(fy < 0.0 ? fy + 4096.0 : fy);
}

void weather_cycle(void)
{
    static const char* names[] = { "off", "changing", "rain", "fog" };

    weather_mode = (weather_get_mode() + 1) % 4;
    highres_config_save_int("Weather", weather_mode);
    tig_debug_printf("Weather: %s\n", names[weather_mode]);
}
