// Lit25d shader (Vulkan GLSL). Edit here, then run gen.py.
#version 450
// Glow of fire and lamps, at a quarter of the game's resolution: the flames
// themselves are taken from the lit frame (pass 0) and blurred (1 = along x,
// 2 = along y), so the glow has their shape and colour. Only what burns: a
// white shirt or snow must not shine.
layout(set = 2, binding = 0) uniform sampler2D u_src;  // lit frame, then the previous pass
layout(set = 2, binding = 1) uniform usampler2D u_id;  // x = sprite texel, y = depth order
layout(std140, set = 3, binding = 0) uniform HdUniforms {
    ivec4 u_size;  // game frame w, h; z = pass, w = blur radius
    vec4 u_world;
    vec4 u_veil;
    vec4 u_lamp[16];
    vec4 u_num;     // x = flames
    vec4 u_flame[32]; // xy = place (frame), z = strength, w = reach
};
layout(location = 0) out vec4 frag;

void main() {
    ivec2 q = ivec2(gl_FragCoord.xy);
    vec3 sum = vec3(0.0);
    if (u_size.z == 0) {
        vec2 mid = vec2(q) * 4.0 + 2.0;
        for (int i = 0; i < int(u_num.x); i++) {
            vec4 f = u_flame[i];
            vec2 far = abs(mid - f.xy);
            if (max(far.x, far.y) > f.w + 3.0) continue;
            vec3 own = vec3(0.0);
            for (int k = 0; k < 16; k++) {
                ivec2 p = q * 4 + ivec2(k & 3, k >> 2);
                if (p.x >= u_size.x || p.y >= u_size.y) continue;
                // Interface and speech are not part of the world.
                if ((texelFetch(u_id, p, 0).g & 0xFFFFu) == 0u) continue;
                vec3 c = texelFetch(u_src, p, 0).rgb;
                float d = length(vec2(p) + 0.5 - f.xy);
                float top = max(c.r, max(c.g, c.b));
                // Away from the wick only the colour of fire counts.
                float fire = smoothstep(0.18, 0.40, c.r - c.b);
                float near = 1.0 - smoothstep(12.0, 20.0, d);
                // The game's fire is lemon yellow; its glow is amber.
                c *= mix(vec3(1.0), vec3(1.0, 0.74, 0.50), fire);
                own += c * smoothstep(0.60, 0.90, top) * max(fire, near) * (1.0 - smoothstep(f.w * 0.7, f.w, d));
            }
            sum = max(sum, own * f.z / 16.0);
        }
    } else {
        ivec2 size = (u_size.xy + 3) / 4;
        ivec2 way = u_size.z == 1 ? ivec2(1, 0) : ivec2(0, 1);
        float s = float(u_size.w) / 3.0;
        float n = 0.0;
        for (int i = -u_size.w; i <= u_size.w; i++) {
            float w = exp(-float(i * i) / (2.0 * s * s)) - 0.011; // down to nothing at the rim
            n += w;
            ivec2 p = q + way * i;
            if (any(lessThan(p, ivec2(0))) || any(greaterThanEqual(p, size))) continue;
            sum += w * texelFetch(u_src, p, 0).rgb;
        }
        sum /= n;
    }
    frag = vec4(sum, 1.0);
}
