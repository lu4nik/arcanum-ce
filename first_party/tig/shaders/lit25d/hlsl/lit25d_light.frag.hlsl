static const float4 _1128[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float _1579[4] = { 7.0f, 15.0f, 27.0f, 42.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _186_u_rect : packoffset(c0);
    float4 _186_u_sundir : packoffset(c1);
    float4 _186_u_grade : packoffset(c2);
    float4 _186_u_params : packoffset(c3);
    int4 _186_u_iparams : packoffset(c4);
    float4 _186_u_hd : packoffset(c5);
    float4 _186_u_lpos[64] : packoffset(c6);
    float4 _186_u_lcol[64] : packoffset(c70);
    float4 _186_u_weather : packoffset(c134);
    float4 _186_u_candle[64] : packoffset(c135);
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
    bool _165 = q.x < 0;
    bool _173;
    if (!_165)
    {
        _173 = q.y < 0;
    }
    else
    {
        _173 = _165;
    }
    bool _192;
    if (!_173)
    {
        _192 = q.x >= _186_u_rect.z;
    }
    else
    {
        _192 = _173;
    }
    bool _202;
    if (!_192)
    {
        _202 = q.y >= _186_u_rect.w;
    }
    else
    {
        _202 = _192;
    }
    if (_202)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _230 = q.x < 0;
    bool _237;
    if (!_230)
    {
        _237 = q.y < 0;
    }
    else
    {
        _237 = _230;
    }
    bool _246;
    if (!_237)
    {
        _246 = q.x >= _186_u_rect.z;
    }
    else
    {
        _246 = _237;
    }
    bool _255;
    if (!_246)
    {
        _255 = q.y >= _186_u_rect.w;
    }
    else
    {
        _255 = _246;
    }
    if (_255)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _266 = r != 4294967295u;
    bool _273;
    if (_266)
    {
        _273 = (r >> uint(31)) != 0u;
    }
    else
    {
        _273 = _266;
    }
    bool _280;
    if (_273)
    {
        _280 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _280 = _273;
    }
    return _280;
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
    float a = 0.3499999940395355224609375f + (0.5f * sin(_186_u_params.z * 0.0130000002682209014892578125f));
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
    float _1021 = fog_hash(param, param_1);
    float a = _1021;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1029 = fog_hash(param_2, param_3);
    float b = _1029;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1037 = fog_hash(param_4, param_5);
    float c = _1037;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1045 = fog_hash(param_6, param_7);
    float d = _1045;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _186_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_186_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_186_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_186_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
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
    float2 pw = float2(q) + _186_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _186_u_rect.xy;
    bool _2017 = code_at(param_3) != code;
    bool _2030;
    if (!_2017)
    {
        int2 param_4 = b - _186_u_rect.xy;
        _2030 = code_at(param_4) != code;
    }
    else
    {
        _2030 = _2017;
    }
    if (_2030)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2050 = leaf_of(param_5) < 0.25f;
    bool _2058;
    if (!_2050)
    {
        float3 param_6 = cb;
        _2058 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2058 = _2050;
    }
    if (_2058)
    {
        return src;
    }
    return lerp(ca, cb, f.xxx);
}

float luma(int2 p)
{
    return dot(u_color.Load(int3(p, 0)).xyz, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
}

float2 water_waves(float2 wp)
{
    float2 grad = 0.0f.xx;
    float2 ripple = 0.0f.xx;
    float h = 0.0f;
    float2 param = (wp + float2(_186_u_params.z * 9.0f, _186_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1128[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_186_u_params.z * _1128[i].z);
        float a = _1128[i].w * ((i < 3) ? 1.0f : gust);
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
    bool _1226 = c != 4294967295u;
    bool _1233;
    if (_1226)
    {
        uint param = c;
        _1233 = cls_of(param) == 0u;
    }
    else
    {
        _1233 = _1226;
    }
    bool _1241;
    if (_1233)
    {
        _1241 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1241 = _1233;
    }
    bool _1249;
    if (_1241)
    {
        _1249 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1249 = _1241;
    }
    return _1249;
}

float3 water_fetch(inout float2 sp)
{
    uint _1325_dummy_parameter;
    sp = clamp(sp, 0.0f.xx, float2(int2(spvTextureSize(u_color, uint(0), _1325_dummy_parameter)) - int2(2, 2)));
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
    int2 sp = q + _186_u_rect.xy;
    bool _1262 = any(bool2(sp.x < int2(0, 0).x, sp.y < int2(0, 0).y));
    bool _1272;
    if (!_1262)
    {
        uint _1269_dummy_parameter;
        int2 _1269 = int2(spvTextureSize(u_color, uint(0), _1269_dummy_parameter));
        _1272 = any(bool2(sp.x >= _1269.x, sp.y >= _1269.y));
    }
    else
    {
        _1272 = _1262;
    }
    if (_1272)
    {
        return false;
    }
    int2 param = q;
    uint c = code_at(param);
    bool _1281 = c == 4294967295u;
    bool _1289;
    if (!_1281)
    {
        uint param_1 = c;
        _1289 = cls_of(param_1) != 0u;
    }
    else
    {
        _1289 = _1281;
    }
    if (_1289)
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
    float3 param_2 = u_color.Load(int3(q + _186_u_rect.xy, 0)).xyz;
    return !water_look(param_2);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src)
{
    float2 pw = float2(q) + _186_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1405 = water_waves(param);
    float2 grad = _1405;
    float h = g_wave_h;
    float2 d = float2(grad.x, grad.y * 2.0f) * 120.0f;
    d = clamp(d, (-2.5f).xx, 2.5f.xx);
    int2 qs = q + int2(floor(d + 0.5f.xx));
    int2 param_1 = qs;
    uint cs = code_at(param_1);
    bool whole = ((code >> uint(21)) & 1u) != 0u;
    bool _1441 = cs == code;
    bool _1459;
    if (!_1441)
    {
        bool _1451;
        if (whole)
        {
            uint param_2 = cs;
            _1451 = water_code(param_2);
        }
        else
        {
            _1451 = whole;
        }
        bool _1458;
        if (_1451)
        {
            _1458 = ((cs >> uint(21)) & 1u) != 0u;
        }
        else
        {
            _1458 = _1451;
        }
        _1459 = _1458;
    }
    else
    {
        _1459 = _1441;
    }
    if (_1459)
    {
        float2 param_3 = float2(p) + d;
        float3 _1468 = water_fetch(param_3);
        float3 moved = _1468;
        bool _1476;
        if (!whole)
        {
            float3 param_4 = moved;
            _1476 = water_look(param_4);
        }
        else
        {
            _1476 = whole;
        }
        if (_1476)
        {
            src = moved;
        }
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_186_u_params.y * (1.0f - _186_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += ((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l));
    if ((_186_u_iparams.w & 128) == 0)
    {
        float dist = 60.0f;
        for (int r = 0; (r < 4) && (dist > 59.0f); r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _1579[r]) + 0.5f.xx));
                int2 param_5 = q + o;
                if (land_at(param_5))
                {
                    dist = _1579[r];
                    break;
                }
            }
        }
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_186_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            src += ((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day)));
            float2 param_6 = (wp + float2(0.0f, _186_u_params.z * 3.0f)) / 32.0f.xx;
            float param_7 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_6, param_7));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            src = lerp(src, float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day)), (foam * 0.180000007152557373046875f).xxx);
        }
    }
    if (_186_u_grade.w > 0.0f)
    {
        float ring = 0.0f;
        float2 cellsz = 26.0f.xx;
        float2 per = float2(4096.0f, 8192.0f) / cellsz;
        float2 base = floor((wp / cellsz) - 0.5f.xx);
        for (int j = 0; j < 4; j++)
        {
            float2 cell = base + float2(float(j & 1), float(j >> 1));
            float2 param_8 = cell;
            float2 param_9 = per;
            float _1740 = water_hash(param_8, param_9);
            float r1 = _1740;
            if (r1 > (0.25f + (0.75f * _186_u_grade.w)))
            {
                continue;
            }
            float2 param_10 = cell + 17.0f.xx;
            float2 param_11 = per;
            float _1759 = water_hash(param_10, param_11);
            float r2 = _1759;
            float2 param_12 = cell + 41.0f.xx;
            float2 param_13 = per;
            float _1768 = water_hash(param_12, param_13);
            float r3 = _1768;
            float t = frac((_186_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_186_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

float paving_look(int2 p)
{
    float sat = 0.0f;
    int _2373;
    int _2385;
    for (int k = 0; k < 5; k++)
    {
        if (k == 1)
        {
            _2373 = 6;
        }
        else
        {
            _2373 = (k == 2) ? (-6) : 0;
        }
        if (k == 3)
        {
            _2385 = 3;
        }
        else
        {
            _2385 = (k == 4) ? (-3) : 0;
        }
        int2 o = int2(_2373, _2385);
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
    int2 p = q + _186_u_rect.xy;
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
    float _345;
    if (w == 0u)
    {
        _345 = 1.0f;
    }
    else
    {
        float _351;
        if (w == 1u)
        {
            _351 = 0.800000011920928955078125f;
        }
        else
        {
            _351 = (w == 2u) ? 0.5f : 0.25f;
        }
        _345 = _351;
    }
    return _345;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _444 = g_rcls != 3u;
    bool _451;
    if (_444)
    {
        _451 = from.z < 102.0f;
    }
    else
    {
        _451 = _444;
    }
    bool _457;
    if (_451)
    {
        _457 = dv.z > 0.0f;
    }
    else
    {
        _457 = _451;
    }
    if (_457)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _495 = rc != 4294967295u;
            bool _510;
            if (_495)
            {
                uint param_2 = rc;
                bool _502 = cls_of(param_2) == 4u;
                bool _509;
                if (!_502)
                {
                    int2 param_3 = rp;
                    _509 = roofed_at(param_3);
                }
                else
                {
                    _509 = _502;
                }
                _510 = _509;
            }
            else
            {
                _510 = _495;
            }
            if (_510)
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
        bool _560 = cls == 4u;
        bool _567;
        if (!_560)
        {
            int2 param_7 = sp;
            _567 = roofed_at(param_7);
        }
        else
        {
            _567 = _560;
        }
        bool _574;
        if (_567)
        {
            _574 = s.z < 106.0f;
        }
        else
        {
            _574 = _567;
        }
        if (_574 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _593 = rc_1 != 4294967295u;
            bool _607;
            if (_593)
            {
                uint param_10 = rc_1;
                bool _599 = cls_of(param_10) == 4u;
                bool _606;
                if (!_599)
                {
                    int2 param_11 = rp_1;
                    _606 = roofed_at(param_11);
                }
                else
                {
                    _606 = _599;
                }
                _607 = _606;
            }
            else
            {
                _607 = _593;
            }
            if (_607)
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
        bool _632 = (g_rcls == 3u) && (cls == 3u);
        bool _643;
        if (_632)
        {
            _643 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _643 = _632;
        }
        if (_643)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _662;
        if (raised)
        {
            _662 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _662 = raised;
        }
        if (_662)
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
            bool _705 = prev_wall != 4294967295u;
            bool _715;
            if (_705)
            {
                _715 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _715 = _705;
            }
            bool same = _715;
            bool _724;
            if (same)
            {
                _724 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _724 = same;
            }
            bool _733;
            if (_724)
            {
                _733 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _733 = _724;
            }
            if (_733)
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
        bool _2134 = c == 4294967295u;
        bool _2142;
        if (!_2134)
        {
            uint param_2 = c;
            _2142 = cls_of(param_2) != 2u;
        }
        else
        {
            _2142 = _2134;
        }
        if (_2142)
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
    float cx = ((wind_dir().x * up) * 0.4000000059604644775390625f) + (sin((up * 0.0500000007450580596923828125f) - (_186_u_params.z * 1.2999999523162841796875f)) * 4.0f);
    float width = 6.0f + (up * 0.25f);
    float body = exp(((-(v.x - cx)) * (v.x - cx)) / (width * width));
    float along = smoothstep(8.0f, 30.0f, up) * (1.0f - smoothstep(90.0f, 190.0f, up));
    float2 pw = qf + _186_u_weather.yz;
    float2 param = (pw + float2(0.0f, _186_u_params.z * 28.0f)) / 16.0f.xx;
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
    bool _817 = cls == 3u;
    bool _824;
    if (_817)
    {
        _824 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _824 = _817;
    }
    float _825;
    if (_824)
    {
        _825 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _825 = 1.0f;
    }
    float k = _825;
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

float4 candle_flame(float2 v, float seed)
{
    float t = _186_u_params.z + (seed * 97.0f);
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
    g_ripple_grad = 0.0f.xx;
    g_water_grad = 0.0f.xx;
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _186_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _2476 = code == 4294967295u;
    bool _2484;
    if (!_2476)
    {
        _2484 = (_186_u_iparams.w & 8) != 0;
    }
    else
    {
        _2484 = _2476;
    }
    if (_2484)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _2499 = (_186_u_iparams.w & 32) != 0;
    bool _2505;
    if (_2499)
    {
        int2 param_1 = q;
        _2505 = roofed_at(param_1);
    }
    else
    {
        _2505 = _2499;
    }
    if (_2505)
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
    float _2537;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _2537 = leaf_of(param_4);
    }
    else
    {
        _2537 = 0.0f;
    }
    float leaf = _2537;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _186_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_186_u_iparams.w & 256) == 0) && (!indoor))
    {
        bool _2585 = cls == 1u;
        bool _2597;
        if (_2585)
        {
            _2597 = ((u_gbuf.Load(int3(q, 0)).x >> uint(24)) & 1u) != 0u;
        }
        else
        {
            _2597 = _2585;
        }
        if (_2597)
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
        bool _2894 = (wb & 1u) != 0u;
        bool _2915;
        if (!_2894)
        {
            bool _2902 = ((wb & 2u) != 0u) && calm;
            bool _2911;
            if (_2902)
            {
                _2911 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _2911 = _2902;
            }
            _2915 = _2911 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _2915 = _2894;
        }
        water = _2915;
    }
    bool _2924;
    if (water)
    {
        _2924 = (_186_u_iparams.w & 64) == 0;
    }
    else
    {
        _2924 = water;
    }
    if (_2924)
    {
        int2 param_27 = p;
        int2 param_28 = q;
        uint param_29 = code;
        float3 param_30 = src;
        float3 _2935 = water_surface(param_27, param_28, param_29, param_30);
        src = _2935;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    float _2944;
    if (natural)
    {
        float _2949;
        if (cls == 0u)
        {
            int2 param_31 = p;
            _2949 = paving_look(param_31);
        }
        else
        {
            _2949 = 0.0f;
        }
        _2944 = _2949;
    }
    else
    {
        _2944 = 1.0f;
    }
    float pave = _2944;
    bool _2964 = (cls == 0u) && (!indoor);
    bool _2970;
    if (_2964)
    {
        _2970 = _186_u_grade.w > 0.0f;
    }
    else
    {
        _2970 = _2964;
    }
    bool wet_floor = (_2970 && (!water)) && (pave > 0.00999999977648258209228515625f);
    bool _2985 = ((_186_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _2996;
    if (_2985)
    {
        _2996 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _2996 = _2985;
    }
    if (_2996)
    {
        float k = _186_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_186_u_iparams.y == 2)
    {
        float3 _3028;
        if (cls == 0u)
        {
            _3028 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _3035;
            if (cls == 1u)
            {
                _3035 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _3042;
                if (cls == 2u)
                {
                    _3042 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _3052 = (cls == 3u).xxx;
                    _3042 = float3(_3052.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _3052.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _3052.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _3035 = _3042;
            }
            _3028 = _3035;
        }
        float3 tint = _3028;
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
    for (int i_2 = 0; i_2 < (_186_u_iparams.z & 255); i_2++)
    {
        float4 lp = _186_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _3123 = cls == 3u;
        bool _3130;
        if (_3123)
        {
            _3130 = d.y < (-6.0f);
        }
        else
        {
            _3130 = _3123;
        }
        if (_3130)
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
        float fl = frac(_186_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_186_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_186_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_186_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _3220 = (_186_u_iparams.w & 1) == 0;
        bool _3228;
        if (_3220)
        {
            _3228 = i_2 < (_186_u_iparams.z >> 8);
        }
        else
        {
            _3228 = _3220;
        }
        bool _3235;
        if (_3228)
        {
            _3235 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _3235 = _3228;
        }
        if (_3235)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_32 = w;
            float3 param_33 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_34 = code;
            int param_35 = 16;
            float param_36 = jn;
            float3 param_37 = w;
            float3 param_38 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_39 = code;
            int param_40 = 16;
            float param_41 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_32, param_33, param_34, param_35, param_36) + trace(param_37, param_38, param_39, param_40, param_41));
            bool _3293 = cls == 0u;
            bool _3301;
            if (_3293)
            {
                _3301 = (_186_u_iparams.w & 512) == 0;
            }
            else
            {
                _3301 = _3293;
            }
            if (_3301)
            {
                float3 param_42 = w;
                float3 param_43 = lw;
                float param_44 = jn;
                sh = min(sh, 1.0f - (0.85000002384185791015625f * critter_shadow(param_42, param_43, param_44)));
            }
        }
        acc += ((((_186_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _3348 = (((!water) && (cls == 0u)) && (!indoor)) && (pave > 0.00999999977648258209228515625f);
        bool _3356;
        if (_3348)
        {
            _3356 = (_186_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _3356 = _3348;
        }
        if (_3356)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_186_u_lcol[i_2].xyz * streak) * 0.1599999964237213134765625f) * _186_u_params.w) * pave);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_186_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + ((pool * 0.119999997317790985107421875f) * lerp(1.0f, sh, smoothstep(0.0199999995529651641845703125f, 0.0599999986588954925537109375f, att * strength))))) * catchlight) * _186_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _186_u_params.w))) * pave);
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _186_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_45 = float2((wp.x / 32.0f) + (_186_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_186_u_params.z * 1.10000002384185791015625f));
        float param_46 = 128.0f;
        float fine = fog_noise(param_45, param_46);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_186_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_186_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _186_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _186_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_186_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_186_u_params.w, _186_u_grade.w))));
        }
    }
    float smoke = 0.0f;
    for (int i_4 = 0; i_4 < (_186_u_iparams.z & 255); i_4++)
    {
        int lflags = int(_186_u_lcol[i_4].w);
        if ((lflags & 1) == 0)
        {
            continue;
        }
        float4 lp_2 = _186_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_186_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _186_u_params.w)));
        bool _3701 = (lflags & 2) == 0;
        bool _3709;
        if (_3701)
        {
            _3709 = frac(_186_u_lcol[i_4].w) > 0.0500000007450580596923828125f;
        }
        else
        {
            _3709 = _3701;
        }
        bool _3720;
        if (_3709)
        {
            _3720 = _186_u_lcol[i_4].x > (_186_u_lcol[i_4].z + 0.1500000059604644775390625f);
        }
        else
        {
            _3720 = _3709;
        }
        bool fire = _3720;
        bool _3729;
        if (fire)
        {
            _3729 = (_186_u_iparams.w & 1024) == 0;
        }
        else
        {
            _3729 = fire;
        }
        bool _3733 = _3729 && (r2 < 40000.0f);
        bool _3744;
        if (_3733)
        {
            _3744 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _3744 = _3733;
        }
        if (_3744)
        {
            float2 param_47 = float2(q);
            float2 param_48 = flame;
            smoke = max(smoke, fire_smoke(param_47, param_48));
        }
        bool _3757 = _186_u_weather.x > 0.0f;
        bool _3768;
        if (_3757)
        {
            _3768 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _3768 = _3757;
        }
        bool _3781;
        if (_3768)
        {
            bool _3772 = cls != 0u;
            bool _3779;
            if (_3772)
            {
                _3779 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _3779 = _3772;
            }
            _3781 = !_3779;
        }
        else
        {
            _3781 = _3768;
        }
        if (_3781)
        {
            glow += ((((_186_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _186_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _186_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_186_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _3840 = ((_186_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _3847;
    if (_3840)
    {
        _3847 = (_186_u_iparams.w & 2) == 0;
    }
    else
    {
        _3847 = _3840;
    }
    if (_3847)
    {
        float3 sd = normalize(_186_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_49 = w;
            float3 param_50 = w + (dir * _186_u_sundir.w);
            uint param_51 = code;
            int param_52 = 18;
            float param_53 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_49, param_50, param_51, param_52, param_53);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _3929;
        if (cls == 0u)
        {
            _3929 = 1.0f;
        }
        else
        {
            _3929 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _3929;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _186_u_params.y);
    }
    bool _3977 = cls == 4u;
    bool _3985;
    if (!_3977)
    {
        _3985 = (_186_u_iparams.w & 4) != 0;
    }
    else
    {
        _3985 = _3977;
    }
    float _3986;
    if (_3985)
    {
        _3986 = 0.0f;
    }
    else
    {
        float3 param_54 = w;
        uint param_55 = code;
        float param_56 = jn;
        _3986 = ambient_occlusion(param_54, param_55, param_56);
    }
    float ao = _3986;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_186_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_57 = w;
            uint param_58 = code;
            float param_59 = jn;
            float _4024 = contact_occlusion(param_57, param_58, param_59);
            float co = _4024;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _4035 = cls == 1u;
            bool _4048;
            if (!_4035)
            {
                bool _4040 = cls == 3u;
                bool _4047;
                if (_4040)
                {
                    _4047 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _4047 = _4040;
                }
                _4048 = _4047;
            }
            else
            {
                _4048 = _4035;
            }
            if (_4048)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _186_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += (((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _186_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _186_u_params.w))) * (1.0f - ao)) * pave);
    }
    bool _4108 = cls != 0u;
    bool _4115;
    if (_4108)
    {
        _4115 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _4115 = _4108;
    }
    bool revealed = _4115;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_186_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _186_u_weather.yz;
        float2 drift = float2(_186_u_params.z * 7.0f, _186_u_params.z * 2.5f);
        float2 param_60 = (pw_1 + drift) / 128.0f.xx;
        float param_61 = 32.0f;
        float2 param_62 = (pw_1 + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_63 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_60, param_61)) + (0.4000000059604644775390625f * fog_noise(param_62, param_63));
        float bank = 0.07999999821186065673828125f + (0.920000016689300537109375f * smoothstep(0.300000011920928955078125f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_186_u_weather.x * (0.0500000007450580596923828125f + ((0.660000026226043701171875f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.36000001430511474609375f, _186_u_params.w)) * _186_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
    }
    if (smoke > 0.0f)
    {
        float3 smokec = (float3(0.62000000476837158203125f, 0.61000001430511474609375f, 0.60000002384185791015625f) * lerp(1.0f, 0.20000000298023223876953125f, _186_u_params.w)) * _186_u_grade.xyz;
        outc = lerp(outc, smokec, (smoke * 0.5f).xxx);
    }
    outc += glow;
    if (((_186_u_iparams.w & 2048) == 0) && (cls != 4u))
    {
        int foot_1 = (int(code & 65535u) + _186_u_iparams.x) & 65535;
        if (foot_1 >= 32768)
        {
            foot_1 -= 65536;
        }
        float _4281;
        if (cls == 0u)
        {
            _4281 = -1000000.0f;
        }
        else
        {
            _4281 = float(foot_1) - ((cls == 3u) ? 24.0f : 4.0f);
        }
        float front = _4281;
        for (int i_5 = 0; i_5 < int(_186_u_weather.w); i_5++)
        {
            float4 c = _186_u_candle[i_5];
            float2 v = (float2(q) + 0.5f.xx) - c.xy;
            float2 g = v + float2(0.0f, 3.0f);
            float r2_1 = dot(g, g);
            bool _4328 = r2_1 > 1600.0f;
            bool _4336;
            if (!_4328)
            {
                _4336 = front > c.z;
            }
            else
            {
                _4336 = _4328;
            }
            if (_4336)
            {
                continue;
            }
            float breathe = 1.0f + (0.100000001490116119384765625f * sin((_186_u_params.z + (c.w * 97.0f)) * 7.30000019073486328125f));
            outc += ((float3(1.0f, 0.699999988079071044921875f, 0.3400000035762786865234375f) * ((0.2599999904632568359375f * exp((-r2_1) / 30.0f)) + (0.0900000035762786865234375f * exp((-r2_1) / 220.0f)))) * breathe);
            float2 param_64 = v;
            float param_65 = c.w;
            float4 f = candle_flame(param_64, param_65);
            outc = lerp(outc, f.xyz, f.w.xxx);
        }
    }
    frag = float4(min(outc, 1.0f.xxx), 1.0f);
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
