// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// HD sprites, pass 2 (3x frame): every pixel whose sprite has an HD version is
// taken from it, lit by pass 1. Edges follow the HD outline, so a sprite may
// reach into the game pixel next to it or show what is behind it.
layout(set = 2, binding = 0) uniform sampler2D u_up;         // upscaled lit frame
layout(set = 2, binding = 1) uniform usampler2D u_id;        // x = sprite texel, y = depth order
layout(set = 2, binding = 2) uniform sampler2D u_ratio;      // pass 1
layout(set = 2, binding = 3) uniform sampler2DArray u_hd;    // HD sprites, 3x the texel grid
layout(set = 2, binding = 4) uniform sampler2D u_ground_own; // hdsprite-ground.frag
layout(set = 2, binding = 5) uniform sampler2D u_ground_all;
layout(set = 2, binding = 6) uniform sampler2D u_lit; // 1 - alpha = how bright the veil is
layout(set = 2, binding = 7) uniform usampler2D u_below; // soft ground texel, also under what stands on it
layout(set = 2, binding = 8) uniform sampler2D u_glow;  // hdsprite-glow.frag, close to the flame
layout(set = 2, binding = 9) uniform sampler2D u_glow2; // and wide
layout(std140, set = 3, binding = 0) uniform HdUniforms {
    ivec4 u_size;  // game frame w, h
    vec4 u_world;  // pixel -> world x, y (mod 4096), z = time
    vec4 u_veil;   // colour of fog and smoke, mean 1; w = lamps
    vec4 u_lamp[16]; // xy = flame (frame), z = strength: the lamps inside the house in view
    vec4 u_air; // z = night, w = mist
    vec4 u_flame[32]; // hdsprite-glow.frag
    vec4 u_wall[16]; // what lights the walls: x, y, y of its foot, radius + strength / 2; w = 0 ends
};
layout(location = 0) out vec4 frag;

uvec2 id_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return uvec2(0u);
    return texelFetch(u_id, p, 0).rg & uvec2(0xFFFFFFFFu, 0xFFFFu);
}
uint shift_id(uint id, ivec2 o) {
    int sx = (id >> 31) != 0u ? -o.x : o.x;
    return uint(int(id) + sx + o.y * 1024);
}
vec4 hd(uint id, ivec2 sub) {
    int hx = (id >> 31) != 0u ? 2 - sub.x : sub.x;
    return texelFetch(u_hd, ivec3(int(id & 1023u) * 3 + hx, int((id >> 10) & 1023u) * 3 + sub.y, int((id >> 20) & 255u)), 0);
}

// Whether the original sprite covers this game pixel: the lowest alpha bit of
// the middle HD pixel (lit25d_hd_run).
bool solid(uint id) {
    return (int(hd(id, ivec2(1)).a * 255.0 + 0.5) & 1) != 0;
}

// Bits: 1 = water, 2 = shore, 4 = soft ground (no straight edges).
uint ground_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return 0u;
    uvec2 d = texelFetch(u_id, p, 0).rg;
    return d.x != 0u && (d.y & 0xFFFFu) == 1u ? d.y >> 16 : 0u;
}
uint below_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return 0u;
    return texelFetch(u_below, p, 0).r & 0xBFFFFFFFu;
}
vec3 glow_at(sampler2D tex, vec2 at) {
    at = at / 4.0 - 0.5;
    ivec2 i = ivec2(floor(at));
    vec2 f = at - vec2(i);
    ivec2 m = (u_size.xy + 3) / 4 - 1;
    #define G(x, y) texelFetch(tex, clamp(i + ivec2(x, y), ivec2(0), m), 0).rgb
    return mix(mix(G(0, 0), G(1, 0), f.x), mix(G(0, 1), G(1, 1), f.x), f.y);
}
float hash(vec2 c, float period) {
    c = mod(c, period);
    return fract(sin(dot(c, vec2(127.1, 311.7))) * 43758.5453);
}
float noise(vec2 p, float period) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i, period), hash(i + vec2(1.0, 0.0), period), f.x),
        mix(hash(i + vec2(0.0, 1.0), period), hash(i + vec2(1.0, 1.0), period), f.x), f.y);
}
// `at` in game pixels.
vec4 ground_mean(sampler2D tex, vec2 at) {
    at -= 0.5;
    ivec2 i = ivec2(floor(at));
    vec2 f = at - vec2(i);
    vec4 sum = vec4(0.0);
    for (int k = 0; k < 4; k++) {
        ivec2 o = ivec2(k & 1, k >> 1);
        ivec2 t = clamp(i + o, ivec2(0), u_size.xy - 1);
        sum += ((k & 1) != 0 ? f.x : 1.0 - f.x) * ((k >> 1) != 0 ? f.y : 1.0 - f.y) * texelFetch(tex, t, 0);
    }
    return sum;
}
// Where natural ground takes its picture from: the straight edges of the tiles
// are bent, so that a shore or a patch of grass does not end in squares.
vec2 bend(vec2 w) {
    w = w * vec2(1.0, 2.0);
    // Long and gentle, or the grain of the ground turns into swirls.
    vec2 b = vec2(noise(w / 128.0, 32.0), noise(w / 128.0 + 13.0, 32.0)) - 0.5;
    b += 0.4 * (vec2(noise(w / 64.0 + 31.0, 64.0), noise(w / 64.0 + 47.0, 64.0)) - 0.5);
    return b * vec2(28.0, 14.0);
}

// Dust in the light of a lamp indoors. It is drawn here and not in the light
// pass, where a speck could not be smaller than three screen pixels. Pale,
// faint and slow: it must never read as sparks. v = place in the world (mod
// 4096), `cell` divides 4096, `size` in game pixels.
float dust_layer(vec2 v, float cell, float size, float seed, vec2 drift) {
    vec2 at = (v + drift * u_world.z) / cell;
    vec2 base = floor(at - 0.5);
    float per = 4096.0 / cell;
    float sum = 0.0;
    for (int k = 0; k < 4; k++) {
        vec2 c = base + vec2(float(k & 1), float(k >> 1));
        float a = hash(c + seed, per);
        float b = hash(c + seed + 57.0, per);
        float e = hash(c + seed + 113.0, per);
        // Every speck wanders on its own slow loop within the drift.
        vec2 o = vec2(a, b) + 0.24 * vec2(sin(u_world.z * (0.15 + 0.25 * b) + a * 40.0), sin(u_world.z * (0.12 + 0.22 * a) + b * 40.0));
        vec2 d = (at - c - o) * cell;
        float s = size * (0.75 + 0.5 * e);
        // Unequal, and mostly dim; each comes and goes over many seconds.
        float bright = (0.12 + 0.88 * e * e * e) * (0.55 + 0.45 * sin(u_world.z * (0.1 + 0.15 * b) + e * 60.0));
        sum += exp(-dot(d, d) / (2.0 * s * s)) * bright;
    }
    return sum;
}
vec3 dust(vec2 at) {
    float beam = 0.0;
    for (int i = 0; i < int(u_veil.w); i++) {
        // Beside and below the flame, where the light falls.
        vec2 d = (at - u_lamp[i].xy - vec2(0.0, 12.0)) / vec2(70.0, 56.0);
        beam += u_lamp[i].z * exp(-dot(d, d) * 1.5);
    }
    if (beam < 0.02) return vec3(0.0);
    vec2 v = at + u_world.xy;
    // The air moves in slow strands: thick here, clear there.
    vec2 w = v / 64.0;
    vec2 warp = vec2(noise(w + vec2(u_world.z * 0.03, 0.0), 64.0), noise(w + 17.0 - vec2(0.0, u_world.z * 0.025), 64.0));
    float strand = smoothstep(0.35, 0.75, noise(v / 32.0 + warp * 1.6 + vec2(u_world.z * 0.02, -u_world.z * 0.03), 128.0));
    float sum = dust_layer(v, 8.0, 0.36, 0.0, vec2(-0.9, 1.3)) * 0.65
        + dust_layer(v, 16.0, 0.48, 9.0, vec2(1.2, -0.8)) * 0.62
        + dust_layer(v, 64.0, 2.2, 21.0, vec2(2.2, 1.6)) * 0.13;
    // The finest of it is only a haze; a little noise keeps it from banding.
    float haze = 0.05 * strand + (hash(at * 3.0, 4096.0) - 0.5) / 255.0;
    return vec3(1.0, 0.92, 0.78) * min(beam, 1.0) * ((0.12 + 0.88 * strand) * sum + haze);
}

// Wisps of haze that wander low over the ground, mornings and evenings,
// now here, now there: thin smoke or mist, a little cooler than the ground.
vec4 wisps(vec2 at) {
    vec2 v = (at + u_world.xy) * vec2(1.0, 2.0);
    float t = u_world.z;
    vec2 warp = vec2(noise(v / 128.0 + vec2(t * 0.02, 3.0), 32.0), noise(v / 128.0 + vec2(19.0, -t * 0.017), 32.0)) - 0.5;
    // Where they lie, and the torn shape of each.
    float where = noise(v / 256.0 - vec2(t * 0.022, t * 0.008) + warp * 0.7, 16.0);
    where += 0.16 * sin(t * 0.09 + 6.3 * noise(v / 512.0 + 5.0, 8.0) * 2.0);
    float a = smoothstep(0.46, 0.84, where);
    if (a <= 0.0) return vec4(0.0);
    vec2 s = v / 64.0 - vec2(t * 0.14, t * 0.05) + warp * 2.2;
    float shape = 0.62 * noise(s, 64.0) + 0.26 * noise(s * 2.0 + 7.0, 128.0) + 0.12 * noise(s * 4.0 + 11.0, 256.0);
    a *= smoothstep(0.30, 0.78, shape);
    return vec4(mix(vec3(0.62, 0.65, 0.69), vec3(0.27, 0.33, 0.45), u_air.z), a);
}

// Where the water of a pixel comes from: the waves of lit25d-light.frag
// (water_waves, water_surface), number for number. v = place in the world.
float wave_noise(vec2 p, float period) {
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
vec2 water_shift(vec2 v) {
    const vec4 W[7] = vec4[7](
        vec4(11.0, 7.0, 0.55, 1.00),
        vec4(-8.0, 13.0, 0.43, 0.80),
        vec4(5.0, -17.0, 0.37, 0.55),
        vec4(37.0, -21.0, 1.30, 0.30),
        vec4(-29.0, -41.0, 1.70, 0.25),
        vec4(67.0, 53.0, 2.40, 0.12),
        vec4(-83.0, 31.0, 2.90, 0.10));
    vec2 wp = vec2(v.x, v.y * 2.0);
    vec2 grad = vec2(0.0);
    float gust = 0.35 + 0.65 * wave_noise((wp + vec2(u_world.z * 9.0, u_world.z * 4.0)) / 256.0, 16.0);
    for (int i = 0; i < 7; i++) {
        vec2 k = W[i].xy * (6.2831853 / 4096.0);
        grad += W[i].w * (i < 3 ? 1.0 : gust) * cos(dot(k, wp) - u_world.z * W[i].z) * k;
    }
    return clamp(vec2(grad.x, grad.y * 2.0) * 120.0, vec2(-2.5), vec2(2.5));
}

vec4 ratio_at(ivec2 p) { // without the part of water and the mark on red
    vec4 r = texelFetch(u_ratio, p, 0);
    r.r = abs(r.r);
    r.w -= 2.0 * floor(r.w * 0.5);
    return r;
}
// HD water, moved with the waves: `at` in HD pixels.
vec4 hd_water(vec2 at, vec4 still) {
    ivec2 i0 = ivec2(floor(at));
    vec2 f = at - vec2(i0);
    vec4 sum = vec4(0.0);
    float n = 0.0;
    for (int k = 0; k < 4; k++) {
        ivec2 t3 = i0 + ivec2(k & 1, k >> 1);
        if (t3.x < 0 || t3.y < 0) continue;
        ivec2 t = t3 / 3;
        if ((ground_at(t) & 3u) == 0u) continue;
        float w = ((k & 1) != 0 ? f.x : 1.0 - f.x) * ((k >> 1) != 0 ? f.y : 1.0 - f.y);
        sum += w * hd(id_at(t).x, t3 - t * 3);
        n += w;
    }
    return n > 0.01 ? sum / n : still;
}

// How high the stone stands out at an HD pixel: the picture's own brightness
// (joints are dark). -1 outside the sprite `id` that shows at p: the pieces
// of a wall do not quite meet, and their edges would stand out as lines.
float height_at(ivec2 t3, ivec2 p, uint id) {
    if (t3.x < 0 || t3.y < 0) return -1.0;
    ivec2 t = t3 / 3;
    if (t != p && id_at(t).x != shift_id(id, t - p)) return -1.0;
    vec4 c = hd(shift_id(id, t - p), t3 - t * 3);
    return c.a > 0.9 ? sqrt(dot(c.rgb, vec3(0.299, 0.587, 0.114))) : -1.0;
}
// Fine grain of stone, plaster and brick, -1..1: enlarged pictures come out
// smooth as clay. It belongs to the sprite's own pixel, so it does not swim
// when the view moves.
const float GRAIN = 1.0;
float grain_at(uint id, ivec2 sub) {
    int hx = (id >> 31) != 0u ? 2 - sub.x : sub.x;
    vec2 v = vec2(float(int(id & 1023u) * 3 + hx), float(int((id >> 10) & 1023u) * 3 + sub.y));
    float fine = hash(v, 4096.0) + hash(v + vec2(1.0, 0.0), 4096.0) + hash(v + vec2(0.0, 1.0), 4096.0) - 1.5;
    float coarse = noise(v / 2.6 + 37.0, 4096.0) - 0.5;
    return fine * 0.62 + coarse * 1.1;
}
// The stones of a wall in the light of lamps: the side that faces a lamp is
// brighter, the other one darker. The light pass sees a wall as one flat
// board, and its light is spread over several pixels. Factor of the light.
float wall_relief(ivec2 p3, uint id, float foot) {
    ivec2 p = p3 / 3;
    float mid = height_at(p3, p, id);
    if (mid < 0.0) return 1.0;
    vec2 at = (vec2(p3) + 0.5) / 3.0;
    vec2 pull = vec2(0.0);
    float all = 0.45; // what comes from everywhere
    for (int i = 0; i < 16; i++) {
        vec4 l = u_wall[i];
        if (l.w == 0.0) break;
        vec2 d = l.xy - at;
        float r = floor(l.w);
        float dist = length(vec2(d.x, d.y));
        if (dist >= r) continue;
        float a = 1.0 - dist / r;
        a *= a * fract(l.w) * 2.0 * smoothstep(-14.0, 0.0, l.z - foot);
        all += a;
        // Straight ahead of the lamp the light falls flat on the wall.
        pull += a * d / sqrt(dot(d, d) + 24.0 * 24.0);
    }
    pull /= all;
    // The slope, over a joint's width and over a stone's rounding.
    vec2 g = vec2(0.0);
    float around = 0.0;
    float n = 0.0;
    float rough = 0.0;
    for (int k = 0; k < 6; k++) {
        float a = float(k) * 1.0471976 + (k < 3 ? 0.0 : 0.5235988);
        vec2 o = vec2(cos(a), sin(a));
        ivec2 e = ivec2(floor(o * (k < 3 ? 2.5 : 7.0) + 0.5));
        float h = height_at(p3 + e, p, id);
        float l = height_at(p3 - e, p, id);
        if (h < 0.0 || l < 0.0) continue;
        g += o * (h - l) * (k < 3 ? 0.4 : 0.5);
        around += h + l;
        rough += abs(h - mid) + abs(l - mid);
        n += 2.0;
    }
    around = n > 0.0 ? around / n : mid;
    // Dark stone has as much relief as pale stone.
    float even = 1.0 / (around + 0.12);
    // Stronger where the wall is rough. Never none: the smoothest stones are
    // the ones that look like clay.
    rough = n > 0.0 ? rough / n * even : 0.0;
    float grain = 1.0 + GRAIN * grain_at(id, p3 - p * 3) * clamp(rough * 2.5, 0.16, 0.34);
    // Uphill towards the lamp is a side that looks away from it.
    float s = -dot(g, pull) * even * 10.0;
    // Less light gets into a joint, lamp or no lamp.
    float deep = clamp((around - mid) * even * 1.2, 0.0, 0.25);
    return (1.0 + 0.7 * s / (1.0 + abs(s))) * (1.0 - deep) * grain;
}

void main() {
    ivec2 p3 = ivec2(gl_FragCoord.xy);
    ivec2 p = p3 / 3;
    ivec2 sub = p3 - p * 3;
    vec3 up = texelFetch(u_up, p3, 0).rgb;
    uvec2 c = id_at(p);
    if (c.y == 0u) { frag = vec4(up, 1.0); return; }

    vec4 own = vec4(0.0);
    if (c.x != 0u) {
        own = hd(c.x, sub);
        if (c.y == 1u && (ground_at(p) & 4u) != 0u) {
            vec2 b = bend(vec2(p3) / 3.0 + u_world.xy);
            for (int k = 0; k < 3; k++) {
                ivec2 t3 = p3 + ivec2(floor(b * 3.0 + 0.5));
                ivec2 t = t3 / 3;
                // Not what is seen there: someone walking past would change
                // the ground beside them.
                uint g = t3.x >= 0 && t3.y >= 0 ? below_at(t) : 0u;
                if (g != 0u) {
                    own = hd(g, t3 - t * 3);
                    // The colour runs from tile to tile, along a ragged line.
                    vec2 at = (vec2(t3) + 0.5) / 3.0;
                    vec2 r = (vec2(p3) / 3.0 + u_world.xy) * vec2(1.0, 2.0) / 16.0;
                    vec2 rag = (vec2(noise(r, 256.0), noise(r + 91.0, 256.0)) - 0.5) * vec2(18.0, 9.0);
                    vec4 mean = texelFetch(u_ground_own, t, 0);
                    vec4 all = ground_mean(u_ground_all, at + rag);
                    if (all.a > 0.99) own.rgb = max(own.rgb + all.rgb - mean.rgb, 0.0);
                    break;
                }
                b *= 0.5;
            }
        }
        // Light between the pixels of the same sprite.
        vec2 f = (vec2(sub) + 0.5) / 3.0 - 0.5;
        ivec2 s = ivec2(f.x < 0.0 ? -1 : 1, f.y < 0.0 ? -1 : 1);
        vec2 a = abs(f);
        vec4 sum = vec4(0.0);
        float n = 0.0;
        float veil = 0.0;
        float moved = 0.0;
        for (int k = 0; k < 4; k++) {
            ivec2 o = ivec2((k & 1) * s.x, (k >> 1) * s.y);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            float w = ((k & 1) != 0 ? a.x : 1.0 - a.x) * ((k >> 1) != 0 ? a.y : 1.0 - a.y);
            vec4 r = texelFetch(u_ratio, p + o, 0);
            float part = floor(r.w * 0.5);
            sum += w * vec4(abs(r.r), r.gb, r.w - 2.0 * part);
            moved += w * part / 15.0;
            veil += w * (1.0 - texelFetch(u_lit, p + o, 0).a);
            n += w;
        }
        sum /= n;
        veil /= n;
        moved /= n;
        if (moved > 0.0) {
            vec2 d = water_shift((vec2(p3) + 0.5) / 3.0 - 0.5 + u_world.xy) * moved;
            own = mix(own, hd_water(vec2(p3) + d * 3.0, own), smoothstep(0.0, 0.15, moved));
        }
        if (c.y > 1u && (texelFetch(u_id, p, 0).g & 0x10000u) != 0u) sum.rgb *= wall_relief(p3, c.x, float(c.y) - 16002.0);
        own = vec4(mix(up, clamp(own.rgb * sum.rgb + veil * u_veil.rgb, 0.0, 1.0), sum.w), own.a);
    }

    // Neighbouring sprites whose HD outline reaches here.
    vec4 front = vec4(0.0);
    vec4 back = vec4(0.0);
    uint front_order = c.y;
    if (c.x == 0u || texelFetch(u_ratio, p, 0).r > 0.0)
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u) continue;
            uint here = shift_id(d.x, -o);
            if (here == c.x) continue;
            // Two sprites that overlap show which is in front, whatever their
            // feet say (a lantern on a wall, a coat rack close to it).
            bool over = d.y > c.y;
            if (c.x != 0u) {
                if (solid(here)) over = false;
                else if (solid(shift_id(c.x, o))) over = true;
            }
            bool is_front = over && (front.a == 0.0 || d.y > front_order);
            if (!is_front && (own.a > 0.99 || over)) continue;
            vec4 h = hd(here, sub);
            if (h.a <= (is_front ? 0.02 : back.a)) continue;
            vec4 r = ratio_at(p + o);
            float v = 1.0 - texelFetch(u_lit, p + o, 0).a;
            h = vec4(clamp(h.rgb * r.rgb + v * u_veil.rgb, 0.0, 1.0), h.a * r.w);
            if (is_front) { front = h; front_order = d.y; } else { back = h; }
        }

    vec3 res = up;
    if (c.x != 0u) {
        res = mix(res, back.rgb, back.a);
        res = mix(res, own.rgb, own.a);
    }
    res = mix(res, front.rgb, front.a);
    // Rooms only (top bit, lit_snapshot).
    if (u_veil.w > 0.0 && (texelFetch(u_id, p, 0).g >> 31) != 0u) res += dust((vec2(p3) + 0.5) / 3.0);
    if (u_air.w > 0.01 && (texelFetch(u_id, p, 0).g >> 31) == 0u) {
        // Thickest on the ground; people and walls stand out of it.
        vec4 w = wisps((vec2(p3) + 0.5) / 3.0);
        res = mix(res, w.rgb, w.a * u_air.w * (c.y == 1u ? 0.26 : (c.y == 60000u ? 0.08 : 0.17)));
        res += (hash(vec2(p3) + 5.0, 4096.0) - 0.5) / 255.0;
    }
    // Fire and lamps glow. Even a small flame shows it, a big one does not
    // wash the picture out.
    vec2 at = (vec2(p3) + 0.5) / 3.0;
    vec3 glow = glow_at(u_glow, at) * 0.9 + glow_at(u_glow2, at) * 1.6;
    float most = max(glow.r, max(glow.g, glow.b));
    if (most > 0.002) {
        glow *= 0.42 * (1.0 - exp(-3.4 * pow(most, 0.75))) / most;
        glow += (hash(vec2(p3), 4096.0) - 0.5) / 255.0;
        res = 1.0 - (1.0 - min(res, vec3(1.0))) * (1.0 - glow);
    }
    frag = vec4(res, 1.0);
}
