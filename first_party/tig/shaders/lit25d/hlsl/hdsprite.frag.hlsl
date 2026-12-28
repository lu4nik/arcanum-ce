static const float4 _1261[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };

cbuffer HdUniforms : register(b0, space3)
{
    int4 _131_u_size : packoffset(c0);
    float4 _131_u_world : packoffset(c1);
    float4 _131_u_veil : packoffset(c2);
    float4 _131_u_lamp[16] : packoffset(c3);
    float4 _131_u_air : packoffset(c19);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2DArray<float4> u_hd : register(t3, space2);
SamplerState _u_hd_sampler : register(s3, space2);
Texture2D<uint4> u_below : register(t7, space2);
SamplerState _u_below_sampler : register(s7, space2);
Texture2D<float4> u_ratio : register(t2, space2);
SamplerState _u_ratio_sampler : register(s2, space2);
Texture2D<float4> u_up : register(t0, space2);
SamplerState _u_up_sampler : register(s0, space2);
Texture2D<float4> u_ground_own : register(t4, space2);
SamplerState _u_ground_own_sampler : register(s4, space2);
Texture2D<float4> u_ground_all : register(t5, space2);
SamplerState _u_ground_all_sampler : register(s5, space2);
Texture2D<float4> u_lit : register(t6, space2);
SamplerState _u_lit_sampler : register(s6, space2);
Texture2D<float4> u_glow : register(t8, space2);
SamplerState _u_glow_sampler : register(s8, space2);
Texture2D<float4> u_glow2 : register(t9, space2);
SamplerState _u_glow2_sampler : register(s9, space2);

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
    bool _112 = p.x < 0;
    bool _120;
    if (!_112)
    {
        _120 = p.y < 0;
    }
    else
    {
        _120 = _112;
    }
    bool _136;
    if (!_120)
    {
        _136 = p.x >= _131_u_size.x;
    }
    else
    {
        _136 = _120;
    }
    bool _145;
    if (!_136)
    {
        _145 = p.y >= _131_u_size.y;
    }
    else
    {
        _145 = _136;
    }
    if (_145)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _197;
    if ((id >> uint(31)) != 0u)
    {
        _197 = 2 - sub.x;
    }
    else
    {
        _197 = sub.x;
    }
    int hx = _197;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _261 = p.x < 0;
    bool _268;
    if (!_261)
    {
        _268 = p.y < 0;
    }
    else
    {
        _268 = _261;
    }
    bool _277;
    if (!_268)
    {
        _277 = p.x >= _131_u_size.x;
    }
    else
    {
        _277 = _268;
    }
    bool _286;
    if (!_277)
    {
        _286 = p.y >= _131_u_size.y;
    }
    else
    {
        _286 = _277;
    }
    if (_286)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _299 = d.x != 0u;
    bool _306;
    if (_299)
    {
        _306 = (d.y & 65535u) == 1u;
    }
    else
    {
        _306 = _299;
    }
    uint _307;
    if (_306)
    {
        _307 = d.y >> uint(16);
    }
    else
    {
        _307 = 0u;
    }
    return _307;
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
    float _470 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _479 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _489 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _496 = hash(param_6, param_7);
    return lerp(lerp(_470, _479, f.x), lerp(_489, _496, f.x), f.y);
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
    bool _320 = p.x < 0;
    bool _327;
    if (!_320)
    {
        _327 = p.y < 0;
    }
    else
    {
        _327 = _320;
    }
    bool _336;
    if (!_327)
    {
        _336 = p.x >= _131_u_size.x;
    }
    else
    {
        _336 = _327;
    }
    bool _345;
    if (!_336)
    {
        _345 = p.y >= _131_u_size.y;
    }
    else
    {
        _345 = _336;
    }
    if (_345)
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
    float _546;
    float _559;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _131_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _546 = f.x;
        }
        else
        {
            _546 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _559 = f.y;
        }
        else
        {
            _559 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_546 * _559));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _171;
    if ((id >> uint(31)) != 0u)
    {
        _171 = -o.x;
    }
    else
    {
        _171 = o.x;
    }
    int sx = _171;
    return uint((int(id) + sx) + (o.y * 1024));
}

float4 ratio_at(int2 p)
{
    float4 r = u_ratio.Load(int3(p, 0));
    if (r.w > 1.5f)
    {
        r.w -= 2.0f;
    }
    return r;
}

uint water_kind(int2 p)
{
    int2 param = p;
    uint bits = ground_at(param) & 3u;
    return ((bits & 1u) != 0u) ? 1u : bits;
}

float wave_noise(float2 p, float period)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = (f * f) * (3.0f.xx - (f * 2.0f));
    float2 k = float2(127.09999847412109375f, 311.70001220703125f);
    float a = frac(sin(dot(mod(i, period.xx), k)) * 43758.546875f);
    float b = frac(sin(dot(mod(i + float2(1.0f, 0.0f), period.xx), k)) * 43758.546875f);
    float c = frac(sin(dot(mod(i + float2(0.0f, 1.0f), period.xx), k)) * 43758.546875f);
    float d = frac(sin(dot(mod(i + 1.0f.xx, period.xx), k)) * 43758.546875f);
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float2 water_shift(float2 v)
{
    float2 wp = float2(v.x, v.y * 2.0f);
    float2 grad = 0.0f.xx;
    float2 param = (wp + float2(_131_u_world.z * 9.0f, _131_u_world.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * wave_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1261[i].xy * 0.001533980830572545528411865234375f;
        grad += (k * ((_1261[i].w * ((i < 3) ? 1.0f : gust)) * cos(dot(k, wp) - (_131_u_world.z * _1261[i].z))));
    }
    return clamp(float2(grad.x, grad.y * 2.0f) * 120.0f, (-2.5f).xx, 2.5f.xx);
}

float4 hd_water(float2 at, uint kind, float4 still)
{
    int2 i0 = int2(floor(at));
    float2 f = at - float2(i0);
    float4 sum = 0.0f.xxxx;
    float n = 0.0f;
    float _1399;
    float _1412;
    for (int k = 0; k < 4; k++)
    {
        int2 t3 = i0 + int2(k & 1, k >> 1);
        bool _1372 = t3.x < 0;
        bool _1379;
        if (!_1372)
        {
            _1379 = t3.y < 0;
        }
        else
        {
            _1379 = _1372;
        }
        if (_1379)
        {
            continue;
        }
        int2 t = t3 / int2(3, 3);
        int2 param = t;
        if (water_kind(param) != kind)
        {
            continue;
        }
        if ((k & 1) != 0)
        {
            _1399 = f.x;
        }
        else
        {
            _1399 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _1412 = f.y;
        }
        else
        {
            _1412 = 1.0f - f.y;
        }
        float w = _1399 * _1412;
        int2 param_1 = t;
        uint param_2 = id_at(param_1).x;
        int2 param_3 = t3 - (t * int2(3, 3));
        sum += (hd(param_2, param_3) * w);
        n += w;
    }
    float4 _1447;
    if (n > 0.00999999977648258209228515625f)
    {
        _1447 = sum / n.xxxx;
    }
    else
    {
        _1447 = still;
    }
    return _1447;
}

bool solid(uint id)
{
    uint param = id;
    int2 param_1 = int2(1, 1);
    return (int((hd(param, param_1).w * 255.0f) + 0.5f) & 1) != 0;
}

float dust_layer(float2 v, float cell, float size, float seed, float2 drift)
{
    float2 at = (v + (drift * _131_u_world.z)) / cell.xx;
    float2 base = floor(at - 0.5f.xx);
    float per = 4096.0f / cell;
    float sum = 0.0f;
    for (int k = 0; k < 4; k++)
    {
        float2 c = base + float2(float(k & 1), float(k >> 1));
        float2 param = c + seed.xx;
        float param_1 = per;
        float _687 = hash(param, param_1);
        float a = _687;
        float2 param_2 = (c + seed.xx) + 57.0f.xx;
        float param_3 = per;
        float _699 = hash(param_2, param_3);
        float b = _699;
        float2 param_4 = (c + seed.xx) + 113.0f.xx;
        float param_5 = per;
        float _711 = hash(param_4, param_5);
        float e = _711;
        float2 o = float2(a, b) + (float2(sin((_131_u_world.z * (0.1500000059604644775390625f + (0.25f * b))) + (a * 40.0f)), sin((_131_u_world.z * (0.119999997317790985107421875f + (0.2199999988079071044921875f * a))) + (b * 40.0f))) * 0.23999999463558197021484375f);
        float2 d = ((at - c) - o) * cell;
        float s = size * (0.75f + (0.5f * e));
        float bright = (0.119999997317790985107421875f + (((0.87999999523162841796875f * e) * e) * e)) * (0.550000011920928955078125f + (0.449999988079071044921875f * sin((_131_u_world.z * (0.100000001490116119384765625f + (0.1500000059604644775390625f * b))) + (e * 60.0f))));
        sum += (exp((-dot(d, d)) / ((2.0f * s) * s)) * bright);
    }
    return sum;
}

float3 dust(float2 at)
{
    float beam = 0.0f;
    for (int i = 0; i < int(_131_u_veil.w); i++)
    {
        float2 d = ((at - _131_u_lamp[i].xy) - float2(0.0f, 12.0f)) / float2(70.0f, 56.0f);
        beam += (_131_u_lamp[i].z * exp((-dot(d, d)) * 1.5f));
    }
    if (beam < 0.0199999995529651641845703125f)
    {
        return 0.0f.xxx;
    }
    float2 v = at + _131_u_world.xy;
    float2 w = v / 64.0f.xx;
    float2 param = w + float2(_131_u_world.z * 0.02999999932944774627685546875f, 0.0f);
    float param_1 = 64.0f;
    float2 param_2 = (w + 17.0f.xx) - float2(0.0f, _131_u_world.z * 0.02500000037252902984619140625f);
    float param_3 = 64.0f;
    float2 warp = float2(_noise(param, param_1), _noise(param_2, param_3));
    float2 param_4 = ((v / 32.0f.xx) + (warp * 1.60000002384185791015625f)) + float2(_131_u_world.z * 0.0199999995529651641845703125f, (-_131_u_world.z) * 0.02999999932944774627685546875f);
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
    float _963 = hash(param_21, param_22);
    float haze = (0.0500000007450580596923828125f * strand) + ((_963 - 0.5f) / 255.0f);
    return (float3(1.0f, 0.920000016689300537109375f, 0.7799999713897705078125f) * min(beam, 1.0f)) * (((0.119999997317790985107421875f + (0.87999999523162841796875f * strand)) * sum) + haze);
}

float4 wisps(float2 at)
{
    float2 v = (at + _131_u_world.xy) * float2(1.0f, 2.0f);
    float t = _131_u_world.z;
    float2 param = (v / 128.0f.xx) + float2(t * 0.0199999995529651641845703125f, 3.0f);
    float param_1 = 32.0f;
    float2 param_2 = (v / 128.0f.xx) + float2(19.0f, (-t) * 0.0170000009238719940185546875f);
    float param_3 = 32.0f;
    float2 warp = float2(_noise(param, param_1), _noise(param_2, param_3)) - 0.5f.xx;
    float2 param_4 = ((v / 256.0f.xx) - float2(t * 0.02199999988079071044921875f, t * 0.008000000379979610443115234375f)) + (warp * 0.699999988079071044921875f);
    float param_5 = 16.0f;
    float where = _noise(param_4, param_5);
    float2 param_6 = (v / 512.0f.xx) + 5.0f.xx;
    float param_7 = 8.0f;
    where += (0.1599999964237213134765625f * sin((t * 0.0900000035762786865234375f) + ((6.30000019073486328125f * _noise(param_6, param_7)) * 2.0f)));
    float2 s = ((v / 64.0f.xx) - float2(t * 0.14000000059604644775390625f, t * 0.0500000007450580596923828125f)) + (warp * 2.2000000476837158203125f);
    float2 param_8 = s;
    float param_9 = 64.0f;
    float2 param_10 = (s * 2.0f) + 7.0f.xx;
    float param_11 = 128.0f;
    float2 param_12 = (s * 4.0f) + 11.0f.xx;
    float param_13 = 256.0f;
    float shape = ((0.62000000476837158203125f * _noise(param_8, param_9)) + (0.2599999904632568359375f * _noise(param_10, param_11))) + (0.119999997317790985107421875f * _noise(param_12, param_13));
    float a = smoothstep(0.4600000083446502685546875f, 0.839999973773956298828125f, where) * smoothstep(0.300000011920928955078125f, 0.7799999713897705078125f, shape);
    return float4(lerp(float3(0.62000000476837158203125f, 0.64999997615814208984375f, 0.689999997615814208984375f), float3(0.2700000107288360595703125f, 0.3300000131130218505859375f, 0.449999988079071044921875f), _131_u_air.z.xxx), a);
}

float3 glow_at(Texture2D<float4> tex, SamplerState _tex_sampler, inout float2 at)
{
    at = (at / 4.0f.xx) - 0.5f.xx;
    int2 i = int2(floor(at));
    float2 f = at - float2(i);
    int2 m = ((_131_u_size.xy + int2(3, 3)) / int2(4, 4)) - int2(1, 1);
    return lerp(lerp(tex.Load(int3(clamp(i + int2(0, 0), int2(0, 0), m), 0)).xyz, tex.Load(int3(clamp(i + int2(1, 0), int2(0, 0), m), 0)).xyz, f.x.xxx), lerp(tex.Load(int3(clamp(i + int2(0, 1), int2(0, 0), m), 0)).xyz, tex.Load(int3(clamp(i + int2(1, 1), int2(0, 0), m), 0)).xyz, f.x.xxx), f.y.xxx);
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
        bool _1514 = c.y == 1u;
        bool _1523;
        if (_1514)
        {
            int2 param_3 = p;
            _1523 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _1523 = _1514;
        }
        if (_1523)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _131_u_world.xy;
            float2 _1536 = bend(param_4);
            float2 b = _1536;
            uint _1568;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _1561 = t3.x >= 0;
                bool _1567;
                if (_1561)
                {
                    _1567 = t3.y >= 0;
                }
                else
                {
                    _1567 = _1561;
                }
                if (_1567)
                {
                    int2 param_5 = t;
                    _1568 = below_at(param_5);
                }
                else
                {
                    _1568 = 0u;
                }
                uint g = _1568;
                if (g != 0u)
                {
                    uint param_6 = g;
                    int2 param_7 = t3 - (t * int2(3, 3));
                    own = hd(param_6, param_7);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _131_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_8 = r;
                    float param_9 = 256.0f;
                    float2 param_10 = r + 91.0f.xx;
                    float param_11 = 256.0f;
                    float2 rag = (float2(_noise(param_8, param_9), _noise(param_10, param_11)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_12 = at + rag;
                    float4 _1638 = ground_mean(u_ground_all, _u_ground_all_sampler, param_12);
                    float4 _all = _1638;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _1645 = own;
                        float3 _1654 = max((_1645.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _1654.x;
                        own.y = _1654.y;
                        own.z = _1654.z;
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
        float moved = 0.0f;
        float _1756;
        float _1769;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_13 = p + o;
            uint2 d = id_at(param_13);
            bool _1721 = d.x == 0u;
            bool _1748;
            if (!_1721)
            {
                bool _1727 = c.y == 1u;
                bool _1733;
                if (_1727)
                {
                    _1733 = d.y == 1u;
                }
                else
                {
                    _1733 = _1727;
                }
                bool _1746;
                if (!_1733)
                {
                    uint param_14 = c.x;
                    int2 param_15 = o;
                    _1746 = d.x == shift_id(param_14, param_15);
                }
                else
                {
                    _1746 = _1733;
                }
                _1748 = !_1746;
            }
            else
            {
                _1748 = _1721;
            }
            if (_1748)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _1756 = a.x;
            }
            else
            {
                _1756 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _1769 = a.y;
            }
            else
            {
                _1769 = 1.0f - a.y;
            }
            float w = _1756 * _1769;
            int2 param_16 = p + o;
            sum += (ratio_at(param_16) * w);
            if (u_ratio.Load(int3(p + o, 0)).w > 1.5f)
            {
                moved += w;
            }
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        int2 param_17 = p;
        uint kind = water_kind(param_17);
        if ((kind != 0u) && (moved > 0.0f))
        {
            float2 param_18 = (((float2(p3) + 0.5f.xx) / 3.0f.xx) - 0.5f.xx) + _131_u_world.xy;
            float2 d_1 = water_shift(param_18);
            int2 param_19 = p + int2(floor(d_1 + 0.5f.xx));
            if (water_kind(param_19) == kind)
            {
                float2 param_20 = float2(p3) + (d_1 * 3.0f);
                uint param_21 = kind;
                float4 param_22 = own;
                own = lerp(own, hd_water(param_20, param_21, param_22), (moved / n).xxxx);
            }
        }
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_131_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _2028;
    for (int j = -1; j <= 1; j++)
    {
        for (int i = -1; i <= 1; i++)
        {
            int2 o_1 = int2(i, j);
            int2 param_23 = p + o_1;
            uint2 d_2 = id_at(param_23);
            if (d_2.x == 0u)
            {
                continue;
            }
            uint param_24 = d_2.x;
            int2 param_25 = -o_1;
            uint here = shift_id(param_24, param_25);
            if (here == c.x)
            {
                continue;
            }
            bool over = d_2.y > c.y;
            if (c.x != 0u)
            {
                uint param_26 = here;
                if (solid(param_26))
                {
                    over = false;
                }
                else
                {
                    uint param_27 = c.x;
                    int2 param_28 = o_1;
                    uint param_29 = shift_id(param_27, param_28);
                    if (solid(param_29))
                    {
                        over = true;
                    }
                }
            }
            bool _2005;
            if (over)
            {
                bool _1996 = front.w == 0.0f;
                bool _2004;
                if (!_1996)
                {
                    _2004 = d_2.y > front_order;
                }
                else
                {
                    _2004 = _1996;
                }
                _2005 = _2004;
            }
            else
            {
                _2005 = over;
            }
            bool is_front = _2005;
            bool _2007 = !is_front;
            bool _2015;
            if (_2007)
            {
                _2015 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _2015 = _2007;
            }
            if (_2015)
            {
                continue;
            }
            uint param_30 = here;
            int2 param_31 = sub;
            float4 h = hd(param_30, param_31);
            if (is_front)
            {
                _2028 = 0.0199999995529651641845703125f;
            }
            else
            {
                _2028 = back.w;
            }
            if (h.w <= _2028)
            {
                continue;
            }
            int2 param_32 = p + o_1;
            float4 r_1 = ratio_at(param_32);
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_131_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
            if (is_front)
            {
                front = h;
                front_order = d_2.y;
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
    bool _2119 = _131_u_veil.w > 0.0f;
    bool _2129;
    if (_2119)
    {
        _2129 = (u_id.Load(int3(p, 0)).y >> uint(31)) != 0u;
    }
    else
    {
        _2129 = _2119;
    }
    if (_2129)
    {
        float2 param_33 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        res += dust(param_33);
    }
    bool _2144 = _131_u_air.w > 0.00999999977648258209228515625f;
    bool _2154;
    if (_2144)
    {
        _2154 = (u_id.Load(int3(p, 0)).y >> uint(31)) == 0u;
    }
    else
    {
        _2154 = _2144;
    }
    if (_2154)
    {
        float2 param_34 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        float4 w_1 = wisps(param_34);
        float _2177;
        if (c.y == 1u)
        {
            _2177 = 0.2599999904632568359375f;
        }
        else
        {
            _2177 = (c.y == 60000u) ? 0.07999999821186065673828125f : 0.17000000178813934326171875f;
        }
        res = lerp(res, w_1.xyz, ((w_1.w * _131_u_air.w) * _2177).xxx);
        float2 param_35 = float2(p3) + 5.0f.xx;
        float param_36 = 4096.0f;
        float _2198 = hash(param_35, param_36);
        res += ((_2198 - 0.5f) / 255.0f).xxx;
    }
    float2 at_1 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
    float2 param_37 = at_1;
    float3 _2215 = glow_at(u_glow, _u_glow_sampler, param_37);
    float2 param_38 = at_1;
    float3 _2221 = glow_at(u_glow2, _u_glow2_sampler, param_38);
    float3 glow = (_2215 * 0.89999997615814208984375f) + (_2221 * 1.60000002384185791015625f);
    float most = max(glow.x, max(glow.y, glow.z));
    if (most > 0.00200000009499490261077880859375f)
    {
        glow *= ((0.4199999868869781494140625f * (1.0f - exp((-3.400000095367431640625f) * pow(most, 0.75f)))) / most);
        float2 param_39 = float2(p3);
        float param_40 = 4096.0f;
        float _2254 = hash(param_39, param_40);
        glow += ((_2254 - 0.5f) / 255.0f).xxx;
        res = 1.0f.xxx - ((1.0f.xxx - min(res, 1.0f.xxx)) * (1.0f.xxx - glow));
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
