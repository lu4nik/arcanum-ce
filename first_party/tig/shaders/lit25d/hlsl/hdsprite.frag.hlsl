static const float4 _1272[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };

cbuffer HdUniforms : register(b0, space3)
{
    int4 _142_u_size : packoffset(c0);
    float4 _142_u_world : packoffset(c1);
    float4 _142_u_veil : packoffset(c2);
    float4 _142_u_lamp[16] : packoffset(c3);
    float4 _142_u_air : packoffset(c19);
    float4 _142_u_flame[32] : packoffset(c20);
    float4 _142_u_wall[16] : packoffset(c52);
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
    bool _120 = p.x < 0;
    bool _128;
    if (!_120)
    {
        _128 = p.y < 0;
    }
    else
    {
        _128 = _120;
    }
    bool _147;
    if (!_128)
    {
        _147 = p.x >= _142_u_size.x;
    }
    else
    {
        _147 = _128;
    }
    bool _156;
    if (!_147)
    {
        _156 = p.y >= _142_u_size.y;
    }
    else
    {
        _156 = _147;
    }
    if (_156)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _208;
    if ((id >> uint(31)) != 0u)
    {
        _208 = 2 - sub.x;
    }
    else
    {
        _208 = sub.x;
    }
    int hx = _208;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _272 = p.x < 0;
    bool _279;
    if (!_272)
    {
        _279 = p.y < 0;
    }
    else
    {
        _279 = _272;
    }
    bool _288;
    if (!_279)
    {
        _288 = p.x >= _142_u_size.x;
    }
    else
    {
        _288 = _279;
    }
    bool _297;
    if (!_288)
    {
        _297 = p.y >= _142_u_size.y;
    }
    else
    {
        _297 = _288;
    }
    if (_297)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _310 = d.x != 0u;
    bool _317;
    if (_310)
    {
        _317 = (d.y & 65535u) == 1u;
    }
    else
    {
        _317 = _310;
    }
    uint _318;
    if (_317)
    {
        _318 = d.y >> uint(16);
    }
    else
    {
        _318 = 0u;
    }
    return _318;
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
    float _481 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _490 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _500 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _507 = hash(param_6, param_7);
    return lerp(lerp(_481, _490, f.x), lerp(_500, _507, f.x), f.y);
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
    bool _331 = p.x < 0;
    bool _338;
    if (!_331)
    {
        _338 = p.y < 0;
    }
    else
    {
        _338 = _331;
    }
    bool _347;
    if (!_338)
    {
        _347 = p.x >= _142_u_size.x;
    }
    else
    {
        _347 = _338;
    }
    bool _356;
    if (!_347)
    {
        _356 = p.y >= _142_u_size.y;
    }
    else
    {
        _356 = _347;
    }
    if (_356)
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
    float _557;
    float _570;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _142_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _557 = f.x;
        }
        else
        {
            _557 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _570 = f.y;
        }
        else
        {
            _570 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_557 * _570));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _182;
    if ((id >> uint(31)) != 0u)
    {
        _182 = -o.x;
    }
    else
    {
        _182 = o.x;
    }
    int sx = _182;
    return uint((int(id) + sx) + (o.y * 1024));
}

float4 ratio_at(int2 p)
{
    float4 r = u_ratio.Load(int3(p, 0));
    r.w -= (2.0f * floor(r.w * 0.5f));
    return r;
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
    float2 param = (wp + float2(_142_u_world.z * 9.0f, _142_u_world.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * wave_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1272[i].xy * 0.001533980830572545528411865234375f;
        grad += (k * ((_1272[i].w * ((i < 3) ? 1.0f : gust)) * cos(dot(k, wp) - (_142_u_world.z * _1272[i].z))));
    }
    return clamp(float2(grad.x, grad.y * 2.0f) * 120.0f, (-2.5f).xx, 2.5f.xx);
}

float4 hd_water(float2 at, float4 still)
{
    int2 i0 = int2(floor(at));
    float2 f = at - float2(i0);
    float4 sum = 0.0f.xxxx;
    float n = 0.0f;
    float _1398;
    float _1411;
    for (int k = 0; k < 4; k++)
    {
        int2 t3 = i0 + int2(k & 1, k >> 1);
        bool _1371 = t3.x < 0;
        bool _1378;
        if (!_1371)
        {
            _1378 = t3.y < 0;
        }
        else
        {
            _1378 = _1371;
        }
        if (_1378)
        {
            continue;
        }
        int2 t = t3 / int2(3, 3);
        int2 param = t;
        if ((ground_at(param) & 3u) == 0u)
        {
            continue;
        }
        if ((k & 1) != 0)
        {
            _1398 = f.x;
        }
        else
        {
            _1398 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _1411 = f.y;
        }
        else
        {
            _1411 = 1.0f - f.y;
        }
        float w = _1398 * _1411;
        int2 param_1 = t;
        uint param_2 = id_at(param_1).x;
        int2 param_3 = t3 - (t * int2(3, 3));
        sum += (hd(param_2, param_3) * w);
        n += w;
    }
    float4 _1446;
    if (n > 0.00999999977648258209228515625f)
    {
        _1446 = sum / n.xxxx;
    }
    else
    {
        _1446 = still;
    }
    return _1446;
}

float height_at(int2 t3, int2 p, uint id)
{
    bool _1460 = t3.x < 0;
    bool _1467;
    if (!_1460)
    {
        _1467 = t3.y < 0;
    }
    else
    {
        _1467 = _1460;
    }
    if (_1467)
    {
        return -1.0f;
    }
    int2 t = t3 / int2(3, 3);
    bool _1480 = any(bool2(t.x != p.x, t.y != p.y));
    bool _1495;
    if (_1480)
    {
        int2 param = t;
        uint param_1 = id;
        int2 param_2 = t - p;
        _1495 = id_at(param).x != shift_id(param_1, param_2);
    }
    else
    {
        _1495 = _1480;
    }
    if (_1495)
    {
        return -1.0f;
    }
    uint param_3 = id;
    int2 param_4 = t - p;
    uint param_5 = shift_id(param_3, param_4);
    int2 param_6 = t3 - (t * int2(3, 3));
    float4 c = hd(param_5, param_6);
    float _1519;
    if (c.w > 0.89999997615814208984375f)
    {
        _1519 = sqrt(dot(c.xyz, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    }
    else
    {
        _1519 = -1.0f;
    }
    return _1519;
}

float wall_relief(int2 p3, uint id, float foot)
{
    int2 p = p3 / int2(3, 3);
    float2 at = (float2(p3) + 0.5f.xx) / 3.0f.xx;
    float2 pull = 0.0f.xx;
    float _all = 0.449999988079071044921875f;
    for (int i = 0; i < 16; i++)
    {
        float4 l = _142_u_wall[i];
        if (l.w == 0.0f)
        {
            break;
        }
        float2 d = l.xy - at;
        float r = floor(l.w);
        float dist = length(float2(d.x, d.y));
        if (dist >= r)
        {
            continue;
        }
        float a = 1.0f - (dist / r);
        a *= (((a * frac(l.w)) * 2.0f) * smoothstep(-14.0f, 0.0f, l.z - foot));
        _all += a;
        pull += ((d * a) / sqrt(dot(d, d) + 576.0f).xx);
    }
    pull /= _all.xx;
    int2 param = p3;
    int2 param_1 = p;
    uint param_2 = id;
    float mid = height_at(param, param_1, param_2);
    if (mid < 0.0f)
    {
        return 1.0f;
    }
    float2 g = 0.0f.xx;
    float around = 0.0f;
    float n = 0.0f;
    for (int k = 0; k < 6; k++)
    {
        float a_1 = (float(k) * 1.0471975803375244140625f) + ((k < 3) ? 0.0f : 0.52359879016876220703125f);
        float2 o = float2(cos(a_1), sin(a_1));
        int2 e = int2(floor((o * ((k < 3) ? 2.5f : 7.0f)) + 0.5f.xx));
        int2 param_3 = p3 + e;
        int2 param_4 = p;
        uint param_5 = id;
        float h = height_at(param_3, param_4, param_5);
        int2 param_6 = p3 - e;
        int2 param_7 = p;
        uint param_8 = id;
        float l_1 = height_at(param_6, param_7, param_8);
        if ((h < 0.0f) || (l_1 < 0.0f))
        {
            continue;
        }
        g += ((o * (h - l_1)) * ((k < 3) ? 0.4000000059604644775390625f : 0.5f));
        around += (h + l_1);
        n += 2.0f;
    }
    float _1730;
    if (n > 0.0f)
    {
        _1730 = around / n;
    }
    else
    {
        _1730 = mid;
    }
    around = _1730;
    float even = 1.0f / (around + 0.119999997317790985107421875f);
    float s = ((-dot(g, pull)) * even) * 10.0f;
    float deep = clamp(((around - mid) * even) * 1.2000000476837158203125f, 0.0f, 0.25f);
    return (1.0f + ((0.699999988079071044921875f * s) / (1.0f + abs(s)))) * (1.0f - deep);
}

bool solid(uint id)
{
    uint param = id;
    int2 param_1 = int2(1, 1);
    return (int((hd(param, param_1).w * 255.0f) + 0.5f) & 1) != 0;
}

float dust_layer(float2 v, float cell, float size, float seed, float2 drift)
{
    float2 at = (v + (drift * _142_u_world.z)) / cell.xx;
    float2 base = floor(at - 0.5f.xx);
    float per = 4096.0f / cell;
    float sum = 0.0f;
    for (int k = 0; k < 4; k++)
    {
        float2 c = base + float2(float(k & 1), float(k >> 1));
        float2 param = c + seed.xx;
        float param_1 = per;
        float _698 = hash(param, param_1);
        float a = _698;
        float2 param_2 = (c + seed.xx) + 57.0f.xx;
        float param_3 = per;
        float _710 = hash(param_2, param_3);
        float b = _710;
        float2 param_4 = (c + seed.xx) + 113.0f.xx;
        float param_5 = per;
        float _722 = hash(param_4, param_5);
        float e = _722;
        float2 o = float2(a, b) + (float2(sin((_142_u_world.z * (0.1500000059604644775390625f + (0.25f * b))) + (a * 40.0f)), sin((_142_u_world.z * (0.119999997317790985107421875f + (0.2199999988079071044921875f * a))) + (b * 40.0f))) * 0.23999999463558197021484375f);
        float2 d = ((at - c) - o) * cell;
        float s = size * (0.75f + (0.5f * e));
        float bright = (0.119999997317790985107421875f + (((0.87999999523162841796875f * e) * e) * e)) * (0.550000011920928955078125f + (0.449999988079071044921875f * sin((_142_u_world.z * (0.100000001490116119384765625f + (0.1500000059604644775390625f * b))) + (e * 60.0f))));
        sum += (exp((-dot(d, d)) / ((2.0f * s) * s)) * bright);
    }
    return sum;
}

float3 dust(float2 at)
{
    float beam = 0.0f;
    for (int i = 0; i < int(_142_u_veil.w); i++)
    {
        float2 d = ((at - _142_u_lamp[i].xy) - float2(0.0f, 12.0f)) / float2(70.0f, 56.0f);
        beam += (_142_u_lamp[i].z * exp((-dot(d, d)) * 1.5f));
    }
    if (beam < 0.0199999995529651641845703125f)
    {
        return 0.0f.xxx;
    }
    float2 v = at + _142_u_world.xy;
    float2 w = v / 64.0f.xx;
    float2 param = w + float2(_142_u_world.z * 0.02999999932944774627685546875f, 0.0f);
    float param_1 = 64.0f;
    float2 param_2 = (w + 17.0f.xx) - float2(0.0f, _142_u_world.z * 0.02500000037252902984619140625f);
    float param_3 = 64.0f;
    float2 warp = float2(_noise(param, param_1), _noise(param_2, param_3));
    float2 param_4 = ((v / 32.0f.xx) + (warp * 1.60000002384185791015625f)) + float2(_142_u_world.z * 0.0199999995529651641845703125f, (-_142_u_world.z) * 0.02999999932944774627685546875f);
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
    float _974 = hash(param_21, param_22);
    float haze = (0.0500000007450580596923828125f * strand) + ((_974 - 0.5f) / 255.0f);
    return (float3(1.0f, 0.920000016689300537109375f, 0.7799999713897705078125f) * min(beam, 1.0f)) * (((0.119999997317790985107421875f + (0.87999999523162841796875f * strand)) * sum) + haze);
}

float4 wisps(float2 at)
{
    float2 v = (at + _142_u_world.xy) * float2(1.0f, 2.0f);
    float t = _142_u_world.z;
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
    return float4(lerp(float3(0.62000000476837158203125f, 0.64999997615814208984375f, 0.689999997615814208984375f), float3(0.2700000107288360595703125f, 0.3300000131130218505859375f, 0.449999988079071044921875f), _142_u_air.z.xxx), a);
}

float3 glow_at(Texture2D<float4> tex, SamplerState _tex_sampler, inout float2 at)
{
    at = (at / 4.0f.xx) - 0.5f.xx;
    int2 i = int2(floor(at));
    float2 f = at - float2(i);
    int2 m = ((_142_u_size.xy + int2(3, 3)) / int2(4, 4)) - int2(1, 1);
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
        bool _1827 = c.y == 1u;
        bool _1836;
        if (_1827)
        {
            int2 param_3 = p;
            _1836 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _1836 = _1827;
        }
        if (_1836)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _142_u_world.xy;
            float2 _1849 = bend(param_4);
            float2 b = _1849;
            uint _1881;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _1874 = t3.x >= 0;
                bool _1880;
                if (_1874)
                {
                    _1880 = t3.y >= 0;
                }
                else
                {
                    _1880 = _1874;
                }
                if (_1880)
                {
                    int2 param_5 = t;
                    _1881 = below_at(param_5);
                }
                else
                {
                    _1881 = 0u;
                }
                uint g = _1881;
                if (g != 0u)
                {
                    uint param_6 = g;
                    int2 param_7 = t3 - (t * int2(3, 3));
                    own = hd(param_6, param_7);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _142_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_8 = r;
                    float param_9 = 256.0f;
                    float2 param_10 = r + 91.0f.xx;
                    float param_11 = 256.0f;
                    float2 rag = (float2(_noise(param_8, param_9), _noise(param_10, param_11)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_12 = at + rag;
                    float4 _1951 = ground_mean(u_ground_all, _u_ground_all_sampler, param_12);
                    float4 _all = _1951;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _1958 = own;
                        float3 _1967 = max((_1958.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _1967.x;
                        own.y = _1967.y;
                        own.z = _1967.z;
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
        float _2069;
        float _2082;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_13 = p + o;
            uint2 d = id_at(param_13);
            bool _2034 = d.x == 0u;
            bool _2061;
            if (!_2034)
            {
                bool _2040 = c.y == 1u;
                bool _2046;
                if (_2040)
                {
                    _2046 = d.y == 1u;
                }
                else
                {
                    _2046 = _2040;
                }
                bool _2059;
                if (!_2046)
                {
                    uint param_14 = c.x;
                    int2 param_15 = o;
                    _2059 = d.x == shift_id(param_14, param_15);
                }
                else
                {
                    _2059 = _2046;
                }
                _2061 = !_2059;
            }
            else
            {
                _2061 = _2034;
            }
            if (_2061)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _2069 = a.x;
            }
            else
            {
                _2069 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _2082 = a.y;
            }
            else
            {
                _2082 = 1.0f - a.y;
            }
            float w = _2069 * _2082;
            int2 param_16 = p + o;
            sum += (ratio_at(param_16) * w);
            moved += ((w * floor(u_ratio.Load(int3(p + o, 0)).w * 0.5f)) / 15.0f);
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        moved /= n;
        if (moved > 0.0f)
        {
            float2 param_17 = (((float2(p3) + 0.5f.xx) / 3.0f.xx) - 0.5f.xx) + _142_u_world.xy;
            float2 d_1 = water_shift(param_17) * moved;
            float2 param_18 = float2(p3) + (d_1 * 3.0f);
            float4 param_19 = own;
            own = lerp(own, hd_water(param_18, param_19), smoothstep(0.0f, 0.1500000059604644775390625f, moved).xxxx);
        }
        bool _2182 = c.y > 1u;
        bool _2193;
        if (_2182)
        {
            _2193 = (u_id.Load(int3(p, 0)).y & 65536u) != 0u;
        }
        else
        {
            _2193 = _2182;
        }
        if (_2193)
        {
            int2 param_20 = p3;
            uint param_21 = c.x;
            float param_22 = float(c.y) - 16002.0f;
            float4 _2208 = sum;
            float3 _2210 = _2208.xyz * wall_relief(param_20, param_21, param_22);
            sum.x = _2210.x;
            sum.y = _2210.y;
            sum.z = _2210.z;
        }
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_142_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _2362;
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
            bool _2339;
            if (over)
            {
                bool _2330 = front.w == 0.0f;
                bool _2338;
                if (!_2330)
                {
                    _2338 = d_2.y > front_order;
                }
                else
                {
                    _2338 = _2330;
                }
                _2339 = _2338;
            }
            else
            {
                _2339 = over;
            }
            bool is_front = _2339;
            bool _2341 = !is_front;
            bool _2349;
            if (_2341)
            {
                _2349 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _2349 = _2341;
            }
            if (_2349)
            {
                continue;
            }
            uint param_30 = here;
            int2 param_31 = sub;
            float4 h = hd(param_30, param_31);
            if (is_front)
            {
                _2362 = 0.0199999995529651641845703125f;
            }
            else
            {
                _2362 = back.w;
            }
            if (h.w <= _2362)
            {
                continue;
            }
            int2 param_32 = p + o_1;
            float4 r_1 = ratio_at(param_32);
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_142_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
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
    bool _2453 = _142_u_veil.w > 0.0f;
    bool _2463;
    if (_2453)
    {
        _2463 = (u_id.Load(int3(p, 0)).y >> uint(31)) != 0u;
    }
    else
    {
        _2463 = _2453;
    }
    if (_2463)
    {
        float2 param_33 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        res += dust(param_33);
    }
    bool _2478 = _142_u_air.w > 0.00999999977648258209228515625f;
    bool _2488;
    if (_2478)
    {
        _2488 = (u_id.Load(int3(p, 0)).y >> uint(31)) == 0u;
    }
    else
    {
        _2488 = _2478;
    }
    if (_2488)
    {
        float2 param_34 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
        float4 w_1 = wisps(param_34);
        float _2511;
        if (c.y == 1u)
        {
            _2511 = 0.2599999904632568359375f;
        }
        else
        {
            _2511 = (c.y == 60000u) ? 0.07999999821186065673828125f : 0.17000000178813934326171875f;
        }
        res = lerp(res, w_1.xyz, ((w_1.w * _142_u_air.w) * _2511).xxx);
        float2 param_35 = float2(p3) + 5.0f.xx;
        float param_36 = 4096.0f;
        float _2532 = hash(param_35, param_36);
        res += ((_2532 - 0.5f) / 255.0f).xxx;
    }
    float2 at_1 = (float2(p3) + 0.5f.xx) / 3.0f.xx;
    float2 param_37 = at_1;
    float3 _2549 = glow_at(u_glow, _u_glow_sampler, param_37);
    float2 param_38 = at_1;
    float3 _2554 = glow_at(u_glow2, _u_glow2_sampler, param_38);
    float3 glow = (_2549 * 0.89999997615814208984375f) + (_2554 * 1.60000002384185791015625f);
    float most = max(glow.x, max(glow.y, glow.z));
    if (most > 0.00200000009499490261077880859375f)
    {
        glow *= ((0.4199999868869781494140625f * (1.0f - exp((-3.400000095367431640625f) * pow(most, 0.75f)))) / most);
        float2 param_39 = float2(p3);
        float param_40 = 4096.0f;
        float _2587 = hash(param_39, param_40);
        glow += ((_2587 - 0.5f) / 255.0f).xxx;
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
