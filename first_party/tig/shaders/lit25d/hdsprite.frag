// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// HD sprites, pass 2 (3x frame): every pixel whose sprite has an HD version is
// taken from it, lit by pass 1. Edges follow the HD outline, so a sprite may
// reach into the game pixel next to it or show what is behind it.
layout(set = 2, binding = 0) uniform sampler2D u_up;         // upscaled lit frame
layout(set = 2, binding = 1) uniform usampler2D u_id;        // x = sprite texel, y = depth order
layout(set = 2, binding = 2) uniform sampler2D u_ratio;      // pass 1
layout(set = 2, binding = 3) uniform sampler2DArray u_hd;    // HD sprites, 3x the texel grid
layout(std140, set = 3, binding = 0) uniform HdUniforms {
    ivec4 u_size; // game frame w, h
};
layout(location = 0) out vec4 frag;

uvec2 id_at(ivec2 p) {
    if (p.x < 0 || p.y < 0 || p.x >= u_size.x || p.y >= u_size.y) return uvec2(0u);
    return texelFetch(u_id, p, 0).rg;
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
        // Light between the pixels of the same sprite.
        vec2 f = (vec2(sub) + 0.5) / 3.0 - 0.5;
        ivec2 s = ivec2(f.x < 0.0 ? -1 : 1, f.y < 0.0 ? -1 : 1);
        vec2 a = abs(f);
        vec4 sum = vec4(0.0);
        float n = 0.0;
        for (int k = 0; k < 4; k++) {
            ivec2 o = ivec2((k & 1) * s.x, (k >> 1) * s.y);
            uvec2 d = id_at(p + o);
            if (d.x == 0u || !((c.y == 1u && d.y == 1u) || d.x == shift_id(c.x, o))) continue;
            float w = ((k & 1) != 0 ? a.x : 1.0 - a.x) * ((k >> 1) != 0 ? a.y : 1.0 - a.y);
            sum += w * texelFetch(u_ratio, p + o, 0);
            n += w;
        }
        sum /= n;
        own = vec4(mix(up, clamp(own.rgb * sum.rgb, 0.0, 1.0), sum.w), own.a);
    }

    // Neighbouring sprites whose HD outline reaches here.
    vec4 front = vec4(0.0);
    vec4 back = vec4(0.0);
    uint front_order = c.y;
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
            vec4 r = texelFetch(u_ratio, p + o, 0);
            h = vec4(clamp(h.rgb * r.rgb, 0.0, 1.0), h.a * r.w);
            if (is_front) { front = h; front_order = d.y; } else { back = h; }
        }

    vec3 res = up;
    if (c.x != 0u) {
        res = mix(res, back.rgb, back.a);
        res = mix(res, own.rgb, own.a);
    }
    res = mix(res, front.rgb, front.a);
    frag = vec4(res, 1.0);
}
