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
    ivec4 u_size; // game frame w, h
};
layout(location = 0) out vec4 frag;

uvec2 id_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return uvec2(0u);
    return texelFetch(u_id, p, 0).rg;
}
// The same sprite's texel `o` pixels away on screen.
uint shift_id(uint id, ivec2 o) {
    int sx = (id >> 31) != 0u ? -o.x : o.x;
    return uint(int(id) + sx + o.y * 1024);
}
vec4 orig(uint id) {
    return texelFetch(u_orig, ivec3(int(id & 1023u), int((id >> 10) & 1023u), int((id >> 20) & 255u)), 0);
}

void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    uvec2 c = id_at(p);
    if (c.x == 0u) { frag = vec4(1.0, 1.0, 1.0, 0.0); return; }

    vec3 lit = vec3(0.0);
    vec3 base = vec3(0.0);
    float bb = 0.0;
    float bl = 0.0;
    float n = 0.0;
    for (int j = -2; j <= 2; j++)
        for (int i = -2; i <= 2; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            float w = exp(-0.35 * float(i * i + j * j));
            vec3 l = texelFetch(u_lit, p + o, 0).rgb;
            vec3 b = orig(d.x).rgb;
            lit += w * l;
            base += w * b;
            bb += w * dot(b, b);
            bl += w * dot(b, l);
            n += w;
        }
    vec3 ratio = clamp((lit + 0.004 * n) / (base + 0.004 * n), 0.0, 4.0);

    // A flame's glow or fog lies on the picture as an even veil, which no ratio
    // describes on dark pixels: fit gain and veil too.
    float even = dot(ratio, vec3(1.0 / 3.0));
    float gain = (bl / n - dot(base, lit) / (n * n) + 0.0004 * even) / (bb / n - dot(base, base) / (n * n) + 0.0004);
    vec3 veil = (lit - gain * base) / n;
    bool veiled = gain > 0.3 * even && min(veil.r, min(veil.g, veil.b)) > -0.02;

    float miss = 0.0;
    float miss2 = 0.0;
    float m = 0.0;
    for (int j = -1; j <= 1; j++)
        for (int i = -1; i <= 1; i++) {
            ivec2 o = ivec2(i, j);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            vec3 want = orig(d.x).rgb * ratio;
            vec3 l = texelFetch(u_lit, p + o, 0).rgb;
            vec3 e = abs(l - want);
            miss += max(e.r, max(e.g, e.b)) / (max(want.r, max(want.g, want.b)) + 0.06);
            want = max(orig(d.x).rgb * gain + veil, 0.0);
            e = abs(l - want);
            miss2 += max(e.r, max(e.g, e.b)) / (max(want.r, max(want.g, want.b)) + 0.06);
            m += 1.0;
        }
    if (veiled) miss = min(miss, miss2);
    frag = vec4(ratio, 1.0 - smoothstep(0.16, 0.32, miss / m));
}
