#include "game/weather.h"

#include <tig/art.h>
#include <tig/debug.h>
#include <tig/video.h>
#include <tig/window.h>

#include <tig/core.h>

#include "game/gamelib.h"
#include "game/highres_config.h"
#include "game/light.h"
#include "game/lit25d.h"
#include "game/location.h"
#include "game/map.h"
#include "game/obj.h"
#include "game/player.h"
#include "game/roof.h"
#include "game/sector.h"
#include "game/terrain.h"
#include "game/tile.h"
#include "game/timeevent.h"

#include <math.h>

// Local experiment: rain prototype. Drops live in world space (they scroll
// with the map), fall to a ground point picked when they spawn, and splash
// there. A drop is only drawn if its ground point is outdoors or on a
// visible roof, so it never rains inside houses.

#define WEATHER_MAX_DROPS 4000
#define WEATHER_SPLASH_TIME 0.12f
// A snowflake stays on the ground this long, fading.
#define WEATHER_SNOW_LIE_TIME 0.8f

typedef struct WeatherDrop {
    double gx; // ground point, world pixels
    double gy;
    float height; // above the ground point, pixels
    float speed; // pixels per second
    float length;
    int alpha; // 0..256
    float splash; // > 0 while splashing (seconds left); snow: lying
    float phase; // snow: sway phase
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
static void weather_sound_update(float intensity);
static void weather_sound_exit(void);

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
    weather_sound_exit();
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

// Climate of the world map region the player is in (its terrain type):
// how often and how hard it rains, how often there is morning fog, and how
// much dust the wind carries. Snowy regions get no rain (Stillwater, the
// northern mountains), deserts hardly any.
typedef struct WeatherClimate {
    float rain; // multiplies the rain forecast; 0 = never rains
    float fog; // chance of a foggy morning
    float dust;
    bool snow; // falls as snow
} WeatherClimate;

static WeatherClimate weather_climate(void)
{
    WeatherClimate c = { 1.0f, 0.33f, 1.0f, false };
    int64_t pc_obj = player_get_local_pc_obj();
    if (pc_obj == OBJ_HANDLE_NULL) {
        return c;
    }

    uint16_t tid = sub_4E87F0(sector_id_from_loc(obj_field_int64_get(pc_obj, OBJ_F_LOCATION)));
    if (tid == 0xFFFF) {
        return c;
    }

    switch (sub_4E8DC0(tid)) {
    case TERRAIN_TYPE_SNOW_PLAINS:
    case TERRAIN_TYPE_SNOWY_MOUNTAINS:
        // It snows instead, a little more often than it rains elsewhere.
        c.rain = 1.2f;
        c.dust = 0.0f;
        c.snow = true;
        break;
    case TERRAIN_TYPE_DESERT:
    case TERRAIN_TYPE_DESERT_ISLAND:
    case TERRAIN_TYPE_DESERT_MOUNTAINS:
    case TERRAIN_TYPE_SCORCHED_EARTH:
        c.rain = 0.15f;
        c.fog = 0.0f;
        c.dust = 3.0f;
        break;
    case TERRAIN_TYPE_SWAMPS:
        c.rain = 1.2f;
        c.fog = 0.66f;
        c.dust = 0.2f;
        break;
    case TERRAIN_TYPE_TROPICAL_JUNGLE:
    case TERRAIN_TYPE_TROPICAL_MOUNTAINS:
        c.rain = 1.4f;
        c.fog = 0.5f;
        c.dust = 0.3f;
        break;
    case TERRAIN_TYPE_PLAINS:
    case TERRAIN_TYPE_DEFORESTED:
        c.dust = 1.6f;
        break;
    default:
        break;
    }
    return c;
}

static WeatherClimate weather_here = { 1.0f, 0.33f, 1.0f, false };
// What the drops on screen are: snowflakes or raindrops.
static bool weather_drops_snow;

static int weather_config_mode(void)
{
    if (weather_mode < 0) {
        // ARCANUM_WEATHER (0-3) overrides the config for test runs, like
        // ARCANUM_LIT25D; it is not saved.
        const char* env = SDL_getenv("ARCANUM_WEATHER");
        weather_mode = env != NULL ? SDL_atoi(env) % 4 : highres_config_get()->weather;
    }
    return weather_mode;
}

// Weather is part of the 2.5D lighting: with the "2.5D Lighting" option off
// there is no rain, snow, fog, wet ground, weather dimming or rain sound.
static int weather_get_mode(void)
{
    return lit25d_enabled() ? weather_config_mode() : 0;
}

static float weather_target(void)
{
    switch (weather_get_mode()) {
    case 1: {
        float rain = weather_forecast() * weather_here.rain;
        return rain > 1.0f ? 1.0f : rain;
    }
    case 2:
        // "Always raining" (or snowing), wherever the climate has any.
        return weather_here.rain > 0.0f ? 1.0f : 0.0f;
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
    if (u > weather_here.fog) {
        return 0.0f;
    }

    float amount = 0.6f + u / weather_here.fog * 0.4f;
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

    float rain = weather_forecast() * weather_here.rain;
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
    drop->phase = weather_rand() * 6.2831853f;
    if (weather_drops_snow) {
        // Flakes drift down slowly; near ones are bigger and brighter.
        drop->speed = 90.0f + near * 110.0f;
        drop->length = near > 0.75f ? 2.0f : 1.0f;
        drop->alpha = 120 + (int)(near * 110.0f);
        if (initial) {
            drop->height = weather_rand() * top;
        }
    }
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
        weather_sound_update(0.0f);
        return false;
    }

    if (!map_is_valid() || map_current_map() != map_by_type(MAP_TYPE_START_MAP)) {
        weather_intensity = 0.0f;
        weather_wet = 0.0f;
        weather_fog_amount = 0.0f;
        weather_num_drops = 0;
        weather_set_dim(0);
        weather_sound_update(0.0f);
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

    weather_here = weather_climate();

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
    // Snow does not wet it.
    if (weather_intensity > 0.1f && !weather_here.snow) {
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
    float cloud = weather_intensity * (weather_here.snow ? 0.5f : 1.4f);
    if (cloud < weather_fog_amount * 0.5f) {
        cloud = weather_fog_amount * 0.5f;
    }
    weather_set_dim(((int)((cloud > 1.0f ? 1.0f : cloud) * 10.0f + 0.5f)) * 10);
    weather_sound_update(weather_here.snow ? 0.0f : weather_intensity);

    if (weather_intensity < 0.02f) {
        weather_num_drops = 0;
        weather_last_ns = now;
        return false;
    }

    return true;
}

// One snowflake: falls slowly, swaying, and lies on the ground for a moment.
static void weather_draw_flake(WeatherDrop* drop, uint32_t* pixels, int pitch, int gx, int gy, float dt, double ox, double oy, int view_w, int view_h, int clip_x0, int clip_y0, int clip_x1, int clip_y1, uint32_t r, uint32_t g, uint32_t b)
{
    int a = drop->alpha;

    if (drop->splash > 0.0f) {
        drop->splash -= dt;
        if (drop->splash <= 0.0f) {
            weather_spawn(drop, ox, oy, view_w, view_h, false);
            return;
        }
        a = (int)((float)a * drop->splash / WEATHER_SNOW_LIE_TIME * 0.6f);
    } else {
        drop->height -= drop->speed * dt;
        drop->phase += dt * (1.6f + drop->speed * 0.01f);
        if (drop->height <= 0.0f) {
            drop->height = 0.0f;
            drop->splash = WEATHER_SNOW_LIE_TIME;
        }
    }

    if (!drop->visible) {
        return;
    }

    // Sway and the wind's drift grow with the height above the ground.
    float sway = sinf(drop->phase) * (2.0f + drop->height * 0.03f);
    int px = gx + (int)(sway + weather_slant * 2.0f * drop->height);
    int py = gy - (int)drop->height;
    int size = (int)drop->length;

    for (int dy = 0; dy < size; dy++) {
        for (int dx = 0; dx < size; dx++) {
            int x = px + dx;
            int y = py + dy;
            if (x >= clip_x0 && x < clip_x1 && y >= clip_y0 && y < clip_y1) {
                weather_blend(&pixels[y * pitch + x], r, g, b, a);
            }
        }
    }
    // A soft rim on the big flakes.
    if (size > 1) {
        static const int rim[4][2] = { { -1, 0 }, { 2, 1 }, { 0, -1 }, { 1, 2 } };
        for (int k = 0; k < 4; k++) {
            int x = px + rim[k][0];
            int y = py + rim[k][1];
            if (x >= clip_x0 && x < clip_x1 && y >= clip_y0 && y < clip_y1) {
                weather_blend(&pixels[y * pitch + x], r, g, b, a / 3);
            }
        }
    }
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

    if (weather_drops_snow != weather_here.snow) {
        weather_drops_snow = weather_here.snow;
        weather_num_drops = 0;
    }

    int wanted = (int)((float)view_w * (float)view_h / (weather_drops_snow ? 260.0f : 700.0f) * weather_intensity);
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
    // Snow is whiter than rain.
    uint32_t rr = (uint32_t)((weather_drops_snow ? 245 : 205) * tig_color_get_red(ambient) / 255);
    uint32_t rg = (uint32_t)((weather_drops_snow ? 248 : 215) * tig_color_get_green(ambient) / 255);
    uint32_t rb = (uint32_t)((weather_drops_snow ? 255 : 230) * tig_color_get_blue(ambient) / 255);

    for (int index = 0; index < weather_num_drops; index++) {
        WeatherDrop* drop = &(weather_drops[index]);
        double sx = drop->gx + ox;
        double sy = drop->gy + oy;

        // Scrolled out of view: start again somewhere on screen.
        if (sx < -96.0 || sx > (double)(view_w + 96) || sy < -32.0 || sy > (double)view_h * 1.7) {
            weather_spawn(drop, ox, oy, view_w, view_h, true);
            continue;
        }

        if (weather_drops_snow) {
            weather_draw_flake(drop, pixels, pitch, view_x + (int)sx, view_y + (int)sy, dt, ox, oy, view_w, view_h, clip_x0, clip_y0, clip_x1, clip_y1, rr, rg, rb);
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

    weather_mode = (weather_config_mode() + 1) % 4;
    highres_config_save_int("Weather", weather_mode);
    tig_debug_printf("Weather: %s\n", names[weather_mode]);
}

// Rain sound, synthesized (the game has none): band-limited noise for the
// wash, a low rumble, and single drops ticking on things. It plays on its own
// SDL audio stream, follows the rain and the effects volume, and is muffled
// while the player is indoors.

#define WEATHER_AUDIO_RATE 44100
#define WEATHER_AUDIO_VOICES 48
// Single drop ticks (sine pings) sounded synthetic: off.
#define WEATHER_AUDIO_DROPS 0.0f

typedef struct WeatherDropVoice {
    float amp;
    float decay;
    float phase;
    float step;
    float pan;
} WeatherDropVoice;

typedef struct WeatherAudio {
    uint32_t rng;
    float gain; // smoothed
    float muffle; // smoothed, 0 open .. 1 indoors
    float intensity; // smoothed
    float lp_hi[2];
    float lp_lo[2];
    float lp_wash[2];
    float lp_rumble[2];
    float lp_out[2];
    float swell;
    float swell_target;
    int swell_count;
    WeatherDropVoice voices[WEATHER_AUDIO_VOICES];
} WeatherAudio;

static SDL_AudioStream* weather_audio_stream;
static bool weather_audio_failed;
static WeatherAudio weather_audio;
// Written by the game thread, read by the audio thread (x 10000).
static SDL_AtomicInt weather_audio_gain_target;
static SDL_AtomicInt weather_audio_muffle_target;
static SDL_AtomicInt weather_audio_intensity_target;

static inline float weather_audio_noise(WeatherAudio* a)
{
    a->rng ^= a->rng << 13;
    a->rng ^= a->rng >> 17;
    a->rng ^= a->rng << 5;
    return (float)(a->rng >> 8) / 8388608.0f - 1.0f;
}

static inline float weather_audio_unit(WeatherAudio* a)
{
    return 0.5f * (weather_audio_noise(a) + 1.0f);
}

static inline float weather_audio_coef(float hz)
{
    return 1.0f - expf(-6.2831853f * hz / (float)WEATHER_AUDIO_RATE);
}

static void SDLCALL weather_audio_callback(void* userdata, SDL_AudioStream* stream, int additional_amount, int total_amount)
{
    WeatherAudio* a = (WeatherAudio*)userdata;
    float buf[1024];
    (void)total_amount;

    // Silent while the game is in the background, like its own sounds.
    float gain_t = tig_get_active() ? (float)SDL_GetAtomicInt(&weather_audio_gain_target) / 10000.0f : 0.0f;
    float muffle_t = (float)SDL_GetAtomicInt(&weather_audio_muffle_target) / 10000.0f;
    float inten_t = (float)SDL_GetAtomicInt(&weather_audio_intensity_target) / 10000.0f;
    const float smooth = 1.0f / (0.4f * WEATHER_AUDIO_RATE);
    const float c_lo = weather_audio_coef(350.0f);
    const float c_wash = weather_audio_coef(900.0f);
    const float c_rumble = weather_audio_coef(140.0f);

    while (additional_amount > 0) {
        int frames = additional_amount / (int)(2 * sizeof(float));
        if (frames > 512) {
            frames = 512;
        }
        if (frames <= 0) {
            break;
        }

        float c_hi = weather_audio_coef(7000.0f - 5800.0f * a->muffle);
        float c_out = weather_audio_coef(16000.0f - 15200.0f * a->muffle);
        float drop_rate = (35.0f + 260.0f * a->intensity) / (float)WEATHER_AUDIO_RATE;
        float hiss_level = 0.20f + 0.80f * a->intensity;

        for (int i = 0; i < frames; i++) {
            a->gain += (gain_t - a->gain) * smooth;
            a->muffle += (muffle_t - a->muffle) * smooth;
            a->intensity += (inten_t - a->intensity) * smooth;

            // Slow swells, as gusts carry the rain.
            if (--a->swell_count <= 0) {
                a->swell_target = 0.75f + 0.5f * weather_audio_unit(a);
                a->swell_count = WEATHER_AUDIO_RATE / 2 + (int)(weather_audio_unit(a) * WEATHER_AUDIO_RATE);
            }
            a->swell += (a->swell_target - a->swell) * (1.0f / WEATHER_AUDIO_RATE);

            if (WEATHER_AUDIO_DROPS > 0.0f && weather_audio_unit(a) < drop_rate) {
                for (int v = 0; v < WEATHER_AUDIO_VOICES; v++) {
                    WeatherDropVoice* d = &(a->voices[v]);
                    if (d->amp < 0.002f) {
                        float hz = 1400.0f + 4200.0f * weather_audio_unit(a);
                        d->amp = 0.08f + 0.32f * weather_audio_unit(a) * weather_audio_unit(a);
                        d->decay = expf(-1.0f / ((0.002f + 0.006f * weather_audio_unit(a)) * WEATHER_AUDIO_RATE));
                        d->phase = 0.0f;
                        d->step = 6.2831853f * hz / (float)WEATHER_AUDIO_RATE;
                        d->pan = weather_audio_unit(a);
                        break;
                    }
                }
            }

            float drops[2] = { 0.0f, 0.0f };
            for (int v = 0; v < WEATHER_AUDIO_VOICES; v++) {
                WeatherDropVoice* d = &(a->voices[v]);
                if (d->amp >= 0.002f) {
                    float x = d->amp * sinf(d->phase);
                    d->phase += d->step;
                    d->step *= 0.99995f; // a slight downward chirp
                    d->amp *= d->decay;
                    drops[0] += x * (1.0f - d->pan);
                    drops[1] += x * d->pan;
                }
            }

            for (int ch = 0; ch < 2; ch++) {
                float n = weather_audio_noise(a);
                a->lp_hi[ch] += (n - a->lp_hi[ch]) * c_hi;
                a->lp_lo[ch] += (a->lp_hi[ch] - a->lp_lo[ch]) * c_lo;
                float hiss = a->lp_hi[ch] - a->lp_lo[ch];
                a->lp_wash[ch] += (n - a->lp_wash[ch]) * c_wash;
                a->lp_rumble[ch] += (n - a->lp_rumble[ch]) * c_rumble;
                float sig = hiss * 0.55f * hiss_level * a->swell
                    + a->lp_wash[ch] * 0.35f * a->intensity * a->swell
                    + a->lp_rumble[ch] * (0.6f + 1.2f * a->muffle) * a->intensity
                    + drops[ch] * (1.0f - 0.6f * a->muffle) * WEATHER_AUDIO_DROPS;
                a->lp_out[ch] += (sig - a->lp_out[ch]) * c_out;
                float out = a->lp_out[ch] * a->gain;
                buf[i * 2 + ch] = out > 1.0f ? 1.0f : (out < -1.0f ? -1.0f : out);
            }
        }

        SDL_PutAudioStreamData(stream, buf, frames * (int)(2 * sizeof(float)));
        additional_amount -= frames * (int)(2 * sizeof(float));
    }
}

static void weather_sound_update(float intensity)
{
    float gain = 0.0f;
    float muffle = 0.0f;

    if (intensity > 0.0f && tig_get_active()) {
        int volume = settings_get_value(&settings, EFFECTS_VOLUME_KEY);
        gain = powf(intensity, 0.7f) * (float)volume / 10.0f * 0.15f;

        int64_t pc = player_get_local_pc_obj();
        if (pc != OBJ_HANDLE_NULL) {
            int64_t loc = obj_field_int64_get(pc, OBJ_F_LOCATION);
            if (tig_art_tile_id_type_get(tile_art_id_at(loc)) == 0) {
                muffle = 1.0f;
                gain *= 0.8f; // about as loud as before indoors, just duller
            }
        }
    }

    if (gain > 0.0f && weather_audio_stream == NULL && !weather_audio_failed) {
        SDL_AudioSpec spec;
        spec.format = SDL_AUDIO_F32;
        spec.channels = 2;
        spec.freq = WEATHER_AUDIO_RATE;
        SDL_memset(&weather_audio, 0, sizeof(weather_audio));
        weather_audio.rng = 0x2545F491u;
        weather_audio.swell = 1.0f;
        weather_audio_stream = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, weather_audio_callback, &weather_audio);
        if (weather_audio_stream == NULL) {
            tig_debug_printf("Weather: no rain sound: %s\n", SDL_GetError());
            weather_audio_failed = true;
        } else {
            SDL_ResumeAudioStreamDevice(weather_audio_stream);
        }
    }

    SDL_SetAtomicInt(&weather_audio_gain_target, (int)(gain * 10000.0f));
    SDL_SetAtomicInt(&weather_audio_muffle_target, (int)(muffle * 10000.0f));
    SDL_SetAtomicInt(&weather_audio_intensity_target, (int)(intensity * 10000.0f));
}

static void weather_sound_exit(void)
{
    if (weather_audio_stream != NULL) {
        SDL_DestroyAudioStream(weather_audio_stream);
        weather_audio_stream = NULL;
    }
    SDL_SetAtomicInt(&weather_audio_gain_target, 0);
}

float weather_dust(void)
{
    if (!map_is_valid() || map_current_map() != map_by_type(MAP_TYPE_START_MAP)) {
        return 0.0f;
    }
    return weather_climate().dust;
}
