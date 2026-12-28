// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// HD sprites, pass 1 (game resolution): how the lighting changed each pixel's
// own sprite colour, averaged over a few pixels of the same sprite so the old
// pixel grain does not come back. w = 0 where the frame does not look like
// that sprite at all (something unmarked is drawn over it).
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

void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    uvec2 c = id_at(p);
    if (c.x == 0u) { frag = vec4(1.0, 1.0, 1.0, 0.0); return; }

    vec3 lit = vec3(0.0);
    vec3 base = vec3(0.0);
    float n = 0.0;
    for (int j = -2; j <= 2; j++)
        for (int i = -2; i <= 2; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            float w = exp(-0.35 * float(i * i + j * j));
            lit += w * unveiled(p + o);
            base += w * orig(d.x).rgb;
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
            vec3 want = orig(d.x).rgb * ratio;
            vec3 e = abs(unveiled(p + o) - want);
            miss += max(e.r, max(e.g, e.b)) / (max(want.r, max(want.g, want.b)) + 0.06 + 0.3 * (1.0 - texelFetch(u_lit, p + o, 0).a));
            m += 1.0;
        }
    // Moving water never quite looks like its picture.
    if (c.y == 1u && ((texelFetch(u_id, p, 0).g >> 16) & 3u) != 0u) miss *= 0.7;
    frag = vec4(ratio, 1.0 - smoothstep(0.16, 0.32, miss / m));
}
