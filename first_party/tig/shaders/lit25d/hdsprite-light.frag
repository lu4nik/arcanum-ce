// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// HD sprites, pass 1 (game resolution): how the lighting changed each pixel's
// own sprite colour, averaged over a few pixels of the same sprite so the old
// pixel grain does not come back. w = 0 where the frame does not look like
// that sprite at all (something unmarked is drawn over it); 2 more on water that
// has moved with the waves.
layout(set = 2, binding = 0) uniform sampler2D u_lit;        // lit frame
layout(set = 2, binding = 1) uniform usampler2D u_id;        // x = sprite texel, y = depth order
layout(set = 2, binding = 2) uniform sampler2DArray u_orig;  // the sprites' original pixels
layout(std140, set = 3, binding = 0) uniform HdUniforms {
    ivec4 u_size;  // game frame w, h
    vec4 u_world;  // pixel -> world x, y (mod 4096), z = time
    vec4 u_veil;   // colour of fog and smoke, mean 1
};
layout(location = 0) out vec4 frag;

uvec2 id_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return uvec2(0u);
    return texelFetch(u_id, p, 0).rg & uvec2(0xFFFFFFFFu, 0xFFFFu);
}
// The same sprite's texel `o` pixels away on screen.
uint shift_id(uint id, ivec2 o) {
    int sx = (id >> 31) != 0u ? -o.x : o.x;
    return uint(int(id) + sx + o.y * 1024);
}
vec4 orig(uint id) {
    return texelFetch(u_orig, ivec3(int(id & 1023u), int((id >> 10) & 1023u), int((id >> 20) & 255u)), 0);
}

// The veil of fog and smoke is laid over the light, not part of it.
vec3 unveiled(ivec2 p) {
    vec4 l = texelFetch(u_lit, p, 0);
    return max(l.rgb - (1.0 - l.a) * u_veil.rgb, 0.0);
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

// 1 = open water, 2 = shore (water and land in one tile), 0 = neither.
uint water_kind(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return 0u;
    uvec2 d = texelFetch(u_id, p, 0).rg;
    if (d.x == 0u || (d.y & 0xFFFFu) != 1u) return 0u;
    uint bits = (d.y >> 16) & 3u;
    return (bits & 1u) != 0u ? 1u : bits;
}
// The picture the waves have brought to p.
vec3 moved_at(ivec2 p, uint id) {
    uint kind = water_kind(p);
    if (kind == 0u) return orig(id).rgb;
    vec2 d = water_shift(vec2(p) + u_world.xy);
    if (water_kind(p + ivec2(floor(d + 0.5))) != kind) return orig(id).rgb;
    vec2 at = vec2(p) + d;
    ivec2 i0 = ivec2(floor(at));
    vec2 f = at - vec2(i0);
    vec3 sum = vec3(0.0);
    float n = 0.0;
    for (int k = 0; k < 4; k++) {
        ivec2 t = i0 + ivec2(k & 1, k >> 1);
        if (water_kind(t) != kind) continue;
        float w = ((k & 1) != 0 ? f.x : 1.0 - f.x) * ((k >> 1) != 0 ? f.y : 1.0 - f.y);
        sum += w * orig(id_at(t).x).rgb;
        n += w;
    }
    return n > 0.01 ? sum / n : orig(id).rgb;
}

// rgb = how the light changed the sprite's colour, w = how much the frame
// differs from the sprite in that light.
vec4 compare(ivec2 p, uvec2 c, bool moved) {
    vec3 lit = vec3(0.0);
    vec3 base = vec3(0.0);
    float n = 0.0;
    vec3 pic[9] = vec3[9](vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0), vec3(0.0));
    for (int j = -2; j <= 2; j++)
        for (int i = -2; i <= 2; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            vec3 b = moved ? moved_at(p + o, d.x) : orig(d.x).rgb;
            if (abs(i) < 2 && abs(j) < 2) pic[(j + 1) * 3 + i + 1] = b;
            float w = exp(-0.35 * float(i * i + j * j));
            lit += w * unveiled(p + o);
            base += w * b;
            n += w;
        }
    vec3 ratio = clamp((lit + 0.004 * n) / (base + 0.004 * n), 0.0, 4.0);

    float miss = 0.0;
    float m = 0.0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            vec3 want = pic[(j + 1) * 3 + i + 1] * ratio;
            vec3 e = abs(unveiled(p + o) - want);
            miss += max(e.r, max(e.g, e.b)) / (max(want.r, max(want.g, want.b)) + 0.06 + 0.3 * (1.0 - texelFetch(u_lit, p + o, 0).a));
            m += 1.0;
        }
    return vec4(ratio, miss / m);
}

void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    uvec2 c = id_at(p);
    if (c.x == 0u) { frag = vec4(1.0, 1.0, 1.0, 0.0); return; }

    uint kind = c.y == 1u ? water_kind(p) : 0u;
    vec4 r = compare(p, c, kind == 1u);
    // On a shore only the water moves; which of the two this is shows in what
    // fits the frame better.
    float moved = kind == 1u ? 2.0 : 0.0;
    if (kind == 2u) {
        vec4 r2 = compare(p, c, true);
        if (r2.w < r.w) { r = r2; moved = 2.0; }
    }
    // Glints on the waves are finer than the averaged light.
    if (moved > 0.0) r.w *= 0.45;
    else if (kind != 0u) r.w *= 0.7;
    // + 2 = the picture has moved with the waves.
    frag = vec4(r.rgb, 1.0 - smoothstep(0.16, 0.32, r.w) + moved);
}
