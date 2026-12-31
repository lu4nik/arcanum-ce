// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
layout(set = 2, binding = 0) uniform sampler2D u_color;
layout(set = 2, binding = 1) uniform usampler2D u_gbuf;
layout(set = 2, binding = 2) uniform sampler2D u_geo;
layout(std140, set = 3, binding = 0) uniform LitUniforms {
    ivec4 u_rect;     // G-buffer x, y, w, h on screen
    vec4 u_sundir;    // xyz = towards the sun, w = trace length
    vec4 u_grade;     // xyz = outdoor colour grade, w = wet ground (rain)
    vec4 u_params;    // x = ambient, y = sun, z = time (s), w = night
    ivec4 u_iparams;  // x = origin, y = mode, z = lights | shadowed lights << 8
    vec4 u_hd;        // HD tiles: x, y = a tile's top-left (G-buffer), z = scale, w = layers
    vec4 u_lpos[64];  // x, y (G-buffer), z, radius
    vec4 u_lcol[64];  // rgb, a = flicker + 1 (visible flame) + 2 (in a building)
    vec4 u_weather;   // x = fog, yz = world offset of the view (mod 4096), w = candles
    vec4 u_candle[64]; // xy = wick (G-buffer), z = foot of the stand, w = seed
    vec4 u_air;       // x = smog, y = chimneys, z = blue to red of the hour's tint
    vec4 u_stack[16]; // xy = mouth, z = seed, w = strength
};
#define u_origin u_iparams.x
#define u_mode u_iparams.y
#define u_num_lights (u_iparams.z & 255)
// Lights are sorted by importance on the CPU; only the first ones cast
// shadows (each shadowed light costs two ray marches per pixel).
#define u_num_shadowed (u_iparams.z >> 8)
#define u_skip u_iparams.w
#define u_ambient u_params.x
#define u_sun u_params.y
#define u_time u_params.z
#define u_night u_params.w
#define u_wet u_grade.w
#define u_fog u_weather.x
#define u_smog u_air.x

layout(location = 0) out vec4 frag;

const uint NONE = 0xFFFFFFFFu;
const float ROOF_H = 110.0;
const float THICK = 14.0;

uint code_at(ivec2 q) {
    if (q.x < 0 || q.y < 0 || q.x >= u_rect.z || q.y >= u_rect.w) return NONE;
    return texelFetch(u_gbuf, q, 0).r & 0xFFFFFFu;
}
uint cls_of(uint c) { return (c >> 16) & 15u; }
// Shows through a roof faded away (top bit, set by the CPU; not on characters).
bool roofed_at(ivec2 q) {
    if (q.x < 0 || q.y < 0 || q.x >= u_rect.z || q.y >= u_rect.w) return false;
    uint r = texelFetch(u_gbuf, q, 0).r;
    return r != NONE && (r >> 31) != 0u && ((r >> 16) & 15u) != 2u;
}

vec3 world_at(ivec2 q) {
    vec4 g = texelFetch(u_geo, q, 0);
    return vec3(float(q.x), g.r * 2.0, g.g);
}
float ign(vec2 p) { return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715)))); }
ivec2 project(vec3 w) { return ivec2(floor(vec2(w.x, w.y * 0.5 - w.z) + 0.5)); }

// Class of the pixel being lit; walls don't shade themselves through their
// neighbouring pieces.
uint g_rcls;
// Shadow strength of an occluder: small objects (grass, little bushes)
// cast fainter shadows, set per sprite by the CPU from its height.
float occluder_weight(uint c, uint cls) {
    if (cls != 1u) return 1.0;
    uint w = (c >> 22) & 3u;
    return w == 0u ? 1.0 : (w == 1u ? 0.8 : (w == 2u ? 0.5 : 0.25));
}
// Leaves and grass (green or yellow-green, not grey rock or brown wood) let
// some light through: they shade less than solid things.
float leaf_of(vec3 c) {
    return smoothstep(0.12, 0.3, (c.g - c.b) / max(c.g, 0.03)) * smoothstep(0.78, 0.9, c.g / max(c.r, 0.01));
}
// Around the spot too: the dark strokes inside a tuft belong to it.
float leaf_at(ivec2 q) {
    ivec2 p = q + u_rect.xy;
    return max(leaf_of(texelFetch(u_color, p, 0).rgb),
        max(leaf_of(texelFetch(u_color, p + ivec2(2, 1), 0).rgb), leaf_of(texelFetch(u_color, p - ivec2(2, 1), 0).rgb)));
}
float trace(vec3 from, vec3 to, uint self_code, int steps, float j) {
    float occ = 0.0;
    bool raised = from.z > 0.5;
    // A wall is a thin plane: a ray can step over it between two samples.
    // Seeing the same wall in front of one sample and behind the next is a
    // hit too.
    float prev_d = 0.0;
    uint prev_wall = NONE;
    // Exact test where the ray reaches roof height: if a roof (drawn or
    // faded) covers that spot, the house is in the way. This follows the
    // roof's outline instead of the coarse steps below.
    vec3 dv = to - from;
    if (g_rcls != 3u && from.z < ROOF_H - 8.0 && dv.z > 0.0) {
        float tr = (ROOF_H - 6.0 - from.z) / dv.z;
        if (tr > 0.0 && tr < 1.0) {
            vec3 sr = from + dv * tr;
            ivec2 rp = project(vec3(sr.xy, ROOF_H));
            uint rc = code_at(rp);
            if (rc != NONE && (cls_of(rc) == 4u || roofed_at(rp))) return 0.0;
        }
    }
    for (int i = 1; i < steps; i++) {
        float t = (float(i) + j - 0.5) / float(steps);
        vec3 s = mix(from, to, t);
        ivec2 sp = project(s);
        uint c = code_at(sp);
        if (c == NONE || c == self_code) { prev_wall = NONE; continue; }
        uint cls = cls_of(c);
        // Under a roof (drawn, or faded away with the player inside): inside
        // the building, if the roof also covers the ground point below.
        if ((cls == 4u || roofed_at(sp)) && s.z < ROOF_H - 4.0 && g_rcls != 3u) {
            ivec2 rp = project(vec3(s.xy, ROOF_H));
            uint rc = code_at(rp);
            if (rc != NONE && (cls_of(rc) == 4u || roofed_at(rp))) { occ = 1.0; break; }
        }
        if (cls == 4u) { prev_wall = NONE; continue; }
        if (cls == 0u || cls == 15u) { prev_wall = NONE; continue; }
        vec3 o = world_at(sp);
        if (g_rcls == 3u && cls == 3u && length(o.xy - from.xy) < 90.0) { prev_wall = NONE; continue; }
        if (raised && abs(o.y - from.y) < (cls == 1u ? 46.0 : 16.0)) { prev_wall = NONE; continue; }
        float d = o.y - s.y;
        float dy = abs(d);
        float th = cls == 3u ? THICK * 1.6 : THICK;
        float hit = 1.0 - smoothstep(th * 0.4, th, dy);
        if (cls == 3u) {
            uint wc = c & 0xFFFFu;
            // Same facade: wall pieces next to each other have close anchors.
            int da = int((wc - prev_wall) & 0xFFFFu);
            bool same = prev_wall != NONE && min(da, 65536 - da) < 40;
            if (same && (d > 0.0) != (prev_d > 0.0) && abs(d - prev_d) < 120.0) hit = 1.0;
            prev_wall = wc;
            prev_d = d;
        } else {
            prev_wall = NONE;
        }
        if (cls == 1u) hit *= 1.0 - 0.6 * leaf_at(sp);
        occ = max(occ, hit * occluder_weight(c, cls));
        if (occ >= 1.0) break;
    }
    return 1.0 - occ;
}

bool g_contact = false;
float solid_at(vec3 s, uint self_code) {
    ivec2 sp = project(s);
    uint c = code_at(sp);
    if (c == NONE || c == self_code) return 0.0;
    uint cls = cls_of(c);
    if (cls == 0u || cls == 4u || cls == 15u) return 0.0;
    if (g_rcls == 3u && cls == 3u) return 0.0;
    vec3 o = world_at(sp);
    // Natural rock (caves) has rubble at its foot: no dark seam there.
    float k = (cls == 3u && ((c >> 22) & 1u) != 0u) ? (g_contact ? 0.0 : 0.4) : 1.0;
    // Grass tufts and small plants hardly darken the ground around them.
    if (cls == 1u) { float ow = occluder_weight(c, cls); k *= ow * ow * (1.0 - 0.7 * leaf_at(sp)); }
    return k * (1.0 - smoothstep(THICK * 0.6, THICK * 1.4, abs(o.y - s.y)));
}
float ambient_occlusion(vec3 w, uint self_code, float j) {
    float occ = 0.0;
    for (int k = 0; k < 8; k++) {
        float a = (float(k) + j) * 0.785398;
        vec2 d = vec2(cos(a), sin(a));
        occ += solid_at(w + vec3(d * 14.0, 6.0), self_code);
        occ += 0.6 * solid_at(w + vec3(d * 30.0, 14.0), self_code);
    }
    return clamp(occ / 12.8, 0.0, 1.0);
}

// Contact shadow: a tight, dark ring of occlusion right where walls and
// things meet the ground (the wide AO above is too soft to ground them).
float contact_occlusion(vec3 w, uint self_code, float j) {
    float occ = 0.0;
    g_contact = true;
    for (int k = 0; k < 8; k++) {
        float a = (float(k) + j) * 0.785398;
        vec2 d = vec2(cos(a), sin(a));
        occ += solid_at(w + vec3(d * 4.0, 2.0), self_code);
        occ += 0.7 * solid_at(w + vec3(d * 9.0, 3.0), self_code);
    }
    g_contact = false;
    return clamp(occ / 9.0, 0.0, 1.0);
}

// Value noise that repeats every `period` cells (the view's world offset is
// passed mod 4096, so the pattern must tile at that size).
float fog_hash(vec2 c, float period) {
    c = mod(c, period);
    return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
float fog_noise(vec2 p, float period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = fog_hash(i, period);
    float b = fog_hash(i + vec2(1.0, 0.0), period);
    float c = fog_hash(i + vec2(0.0, 1.0), period);
    float d = fog_hash(i + vec2(1.0, 1.0), period);
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fog_noise2(vec2 p, vec2 period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    vec2 k = vec2(127.1, 311.7);
    float a = fract(sin(dot(mod(i, period), k)) * 43758.5453);
    float b = fract(sin(dot(mod(i + vec2(1.0, 0.0), period), k)) * 43758.5453);
    float c = fract(sin(dot(mod(i + vec2(0.0, 1.0), period), k)) * 43758.5453);
    float d = fract(sin(dot(mod(i + vec2(1.0, 1.0), period), k)) * 43758.5453);
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
// Mist lies in long wisps that slide past each other, thinning out and
// gathering again. 0..1.
float fog_wisps(vec2 pw, float t) {
    float swell = fog_noise(pw / 256.0 + vec2(t * 0.012, 0.0), 16.0) - 0.5;
    float curl = fog_noise((pw + vec2(t * 5.0, 0.0)) / 64.0, 64.0) - 0.5;
    float y = pw.y + 70.0 * swell + 16.0 * curl;
    // Broad soft streaks of two sizes over a thin veil; no ridges, they read
    // as hard-edged ribbons.
    float a = fog_noise2(vec2((pw.x + t * 11.0) / 256.0, y / 64.0), vec2(16.0, 64.0));
    float b = fog_noise2(vec2((pw.x + t * 6.0) / 128.0, y / 32.0 + 40.0), vec2(32.0, 128.0));
    float c = fog_noise2(vec2((pw.x - t * 4.0) / 512.0, y / 128.0 + 9.0), vec2(8.0, 32.0));
    float n = 0.45 * a + 0.25 * b + 0.30 * c;
    return smoothstep(0.22, 0.85, n);
}

// Moving water. The view's world offset comes mod 4096, so every wave has a
// whole number of wavelengths in 4096 pixels (world y counts double: the
// iso view halves it) and the pattern stays seamless when the offset wraps.
const float TAU = 6.2831853;
float g_wave_h;
vec2 g_ripple_grad;
vec2 g_water_grad; // total slope of the waves, zero when the water is still
vec2 water_waves(vec2 wp) {
    // (cycles per 4096 px in x, in y, speed, amplitude)
    // Swells first, ripples after; the ripples come in patches (gusts), so
    // the surface does not read as one regular pattern.
    const vec4 W[7] = vec4[7](
        vec4(11.0, 7.0, 0.55, 1.00),
        vec4(-8.0, 13.0, 0.43, 0.80),
        vec4(5.0, -17.0, 0.37, 0.55),
        vec4(37.0, -21.0, 1.30, 0.30),
        vec4(-29.0, -41.0, 1.70, 0.25),
        vec4(67.0, 53.0, 2.40, 0.12),
        vec4(-83.0, 31.0, 2.90, 0.10));
    vec2 grad = vec2(0.0);
    vec2 ripple = vec2(0.0);
    float h = 0.0;
    float gust = 0.35 + 0.65 * fog_noise((wp + vec2(u_time * 9.0, u_time * 4.0)) / 256.0, 16.0);
    for (int i = 0; i < 7; i++) {
        vec2 k = W[i].xy * (TAU / 4096.0);
        float ph = dot(k, wp) - u_time * W[i].z;
        float a = W[i].w * (i < 3 ? 1.0 : gust);
        h += a * sin(ph);
        vec2 g = a * cos(ph) * k;
        grad += g;
        if (i >= 3) ripple += g;
    }
    g_wave_h = h;
    g_ripple_grad = ripple;
    g_water_grad = grad;
    return grad;
}
float water_hash(vec2 c, vec2 period) {
    c = mod(c, period);
    return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
// Water pixel on a shore tile: the same test as in main().
bool water_look(vec3 c) {
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    return c.g >= c.r * 0.95 && l < 0.42;
}
// The same on a facade or a pier, where the rest (hull, planks) is grey and
// mossy: only what is truly blue, apart from the tint of the hour.
bool painted_water(vec3 c) {
    return c.b > c.r * u_air.z * 1.25 + 0.012; // not the black of a hull
}
// Averaged around p: painted water has dark specks, planks have cool ones.
vec3 around(ivec2 p) {
    ivec2 m = textureSize(u_color, 0) - 1;
    vec3 sum = texelFetch(u_color, p, 0).rgb;
    const ivec2 O[8] = ivec2[8](ivec2(2, 0), ivec2(-2, 0), ivec2(1, 2), ivec2(-1, -2),
        ivec2(-1, 2), ivec2(1, -2), ivec2(1, 0), ivec2(-1, 0));
    for (int i = 0; i < 8; i++) sum += texelFetch(u_color, clamp(p + O[i], ivec2(0), m), 0).rgb;
    return sum / 9.0;
}
bool water_code(uint c) {
    return c != NONE && cls_of(c) == 0u && ((c >> 20) & 1u) == 0u && ((c >> 21) & 3u) != 0u;
}
// Is the G-buffer pixel q land (for the shore)? Off-screen counts as water:
// the G-buffer goes on past the screen's edge but the frame does not, and
// what is missing there would read as a shore along the edge.
bool land_at(ivec2 q) {
    ivec2 sp = q + u_rect.xy;
    if (any(lessThan(sp, ivec2(0))) || any(greaterThanEqual(sp, textureSize(u_color, 0)))) return false;
    uint c = code_at(q);
    if (c == NONE || cls_of(c) != 0u) return false;
    uint wb = (c >> 21) & 3u;
    if ((wb & 1u) != 0u) return false;
    if (wb == 0u) return true;
    ivec2 m = textureSize(u_color, 0) - 1;
    vec3 col = texelFetch(u_color, sp, 0).rgb;
    if (((texelFetch(u_gbuf, q, 0).r >> 25) & 1u) == 0u) return !water_look(col);
    col += texelFetch(u_color, min(sp + ivec2(2, 0), m), 0).rgb + texelFetch(u_color, max(sp - ivec2(2, 0), ivec2(0)), 0).rgb
        + texelFetch(u_color, min(sp + ivec2(1, 2), m), 0).rgb + texelFetch(u_color, max(sp - ivec2(1, 2), ivec2(0)), 0).rgb;
    return !painted_water(col);
}
// How much of the place around p is water, 0..1: on a shore tile the sprite
// itself runs from water to land, and a border drawn pixel by pixel would cut
// the waves and the foam into squares.
float shore_water(ivec2 p, ivec2 q) {
    ivec2 m = textureSize(u_color, 0) - 1;
    float sum = 0.0;
    for (int k = 0; k < 24; k++) {
        float r = 2.0 + float(k / 8) * 3.0;
        float a = float(k) * 0.7853982 + float(k / 8) * 0.39;
        ivec2 o = ivec2(floor(vec2(cos(a), sin(a) * 0.6) * r + 0.5));
        uint c = code_at(q + o);
        if (!water_code(c)) continue;
        if (((c >> 21) & 1u) != 0u) { sum += 1.0; continue; }
        vec3 v = texelFetch(u_color, clamp(p + o, ivec2(0), m), 0).rgb;
        sum += smoothstep(0.88, 0.98, v.g / max(v.r, 0.01)) * (1.0 - smoothstep(0.38, 0.46, dot(v, vec3(0.299, 0.587, 0.114))));
    }
    return smoothstep(0.35, 0.85, sum / 24.0);
}
// On a tile that is all water: 0 right at a natural bank that is all land (the
// stones of a river), 1 some way off. Waves that stopped short at the tile's
// edge would draw a straight line. The same in hdsprite-light.frag.
float open_water(ivec2 q, float reach) {
    float land = 0.0;
    for (int k = 0; k < 24; k++) {
        float r = (5.0 + float(k / 8) * 6.0) * reach;
        float a = float(k) * 0.7853982 + float(k / 8) * 0.39;
        ivec2 t = q + ivec2(floor(vec2(cos(a), sin(a) * 0.5) * r + 0.5));
        uint c = code_at(t);
        if (c != NONE && cls_of(c) == 0u && ((c >> 21) & 3u) == 0u && ((texelFetch(u_gbuf, t, 0).r >> 24) & 1u) != 0u) land += 1.0;
    }
    return 1.0 - smoothstep(0.0, 11.0, land);
}
vec3 water_fetch(vec2 sp) {
    sp = clamp(sp, vec2(0.0), vec2(textureSize(u_color, 0) - 2));
    ivec2 i0 = ivec2(floor(sp));
    vec2 f = sp - vec2(i0);
    vec3 a = texelFetch(u_color, i0, 0).rgb;
    vec3 b = texelFetch(u_color, i0 + ivec2(1, 0), 0).rgb;
    vec3 c = texelFetch(u_color, i0 + ivec2(0, 1), 0).rgb;
    vec3 d = texelFetch(u_color, i0 + ivec2(1, 1), 0).rgb;
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
// The painted water, moved: samples shift with the waves (only from other
// water of the same tile kind), the wave slope adds light and shade, and
// crests run up to the shore with a little foam; rain rings in the rain.
vec3 g_foam = vec3(0.0); // light over the water: part of the veil below
vec3 water_surface(ivec2 p, ivec2 q, uint code, vec3 src, float much) {
    vec2 pw = vec2(q) + u_weather.yz;
    vec2 wp = vec2(pw.x, pw.y * 2.0);
    vec2 grad = water_waves(wp);
    float h = g_wave_h;
    // Back to screen space: world y is half as tall on screen.
    // With HD sprites the last pass moves the water itself (bit 131072).
    vec2 d = clamp(vec2(grad.x, grad.y * 2.0) * 120.0, vec2(-2.5), vec2(2.5)) * much;
    if ((u_skip & 131072) == 0 && water_code(code_at(q + ivec2(floor(d + 0.5))))) src = water_fetch(vec2(p) + d);
    float l = dot(src, vec3(0.299, 0.587, 0.114));
    // Slope towards the light (from the upper left) brightens, away darkens.
    // Mostly the ripples catch the light; the long swells only a little.
    vec2 lit = g_ripple_grad + (grad - g_ripple_grad) * 0.25;
    float slope = dot(lit, vec2(-0.55, -0.83)) * 140.0;
    float day = max(u_sun * (1.0 - u_night), 0.25);
    src *= 1.0 + 0.02 * h;
    src += vec3(0.55, 0.62, 0.68) * clamp(slope, -0.5, 0.8) * 0.05 * day * (0.6 + l) * much;

    // Shore: the distance to land, from a few probes around the pixel.
    if ((u_skip & 128) == 0) {
        // How much land there is around, seen from a slightly wandering
        // place: a soft distance, so that the foam does not trace the tiles.
        const float R[4] = float[4](6.0, 14.0, 25.0, 40.0);
        const float K[4] = float[4](4.0, 3.0, 2.0, 1.0);
        vec2 wander = vec2(fog_noise(wp / 32.0 + 5.0, 128.0), fog_noise(wp / 32.0 + 71.0, 128.0)) - 0.5;
        wander += 0.5 * (vec2(fog_noise(wp / 16.0 + 23.0, 256.0), fog_noise(wp / 16.0 + 97.0, 256.0)) - 0.5);
        ivec2 qw = q + ivec2(floor(wander * vec2(18.0, 9.0) + 0.5));
        float land = 0.0;
        for (int r = 0; r < 4; r++) {
            for (int k = 0; k < 8; k++) {
                float a = float(k) * 0.7853982 + float(r) * 0.39;
                ivec2 o = ivec2(floor(vec2(cos(a), sin(a) * 0.5) * R[r] + 0.5));
                if (land_at(qw + o)) land += K[r];
            }
        }
        land = max(land - 2.0, 0.0);
        float dist = land > 0.0 ? mix(46.0, 2.0, smoothstep(0.0, 1.0, sqrt(land / 42.0))) : 60.0;
        if (dist < 59.0) {
            float near = 1.0 - smoothstep(10.0, 50.0, dist);
            // Phase grows with the distance, so crests travel to the shore.
            float jit = 3.0 * sin(wp.x * 0.021 + wp.y * 0.013);
            float c = sin((dist + jit) * (TAU / 22.0) + u_time * 1.7 + h * 0.6);
            float crest = smoothstep(0.55, 1.0, c) * near;
            g_foam += vec3(0.05, 0.06, 0.06) * crest * (0.4 + 0.6 * day) * much;
            // Foam only on short bits of a crest, right at the shore.
            float bit = smoothstep(0.55, 0.8, fog_noise((wp + vec2(0.0, u_time * 3.0)) / 32.0, 128.0));
            float foam = smoothstep(0.8, 1.0, c) * (1.0 - smoothstep(4.0, 18.0, dist)) * bit;
            // None at stones: their tiles end in a straight line, and so would it.
            if (foam > 0.0 && ((code >> 21) & 1u) != 0u) foam *= smoothstep(0.8, 1.0, open_water(q, 2.5));
            g_foam += vec3(0.78, 0.82, 0.84) * (0.35 + 0.65 * day) * foam * 0.26 * much;
        }
    }

    // Rain: rings spreading from where the drops hit.
    if (u_wet > 0.0) {
        float ring = 0.0;
        vec2 cellsz = vec2(26.0);
        vec2 per = vec2(4096.0, 8192.0) / cellsz;
        // The four cells nearest to the pixel; a ring stays within one cell
        // of its centre.
        vec2 base = floor(wp / cellsz - 0.5);
        for (int j = 0; j < 4; j++) {
            vec2 cell = base + vec2(float(j & 1), float(j >> 1));
            float r1 = water_hash(cell, per);
            if (r1 > 0.25 + 0.75 * u_wet) continue;
            float r2 = water_hash(cell + 17.0, per);
            float r3 = water_hash(cell + 41.0, per);
            float t = fract(u_time * 0.9 + r1 * 7.0);
            vec2 c0 = (cell + vec2(r2, r3)) * cellsz;
            vec2 dd = wp - c0;
            float rad = 1.5 + t * 12.0;
            float e = length(dd) - rad;
            // A bright crest with a darker trough just inside it.
            ring += (exp(-e * e / 5.0) - 0.3 * exp(-(e + 3.0) * (e + 3.0) / 5.0)) * (1.0 - t) * (1.0 - t);
        }
        src += vec3(0.20, 0.22, 0.24) * clamp(ring, -0.5, 1.0) * (0.5 + 0.5 * day) * min(u_wet * 3.0, 1.0);
    }
    return src;
}

// Wind. Gusts are world-anchored noise blown along a slowly turning
// direction; foliage sways inside its own silhouette.
vec2 wind_dir() {
    float a = 0.35 + 0.5 * sin(u_time * 0.013);
    return vec2(cos(a), sin(a));
}
float wind_gust(vec2 wp) {
    vec2 drift = wind_dir() * u_time * 55.0;
    return fog_noise((wp - drift) / 256.0, 16.0);
}
// Horizontal sway (pixels) of foliage at world point wp, `tall` pixels above
// its foot.
float wind_sway(vec2 wp, float tall) {
    float g = wind_gust(wp);
    float body = sin(u_time * 1.6 + wp.x * 0.004 + wp.y * 0.002);
    float flutter = sin(u_time * 7.3 + wp.x * 0.09 + wp.y * 0.05) * sin(u_time * 4.1 + wp.y * 0.07);
    float bend = smoothstep(12.0, 150.0, tall) * (1.0 + 0.5 * smoothstep(150.0, 300.0, tall));
    return bend * (0.4 + 1.6 * g) * (0.9 * body + 0.6 * flutter) * wind_dir().x;
}
vec3 wind_foliage(ivec2 p, ivec2 q, uint code, vec3 src) {
    if (leaf_of(src) < 0.25) return src;
    float tall = float(code & 0xFFFFu) - float(q.y);
    if (tall < 12.0) return src;
    vec2 pw = vec2(q) + u_weather.yz;
    float dx = clamp(wind_sway(vec2(pw.x, pw.y * 2.0), tall), -3.0, 3.0);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    ivec2 a = p + ivec2(ix, 0);
    ivec2 b = a + ivec2(1, 0);
    // Only leaves of the same sprite move in: the silhouette stays put and
    // branches, trunks and whatever stands behind do not smear.
    if (code_at(a - u_rect.xy) != code || code_at(b - u_rect.xy) != code) return src;
    vec3 ca = texelFetch(u_color, a, 0).rgb;
    vec3 cb = texelFetch(u_color, b, 0).rgb;
    if (leaf_of(ca) < 0.25 || leaf_of(cb) < 0.25) return src;
    return mix(ca, cb, f);
}
// Sharp shadow of a character on the ground from a lamp: the straight line
// from the ground point to the lamp is sampled by height, densely where
// people are, and a character pixel whose foot depth matches blocks it.
// Returns 0 (open) .. 1 (blocked).
float critter_shadow(vec3 g, vec3 l, float j) {
    float top = min(l.z - 4.0, 120.0);
    if (top <= g.z + 8.0) return 0.0;
    float hit = 0.0;
    for (int k = 0; k < 12; k++) {
        float z = g.z + 4.0 + (float(k) + j) * (top - g.z - 4.0) / 12.0;
        vec3 s = mix(g, l, (z - g.z) / (l.z - g.z));
        ivec2 sp = project(s);
        uint c = code_at(sp);
        if (c == NONE || cls_of(c) != 2u) continue;
        vec3 o = world_at(sp);
        hit = max(hit, 1.0 - smoothstep(5.0, 11.0, abs(o.y - s.y)));
        if (hit >= 1.0) break;
    }
    return hit;
}

// Fire: a thin smoke plume above the flame, bent by the wind.
float fire_smoke(vec2 qf, vec2 flame) {
    vec2 v = qf - flame;
    float up = -v.y;
    if (up < 8.0 || up > 190.0) return 0.0;
    float cx = wind_dir().x * up * 0.4 + sin(up * 0.05 - u_time * 1.3) * 4.0;
    float width = 6.0 + up * 0.25;
    float body = exp(-(v.x - cx) * (v.x - cx) / (width * width));
    float along = smoothstep(8.0, 30.0, up) * (1.0 - smoothstep(90.0, 190.0, up));
    vec2 pw = qf + u_weather.yz;
    float n = fog_noise((pw + vec2(0.0, u_time * 28.0)) / 16.0, 256.0);
    return body * along * (0.35 + 0.65 * n);
}

// Chimney: coal smoke that leaves the mouth narrow and dense, billows, leans
// with the wind and thins out.
float chimney_smoke(vec2 v, float seed) {
    float up = -v.y;
    if (up < -3.0 || up > 340.0 || abs(v.x) > 260.0) return 0.0;
    up = max(up, 0.0);
    float t = u_time + seed * 61.0;
    float x = v.x - wind_dir().x * (up * 0.22 + up * up * 0.0013)
        - sin(up * 0.022 - t * 0.7) * up * 0.05;
    float width = 4.5 + up * 0.17;
    // Billows ride up with the smoke and grow with it.
    float grow = 1.0 + up / 110.0;
    vec2 p = vec2(x, up - t * 26.0 * grow) / grow + seed * 331.0;
    float n = 0.62 * fog_noise(p / 15.0, 256.0) + 0.38 * fog_noise(p / 6.5 + 17.0, 256.0);
    float edge = x / (width * (0.70 + 0.75 * n));
    float body = exp(-edge * edge * 1.3);
    float along = smoothstep(-3.0, 5.0, -v.y) * (1.0 - smoothstep(110.0, 340.0, up));
    return body * along * (0.35 + 0.65 * smoothstep(0.25, 0.70, n));
}

// Candle flame on a wick at the origin: rgb = colour, a = coverage. About 7
// game pixels tall, leaning and stretching a little.
vec4 candle_flame(vec2 v, float seed) {
    float t = u_time + seed * 97.0;
    float tall = 7.0 + 0.5 * sin(t * 7.3) + 0.4 * sin(t * 11.9 + 1.3);
    float up = (0.8 - v.y) / tall;
    if (up <= 0.0 || up >= 1.0) return vec4(0.0);
    float lean = (0.7 * sin(t * 2.1) + 0.4 * sin(t * 5.3 + 2.0)) * up * up;
    float wide = 1.75 * pow(sin(3.14159 * pow(up, 0.6)), 0.8);
    float d = abs(v.x - lean) / max(wide, 0.05);
    float body = clamp((1.0 - d) * wide + 0.35, 0.0, 1.0) * smoothstep(0.0, 0.15, up);
    float core = max(1.0 - d * 1.1, 0.0) * (1.0 - 0.6 * up);
    return vec4(1.0, 0.70 + 0.27 * core, 0.26 + 0.60 * core, body);
}

// How much a patch of ground looks like stone rather than grass or earth:
// grey around this pixel. The game marks some paving at canal edges as
// natural ground; by their look they still get the wet street's sheen.
float paving_look(ivec2 p) {
    float sat = 0.0;
    for (int k = 0; k < 5; k++) {
        ivec2 o = ivec2(k == 1 ? 6 : k == 2 ? -6 : 0, k == 3 ? 3 : k == 4 ? -3 : 0);
        vec3 c = texelFetch(u_color, p + o, 0).rgb;
        sat += (max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b))) / max(max(c.r, max(c.g, c.b)), 0.05);
    }
    return 1.0 - smoothstep(0.12, 0.30, sat / 5.0);
}

float luma(ivec2 p) { return dot(texelFetch(u_color, p, 0).rgb, vec3(0.299, 0.587, 0.114)); }

void main() {
    g_ripple_grad = vec2(0.0);
    g_water_grad = vec2(0.0);
    ivec2 p = ivec2(gl_FragCoord.xy);
    vec3 src = texelFetch(u_color, p, 0).rgb;
    float stone = smoothstep(0.06, 0.32, dot(src, vec3(0.299, 0.587, 0.114)));
    ivec2 q = p - u_rect.xy;
    uint code = code_at(q);
    if (code == NONE || (u_skip & 8) != 0) { frag = vec4(src, 1.0); return; }
    // Debug (ARCANUM_LIT25D_SKIP bit 32): show what a faded roof marked.
    if ((u_skip & 32) != 0 && roofed_at(q)) { frag = vec4(mix(src, vec3(1.0, 0.0, 0.0), 0.5), 1.0); return; }
    // Text and dialog boxes the game draws into the world layer.
    if (cls_of(code) == 15u) { frag = vec4(src, 1.0); return; }
    uint cls = cls_of(code);
    g_rcls = cls;
    // Grass and leaves keep their own colour: no self-shading on them.
    float leaf = cls == 1u ? leaf_of(src) : 0.0;
    bool indoor = ((code >> 20) & 1u) != 0u;
    vec3 w = world_at(q);
    float jn = ign(gl_FragCoord.xy);

    // Wind (ARCANUM_LIT25D_SKIP bit 256 turns it off).
    vec2 wind_wp = vec2(q) + u_weather.yz;
    wind_wp.y *= 2.0;
    float gust = wind_gust(wind_wp);
    if ((u_skip & 256) == 0 && !indoor) {
        // Trees and plants only: a green sign or the yellow glass of a street
        // lamp has a leaf's colour too.
        if (cls == 1u && ((texelFetch(u_gbuf, q, 0).r >> 24) & 1u) != 0u) {
            src = wind_foliage(p, q, code, src);
            leaf = leaf_of(src);
        }
    }

    float gx = 0.5 * (luma(p + ivec2(2, 0)) - luma(p - ivec2(2, 0)))
        + 0.25 * (luma(p + ivec2(2, 1)) - luma(p - ivec2(2, 1)) + luma(p + ivec2(2, -1)) - luma(p - ivec2(2, -1)));
    float gy = 0.5 * (luma(p + ivec2(0, 2)) - luma(p - ivec2(0, 2)))
        + 0.25 * (luma(p + ivec2(1, 2)) - luma(p - ivec2(1, 2)) + luma(p + ivec2(-1, 2)) - luma(p - ivec2(-1, 2)));
    gx = clamp(gx * 0.5, -0.12, 0.12);
    gy = clamp(gy * 0.5, -0.12, 0.12);
    vec3 n;
    if (cls == 0u) {
        n = normalize(vec3(-gx * 1.6, -gy * 1.6, 1.0));
    } else if (cls == 4u) {
        n = normalize(vec3(-gx, 0.5, 0.85));
    } else if (cls == 3u) {
        n = normalize(vec3(-gx * 1.5, 0.85, 0.45 + gy * 1.5));
    } else {
        int dl = 0;
        int dr = 0;
        for (int i = 1; i <= 20; i++) { if (code_at(q - ivec2(i, 0)) != code) break; dl = i; }
        for (int i = 1; i <= 20; i++) { if (code_at(q + ivec2(i, 0)) != code) break; dr = i; }
        float nx = float(dl - dr) / float(dl + dr + 2);
        n = normalize(vec3(nx * 1.2 - gx, sqrt(max(1.0 - nx * nx, 0.0)) * 0.8, 0.45 + gy * 1.5));
        // Characters with baked normals (top byte, see game/lit25d.c):
        // screen-space x right, y up, z towards the viewer.
        uint hi = texelFetch(u_gbuf, q, 0).r >> 24;
        uint na = hi >> 4;
        uint nb = hi & 15u;
        if (cls == 2u && na >= 1u && na <= 14u && nb >= 1u && nb <= 14u) {
            float sx = (float(na) - 7.5) / 6.5;
            float sy = (float(nb) - 7.5) / 6.5;
            float sz = sqrt(max(1.0 - sx * sx - sy * sy, 0.05));
            // Screen up is (0, -1, 2)/sqrt5 in the world, the view (0, 2, 1)/sqrt5.
            n = normalize(vec3(sx, (-sy + 2.0 * sz) * 0.4472, (2.0 * sy + sz) * 0.4472));
        }
    }

    // Water: whole water tiles, and the water half of shore tiles (told by
    // its smooth, dark, greenish look).
    float much = 0.0;
    if (cls == 0u && !indoor && water_code(code)) {
        if (((texelFetch(u_gbuf, q, 0).r >> 25) & 1u) != 0u) {
            vec3 v = around(p);
            much = smoothstep(0.0, 0.025, v.b - v.r * u_air.z * 1.25 - 0.012);
        } else {
            much = ((code >> 21) & 1u) != 0u ? open_water(q, 1.0) : shore_water(p, q);
        }
    }
    bool water = much > 0.01;
    if (water && (u_skip & 64) == 0) {
        src = water_surface(p, q, code, src, much);
    }

    // Rain: wet ground and walls go darker and a little richer.
    bool natural = ((code >> 23) & 1u) != 0u;
    // Only paving gets a mirror-like film of water; grass just darkens.
    float pave = natural ? (cls == 0u ? paving_look(p) : 0.0) : 1.0;
    bool wet_floor = cls == 0u && !indoor && u_wet > 0.0 && !water && pave > 0.01;
    if (u_wet > 0.0 && !indoor && !water && (cls == 0u || cls == 3u || cls == 4u)) {
        float k = u_wet * (cls == 0u ? 1.0 : 0.5);
        float l = dot(src, vec3(0.299, 0.587, 0.114));
        src = mix(src, mix(vec3(l), src, 1.18) * 0.70, k);
    }

    if (u_mode == 2) {
        vec3 tint = cls == 0u ? vec3(0.1, 0.15, 0.4) : cls == 1u ? vec3(1.0, 0.8, 0.3)
            : cls == 2u ? vec3(1.0, 0.3, 0.3) : cls == 3u ? vec3(0.3, 1.0, 0.4) : vec3(0.7, 0.4, 1.0);
        float hh = clamp(w.z / 160.0, 0.0, 1.0);
        frag = vec4(mix(src * 0.25, tint * (0.25 + 0.75 * hh), 0.8), 1.0);
        if (cls == 2u) frag = vec4(n * 0.5 + 0.5, 1.0);
        return;
    }

    vec3 acc = vec3(0.0);
    vec3 glow = vec3(0.0);
    float shade = 0.0;
    for (int i = 0; i < u_num_lights; i++) {
        vec4 lp = u_lpos[i];
        vec3 lw = vec3(lp.x, lp.y * 2.0, lp.z);
        vec3 d = lw - w;
        // A wall is lit on its front face only: lamps behind it don't count.
        if (cls == 3u && d.y < -6.0) continue;
        // Roofs cover lamps rather than catch their light.
        if (cls == 4u) continue;
        float dist = length(d);
        if (dist >= lp.w) continue;
        float att = 1.0 - dist / lp.w;
        att *= att;
        float fl = fract(u_lcol[i].a);
        // Flicker phase from the light's position, not its index: the CPU
        // reorders lights every frame.
        float fi = lp.x * 0.013 + lp.y * 0.007;
        att *= 1.0 + fl * (0.6 * sin(u_time * 6.1 + fi * 1.7) + 0.4 * sin(u_time * 13.7 + fi * 3.9));
        float ndl = max(dot(n, d / max(dist, 1.0)), 0.0) * 0.85 + 0.15;
        float strength = dot(u_lcol[i].rgb, vec3(0.333));
        // Faint tails and the less important lights are not worth two ray
        // marches: they light without a shadow.
        float sh = 1.0;
        if ((u_skip & 1) == 0 && i < u_num_shadowed && att * strength > 0.02) {
            vec3 side = normalize(vec3(-d.y, d.x, 0.0) + 1e-4) * 7.0;
            sh = 0.5 * (trace(w, mix(w, lw + side * (jn - 0.5) * 2.0, 0.9), code, 16, jn)
                + trace(w, mix(w, lw - side * (jn - 0.5) * 2.0, 0.9), code, 16, fract(jn + 0.5)));
            // People get a crisp silhouette shadow from lamps (bit 512 off).
            if (cls == 0u && (u_skip & 512) == 0) {
                sh = min(sh, 1.0 - 0.85 * critter_shadow(w, lw, jn));
            }
        }
        // Water hardly scatters lamp light; it mirrors it instead (below).
        acc += u_lcol[i].rgb * att * ndl * sh * mix(1.0, 0.25, much);
        shade = max(shade, (1.0 - sh) * att * strength);
        // Water mirrors lamps in its own pass below (not limited to the
        // light's radius).
        if (!water && cls == 0u && !indoor && pave > 0.01 && (u_night > 0.0 || wet_floor)) {
            vec2 ls = vec2(lp.x, lp.y);
            vec2 dd = vec2(q) - ls;
            float below = smoothstep(-4.0, 10.0, dd.y);
            float streak = exp(-dd.x * dd.x / 60.0 - dd.y * dd.y / 3200.0) * below;
            // The mirrored streak takes no shadow: the shadow is traced only
            // where the lamp's light still shows, so beyond that it would
            // switch off in a hard line; and a railing between ground and
            // lamp does not hide the lamp's reflection.
            glow += u_lcol[i].rgb * streak * 0.16 * u_night * pave;
            if (wet_floor) {
                // A wet street mirrors lamps as long streaks towards the
                // viewer, broken up by the cobbles and trembling with the rain.
                float mirror = exp(-dd.x * dd.x / 260.0 - dd.y * dd.y / 9000.0) * below;
                float pool = exp(-dot(dd, dd) / 3000.0);
                float catchlight = 0.45 + 0.55 * stone;
                glow += u_lcol[i].rgb * (mirror * 0.35 + pool * 0.12 * mix(1.0, sh, smoothstep(0.02, 0.06, att * strength))) * catchlight * u_wet * (0.35 + 0.65 * u_night) * pave;
            }
        }
    }
    if (water) {
        // Lamps mirrored in the water: a column towards the viewer that the
        // waves bend sideways and break into glints (ripple faces tilted
        // towards the viewer catch the lamp), wider in the rain.
        // Short horizontal dashes that shimmer, as on real water, swaying
        // a few pixels with the ripples.
        vec2 pw = vec2(q) + u_weather.yz;
        vec2 wp = vec2(pw.x, pw.y * 2.0);
        float sway = clamp(g_ripple_grad.x * 160.0 + g_water_grad.x * 40.0, -4.0, 4.0);
        float fine = fog_noise(vec2(wp.x / 32.0 + u_time * 0.3, wp.y / 8.0 - u_time * 1.1), 128.0);
        float glint = 0.2 + 1.6 * smoothstep(0.4, 0.75, fine);
        if ((u_skip & 64) != 0) {
            sway = 0.0;
            glint = 1.0;
        }
        for (int i = 0; i < u_num_lights; i++) {
            vec4 lp = u_lpos[i];
            vec2 dd = vec2(q) - vec2(lp.x, lp.y);
            dd.x += sway * smoothstep(0.0, 60.0, dd.y);
            float wide = 90.0 + 160.0 * u_wet;
            if (dd.x * dd.x > wide * 12.0) continue;
            float below = smoothstep(-4.0, 20.0, dd.y);
            float mirror = exp(-dd.x * dd.x / wide - dd.y * dd.y / 16000.0) * below;
            glow += u_lcol[i].rgb * mirror * 0.4 * glint * (0.25 + 0.75 * max(u_night, u_wet));
        }
    }
    float smoke = 0.0;
    for (int i = 0; i < u_num_lights; i++) {
        int lflags = int(u_lcol[i].a);
        // Only lamps with a visible flame glow in the air; the
        // game also has invisible light sources for mood.
        if ((lflags & 1) == 0) continue;
        vec4 lp = u_lpos[i];
        vec2 flame = vec2(lp.x, lp.y - lp.z);
        vec2 dd = vec2(q) - flame;
        float r2 = dot(dd, dd);
        glow += u_lcol[i].rgb * (exp(-r2 / 260.0) * 0.35 + exp(-r2 / 2400.0) * 0.12) * (0.35 + 0.65 * u_night);
        // Open flames outdoors (warm and flickering, not gas lamps) give a
        // little smoke (ARCANUM_LIT25D_SKIP bit 1024 off).
        bool fire = (lflags & 2) == 0 && fract(u_lcol[i].a) > 0.05 && u_lcol[i].r > u_lcol[i].b + 0.15;
        if (fire && (u_skip & 1024) == 0 && r2 < 200.0 * 200.0 && (!indoor || cls == 3u || cls == 4u)) {
            smoke = max(smoke, fire_smoke(vec2(q), flame));
        }
        // In fog every lamp wears a wide halo.
        if (max(u_fog, u_smog) > 0.0 && (!indoor || cls == 3u || cls == 4u) && !(cls != 0u && ((code >> 21) & 1u) != 0u)) {
            glow += u_lcol[i].rgb * exp(-r2 / 16000.0) * 0.20 * max(u_fog, 0.55 * u_smog) * (0.4 + 0.6 * u_night);
        }
    }

    vec3 m = acc * (0.7 / max(u_ambient, 0.35));
    m = m / (1.0 + m * 0.7);
    vec3 outc = src * (1.0 + m * 1.5) * (1.0 - 0.45 * min(shade * 1.6, 1.0));

    if (u_sun > 0.0 && cls != 4u && !indoor && (u_skip & 2) == 0) {
        vec3 sd = normalize(u_sundir.xyz);
        vec3 t1 = normalize(cross(sd, vec3(0.0, 0.0, 1.0)));
        vec3 t2 = cross(sd, t1);
        float sh = 0.0;
        for (int k = 0; k < 3; k++) {
            float ang = (float(k) + jn) * 2.0943951;
            vec3 dir = normalize(sd + (t1 * cos(ang) + t2 * sin(ang)) * 0.035);
            sh += trace(w, w + dir * u_sundir.w, code, 18, fract(jn + float(k) * 0.333));
        }
        sh *= 0.3333;
        sh = mix(sh, 1.0, 0.6 * leaf);
        float facing = cls == 0u ? 1.0 : 0.8 + 0.4 * max(dot(n, sd), 0.0);
        // Characters get real modelling from the sun: lit side, shaded side.
        // Characters get real modelling: the sun as a key (often from behind,
        // so a rim) and a soft fill from the viewer's side opposite to it.
        if (cls == 2u) {
            vec3 fill = normalize(vec3(-sd.x, 1.0, 0.9));
            facing = 0.55 + 0.5 * max(dot(n, sd), 0.0) + 0.38 * max(dot(n, fill), 0.0);
        }
        facing = mix(facing, 1.0, leaf);
        outc *= mix(1.0, facing * mix(0.6, 1.0, sh), u_sun);
    }

    float ao = (cls == 4u || (u_skip & 4) != 0) ? 0.0 : ambient_occlusion(w, code, jn);
    outc *= 1.0 - 0.38 * ao * (1.0 - 0.7 * leaf);
    // Grounding (ARCANUM_LIT25D_SKIP bit 16 turns it off): contact shadow on
    // the ground at the foot of walls and things, and walls and things get
    // darker towards their foot.
    if ((u_skip & 16) == 0) {
        if (cls == 0u) {
            float co = contact_occlusion(w, code, jn);
            outc *= 1.0 - 0.45 * co;
            ao = max(ao, co);
        } else if (cls == 1u || (cls == 3u && ((code >> 22) & 1u) == 0u)) {
            float foot = 1.0 - smoothstep(0.0, cls == 3u ? 34.0 : 12.0, max(w.z, 0.0));
            outc *= 1.0 - (cls == 3u ? 0.28 : 0.22) * foot * foot * (1.0 - leaf);
        }
    }
    if (!indoor) outc *= u_grade.xyz;
    if (wet_floor) {
        outc += vec3(0.035, 0.040, 0.050) * u_wet * stone * (1.0 - 0.7 * u_night) * (1.0 - ao) * pave;
    }
    // Ground fog: drifting banks anchored to the world, thick at the ground
    // and thinning with height, so people and lamps stand out of it. Lamps
    // light the fog around them.
    // Building walls, roofs and the signs and doors on them stand on indoor
    // tiles too: they are seen from the street, so they get fog; only the
    // inside (floor and people, seen with the roof lifted) stays clear.
    // Except inside a building the player has entered (roof lifted).
    bool revealed = cls != 0u && ((code >> 21) & 1u) != 0u;
    bool fog_here = (!indoor || cls == 1u || cls == 3u || cls == 4u) && !revealed;
    // How bright the veil (fog, smoke) is that lies over the scene: goes out
    // in alpha, so that the HD pass can take it off and lay it back.
    vec3 veil = g_foam;
    outc += g_foam;
    if (u_fog > 0.0 && fog_here) {
        vec2 pw = vec2(q) + u_weather.yz;
        // On what stands in it the wisp is the one at its foot, so it wraps
        // around things instead of being printed on them.
        float bank = 0.10 + 0.90 * fog_wisps(vec2(pw.x, pw.y + 0.6 * max(w.z, 0.0)), u_time);
        float low = exp(-max(w.z, 0.0) / 55.0);
        float amount = clamp(u_fog * (0.05 + 0.62 * bank * low), 0.0, 0.8);
        vec3 fogc = vec3(0.60, 0.64, 0.68) * mix(1.0, 0.36, u_night) * u_grade.xyz;
        fogc += acc * 0.30 / (1.0 + dot(acc, vec3(0.333)) * 0.5);
        outc = mix(outc, fogc, amount);
        veil = mix(veil, fogc, amount);
    }
    // Smog of the factory quarter: a thin brownish haze that hangs over the
    // whole street, in slow broad drifts (ARCANUM_LIT25D_SKIP bit 4096 off).
    if (u_smog > 0.0 && fog_here && (u_skip & 4096) == 0) {
        vec2 pw = vec2(q) + u_weather.yz;
        float n = 0.6 * fog_noise(pw / 256.0 + vec2(u_time * 0.020, u_time * 0.006), 16.0)
            + 0.4 * fog_noise(pw / 128.0 - vec2(u_time * 0.015, u_time * 0.022), 32.0);
        float amount = u_smog * (0.09 + 0.24 * smoothstep(0.20, 0.80, n));
        vec3 smogc = vec3(0.55, 0.49, 0.41) * mix(1.0, 0.34, u_night) * u_grade.xyz;
        smogc += acc * 0.25 / (1.0 + dot(acc, vec3(0.333)) * 0.5);
        outc = mix(outc, smogc, amount);
        veil = mix(veil, smogc, amount);
    }
    if ((u_skip & 8192) == 0) {
        float coal = 0.0;
        for (int i = 0; i < int(u_air.y); i++) {
            vec4 s = u_stack[i];
            coal = max(coal, s.w * chimney_smoke(vec2(q) + 0.5 - s.xy, s.z));
        }
        if (coal > 0.0) {
            vec3 coalc = mix(vec3(0.46, 0.44, 0.42), vec3(0.70, 0.67, 0.62), 1.0 - coal)
                * mix(1.0, 0.34, u_night) * u_grade.xyz;
            outc = mix(outc, coalc, min(coal * 1.05, 0.85));
            veil = mix(veil, coalc, min(coal * 1.05, 0.85));
        }
    }
    // Smoke veils what is behind it, lit by the scene's ambient light.
    if (smoke > 0.0) {
        vec3 smokec = vec3(0.62, 0.61, 0.60) * mix(1.0, 0.2, u_night) * u_grade.xyz;
        outc = mix(outc, smokec, smoke * 0.5);
        veil = mix(veil, smokec, smoke * 0.5);
    }
    outc += glow;
    // Candles (ARCANUM_LIT25D_SKIP bit 2048 off). The game drew its
    // candlesticks without a flame. Things nearer to the viewer hide it.
    if ((u_skip & 2048) == 0 && cls != 4u) {
        int foot = (int(code & 0xFFFFu) + u_origin) & 0xFFFF;
        if (foot >= 32768) foot -= 65536;
        float front = cls == 0u ? -1e6 : float(foot) - (cls == 3u ? 24.0 : 4.0);
        for (int i = 0; i < int(u_weather.w); i++) {
            vec4 c = u_candle[i];
            vec2 v = vec2(q) + 0.5 - c.xy;
            vec2 g = v + vec2(0.0, 3.0);
            float r2 = dot(g, g);
            if (r2 > 1600.0 || front > c.z) continue;
            float breathe = 1.0 + 0.10 * sin((u_time + c.w * 97.0) * 7.3);
            outc += vec3(1.0, 0.70, 0.34) * (0.26 * exp(-r2 / 30.0) + 0.09 * exp(-r2 / 220.0)) * breathe;
            vec4 f = candle_flame(v, c.w);
            outc = mix(outc, f.rgb, f.a);
        }
    }
    frag = vec4(min(outc, vec3(1.0)), 1.0 - clamp(dot(veil, vec3(1.0 / 3.0)), 0.0, 1.0));
}
