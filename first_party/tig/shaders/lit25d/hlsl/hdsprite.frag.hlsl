cbuffer HdUniforms : register(b0, space3)
{
    int4 _86_u_size : packoffset(c0);
    float4 _86_u_world : packoffset(c1);
    float4 _86_u_veil : packoffset(c2);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2DArray<float4> u_hd : register(t3, space2);
SamplerState _u_hd_sampler : register(s3, space2);
Texture2D<uint4> u_below : register(t7, space2);
SamplerState _u_below_sampler : register(s7, space2);
Texture2D<float4> u_up : register(t0, space2);
SamplerState _u_up_sampler : register(s0, space2);
Texture2D<float4> u_ground_own : register(t4, space2);
SamplerState _u_ground_own_sampler : register(s4, space2);
Texture2D<float4> u_ground_all : register(t5, space2);
SamplerState _u_ground_all_sampler : register(s5, space2);
Texture2D<float4> u_ratio : register(t2, space2);
SamplerState _u_ratio_sampler : register(s2, space2);
Texture2D<float4> u_lit : register(t6, space2);
SamplerState _u_lit_sampler : register(s6, space2);

static float4 gl_FragCoord;
static float4 frag;

struct SPIRV_Cross_Input
{
    float4 gl_FragCoord : SV_Position;
};

struct SPIRV_Cross_Output
{
    float4 frag : SV_Target0;
};

float mod(float x, float y)
{
    return x - y * floor(x / y);
}

float2 mod(float2 x, float2 y)
{
    return x - y * floor(x / y);
}

float3 mod(float3 x, float3 y)
{
    return x - y * floor(x / y);
}

float4 mod(float4 x, float4 y)
{
    return x - y * floor(x / y);
}

uint2 id_at(int2 p)
{
    bool _69 = p.x < 0;
    bool _77;
    if (!_69)
    {
        _77 = p.y < 0;
    }
    else
    {
        _77 = _69;
    }
    bool _91;
    if (!_77)
    {
        _91 = p.x >= _86_u_size.x;
    }
    else
    {
        _91 = _77;
    }
    bool _100;
    if (!_91)
    {
        _100 = p.y >= _86_u_size.y;
    }
    else
    {
        _100 = _91;
    }
    if (_100)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _152;
    if ((id >> uint(31)) != 0u)
    {
        _152 = 2 - sub.x;
    }
    else
    {
        _152 = sub.x;
    }
    int hx = _152;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _216 = p.x < 0;
    bool _223;
    if (!_216)
    {
        _223 = p.y < 0;
    }
    else
    {
        _223 = _216;
    }
    bool _232;
    if (!_223)
    {
        _232 = p.x >= _86_u_size.x;
    }
    else
    {
        _232 = _223;
    }
    bool _241;
    if (!_232)
    {
        _241 = p.y >= _86_u_size.y;
    }
    else
    {
        _241 = _232;
    }
    if (_241)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _254 = d.x != 0u;
    bool _261;
    if (_254)
    {
        _261 = (d.y & 65535u) == 1u;
    }
    else
    {
        _261 = _254;
    }
    uint _262;
    if (_261)
    {
        _262 = d.y >> uint(16);
    }
    else
    {
        _262 = 0u;
    }
    return _262;
}

float hash(inout float2 c, float period)
{
    c = mod(c, period.xx);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float _noise(float2 p, float period)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = (f * f) * (3.0f.xx - (f * 2.0f));
    float2 param = i;
    float param_1 = period;
    float _349 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _358 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _368 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _375 = hash(param_6, param_7);
    return lerp(lerp(_349, _358, f.x), lerp(_368, _375, f.x), f.y);
}

float2 bend(inout float2 w)
{
    w *= float2(1.0f, 2.0f);
    float2 param = w / 128.0f.xx;
    float param_1 = 32.0f;
    float2 param_2 = (w / 128.0f.xx) + 13.0f.xx;
    float param_3 = 32.0f;
    float2 b = float2(_noise(param, param_1), _noise(param_2, param_3)) - 0.5f.xx;
    float2 param_4 = (w / 64.0f.xx) + 31.0f.xx;
    float param_5 = 64.0f;
    float2 param_6 = (w / 64.0f.xx) + 47.0f.xx;
    float param_7 = 64.0f;
    b += ((float2(_noise(param_4, param_5), _noise(param_6, param_7)) - 0.5f.xx) * 0.4000000059604644775390625f);
    return b * float2(28.0f, 14.0f);
}

uint below_at(int2 p)
{
    bool _275 = p.x < 0;
    bool _282;
    if (!_275)
    {
        _282 = p.y < 0;
    }
    else
    {
        _282 = _275;
    }
    bool _291;
    if (!_282)
    {
        _291 = p.x >= _86_u_size.x;
    }
    else
    {
        _291 = _282;
    }
    bool _300;
    if (!_291)
    {
        _300 = p.y >= _86_u_size.y;
    }
    else
    {
        _300 = _291;
    }
    if (_300)
    {
        return 0u;
    }
    return u_below.Load(int3(p, 0)).x & 3221225471u;
}

float4 ground_mean(Texture2D<float4> tex, SamplerState _tex_sampler, inout float2 at)
{
    at -= 0.5f.xx;
    int2 i = int2(floor(at));
    float2 f = at - float2(i);
    float4 sum = 0.0f.xxxx;
    float _429;
    float _442;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _86_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _429 = f.x;
        }
        else
        {
            _429 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _442 = f.y;
        }
        else
        {
            _442 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_429 * _442));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _126;
    if ((id >> uint(31)) != 0u)
    {
        _126 = -o.x;
    }
    else
    {
        _126 = o.x;
    }
    int sx = _126;
    return uint((int(id) + sx) + (o.y * 1024));
}

bool solid(uint id)
{
    uint param = id;
    int2 param_1 = int2(1, 1);
    return (int((hd(param, param_1).w * 255.0f) + 0.5f) & 1) != 0;
}

void frag_main()
{
    int2 p3 = int2(gl_FragCoord.xy);
    int2 p = p3 / int2(3, 3);
    int2 sub = p3 - (p * int2(3, 3));
    float3 up = u_up.Load(int3(p3, 0)).xyz;
    int2 param = p;
    uint2 c = id_at(param);
    if (c.y == 0u)
    {
        frag = float4(up, 1.0f);
        return;
    }
    float4 own = 0.0f.xxxx;
    if (c.x != 0u)
    {
        uint param_1 = c.x;
        int2 param_2 = sub;
        own = hd(param_1, param_2);
        bool _578 = c.y == 1u;
        bool _587;
        if (_578)
        {
            int2 param_3 = p;
            _587 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _587 = _578;
        }
        if (_587)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _86_u_world.xy;
            float2 _601 = bend(param_4);
            float2 b = _601;
            uint _633;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _626 = t3.x >= 0;
                bool _632;
                if (_626)
                {
                    _632 = t3.y >= 0;
                }
                else
                {
                    _632 = _626;
                }
                if (_632)
                {
                    int2 param_5 = t;
                    _633 = below_at(param_5);
                }
                else
                {
                    _633 = 0u;
                }
                uint g = _633;
                if (g != 0u)
                {
                    uint param_6 = g;
                    int2 param_7 = t3 - (t * int2(3, 3));
                    own = hd(param_6, param_7);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _86_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_8 = r;
                    float param_9 = 256.0f;
                    float2 param_10 = r + 91.0f.xx;
                    float param_11 = 256.0f;
                    float2 rag = (float2(_noise(param_8, param_9), _noise(param_10, param_11)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_12 = at + rag;
                    float4 _706 = ground_mean(u_ground_all, _u_ground_all_sampler, param_12);
                    float4 _all = _706;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _713 = own;
                        float3 _722 = max((_713.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _722.x;
                        own.y = _722.y;
                        own.z = _722.z;
                    }
                    break;
                }
                b *= 0.5f;
            }
        }
        float2 f = ((float2(sub) + 0.5f.xx) / 3.0f.xx) - 0.5f.xx;
        int2 s = int2((f.x < 0.0f) ? (-1) : 1, (f.y < 0.0f) ? (-1) : 1);
        float2 a = abs(f);
        float4 sum = 0.0f.xxxx;
        float n = 0.0f;
        float veil = 0.0f;
        float _824;
        float _837;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_13 = p + o;
            uint2 d = id_at(param_13);
            bool _789 = d.x == 0u;
            bool _816;
            if (!_789)
            {
                bool _795 = c.y == 1u;
                bool _801;
                if (_795)
                {
                    _801 = d.y == 1u;
                }
                else
                {
                    _801 = _795;
                }
                bool _814;
                if (!_801)
                {
                    uint param_14 = c.x;
                    int2 param_15 = o;
                    _814 = d.x == shift_id(param_14, param_15);
                }
                else
                {
                    _814 = _801;
                }
                _816 = !_814;
            }
            else
            {
                _816 = _789;
            }
            if (_816)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _824 = a.x;
            }
            else
            {
                _824 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _837 = a.y;
            }
            else
            {
                _837 = 1.0f - a.y;
            }
            float w = _824 * _837;
            sum += (u_ratio.Load(int3(p + o, 0)) * w);
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_86_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _1029;
    for (int j = -1; j <= 1; j++)
    {
        for (int i = -1; i <= 1; i++)
        {
            int2 o_1 = int2(i, j);
            int2 param_16 = p + o_1;
            uint2 d_1 = id_at(param_16);
            if (d_1.x == 0u)
            {
                continue;
            }
            uint param_17 = d_1.x;
            int2 param_18 = -o_1;
            uint here = shift_id(param_17, param_18);
            if (here == c.x)
            {
                continue;
            }
            bool over = d_1.y > c.y;
            if (c.x != 0u)
            {
                uint param_19 = here;
                if (solid(param_19))
                {
                    over = false;
                }
                else
                {
                    uint param_20 = c.x;
                    int2 param_21 = o_1;
                    uint param_22 = shift_id(param_20, param_21);
                    if (solid(param_22))
                    {
                        over = true;
                    }
                }
            }
            bool _1006;
            if (over)
            {
                bool _997 = front.w == 0.0f;
                bool _1005;
                if (!_997)
                {
                    _1005 = d_1.y > front_order;
                }
                else
                {
                    _1005 = _997;
                }
                _1006 = _1005;
            }
            else
            {
                _1006 = over;
            }
            bool is_front = _1006;
            bool _1008 = !is_front;
            bool _1016;
            if (_1008)
            {
                _1016 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _1016 = _1008;
            }
            if (_1016)
            {
                continue;
            }
            uint param_23 = here;
            int2 param_24 = sub;
            float4 h = hd(param_23, param_24);
            if (is_front)
            {
                _1029 = 0.0199999995529651641845703125f;
            }
            else
            {
                _1029 = back.w;
            }
            if (h.w <= _1029)
            {
                continue;
            }
            float4 r_1 = u_ratio.Load(int3(p + o_1, 0));
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_86_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
            if (is_front)
            {
                front = h;
                front_order = d_1.y;
            }
            else
            {
                back = h;
            }
        }
    }
    float3 res = up;
    if (c.x != 0u)
    {
        res = lerp(res, back.xyz, back.w.xxx);
        res = lerp(res, own.xyz, own.w.xxx);
    }
    res = lerp(res, front.xyz, front.w.xxx);
    frag = float4(res, 1.0f);
}

SPIRV_Cross_Output main(SPIRV_Cross_Input stage_input)
{
    gl_FragCoord = stage_input.gl_FragCoord;
    gl_FragCoord.w = 1.0 / gl_FragCoord.w;
    frag_main();
    SPIRV_Cross_Output stage_output;
    stage_output.frag = frag;
    return stage_output;
}
