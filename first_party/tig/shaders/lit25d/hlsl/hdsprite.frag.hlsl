cbuffer HdUniforms : register(b0, space3)
{
    int4 _101_u_size : packoffset(c0);
    float4 _101_u_world : packoffset(c1);
    float4 _101_u_veil : packoffset(c2);
    float4 _101_u_lamp[16] : packoffset(c3);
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
    bool _82 = p.x < 0;
    bool _90;
    if (!_82)
    {
        _90 = p.y < 0;
    }
    else
    {
        _90 = _82;
    }
    bool _106;
    if (!_90)
    {
        _106 = p.x >= _101_u_size.x;
    }
    else
    {
        _106 = _90;
    }
    bool _115;
    if (!_106)
    {
        _115 = p.y >= _101_u_size.y;
    }
    else
    {
        _115 = _106;
    }
    if (_115)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _167;
    if ((id >> uint(31)) != 0u)
    {
        _167 = 2 - sub.x;
    }
    else
    {
        _167 = sub.x;
    }
    int hx = _167;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _231 = p.x < 0;
    bool _238;
    if (!_231)
    {
        _238 = p.y < 0;
    }
    else
    {
        _238 = _231;
    }
    bool _247;
    if (!_238)
    {
        _247 = p.x >= _101_u_size.x;
    }
    else
    {
        _247 = _238;
    }
    bool _256;
    if (!_247)
    {
        _256 = p.y >= _101_u_size.y;
    }
    else
    {
        _256 = _247;
    }
    if (_256)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _269 = d.x != 0u;
    bool _276;
    if (_269)
    {
        _276 = (d.y & 65535u) == 1u;
    }
    else
    {
        _276 = _269;
    }
    uint _277;
    if (_276)
    {
        _277 = d.y >> uint(16);
    }
    else
    {
        _277 = 0u;
    }
    return _277;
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
    float _364 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _373 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _383 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _390 = hash(param_6, param_7);
    return lerp(lerp(_364, _373, f.x), lerp(_383, _390, f.x), f.y);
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
    bool _290 = p.x < 0;
    bool _297;
    if (!_290)
    {
        _297 = p.y < 0;
    }
    else
    {
        _297 = _290;
    }
    bool _306;
    if (!_297)
    {
        _306 = p.x >= _101_u_size.x;
    }
    else
    {
        _306 = _297;
    }
    bool _315;
    if (!_306)
    {
        _315 = p.y >= _101_u_size.y;
    }
    else
    {
        _315 = _306;
    }
    if (_315)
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
    float _444;
    float _457;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _101_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _444 = f.x;
        }
        else
        {
            _444 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _457 = f.y;
        }
        else
        {
            _457 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_444 * _457));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _141;
    if ((id >> uint(31)) != 0u)
    {
        _141 = -o.x;
    }
    else
    {
        _141 = o.x;
    }
    int sx = _141;
    return uint((int(id) + sx) + (o.y * 1024));
}

bool solid(uint id)
{
    uint param = id;
    int2 param_1 = int2(1, 1);
    return (int((hd(param, param_1).w * 255.0f) + 0.5f) & 1) != 0;
}

float dust_layer(float2 v, float cell, float size, float seed, float2 drift)
{
    float2 at = (v + (drift * _101_u_world.z)) / cell.xx;
    float2 base = floor(at - 0.5f.xx);
    float per = 4096.0f / cell;
    float sum = 0.0f;
    for (int k = 0; k < 4; k++)
    {
        float2 c = base + float2(float(k & 1), float(k >> 1));
        float2 param = c + seed.xx;
        float param_1 = per;
        float _585 = hash(param, param_1);
        float a = _585;
        float2 param_2 = (c + seed.xx) + 57.0f.xx;
        float param_3 = per;
        float _597 = hash(param_2, param_3);
        float b = _597;
        float2 param_4 = (c + seed.xx) + 113.0f.xx;
        float param_5 = per;
        float _609 = hash(param_4, param_5);
        float e = _609;
        float2 o = float2(a, b) + (float2(sin((_101_u_world.z * (0.1500000059604644775390625f + (0.25f * b))) + (a * 40.0f)), sin((_101_u_world.z * (0.119999997317790985107421875f + (0.2199999988079071044921875f * a))) + (b * 40.0f))) * 0.23999999463558197021484375f);
        float2 d = ((at - c) - o) * cell;
        float s = size * (0.75f + (0.5f * e));
        float bright = (0.119999997317790985107421875f + (((0.87999999523162841796875f * e) * e) * e)) * (0.550000011920928955078125f + (0.449999988079071044921875f * sin((_101_u_world.z * (0.100000001490116119384765625f + (0.1500000059604644775390625f * b))) + (e * 60.0f))));
        sum += (exp((-dot(d, d)) / ((2.0f * s) * s)) * bright);
    }
    return sum;
}

float3 dust(float2 at)
{
    float beam = 0.0f;
    for (int i = 0; i < int(_101_u_veil.w); i++)
    {
        float2 d = ((at - _101_u_lamp[i].xy) - float2(0.0f, 12.0f)) / float2(70.0f, 56.0f);
        beam += (_101_u_lamp[i].z * exp((-dot(d, d)) * 1.5f));
    }
    if (beam < 0.0199999995529651641845703125f)
    {
        return 0.0f.xxx;
    }
    float2 v = at + _101_u_world.xy;
    float2 w = v / 64.0f.xx;
    float2 param = w + float2(_101_u_world.z * 0.02999999932944774627685546875f, 0.0f);
    float param_1 = 64.0f;
    float2 param_2 = (w + 17.0f.xx) - float2(0.0f, _101_u_world.z * 0.02500000037252902984619140625f);
    float param_3 = 64.0f;
    float2 warp = float2(_noise(param, param_1), _noise(param_2, param_3));
    float2 param_4 = ((v / 32.0f.xx) + (warp * 1.60000002384185791015625f)) + float2(_101_u_world.z * 0.0199999995529651641845703125f, (-_101_u_world.z) * 0.02999999932944774627685546875f);
    float param_5 = 128.0f;
    float strand = smoothstep(0.3499999940395355224609375f, 0.75f, _noise(param_4, param_5));
    float2 param_6 = v;
    float param_7 = 8.0f;
    float param_8 = 0.36000001430511474609375f;
    float param_9 = 0.0f;
    float2 param_10 = float2(-0.89999997615814208984375f, 1.2999999523162841796875f);
    float2 param_11 = v;
    float param_12 = 16.0f;
    float param_13 = 0.4799999892711639404296875f;
    float param_14 = 9.0f;
    float2 param_15 = float2(1.2000000476837158203125f, -0.800000011920928955078125f);
    float2 param_16 = v;
    float param_17 = 64.0f;
    float param_18 = 2.2000000476837158203125f;
    float param_19 = 21.0f;
    float2 param_20 = float2(2.2000000476837158203125f, 1.60000002384185791015625f);
    float sum = ((dust_layer(param_6, param_7, param_8, param_9, param_10) * 0.64999997615814208984375f) + (dust_layer(param_11, param_12, param_13, param_14, param_15) * 0.62000000476837158203125f)) + (dust_layer(param_16, param_17, param_18, param_19, param_20) * 0.12999999523162841796875f);
    float2 param_21 = at * 3.0f;
    float param_22 = 4096.0f;
    float _861 = hash(param_21, param_22);
    float haze = (0.0500000007450580596923828125f * strand) + ((_861 - 0.5f) / 255.0f);
    return (float3(1.0f, 0.920000016689300537109375f, 0.7799999713897705078125f) * min(beam, 1.0f)) * (((0.119999997317790985107421875f + (0.87999999523162841796875f * strand)) * sum) + haze);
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
        bool _936 = c.y == 1u;
        bool _945;
        if (_936)
        {
            int2 param_3 = p;
            _945 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _945 = _936;
        }
        if (_945)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _101_u_world.xy;
            float2 _958 = bend(param_4);
            float2 b = _958;
            uint _990;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _983 = t3.x >= 0;
                bool _989;
                if (_983)
                {
                    _989 = t3.y >= 0;
                }
                else
                {
                    _989 = _983;
                }
                if (_989)
                {
                    int2 param_5 = t;
                    _990 = below_at(param_5);
                }
                else
                {
                    _990 = 0u;
                }
                uint g = _990;
                if (g != 0u)
                {
                    uint param_6 = g;
                    int2 param_7 = t3 - (t * int2(3, 3));
                    own = hd(param_6, param_7);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _101_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_8 = r;
                    float param_9 = 256.0f;
                    float2 param_10 = r + 91.0f.xx;
                    float param_11 = 256.0f;
                    float2 rag = (float2(_noise(param_8, param_9), _noise(param_10, param_11)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_12 = at + rag;
                    float4 _1061 = ground_mean(u_ground_all, _u_ground_all_sampler, param_12);
                    float4 _all = _1061;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _1068 = own;
                        float3 _1077 = max((_1068.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _1077.x;
                        own.y = _1077.y;
                        own.z = _1077.z;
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
        float _1178;
        float _1191;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_13 = p + o;
            uint2 d = id_at(param_13);
            bool _1143 = d.x == 0u;
            bool _1170;
            if (!_1143)
            {
                bool _1149 = c.y == 1u;
                bool _1155;
                if (_1149)
                {
                    _1155 = d.y == 1u;
                }
                else
                {
                    _1155 = _1149;
                }
                bool _1168;
                if (!_1155)
                {
                    uint param_14 = c.x;
                    int2 param_15 = o;
                    _1168 = d.x == shift_id(param_14, param_15);
                }
                else
                {
                    _1168 = _1155;
                }
                _1170 = !_1168;
            }
            else
            {
                _1170 = _1143;
            }
            if (_1170)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _1178 = a.x;
            }
            else
            {
                _1178 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _1191 = a.y;
            }
            else
            {
                _1191 = 1.0f - a.y;
            }
            float w = _1178 * _1191;
            sum += (u_ratio.Load(int3(p + o, 0)) * w);
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_101_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _1383;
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
            bool _1360;
            if (over)
            {
                bool _1351 = front.w == 0.0f;
                bool _1359;
                if (!_1351)
                {
                    _1359 = d_1.y > front_order;
                }
                else
                {
                    _1359 = _1351;
                }
                _1360 = _1359;
            }
            else
            {
                _1360 = over;
            }
            bool is_front = _1360;
            bool _1362 = !is_front;
            bool _1370;
            if (_1362)
            {
                _1370 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _1370 = _1362;
            }
            if (_1370)
            {
                continue;
            }
            uint param_23 = here;
            int2 param_24 = sub;
            float4 h = hd(param_23, param_24);
            if (is_front)
            {
                _1383 = 0.0199999995529651641845703125f;
            }
            else
            {
                _1383 = back.w;
            }
            if (h.w <= _1383)
            {
                continue;
            }
            float4 r_1 = u_ratio.Load(int3(p + o_1, 0));
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_101_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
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
    bool _1475 = _101_u_veil.w > 0.0f;
    bool _1485;
    if (_1475)
    {
        _1485 = (u_id.Load(int3(p, 0)).y >> uint(31)) != 0u;
    }
    else
    {
        _1485 = _1475;
    }
    if (_1485)
    {
        float2 param_25 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        res += dust(param_25);
    }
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
