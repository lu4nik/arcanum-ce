static const float4 _1318[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float _1897[4] = { 6.0f, 14.0f, 25.0f, 40.0f };
static const float _1915[4] = { 4.0f, 3.0f, 2.0f, 1.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _207_u_rect : packoffset(c0);
    float4 _207_u_sundir : packoffset(c1);
    float4 _207_u_grade : packoffset(c2);
    float4 _207_u_params : packoffset(c3);
    int4 _207_u_iparams : packoffset(c4);
    float4 _207_u_hd : packoffset(c5);
    float4 _207_u_lpos[64] : packoffset(c6);
    float4 _207_u_lcol[64] : packoffset(c70);
    float4 _207_u_weather : packoffset(c134);
    float4 _207_u_candle[64] : packoffset(c135);
    float4 _207_u_air : packoffset(c199);
    float4 _207_u_stack[16] : packoffset(c200);
};

Texture2D<uint4> u_gbuf : register(t1, space2);
SamplerState _u_gbuf_sampler : register(s1, space2);
Texture2D<float4> u_geo : register(t2, space2);
SamplerState _u_geo_sampler : register(s2, space2);
Texture2D<float4> u_color : register(t0, space2);
SamplerState _u_color_sampler : register(s0, space2);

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

static bool g_contact;
static float3 g_foam;
static uint g_rcls;
static float g_wave_h;
static float2 g_ripple_grad;
static float2 g_water_grad;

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

uint2 spvTextureSize(Texture2D<float4> Tex, uint Level, out uint Param)
{
    uint2 ret;
    Tex.GetDimensions(Level, ret.x, ret.y, Param);
    return ret;
}

uint code_at(int2 q)
{
    bool _184 = q.x < 0;
    bool _192;
    if (!_184)
    {
        _192 = q.y < 0;
    }
    else
    {
        _192 = _184;
    }
    bool _213;
    if (!_192)
    {
        _213 = q.x >= _207_u_rect.z;
    }
    else
    {
        _213 = _192;
    }
    bool _223;
    if (!_213)
    {
        _223 = q.y >= _207_u_rect.w;
    }
    else
    {
        _223 = _213;
    }
    if (_223)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _251 = q.x < 0;
    bool _258;
    if (!_251)
    {
        _258 = q.y < 0;
    }
    else
    {
        _258 = _251;
    }
    bool _267;
    if (!_258)
    {
        _267 = q.x >= _207_u_rect.z;
    }
    else
    {
        _267 = _258;
    }
    bool _276;
    if (!_267)
    {
        _276 = q.y >= _207_u_rect.w;
    }
    else
    {
        _276 = _267;
    }
    if (_276)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _287 = r != 4294967295u;
    bool _294;
    if (_287)
    {
        _294 = (r >> uint(31)) != 0u;
    }
    else
    {
        _294 = _287;
    }
    bool _301;
    if (_294)
    {
        _301 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _301 = _294;
    }
    return _301;
}

uint cls_of(uint c)
{
    return (c >> uint(16)) & 15u;
}

float leaf_of(float3 c)
{
    return smoothstep(0.119999997317790985107421875f, 0.300000011920928955078125f, (c.y - c.z) / max(c.y, 0.02999999932944774627685546875f)) * smoothstep(0.7799999713897705078125f, 0.89999997615814208984375f, c.y / max(c.x, 0.00999999977648258209228515625f));
}

float3 world_at(int2 q)
{
    float4 g = u_geo.Load(int3(q, 0));
    return float3(float(q.x), g.x * 2.0f, g.y);
}

float ign(float2 p)
{
    return frac(52.98291778564453125f * frac(dot(p, float2(0.067110560834407806396484375f, 0.005837149918079376220703125f))));
}

float2 wind_dir()
{
    float a = 0.3499999940395355224609375f + (0.5f * sin(_207_u_params.z * 0.0130000002682209014892578125f));
    return float2(cos(a), sin(a));
}

float fog_hash(inout float2 c, float period)
{
    c = mod(c, period.xx);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float fog_noise(float2 p, float period)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = (f * f) * (3.0f.xx - (f * 2.0f));
    float2 param = i;
    float param_1 = period;
    float _1041 = fog_hash(param, param_1);
    float a = _1041;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1049 = fog_hash(param_2, param_3);
    float b = _1049;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1057 = fog_hash(param_4, param_5);
    float c = _1057;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1065 = fog_hash(param_6, param_7);
    float d = _1065;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _207_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_207_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_207_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_207_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
    float bend = smoothstep(12.0f, 150.0f, tall) * (1.0f + (0.5f * smoothstep(150.0f, 300.0f, tall)));
    return ((bend * (0.4000000059604644775390625f + (1.60000002384185791015625f * g))) * ((0.89999997615814208984375f * body) + (0.60000002384185791015625f * flutter))) * wind_dir().x;
}

float3 wind_foliage(int2 p, int2 q, uint code, float3 src)
{
    float3 param = src;
    if (leaf_of(param) < 0.25f)
    {
        return src;
    }
    float tall = float(code & 65535u) - float(q.y);
    if (tall < 12.0f)
    {
        return src;
    }
    float2 pw = float2(q) + _207_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _207_u_rect.xy;
    bool _2352 = code_at(param_3) != code;
    bool _2365;
    if (!_2352)
    {
        int2 param_4 = b - _207_u_rect.xy;
        _2365 = code_at(param_4) != code;
    }
    else
    {
        _2365 = _2352;
    }
    if (_2365)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2385 = leaf_of(param_5) < 0.25f;
    bool _2393;
    if (!_2385)
    {
        float3 param_6 = cb;
        _2393 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2393 = _2385;
    }
    if (_2393)
    {
        return src;
    }
    return lerp(ca, cb, f.xxx);
}

float luma(int2 p)
{
    return dot(u_color.Load(int3(p, 0)).xyz, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
}

bool painted_water(float3 c)
{
    bool _1421 = c.z > (c.x * 1.39999997615814208984375f);
    bool _1431;
    if (_1421)
    {
        _1431 = c.y > (c.x * 1.14999997615814208984375f);
    }
    else
    {
        _1431 = _1421;
    }
    return _1431;
}

float2 water_waves(float2 wp)
{
    float2 grad = 0.0f.xx;
    float2 ripple = 0.0f.xx;
    float h = 0.0f;
    float2 param = (wp + float2(_207_u_params.z * 9.0f, _207_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1318[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_207_u_params.z * _1318[i].z);
        float a = _1318[i].w * ((i < 3) ? 1.0f : gust);
        h += (a * sin(ph));
        float2 g = k * (a * cos(ph));
        grad += g;
        if (i >= 3)
        {
            ripple += g;
        }
    }
    g_wave_h = h;
    g_ripple_grad = ripple;
    g_water_grad = grad;
    return grad;
}

bool water_code(uint c)
{
    bool _1435 = c != 4294967295u;
    bool _1442;
    if (_1435)
    {
        uint param = c;
        _1442 = cls_of(param) == 0u;
    }
    else
    {
        _1442 = _1435;
    }
    bool _1450;
    if (_1442)
    {
        _1450 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1450 = _1442;
    }
    bool _1458;
    if (_1450)
    {
        _1458 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1458 = _1450;
    }
    return _1458;
}

float3 water_fetch(inout float2 sp)
{
    uint _1594_dummy_parameter;
    sp = clamp(sp, 0.0f.xx, float2(int2(spvTextureSize(u_color, uint(0), _1594_dummy_parameter)) - int2(2, 2)));
    int2 i0 = int2(floor(sp));
    float2 f = sp - float2(i0);
    float3 a = u_color.Load(int3(i0, 0)).xyz;
    float3 b = u_color.Load(int3(i0 + int2(1, 0), 0)).xyz;
    float3 c = u_color.Load(int3(i0 + int2(0, 1), 0)).xyz;
    float3 d = u_color.Load(int3(i0 + int2(1, 1), 0)).xyz;
    return lerp(lerp(a, b, f.x.xxx), lerp(c, d, f.x.xxx), f.y.xxx);
}

bool water_look(float3 c)
{
    float l = dot(c, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    return (c.y >= (c.x * 0.949999988079071044921875f)) && (l < 0.4199999868869781494140625f);
}

bool land_at(int2 q)
{
    int2 sp = q + _207_u_rect.xy;
    bool _1471 = any(bool2(sp.x < int2(0, 0).x, sp.y < int2(0, 0).y));
    bool _1481;
    if (!_1471)
    {
        uint _1478_dummy_parameter;
        int2 _1478 = int2(spvTextureSize(u_color, uint(0), _1478_dummy_parameter));
        _1481 = any(bool2(sp.x >= _1478.x, sp.y >= _1478.y));
    }
    else
    {
        _1481 = _1471;
    }
    if (_1481)
    {
        return false;
    }
    int2 param = q;
    uint c = code_at(param);
    bool _1490 = c == 4294967295u;
    bool _1498;
    if (!_1490)
    {
        uint param_1 = c;
        _1498 = cls_of(param_1) != 0u;
    }
    else
    {
        _1498 = _1490;
    }
    if (_1498)
    {
        return false;
    }
    uint wb = (c >> uint(21)) & 3u;
    if ((wb & 1u) != 0u)
    {
        return false;
    }
    if (wb == 0u)
    {
        return true;
    }
    uint _1520_dummy_parameter;
    int2 m = int2(spvTextureSize(u_color, uint(0), _1520_dummy_parameter)) - int2(1, 1);
    float3 col = u_color.Load(int3(sp, 0)).xyz;
    if (((u_gbuf.Load(int3(q, 0)).x >> uint(25)) & 1u) == 0u)
    {
        float3 param_2 = col;
        return !water_look(param_2);
    }
    col += (((u_color.Load(int3(min((sp + int2(2, 0)), m), 0)).xyz + u_color.Load(int3(max((sp - int2(2, 0)), int2(0, 0)), 0)).xyz) + u_color.Load(int3(min((sp + int2(1, 2)), m), 0)).xyz) + u_color.Load(int3(max((sp - int2(1, 2)), int2(0, 0)), 0)).xyz);
    return col.z < (col.x * 1.2000000476837158203125f);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src)
{
    float2 pw = float2(q) + _207_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1674 = water_waves(param);
    float2 grad = _1674;
    float h = g_wave_h;
    float2 d = float2(grad.x, grad.y * 2.0f) * 120.0f;
    d = clamp(d, (-2.5f).xx, 2.5f.xx);
    int2 qs = q + int2(floor(d + 0.5f.xx));
    int2 param_1 = qs;
    uint cs = code_at(param_1);
    bool whole = ((code >> uint(21)) & 1u) != 0u;
    bool _1710 = cs == code;
    bool _1728;
    if (!_1710)
    {
        bool _1720;
        if (whole)
        {
            uint param_2 = cs;
            _1720 = water_code(param_2);
        }
        else
        {
            _1720 = whole;
        }
        bool _1727;
        if (_1720)
        {
            _1727 = ((cs >> uint(21)) & 1u) != 0u;
        }
        else
        {
            _1727 = _1720;
        }
        _1728 = _1727;
    }
    else
    {
        _1728 = _1710;
    }
    if (_1728)
    {
        float2 param_3 = float2(p) + d;
        float3 _1737 = water_fetch(param_3);
        float3 moved = _1737;
        bool _1745;
        if (!whole)
        {
            float3 param_4 = moved;
            _1745 = water_look(param_4);
        }
        else
        {
            _1745 = whole;
        }
        if (_1745)
        {
            src = moved;
        }
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_207_u_params.y * (1.0f - _207_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += ((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l));
    if ((_207_u_iparams.w & 128) == 0)
    {
        float2 param_5 = (wp / 32.0f.xx) + 5.0f.xx;
        float param_6 = 128.0f;
        float2 param_7 = (wp / 32.0f.xx) + 71.0f.xx;
        float param_8 = 128.0f;
        float2 wander = float2(fog_noise(param_5, param_6), fog_noise(param_7, param_8)) - 0.5f.xx;
        float2 param_9 = (wp / 16.0f.xx) + 23.0f.xx;
        float param_10 = 256.0f;
        float2 param_11 = (wp / 16.0f.xx) + 97.0f.xx;
        float param_12 = 256.0f;
        wander += ((float2(fog_noise(param_9, param_10), fog_noise(param_11, param_12)) - 0.5f.xx) * 0.5f);
        int2 qw = q + int2(floor((wander * float2(18.0f, 9.0f)) + 0.5f.xx));
        float land = 0.0f;
        for (int r = 0; r < 4; r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _1897[r]) + 0.5f.xx));
                int2 param_13 = qw + o;
                if (land_at(param_13))
                {
                    land += _1915[r];
                }
            }
        }
        land = max(land - 2.0f, 0.0f);
        float _1932;
        if (land > 0.0f)
        {
            _1932 = lerp(46.0f, 2.0f, smoothstep(0.0f, 1.0f, sqrt(land / 42.0f)));
        }
        else
        {
            _1932 = 60.0f;
        }
        float dist = _1932;
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_207_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            g_foam += ((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day)));
            float2 param_14 = (wp + float2(0.0f, _207_u_params.z * 3.0f)) / 32.0f.xx;
            float param_15 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_14, param_15));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            g_foam += (((float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day))) * foam) * 0.2599999904632568359375f);
        }
    }
    if (_207_u_grade.w > 0.0f)
    {
        float ring = 0.0f;
        float2 cellsz = 26.0f.xx;
        float2 per = float2(4096.0f, 8192.0f) / cellsz;
        float2 base = floor((wp / cellsz) - 0.5f.xx);
        for (int j = 0; j < 4; j++)
        {
            float2 cell = base + float2(float(j & 1), float(j >> 1));
            float2 param_16 = cell;
            float2 param_17 = per;
            float _2076 = water_hash(param_16, param_17);
            float r1 = _2076;
            if (r1 > (0.25f + (0.75f * _207_u_grade.w)))
            {
                continue;
            }
            float2 param_18 = cell + 17.0f.xx;
            float2 param_19 = per;
            float _2095 = water_hash(param_18, param_19);
            float r2 = _2095;
            float2 param_20 = cell + 41.0f.xx;
            float2 param_21 = per;
            float _2104 = water_hash(param_20, param_21);
            float r3 = _2104;
            float t = frac((_207_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_207_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

float paving_look(int2 p)
{
    float sat = 0.0f;
    int _2844;
    int _2856;
    for (int k = 0; k < 5; k++)
    {
        if (k == 1)
        {
            _2844 = 6;
        }
        else
        {
            _2844 = (k == 2) ? (-6) : 0;
        }
        if (k == 3)
        {
            _2856 = 3;
        }
        else
        {
            _2856 = (k == 4) ? (-3) : 0;
        }
        int2 o = int2(_2844, _2856);
        float3 c = u_color.Load(int3(p + o, 0)).xyz;
        sat += ((max(c.x, max(c.y, c.z)) - min(c.x, min(c.y, c.z))) / max(max(c.x, max(c.y, c.z)), 0.0500000007450580596923828125f));
    }
    return 1.0f - smoothstep(0.119999997317790985107421875f, 0.300000011920928955078125f, sat / 5.0f);
}

int2 project(float3 w)
{
    return int2(floor(float2(w.x, (w.y * 0.5f) - w.z) + 0.5f.xx));
}

float leaf_at(int2 q)
{
    int2 p = q + _207_u_rect.xy;
    float3 param = u_color.Load(int3(p, 0)).xyz;
    float3 param_1 = u_color.Load(int3(p + int2(2, 1), 0)).xyz;
    float3 param_2 = u_color.Load(int3(p - int2(2, 1), 0)).xyz;
    return max(leaf_of(param), max(leaf_of(param_1), leaf_of(param_2)));
}

float occluder_weight(uint c, uint cls)
{
    if (cls != 1u)
    {
        return 1.0f;
    }
    uint w = (c >> uint(22)) & 3u;
    float _366;
    if (w == 0u)
    {
        _366 = 1.0f;
    }
    else
    {
        float _372;
        if (w == 1u)
        {
            _372 = 0.800000011920928955078125f;
        }
        else
        {
            _372 = (w == 2u) ? 0.5f : 0.25f;
        }
        _366 = _372;
    }
    return _366;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _464 = g_rcls != 3u;
    bool _471;
    if (_464)
    {
        _471 = from.z < 102.0f;
    }
    else
    {
        _471 = _464;
    }
    bool _477;
    if (_471)
    {
        _477 = dv.z > 0.0f;
    }
    else
    {
        _477 = _471;
    }
    if (_477)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _515 = rc != 4294967295u;
            bool _530;
            if (_515)
            {
                uint param_2 = rc;
                bool _522 = cls_of(param_2) == 4u;
                bool _529;
                if (!_522)
                {
                    int2 param_3 = rp;
                    _529 = roofed_at(param_3);
                }
                else
                {
                    _529 = _522;
                }
                _530 = _529;
            }
            else
            {
                _530 = _515;
            }
            if (_530)
            {
                return 0.0f;
            }
        }
    }
    for (int i = 1; i < steps; i++)
    {
        float t = ((float(i) + j) - 0.5f) / float(steps);
        float3 s = lerp(from, to, t.xxx);
        float3 param_4 = s;
        int2 sp = project(param_4);
        int2 param_5 = sp;
        uint c = code_at(param_5);
        if ((c == 4294967295u) || (c == self_code))
        {
            prev_wall = 4294967295u;
            continue;
        }
        uint param_6 = c;
        uint cls = cls_of(param_6);
        bool _580 = cls == 4u;
        bool _587;
        if (!_580)
        {
            int2 param_7 = sp;
            _587 = roofed_at(param_7);
        }
        else
        {
            _587 = _580;
        }
        bool _594;
        if (_587)
        {
            _594 = s.z < 106.0f;
        }
        else
        {
            _594 = _587;
        }
        if (_594 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _613 = rc_1 != 4294967295u;
            bool _627;
            if (_613)
            {
                uint param_10 = rc_1;
                bool _619 = cls_of(param_10) == 4u;
                bool _626;
                if (!_619)
                {
                    int2 param_11 = rp_1;
                    _626 = roofed_at(param_11);
                }
                else
                {
                    _626 = _619;
                }
                _627 = _626;
            }
            else
            {
                _627 = _613;
            }
            if (_627)
            {
                occ = 1.0f;
                break;
            }
        }
        if (cls == 4u)
        {
            prev_wall = 4294967295u;
            continue;
        }
        if ((cls == 0u) || (cls == 15u))
        {
            prev_wall = 4294967295u;
            continue;
        }
        int2 param_12 = sp;
        float3 o = world_at(param_12);
        bool _652 = (g_rcls == 3u) && (cls == 3u);
        bool _663;
        if (_652)
        {
            _663 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _663 = _652;
        }
        if (_663)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _682;
        if (raised)
        {
            _682 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _682 = raised;
        }
        if (_682)
        {
            prev_wall = 4294967295u;
            continue;
        }
        float d = o.y - s.y;
        float dy = abs(d);
        float th = (cls == 3u) ? 22.3999996185302734375f : 14.0f;
        float hit = 1.0f - smoothstep(th * 0.4000000059604644775390625f, th, dy);
        if (cls == 3u)
        {
            uint wc = c & 65535u;
            int da = int((wc - prev_wall) & 65535u);
            bool _725 = prev_wall != 4294967295u;
            bool _735;
            if (_725)
            {
                _735 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _735 = _725;
            }
            bool same = _735;
            bool _744;
            if (same)
            {
                _744 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _744 = same;
            }
            bool _753;
            if (_744)
            {
                _753 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _753 = _744;
            }
            if (_753)
            {
                hit = 1.0f;
            }
            prev_wall = wc;
            prev_d = d;
        }
        else
        {
            prev_wall = 4294967295u;
        }
        if (cls == 1u)
        {
            int2 param_13 = sp;
            hit *= (1.0f - (0.60000002384185791015625f * leaf_at(param_13)));
        }
        uint param_14 = c;
        uint param_15 = cls;
        occ = max(occ, hit * occluder_weight(param_14, param_15));
        if (occ >= 1.0f)
        {
            break;
        }
    }
    return 1.0f - occ;
}

float critter_shadow(float3 g, float3 l, float j)
{
    float top = min(l.z - 4.0f, 120.0f);
    if (top <= (g.z + 8.0f))
    {
        return 0.0f;
    }
    float hit = 0.0f;
    for (int k = 0; k < 12; k++)
    {
        float z = (g.z + 4.0f) + (((float(k) + j) * ((top - g.z) - 4.0f)) / 12.0f);
        float3 s = lerp(g, l, ((z - g.z) / (l.z - g.z)).xxx);
        float3 param = s;
        int2 sp = project(param);
        int2 param_1 = sp;
        uint c = code_at(param_1);
        bool _2468 = c == 4294967295u;
        bool _2476;
        if (!_2468)
        {
            uint param_2 = c;
            _2476 = cls_of(param_2) != 2u;
        }
        else
        {
            _2476 = _2468;
        }
        if (_2476)
        {
            continue;
        }
        int2 param_3 = sp;
        float3 o = world_at(param_3);
        hit = max(hit, 1.0f - smoothstep(5.0f, 11.0f, abs(o.y - s.y)));
        if (hit >= 1.0f)
        {
            break;
        }
    }
    return hit;
}

float fire_smoke(float2 qf, float2 flame)
{
    float2 v = qf - flame;
    float up = -v.y;
    if ((up < 8.0f) || (up > 190.0f))
    {
        return 0.0f;
    }
    float cx = ((wind_dir().x * up) * 0.4000000059604644775390625f) + (sin((up * 0.0500000007450580596923828125f) - (_207_u_params.z * 1.2999999523162841796875f)) * 4.0f);
    float width = 6.0f + (up * 0.25f);
    float body = exp(((-(v.x - cx)) * (v.x - cx)) / (width * width));
    float along = smoothstep(8.0f, 30.0f, up) * (1.0f - smoothstep(90.0f, 190.0f, up));
    float2 pw = qf + _207_u_weather.yz;
    float2 param = (pw + float2(0.0f, _207_u_params.z * 28.0f)) / 16.0f.xx;
    float param_1 = 256.0f;
    float n = fog_noise(param, param_1);
    return (body * along) * (0.3499999940395355224609375f + (0.64999997615814208984375f * n));
}

float solid_at(float3 s, uint self_code)
{
    float3 param = s;
    int2 sp = project(param);
    int2 param_1 = sp;
    uint c = code_at(param_1);
    if ((c == 4294967295u) || (c == self_code))
    {
        return 0.0f;
    }
    uint param_2 = c;
    uint cls = cls_of(param_2);
    if (((cls == 0u) || (cls == 4u)) || (cls == 15u))
    {
        return 0.0f;
    }
    if ((g_rcls == 3u) && (cls == 3u))
    {
        return 0.0f;
    }
    int2 param_3 = sp;
    float3 o = world_at(param_3);
    bool _837 = cls == 3u;
    bool _844;
    if (_837)
    {
        _844 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _844 = _837;
    }
    float _845;
    if (_844)
    {
        _845 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _845 = 1.0f;
    }
    float k = _845;
    if (cls == 1u)
    {
        uint param_4 = c;
        uint param_5 = cls;
        float ow = occluder_weight(param_4, param_5);
        int2 param_6 = sp;
        k *= ((ow * ow) * (1.0f - (0.699999988079071044921875f * leaf_at(param_6))));
    }
    return k * (1.0f - smoothstep(8.3999996185302734375f, 19.6000003814697265625f, abs(o.y - s.y)));
}

float ambient_occlusion(float3 w, uint self_code, float j)
{
    float occ = 0.0f;
    for (int k = 0; k < 8; k++)
    {
        float a = (float(k) + j) * 0.785398006439208984375f;
        float2 d = float2(cos(a), sin(a));
        float3 param = w + float3(d * 14.0f, 6.0f);
        uint param_1 = self_code;
        occ += solid_at(param, param_1);
        float3 param_2 = w + float3(d * 30.0f, 14.0f);
        uint param_3 = self_code;
        occ += (0.60000002384185791015625f * solid_at(param_2, param_3));
    }
    return clamp(occ / 12.80000019073486328125f, 0.0f, 1.0f);
}

float contact_occlusion(float3 w, uint self_code, float j)
{
    float occ = 0.0f;
    g_contact = true;
    for (int k = 0; k < 8; k++)
    {
        float a = (float(k) + j) * 0.785398006439208984375f;
        float2 d = float2(cos(a), sin(a));
        float3 param = w + float3(d * 4.0f, 2.0f);
        uint param_1 = self_code;
        occ += solid_at(param, param_1);
        float3 param_2 = w + float3(d * 9.0f, 3.0f);
        uint param_3 = self_code;
        occ += (0.699999988079071044921875f * solid_at(param_2, param_3));
    }
    g_contact = false;
    return clamp(occ / 9.0f, 0.0f, 1.0f);
}

float fog_noise2(float2 p, float2 period)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = (f * f) * (3.0f.xx - (f * 2.0f));
    float2 k = float2(127.09999847412109375f, 311.70001220703125f);
    float a = frac(sin(dot(mod(i, period), k)) * 43758.546875f);
    float b = frac(sin(dot(mod(i + float2(1.0f, 0.0f), period), k)) * 43758.546875f);
    float c = frac(sin(dot(mod(i + float2(0.0f, 1.0f), period), k)) * 43758.546875f);
    float d = frac(sin(dot(mod(i + 1.0f.xx, period), k)) * 43758.546875f);
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float fog_wisps(float2 pw, float t)
{
    float2 param = (pw / 256.0f.xx) + float2(t * 0.01200000010430812835693359375f, 0.0f);
    float param_1 = 16.0f;
    float swell = fog_noise(param, param_1) - 0.5f;
    float2 param_2 = (pw + float2(t * 5.0f, 0.0f)) / 64.0f.xx;
    float param_3 = 64.0f;
    float curl = fog_noise(param_2, param_3) - 0.5f;
    float y = (pw.y + (70.0f * swell)) + (16.0f * curl);
    float2 param_4 = float2((pw.x + (t * 11.0f)) / 256.0f, y / 64.0f);
    float2 param_5 = float2(16.0f, 64.0f);
    float a = fog_noise2(param_4, param_5);
    float2 param_6 = float2((pw.x + (t * 6.0f)) / 128.0f, (y / 32.0f) + 40.0f);
    float2 param_7 = float2(32.0f, 128.0f);
    float b = fog_noise2(param_6, param_7);
    float2 param_8 = float2((pw.x - (t * 4.0f)) / 512.0f, (y / 128.0f) + 9.0f);
    float2 param_9 = float2(8.0f, 32.0f);
    float c = fog_noise2(param_8, param_9);
    float n = ((0.449999988079071044921875f * a) + (0.25f * b)) + (0.300000011920928955078125f * c);
    return smoothstep(0.2199999988079071044921875f, 0.85000002384185791015625f, n);
}

float chimney_smoke(float2 v, float seed)
{
    float up = -v.y;
    bool _2600 = (up < (-3.0f)) || (up > 340.0f);
    bool _2609;
    if (!_2600)
    {
        _2609 = abs(v.x) > 260.0f;
    }
    else
    {
        _2609 = _2600;
    }
    if (_2609)
    {
        return 0.0f;
    }
    up = max(up, 0.0f);
    float t = _207_u_params.z + (seed * 61.0f);
    float x = (v.x - (wind_dir().x * ((up * 0.2199999988079071044921875f) + ((up * up) * 0.001300000003539025783538818359375f)))) - ((sin((up * 0.02199999988079071044921875f) - (t * 0.699999988079071044921875f)) * up) * 0.0500000007450580596923828125f);
    float width = 4.5f + (up * 0.17000000178813934326171875f);
    float grow = 1.0f + (up / 110.0f);
    float2 p = (float2(x, up - ((t * 26.0f) * grow)) / grow.xx) + (seed * 331.0f).xx;
    float2 param = p / 15.0f.xx;
    float param_1 = 256.0f;
    float2 param_2 = (p / 6.5f.xx) + 17.0f.xx;
    float param_3 = 256.0f;
    float n = (0.62000000476837158203125f * fog_noise(param, param_1)) + (0.37999999523162841796875f * fog_noise(param_2, param_3));
    float edge = x / (width * (0.699999988079071044921875f + (0.75f * n)));
    float body = exp(((-edge) * edge) * 1.2999999523162841796875f);
    float along = smoothstep(-3.0f, 5.0f, -v.y) * (1.0f - smoothstep(110.0f, 340.0f, up));
    return (body * along) * (0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.699999988079071044921875f, n)));
}

float4 candle_flame(float2 v, float seed)
{
    float t = _207_u_params.z + (seed * 97.0f);
    float tall = (7.0f + (0.5f * sin(t * 7.30000019073486328125f))) + (0.4000000059604644775390625f * sin((t * 11.8999996185302734375f) + 1.2999999523162841796875f));
    float up = (0.800000011920928955078125f - v.y) / tall;
    if ((up <= 0.0f) || (up >= 1.0f))
    {
        return 0.0f.xxxx;
    }
    float lean = (((0.699999988079071044921875f * sin(t * 2.099999904632568359375f)) + (0.4000000059604644775390625f * sin((t * 5.30000019073486328125f) + 2.0f))) * up) * up;
    float wide = 1.75f * pow(sin(3.141590118408203125f * pow(up, 0.60000002384185791015625f)), 0.800000011920928955078125f);
    float d = abs(v.x - lean) / max(wide, 0.0500000007450580596923828125f);
    float body = clamp(((1.0f - d) * wide) + 0.3499999940395355224609375f, 0.0f, 1.0f) * smoothstep(0.0f, 0.1500000059604644775390625f, up);
    float core = max(1.0f - (d * 1.10000002384185791015625f), 0.0f) * (1.0f - (0.60000002384185791015625f * up));
    return float4(1.0f, 0.699999988079071044921875f + (0.2700000107288360595703125f * core), 0.2599999904632568359375f + (0.60000002384185791015625f * core), body);
}

void frag_main()
{
    g_contact = false;
    g_foam = 0.0f.xxx;
    g_ripple_grad = 0.0f.xx;
    g_water_grad = 0.0f.xx;
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _207_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _2947 = code == 4294967295u;
    bool _2955;
    if (!_2947)
    {
        _2955 = (_207_u_iparams.w & 8) != 0;
    }
    else
    {
        _2955 = _2947;
    }
    if (_2955)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _2970 = (_207_u_iparams.w & 32) != 0;
    bool _2976;
    if (_2970)
    {
        int2 param_1 = q;
        _2976 = roofed_at(param_1);
    }
    else
    {
        _2976 = _2970;
    }
    if (_2976)
    {
        frag = float4(lerp(src, float3(1.0f, 0.0f, 0.0f), 0.5f.xxx), 1.0f);
        return;
    }
    uint param_2 = code;
    if (cls_of(param_2) == 15u)
    {
        frag = float4(src, 1.0f);
        return;
    }
    uint param_3 = code;
    uint cls = cls_of(param_3);
    g_rcls = cls;
    float _3008;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _3008 = leaf_of(param_4);
    }
    else
    {
        _3008 = 0.0f;
    }
    float leaf = _3008;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _207_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_207_u_iparams.w & 256) == 0) && (!indoor))
    {
        bool _3056 = cls == 1u;
        bool _3068;
        if (_3056)
        {
            _3068 = ((u_gbuf.Load(int3(q, 0)).x >> uint(24)) & 1u) != 0u;
        }
        else
        {
            _3068 = _3056;
        }
        if (_3068)
        {
            int2 param_8 = p;
            int2 param_9 = q;
            uint param_10 = code;
            float3 param_11 = src;
            src = wind_foliage(param_8, param_9, param_10, param_11);
            float3 param_12 = src;
            leaf = leaf_of(param_12);
        }
    }
    int2 param_13 = p + int2(2, 0);
    int2 param_14 = p - int2(2, 0);
    int2 param_15 = p + int2(2, 1);
    int2 param_16 = p - int2(2, 1);
    int2 param_17 = p + int2(2, -1);
    int2 param_18 = p - int2(2, -1);
    float gx = (0.5f * (luma(param_13) - luma(param_14))) + (0.25f * (((luma(param_15) - luma(param_16)) + luma(param_17)) - luma(param_18)));
    int2 param_19 = p + int2(0, 2);
    int2 param_20 = p - int2(0, 2);
    int2 param_21 = p + int2(1, 2);
    int2 param_22 = p - int2(1, 2);
    int2 param_23 = p + int2(-1, 2);
    int2 param_24 = p - int2(-1, 2);
    float gy = (0.5f * (luma(param_19) - luma(param_20))) + (0.25f * (((luma(param_21) - luma(param_22)) + luma(param_23)) - luma(param_24)));
    gx = clamp(gx * 0.5f, -0.119999997317790985107421875f, 0.119999997317790985107421875f);
    gy = clamp(gy * 0.5f, -0.119999997317790985107421875f, 0.119999997317790985107421875f);
    float3 n;
    if (cls == 0u)
    {
        n = normalize(float3((-gx) * 1.60000002384185791015625f, (-gy) * 1.60000002384185791015625f, 1.0f));
    }
    else
    {
        if (cls == 4u)
        {
            n = normalize(float3(-gx, 0.5f, 0.85000002384185791015625f));
        }
        else
        {
            if (cls == 3u)
            {
                n = normalize(float3((-gx) * 1.5f, 0.85000002384185791015625f, 0.449999988079071044921875f + (gy * 1.5f)));
            }
            else
            {
                int dl = 0;
                int dr = 0;
                for (int i = 1; i <= 20; i++)
                {
                    int2 param_25 = q - int2(i, 0);
                    if (code_at(param_25) != code)
                    {
                        break;
                    }
                    dl = i;
                }
                for (int i_1 = 1; i_1 <= 20; i_1++)
                {
                    int2 param_26 = q + int2(i_1, 0);
                    if (code_at(param_26) != code)
                    {
                        break;
                    }
                    dr = i_1;
                }
                float nx = float(dl - dr) / float((dl + dr) + 2);
                n = normalize(float3((nx * 1.2000000476837158203125f) - gx, sqrt(max(1.0f - (nx * nx), 0.0f)) * 0.800000011920928955078125f, 0.449999988079071044921875f + (gy * 1.5f)));
                uint hi = u_gbuf.Load(int3(q, 0)).x >> uint(24);
                uint na = hi >> uint(4);
                uint nb = hi & 15u;
                if (((((cls == 2u) && (na >= 1u)) && (na <= 14u)) && (nb >= 1u)) && (nb <= 14u))
                {
                    float sx = (float(na) - 7.5f) / 6.5f;
                    float sy = (float(nb) - 7.5f) / 6.5f;
                    float sz = sqrt(max((1.0f - (sx * sx)) - (sy * sy), 0.0500000007450580596923828125f));
                    n = normalize(float3(sx, ((-sy) + (2.0f * sz)) * 0.447200000286102294921875f, ((2.0f * sy) + sz) * 0.447200000286102294921875f));
                }
            }
        }
    }
    bool water = false;
    if ((cls == 0u) && (!indoor))
    {
        uint wb = (code >> uint(21)) & 3u;
        float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        bool calm = (abs(gx) + abs(gy)) < 0.0350000001490116119384765625f;
        bool _3359 = (wb & 1u) != 0u;
        bool _3380;
        if (!_3359)
        {
            bool _3367 = ((wb & 2u) != 0u) && calm;
            bool _3376;
            if (_3367)
            {
                _3376 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _3376 = _3367;
            }
            _3380 = _3376 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _3380 = _3359;
        }
        water = _3380;
        if (((u_gbuf.Load(int3(q, 0)).x >> uint(25)) & 1u) != 0u)
        {
            float3 param_27 = src;
            water = painted_water(param_27);
        }
    }
    bool _3402;
    if (water)
    {
        _3402 = (_207_u_iparams.w & 64) == 0;
    }
    else
    {
        _3402 = water;
    }
    if (_3402)
    {
        int2 param_28 = p;
        int2 param_29 = q;
        uint param_30 = code;
        float3 param_31 = src;
        float3 _3413 = water_surface(param_28, param_29, param_30, param_31);
        src = _3413;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    float _3422;
    if (natural)
    {
        float _3427;
        if (cls == 0u)
        {
            int2 param_32 = p;
            _3427 = paving_look(param_32);
        }
        else
        {
            _3427 = 0.0f;
        }
        _3422 = _3427;
    }
    else
    {
        _3422 = 1.0f;
    }
    float pave = _3422;
    bool _3442 = (cls == 0u) && (!indoor);
    bool _3448;
    if (_3442)
    {
        _3448 = _207_u_grade.w > 0.0f;
    }
    else
    {
        _3448 = _3442;
    }
    bool wet_floor = (_3448 && (!water)) && (pave > 0.00999999977648258209228515625f);
    bool _3463 = ((_207_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _3474;
    if (_3463)
    {
        _3474 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _3474 = _3463;
    }
    if (_3474)
    {
        float k = _207_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_207_u_iparams.y == 2)
    {
        float3 _3506;
        if (cls == 0u)
        {
            _3506 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _3513;
            if (cls == 1u)
            {
                _3513 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _3520;
                if (cls == 2u)
                {
                    _3520 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _3530 = (cls == 3u).xxx;
                    _3520 = float3(_3530.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _3530.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _3530.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _3513 = _3520;
            }
            _3506 = _3513;
        }
        float3 tint = _3506;
        float hh = clamp(w.z / 160.0f, 0.0f, 1.0f);
        frag = float4(lerp(src * 0.25f, tint * (0.25f + (0.75f * hh)), 0.800000011920928955078125f.xxx), 1.0f);
        if (cls == 2u)
        {
            frag = float4((n * 0.5f) + 0.5f.xxx, 1.0f);
        }
        return;
    }
    float3 acc = 0.0f.xxx;
    float3 glow = 0.0f.xxx;
    float shade = 0.0f;
    for (int i_2 = 0; i_2 < (_207_u_iparams.z & 255); i_2++)
    {
        float4 lp = _207_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _3600 = cls == 3u;
        bool _3607;
        if (_3600)
        {
            _3607 = d.y < (-6.0f);
        }
        else
        {
            _3607 = _3600;
        }
        if (_3607)
        {
            continue;
        }
        if (cls == 4u)
        {
            continue;
        }
        float dist = length(d);
        if (dist >= lp.w)
        {
            continue;
        }
        float att = 1.0f - (dist / lp.w);
        att *= att;
        float fl = frac(_207_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_207_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_207_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_207_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _3697 = (_207_u_iparams.w & 1) == 0;
        bool _3705;
        if (_3697)
        {
            _3705 = i_2 < (_207_u_iparams.z >> 8);
        }
        else
        {
            _3705 = _3697;
        }
        bool _3712;
        if (_3705)
        {
            _3712 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _3712 = _3705;
        }
        if (_3712)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_33 = w;
            float3 param_34 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_35 = code;
            int param_36 = 16;
            float param_37 = jn;
            float3 param_38 = w;
            float3 param_39 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_40 = code;
            int param_41 = 16;
            float param_42 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_33, param_34, param_35, param_36, param_37) + trace(param_38, param_39, param_40, param_41, param_42));
            bool _3770 = cls == 0u;
            bool _3778;
            if (_3770)
            {
                _3778 = (_207_u_iparams.w & 512) == 0;
            }
            else
            {
                _3778 = _3770;
            }
            if (_3778)
            {
                float3 param_43 = w;
                float3 param_44 = lw;
                float param_45 = jn;
                sh = min(sh, 1.0f - (0.85000002384185791015625f * critter_shadow(param_43, param_44, param_45)));
            }
        }
        acc += ((((_207_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _3825 = (((!water) && (cls == 0u)) && (!indoor)) && (pave > 0.00999999977648258209228515625f);
        bool _3833;
        if (_3825)
        {
            _3833 = (_207_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _3833 = _3825;
        }
        if (_3833)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_207_u_lcol[i_2].xyz * streak) * 0.1599999964237213134765625f) * _207_u_params.w) * pave);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_207_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + ((pool * 0.119999997317790985107421875f) * lerp(1.0f, sh, smoothstep(0.0199999995529651641845703125f, 0.0599999986588954925537109375f, att * strength))))) * catchlight) * _207_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _207_u_params.w))) * pave);
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _207_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_46 = float2((wp.x / 32.0f) + (_207_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_207_u_params.z * 1.10000002384185791015625f));
        float param_47 = 128.0f;
        float fine = fog_noise(param_46, param_47);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_207_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_207_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _207_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _207_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_207_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_207_u_params.w, _207_u_grade.w))));
        }
    }
    float smoke = 0.0f;
    for (int i_4 = 0; i_4 < (_207_u_iparams.z & 255); i_4++)
    {
        int lflags = int(_207_u_lcol[i_4].w);
        if ((lflags & 1) == 0)
        {
            continue;
        }
        float4 lp_2 = _207_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_207_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _207_u_params.w)));
        bool _4176 = (lflags & 2) == 0;
        bool _4184;
        if (_4176)
        {
            _4184 = frac(_207_u_lcol[i_4].w) > 0.0500000007450580596923828125f;
        }
        else
        {
            _4184 = _4176;
        }
        bool _4195;
        if (_4184)
        {
            _4195 = _207_u_lcol[i_4].x > (_207_u_lcol[i_4].z + 0.1500000059604644775390625f);
        }
        else
        {
            _4195 = _4184;
        }
        bool fire = _4195;
        bool _4204;
        if (fire)
        {
            _4204 = (_207_u_iparams.w & 1024) == 0;
        }
        else
        {
            _4204 = fire;
        }
        bool _4208 = _4204 && (r2 < 40000.0f);
        bool _4219;
        if (_4208)
        {
            _4219 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _4219 = _4208;
        }
        if (_4219)
        {
            float2 param_48 = float2(q);
            float2 param_49 = flame;
            smoke = max(smoke, fire_smoke(param_48, param_49));
        }
        bool _4236 = max(_207_u_weather.x, _207_u_air.x) > 0.0f;
        bool _4247;
        if (_4236)
        {
            _4247 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _4247 = _4236;
        }
        bool _4260;
        if (_4247)
        {
            bool _4251 = cls != 0u;
            bool _4258;
            if (_4251)
            {
                _4258 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _4258 = _4251;
            }
            _4260 = !_4258;
        }
        else
        {
            _4260 = _4247;
        }
        if (_4260)
        {
            glow += ((((_207_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * max(_207_u_weather.x, 0.550000011920928955078125f * _207_u_air.x)) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _207_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_207_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _4323 = ((_207_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _4330;
    if (_4323)
    {
        _4330 = (_207_u_iparams.w & 2) == 0;
    }
    else
    {
        _4330 = _4323;
    }
    if (_4330)
    {
        float3 sd = normalize(_207_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_50 = w;
            float3 param_51 = w + (dir * _207_u_sundir.w);
            uint param_52 = code;
            int param_53 = 18;
            float param_54 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_50, param_51, param_52, param_53, param_54);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _4412;
        if (cls == 0u)
        {
            _4412 = 1.0f;
        }
        else
        {
            _4412 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _4412;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _207_u_params.y);
    }
    bool _4459 = cls == 4u;
    bool _4467;
    if (!_4459)
    {
        _4467 = (_207_u_iparams.w & 4) != 0;
    }
    else
    {
        _4467 = _4459;
    }
    float _4468;
    if (_4467)
    {
        _4468 = 0.0f;
    }
    else
    {
        float3 param_55 = w;
        uint param_56 = code;
        float param_57 = jn;
        _4468 = ambient_occlusion(param_55, param_56, param_57);
    }
    float ao = _4468;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_207_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_58 = w;
            uint param_59 = code;
            float param_60 = jn;
            float _4506 = contact_occlusion(param_58, param_59, param_60);
            float co = _4506;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _4517 = cls == 1u;
            bool _4530;
            if (!_4517)
            {
                bool _4522 = cls == 3u;
                bool _4529;
                if (_4522)
                {
                    _4529 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _4529 = _4522;
                }
                _4530 = _4529;
            }
            else
            {
                _4530 = _4517;
            }
            if (_4530)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _207_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += (((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _207_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _207_u_params.w))) * (1.0f - ao)) * pave);
    }
    bool _4590 = cls != 0u;
    bool _4597;
    if (_4590)
    {
        _4597 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _4597 = _4590;
    }
    bool revealed = _4597;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    float3 veil = g_foam;
    outc += g_foam;
    if ((_207_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _207_u_weather.yz;
        float2 param_61 = float2(pw_1.x, pw_1.y + (0.60000002384185791015625f * max(w.z, 0.0f)));
        float param_62 = _207_u_params.z;
        float bank = 0.100000001490116119384765625f + (0.89999997615814208984375f * fog_wisps(param_61, param_62));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_207_u_weather.x * (0.0500000007450580596923828125f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.36000001430511474609375f, _207_u_params.w)) * _207_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
        veil = lerp(veil, fogc, amount.xxx);
    }
    bool _4703 = (_207_u_air.x > 0.0f) && fog_here;
    bool _4711;
    if (_4703)
    {
        _4711 = (_207_u_iparams.w & 4096) == 0;
    }
    else
    {
        _4711 = _4703;
    }
    if (_4711)
    {
        float2 pw_2 = float2(q) + _207_u_weather.yz;
        float2 param_63 = (pw_2 / 256.0f.xx) + float2(_207_u_params.z * 0.0199999995529651641845703125f, _207_u_params.z * 0.006000000052154064178466796875f);
        float param_64 = 16.0f;
        float2 param_65 = (pw_2 / 128.0f.xx) - float2(_207_u_params.z * 0.014999999664723873138427734375f, _207_u_params.z * 0.02199999988079071044921875f);
        float param_66 = 32.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_63, param_64)) + (0.4000000059604644775390625f * fog_noise(param_65, param_66));
        float amount_1 = _207_u_air.x * (0.0900000035762786865234375f + (0.23999999463558197021484375f * smoothstep(0.20000000298023223876953125f, 0.800000011920928955078125f, n_1)));
        float3 smogc = (float3(0.550000011920928955078125f, 0.4900000095367431640625f, 0.4099999964237213134765625f) * lerp(1.0f, 0.3400000035762786865234375f, _207_u_params.w)) * _207_u_grade.xyz;
        smogc += ((acc * 0.25f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, smogc, amount_1.xxx);
        veil = lerp(veil, smogc, amount_1.xxx);
    }
    if ((_207_u_iparams.w & 8192) == 0)
    {
        float coal = 0.0f;
        for (int i_5 = 0; i_5 < int(_207_u_air.y); i_5++)
        {
            float4 s = _207_u_stack[i_5];
            float2 param_67 = (float2(q) + 0.5f.xx) - s.xy;
            float param_68 = s.z;
            coal = max(coal, s.w * chimney_smoke(param_67, param_68));
        }
        if (coal > 0.0f)
        {
            float3 coalc = (lerp(float3(0.4600000083446502685546875f, 0.439999997615814208984375f, 0.4199999868869781494140625f), float3(0.699999988079071044921875f, 0.670000016689300537109375f, 0.62000000476837158203125f), (1.0f - coal).xxx) * lerp(1.0f, 0.3400000035762786865234375f, _207_u_params.w)) * _207_u_grade.xyz;
            outc = lerp(outc, coalc, min(coal * 1.0499999523162841796875f, 0.85000002384185791015625f).xxx);
            veil = lerp(veil, coalc, min(coal * 1.0499999523162841796875f, 0.85000002384185791015625f).xxx);
        }
    }
    if (smoke > 0.0f)
    {
        float3 smokec = (float3(0.62000000476837158203125f, 0.61000001430511474609375f, 0.60000002384185791015625f) * lerp(1.0f, 0.20000000298023223876953125f, _207_u_params.w)) * _207_u_grade.xyz;
        outc = lerp(outc, smokec, (smoke * 0.5f).xxx);
        veil = lerp(veil, smokec, (smoke * 0.5f).xxx);
    }
    outc += glow;
    if (((_207_u_iparams.w & 2048) == 0) && (cls != 4u))
    {
        int foot_1 = (int(code & 65535u) + _207_u_iparams.x) & 65535;
        if (foot_1 >= 32768)
        {
            foot_1 -= 65536;
        }
        float _4935;
        if (cls == 0u)
        {
            _4935 = -1000000.0f;
        }
        else
        {
            _4935 = float(foot_1) - ((cls == 3u) ? 24.0f : 4.0f);
        }
        float front = _4935;
        for (int i_6 = 0; i_6 < int(_207_u_weather.w); i_6++)
        {
            float4 c = _207_u_candle[i_6];
            float2 v = (float2(q) + 0.5f.xx) - c.xy;
            float2 g = v + float2(0.0f, 3.0f);
            float r2_1 = dot(g, g);
            bool _4982 = r2_1 > 1600.0f;
            bool _4990;
            if (!_4982)
            {
                _4990 = front > c.z;
            }
            else
            {
                _4990 = _4982;
            }
            if (_4990)
            {
                continue;
            }
            float breathe = 1.0f + (0.100000001490116119384765625f * sin((_207_u_params.z + (c.w * 97.0f)) * 7.30000019073486328125f));
            outc += ((float3(1.0f, 0.699999988079071044921875f, 0.3400000035762786865234375f) * ((0.2599999904632568359375f * exp((-r2_1) / 30.0f)) + (0.0900000035762786865234375f * exp((-r2_1) / 220.0f)))) * breathe);
            float2 param_69 = v;
            float param_70 = c.w;
            float4 f = candle_flame(param_69, param_70);
            outc = lerp(outc, f.xyz, f.w.xxx);
        }
    }
    frag = float4(min(outc, 1.0f.xxx), 1.0f - clamp(dot(veil, 0.3333333432674407958984375f.xxx), 0.0f, 1.0f));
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
