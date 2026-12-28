cbuffer HdUniforms : register(b0, space3)
{
    int4 _115_u_size : packoffset(c0);
    float4 _115_u_world : packoffset(c1);
    float4 _115_u_veil : packoffset(c2);
    float4 _115_u_lamp[16] : packoffset(c3);
    float4 _115_u_air : packoffset(c19);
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
    bool _96 = p.x < 0;
    bool _104;
    if (!_96)
    {
        _104 = p.y < 0;
    }
    else
    {
        _104 = _96;
    }
    bool _120;
    if (!_104)
    {
        _120 = p.x >= _115_u_size.x;
    }
    else
    {
        _120 = _104;
    }
    bool _129;
    if (!_120)
    {
        _129 = p.y >= _115_u_size.y;
    }
    else
    {
        _129 = _120;
    }
    if (_129)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _181;
    if ((id >> uint(31)) != 0u)
    {
        _181 = 2 - sub.x;
    }
    else
    {
        _181 = sub.x;
    }
    int hx = _181;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _245 = p.x < 0;
    bool _252;
    if (!_245)
    {
        _252 = p.y < 0;
    }
    else
    {
        _252 = _245;
    }
    bool _261;
    if (!_252)
    {
        _261 = p.x >= _115_u_size.x;
    }
    else
    {
        _261 = _252;
    }
    bool _270;
    if (!_261)
    {
        _270 = p.y >= _115_u_size.y;
    }
    else
    {
        _270 = _261;
    }
    if (_270)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _283 = d.x != 0u;
    bool _290;
    if (_283)
    {
        _290 = (d.y & 65535u) == 1u;
    }
    else
    {
        _290 = _283;
    }
    uint _291;
    if (_290)
    {
        _291 = d.y >> uint(16);
    }
    else
    {
        _291 = 0u;
    }
    return _291;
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
    float _454 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _463 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _473 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _480 = hash(param_6, param_7);
    return lerp(lerp(_454, _463, f.x), lerp(_473, _480, f.x), f.y);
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
    bool _304 = p.x < 0;
    bool _311;
    if (!_304)
    {
        _311 = p.y < 0;
    }
    else
    {
        _311 = _304;
    }
    bool _320;
    if (!_311)
    {
        _320 = p.x >= _115_u_size.x;
    }
    else
    {
        _320 = _311;
    }
    bool _329;
    if (!_320)
    {
        _329 = p.y >= _115_u_size.y;
    }
    else
    {
        _329 = _320;
    }
    if (_329)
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
    float _531;
    float _544;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _115_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _531 = f.x;
        }
        else
        {
            _531 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _544 = f.y;
        }
        else
        {
            _544 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_531 * _544));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _155;
    if ((id >> uint(31)) != 0u)
    {
        _155 = -o.x;
    }
    else
    {
        _155 = o.x;
    }
    int sx = _155;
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
    float2 at = (v + (drift * _115_u_world.z)) / cell.xx;
    float2 base = floor(at - 0.5f.xx);
    float per = 4096.0f / cell;
    float sum = 0.0f;
    for (int k = 0; k < 4; k++)
    {
        float2 c = base + float2(float(k & 1), float(k >> 1));
        float2 param = c + seed.xx;
        float param_1 = per;
        float _672 = hash(param, param_1);
        float a = _672;
        float2 param_2 = (c + seed.xx) + 57.0f.xx;
        float param_3 = per;
        float _684 = hash(param_2, param_3);
        float b = _684;
        float2 param_4 = (c + seed.xx) + 113.0f.xx;
        float param_5 = per;
        float _696 = hash(param_4, param_5);
        float e = _696;
        float2 o = float2(a, b) + (float2(sin((_115_u_world.z * (0.1500000059604644775390625f + (0.25f * b))) + (a * 40.0f)), sin((_115_u_world.z * (0.119999997317790985107421875f + (0.2199999988079071044921875f * a))) + (b * 40.0f))) * 0.23999999463558197021484375f);
        float2 d = ((at - c) - o) * cell;
        float s = size * (0.75f + (0.5f * e));
        float bright = (0.119999997317790985107421875f + (((0.87999999523162841796875f * e) * e) * e)) * (0.550000011920928955078125f + (0.449999988079071044921875f * sin((_115_u_world.z * (0.100000001490116119384765625f + (0.1500000059604644775390625f * b))) + (e * 60.0f))));
        sum += (exp((-dot(d, d)) / ((2.0f * s) * s)) * bright);
    }
    return sum;
}

float3 dust(float2 at)
{
    float beam = 0.0f;
    for (int i = 0; i < int(_115_u_veil.w); i++)
    {
        float2 d = ((at - _115_u_lamp[i].xy) - float2(0.0f, 12.0f)) / float2(70.0f, 56.0f);
        beam += (_115_u_lamp[i].z * exp((-dot(d, d)) * 1.5f));
    }
    if (beam < 0.0199999995529651641845703125f)
    {
        return 0.0f.xxx;
    }
    float2 v = at + _115_u_world.xy;
    float2 w = v / 64.0f.xx;
    float2 param = w + float2(_115_u_world.z * 0.02999999932944774627685546875f, 0.0f);
    float param_1 = 64.0f;
    float2 param_2 = (w + 17.0f.xx) - float2(0.0f, _115_u_world.z * 0.02500000037252902984619140625f);
    float param_3 = 64.0f;
    float2 warp = float2(_noise(param, param_1), _noise(param_2, param_3));
    float2 param_4 = ((v / 32.0f.xx) + (warp * 1.60000002384185791015625f)) + float2(_115_u_world.z * 0.0199999995529651641845703125f, (-_115_u_world.z) * 0.02999999932944774627685546875f);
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
    float _948 = hash(param_21, param_22);
    float haze = (0.0500000007450580596923828125f * strand) + ((_948 - 0.5f) / 255.0f);
    return (float3(1.0f, 0.920000016689300537109375f, 0.7799999713897705078125f) * min(beam, 1.0f)) * (((0.119999997317790985107421875f + (0.87999999523162841796875f * strand)) * sum) + haze);
}

float4 wisps(float2 at)
{
    float2 v = (at + _115_u_world.xy) * float2(1.0f, 2.0f);
    float t = _115_u_world.z;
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
    float a = smoothstep(0.4199999868869781494140625f, 0.800000011920928955078125f, where) * smoothstep(0.300000011920928955078125f, 0.7799999713897705078125f, shape);
    return float4(lerp(float3(0.62000000476837158203125f, 0.64999997615814208984375f, 0.689999997615814208984375f), float3(0.2700000107288360595703125f, 0.3300000131130218505859375f, 0.449999988079071044921875f), _115_u_air.z.xxx), a);
}

float3 air(float2 at, float amount)
{
    float2 v = at + _115_u_world.xy;
    float2 w = (v / 128.0f.xx) - float2(_115_u_world.z * 0.100000001490116119384765625f, _115_u_world.z * 0.0350000001490116119384765625f);
    float2 param = w;
    float param_1 = 32.0f;
    float drifts = smoothstep(0.37999999523162841796875f, 0.7200000286102294921875f, _noise(param, param_1));
    float2 param_2 = v;
    float param_3 = 32.0f;
    float param_4 = 0.4000000059604644775390625f;
    float param_5 = 33.0f;
    float2 param_6 = float2(-13.0f, -4.0f);
    float2 param_7 = v;
    float param_8 = 64.0f;
    float param_9 = 0.550000011920928955078125f;
    float param_10 = 45.0f;
    float2 param_11 = float2(-17.0f, -7.0f);
    float2 param_12 = v;
    float param_13 = 256.0f;
    float param_14 = 1.0f;
    float param_15 = 71.0f;
    float2 param_16 = float2(-24.0f, -9.0f);
    float sum = (((dust_layer(param_2, param_3, param_4, param_5, param_6) * 0.5f) * (0.20000000298023223876953125f + (0.800000011920928955078125f * drifts))) + ((dust_layer(param_7, param_8, param_9, param_10, param_11) * 0.550000011920928955078125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * drifts)))) + (dust_layer(param_12, param_13, param_14, param_15, param_16) * 0.4199999868869781494140625f);
    return ((lerp(float3(1.0f, 0.9700000286102294921875f, 0.89999997615814208984375f), float3(0.28799998760223388671875f, 0.328000009059906005859375f, 0.4000000059604644775390625f), _115_u_air.z.xxx) * amount) * sum) * 1.7000000476837158203125f;
}

float3 glow_at(Texture2D<float4> tex, SamplerState _tex_sampler, inout float2 at)
{
    at = (at / 4.0f.xx) - 0.5f.xx;
    int2 i = int2(floor(at));
    float2 f = at - float2(i);
    int2 m = ((_115_u_size.xy + int2(3, 3)) / int2(4, 4)) - int2(1, 1);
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
        bool _1261 = c.y == 1u;
        bool _1270;
        if (_1261)
        {
            int2 param_3 = p;
            _1270 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _1270 = _1261;
        }
        if (_1270)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _115_u_world.xy;
            float2 _1283 = bend(param_4);
            float2 b = _1283;
            uint _1315;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _1308 = t3.x >= 0;
                bool _1314;
                if (_1308)
                {
                    _1314 = t3.y >= 0;
                }
                else
                {
                    _1314 = _1308;
                }
                if (_1314)
                {
                    int2 param_5 = t;
                    _1315 = below_at(param_5);
                }
                else
                {
                    _1315 = 0u;
                }
                uint g = _1315;
                if (g != 0u)
                {
                    uint param_6 = g;
                    int2 param_7 = t3 - (t * int2(3, 3));
                    own = hd(param_6, param_7);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _115_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_8 = r;
                    float param_9 = 256.0f;
                    float2 param_10 = r + 91.0f.xx;
                    float param_11 = 256.0f;
                    float2 rag = (float2(_noise(param_8, param_9), _noise(param_10, param_11)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_12 = at + rag;
                    float4 _1385 = ground_mean(u_ground_all, _u_ground_all_sampler, param_12);
                    float4 _all = _1385;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _1392 = own;
                        float3 _1401 = max((_1392.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _1401.x;
                        own.y = _1401.y;
                        own.z = _1401.z;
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
        float _1502;
        float _1515;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_13 = p + o;
            uint2 d = id_at(param_13);
            bool _1467 = d.x == 0u;
            bool _1494;
            if (!_1467)
            {
                bool _1473 = c.y == 1u;
                bool _1479;
                if (_1473)
                {
                    _1479 = d.y == 1u;
                }
                else
                {
                    _1479 = _1473;
                }
                bool _1492;
                if (!_1479)
                {
                    uint param_14 = c.x;
                    int2 param_15 = o;
                    _1492 = d.x == shift_id(param_14, param_15);
                }
                else
                {
                    _1492 = _1479;
                }
                _1494 = !_1492;
            }
            else
            {
                _1494 = _1467;
            }
            if (_1494)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _1502 = a.x;
            }
            else
            {
                _1502 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _1515 = a.y;
            }
            else
            {
                _1515 = 1.0f - a.y;
            }
            float w = _1502 * _1515;
            sum += (u_ratio.Load(int3(p + o, 0)) * w);
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_115_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _1707;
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
            bool _1684;
            if (over)
            {
                bool _1675 = front.w == 0.0f;
                bool _1683;
                if (!_1675)
                {
                    _1683 = d_1.y > front_order;
                }
                else
                {
                    _1683 = _1675;
                }
                _1684 = _1683;
            }
            else
            {
                _1684 = over;
            }
            bool is_front = _1684;
            bool _1686 = !is_front;
            bool _1694;
            if (_1686)
            {
                _1694 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _1694 = _1686;
            }
            if (_1694)
            {
                continue;
            }
            uint param_23 = here;
            int2 param_24 = sub;
            float4 h = hd(param_23, param_24);
            if (is_front)
            {
                _1707 = 0.0199999995529651641845703125f;
            }
            else
            {
                _1707 = back.w;
            }
            if (h.w <= _1707)
            {
                continue;
            }
            float4 r_1 = u_ratio.Load(int3(p + o_1, 0));
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_115_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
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
    bool _1799 = _115_u_veil.w > 0.0f;
    bool _1809;
    if (_1799)
    {
        _1809 = (u_id.Load(int3(p, 0)).y >> uint(31)) != 0u;
    }
    else
    {
        _1809 = _1799;
    }
    if (_1809)
    {
        float2 param_25 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        res += dust(param_25);
    }
    bool _1825 = _115_u_air.y > 0.00999999977648258209228515625f;
    bool _1835;
    if (_1825)
    {
        _1835 = (u_id.Load(int3(p, 0)).y >> uint(31)) == 0u;
    }
    else
    {
        _1835 = _1825;
    }
    if (_1835)
    {
        float2 param_26 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        float4 w_1 = wisps(param_26);
        float _1858;
        if (c.y == 1u)
        {
            _1858 = 0.3400000035762786865234375f;
        }
        else
        {
            _1858 = (c.y == 60000u) ? 0.100000001490116119384765625f : 0.2199999988079071044921875f;
        }
        res = lerp(res, w_1.xyz, ((w_1.w * _115_u_air.y) * _1858).xxx);
        float2 param_27 = float2(p3) + 5.0f.xx;
        float param_28 = 4096.0f;
        float _1878 = hash(param_27, param_28);
        res += ((_1878 - 0.5f) / 255.0f).xxx;
    }
    if (_115_u_air.y > 0.00999999977648258209228515625f)
    {
        float2 param_29 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        float param_30 = _115_u_air.y * (((u_id.Load(int3(p, 0)).y >> uint(31)) != 0u) ? 0.3499999940395355224609375f : 1.0f);
        res += air(param_29, param_30);
    }
    float2 at_1 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
    float2 param_31 = at_1;
    float3 _1922 = glow_at(u_glow, _u_glow_sampler, param_31);
    float2 param_32 = at_1;
    float3 _1927 = glow_at(u_glow2, _u_glow2_sampler, param_32);
    float3 glow = (_1922 * 0.89999997615814208984375f) + (_1927 * 1.60000002384185791015625f);
    float most = max(glow.x, max(glow.y, glow.z));
    if (most > 0.00200000009499490261077880859375f)
    {
        glow *= ((0.4199999868869781494140625f * (1.0f - exp((-3.400000095367431640625f) * pow(most, 0.75f)))) / most);
        float2 param_33 = float2(p3);
        float param_34 = 4096.0f;
        float _1959 = hash(param_33, param_34);
        glow += ((_1959 - 0.5f) / 255.0f).xxx;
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
