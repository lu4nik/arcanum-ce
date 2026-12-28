// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// HD sprites, natural ground (game resolution): its colour averaged over a few
// pixels, either over every tile there (u_world.w = 1) or over the pixel's own
// tile only (0). The two differ along the edge of a tile that does not match
// its neighbour; pass 2 uses that to make one run into the other.
layout(set = 2, binding = 0) uniform usampler2D u_id;        // x = sprite texel, y = depth order
layout(set = 2, binding = 1) uniform sampler2DArray u_orig;  // the sprites' original pixels
layout(std140, set = 3, binding = 0) uniform HdUniforms {
    ivec4 u_size;  // game frame w, h
    vec4 u_world;  // pixel -> world x, y (mod 4096), z = time, w = see above
    vec4 u_veil;   // colour of fog and smoke, mean 1
};
layout(location = 0) out vec4 frag;

uvec2 id_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return uvec2(0u);
    return texelFetch(u_id, p, 0).rg;
}
bool ground(uvec2 d) {
    return d.x != 0u && (d.y & 0xFFFFu) == 1u && ((d.y >> 16) & 4u) != 0u;
}
uint shift_id(uint id, ivec2 o) {
    int sx = (id >> 31) != 0u ? -o.x : o.x;
    return uint(int(id) + sx + o.y * 1024);
}

void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    uvec2 c = id_at(p);
    if (!ground(c)) { frag = vec4(0.0); return; }
    vec4 sum = vec4(0.0);
    for (int j = -3; j <= 3; j++)
        for (int i = -4; i <= 4; i++) {
            ivec2 o = ivec2(i * 3, j * 2);
            uvec2 d = id_at(p + o);
            if (!ground(d) || (u_world.w < 0.5 && d.x != shift_id(c.x, o))) continue;
            float w = exp(-float(o.x * o.x) / 60.0 - float(o.y * o.y) / 15.0);
            sum += w * vec4(texelFetch(u_orig, ivec3(int(d.x & 1023u), int((d.x >> 10) & 1023u), int((d.x >> 20) & 255u)), 0).rgb, 1.0);
        }
    frag = vec4(sum.rgb / sum.w, 1.0);
}
