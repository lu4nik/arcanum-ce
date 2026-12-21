static const float4 _1132[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float _1551[4] = { 7.0f, 15.0f, 27.0f, 42.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _190_u_rect : packoffset(c0);
    float4 _190_u_sundir : packoffset(c1);
    float4 _190_u_grade : packoffset(c2);
    float4 _190_u_params : packoffset(c3);
    int4 _190_u_iparams : packoffset(c4);
    float4 _190_u_hd : packoffset(c5);
    float4 _190_u_lpos[64] : packoffset(c6);
    float4 _190_u_lcol[64] : packoffset(c70);
    float4 _190_u_weather : packoffset(c134);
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

uint code_at(int2 q)
{
    bool _169 = q.x < 0;
    bool _177;
    if (!_169)
    {
        _177 = q.y < 0;
    }
    else
    {
        _177 = _169;
    }
    bool _196;
    if (!_177)
    {
        _196 = q.x >= _190_u_rect.z;
    }
    else
    {
        _196 = _177;
    }
    bool _206;
    if (!_196)
    {
        _206 = q.y >= _190_u_rect.w;
    }
    else
    {
        _206 = _196;
    }
    if (_206)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _234 = q.x < 0;
    bool _241;
    if (!_234)
    {
        _241 = q.y < 0;
    }
    else
    {
        _241 = _234;
    }
    bool _250;
    if (!_241)
    {
        _250 = q.x >= _190_u_rect.z;
    }
    else
    {
        _250 = _241;
    }
    bool _259;
    if (!_250)
    {
        _259 = q.y >= _190_u_rect.w;
    }
    else
    {
        _259 = _250;
    }
    if (_259)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _270 = r != 4294967295u;
    bool _277;
    if (_270)
    {
        _277 = (r >> uint(31)) != 0u;
    }
    else
    {
        _277 = _270;
    }
    bool _284;
    if (_277)
    {
        _284 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _284 = _277;
    }
    return _284;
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
    float a = 0.3499999940395355224609375f + (0.5f * sin(_190_u_params.z * 0.0130000002682209014892578125f));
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
    float _1025 = fog_hash(param, param_1);
    float a = _1025;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1033 = fog_hash(param_2, param_3);
    float b = _1033;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1041 = fog_hash(param_4, param_5);
    float c = _1041;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1049 = fog_hash(param_6, param_7);
    float d = _1049;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _190_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_190_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_190_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_190_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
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
    float2 pw = float2(q) + _190_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _190_u_rect.xy;
    bool _1989 = code_at(param_3) != code;
    bool _2002;
    if (!_1989)
    {
        int2 param_4 = b - _190_u_rect.xy;
        _2002 = code_at(param_4) != code;
    }
    else
    {
        _2002 = _1989;
    }
    if (_2002)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2022 = leaf_of(param_5) < 0.25f;
    bool _2030;
    if (!_2022)
    {
        float3 param_6 = cb;
        _2030 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2030 = _2022;
    }
    if (_2030)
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
    float2 param = (wp + float2(_190_u_params.z * 9.0f, _190_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1132[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_190_u_params.z * _1132[i].z);
        float a = _1132[i].w * ((i < 3) ? 1.0f : gust);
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
    bool _1230 = c != 4294967295u;
    bool _1237;
    if (_1230)
    {
        uint param = c;
        _1237 = cls_of(param) == 0u;
    }
    else
    {
        _1237 = _1230;
    }
    bool _1245;
    if (_1237)
    {
        _1245 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1245 = _1237;
    }
    bool _1253;
    if (_1245)
    {
        _1253 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1253 = _1245;
    }
    return _1253;
}

float3 water_fetch(float2 sp)
{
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
    int2 param = q;
    uint c = code_at(param);
    bool _1261 = c == 4294967295u;
    bool _1269;
    if (!_1261)
    {
        uint param_1 = c;
        _1269 = cls_of(param_1) != 0u;
    }
    else
    {
        _1269 = _1261;
    }
    if (_1269)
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
    float3 param_2 = u_color.Load(int3(q + _190_u_rect.xy, 0)).xyz;
    return !water_look(param_2);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src)
{
    float2 pw = float2(q) + _190_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1377 = water_waves(param);
    float2 grad = _1377;
    float h = g_wave_h;
    float2 d = float2(grad.x, grad.y * 2.0f) * 120.0f;
    d = clamp(d, (-2.5f).xx, 2.5f.xx);
    int2 qs = q + int2(floor(d + 0.5f.xx));
    int2 param_1 = qs;
    uint cs = code_at(param_1);
    bool whole = ((code >> uint(21)) & 1u) != 0u;
    bool _1413 = cs == code;
    bool _1431;
    if (!_1413)
    {
        bool _1423;
        if (whole)
        {
            uint param_2 = cs;
            _1423 = water_code(param_2);
        }
        else
        {
            _1423 = whole;
        }
        bool _1430;
        if (_1423)
        {
            _1430 = ((cs >> uint(21)) & 1u) != 0u;
        }
        else
        {
            _1430 = _1423;
        }
        _1431 = _1430;
    }
    else
    {
        _1431 = _1413;
    }
    if (_1431)
    {
        float2 param_3 = float2(p) + d;
        float3 moved = water_fetch(param_3);
        bool _1448;
        if (!whole)
        {
            float3 param_4 = moved;
            _1448 = water_look(param_4);
        }
        else
        {
            _1448 = whole;
        }
        if (_1448)
        {
            src = moved;
        }
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_190_u_params.y * (1.0f - _190_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += ((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l));
    if ((_190_u_iparams.w & 128) == 0)
    {
        float dist = 60.0f;
        for (int r = 0; (r < 4) && (dist > 59.0f); r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _1551[r]) + 0.5f.xx));
                int2 param_5 = q + o;
                if (land_at(param_5))
                {
                    dist = _1551[r];
                    break;
                }
            }
        }
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_190_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            src += ((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day)));
            float2 param_6 = (wp + float2(0.0f, _190_u_params.z * 3.0f)) / 32.0f.xx;
            float param_7 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_6, param_7));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            src = lerp(src, float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day)), (foam * 0.180000007152557373046875f).xxx);
        }
    }
    if (_190_u_grade.w > 0.0f)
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
            float _1712 = water_hash(param_8, param_9);
            float r1 = _1712;
            if (r1 > (0.25f + (0.75f * _190_u_grade.w)))
            {
                continue;
            }
            float2 param_10 = cell + 17.0f.xx;
            float2 param_11 = per;
            float _1731 = water_hash(param_10, param_11);
            float r2 = _1731;
            float2 param_12 = cell + 41.0f.xx;
            float2 param_13 = per;
            float _1740 = water_hash(param_12, param_13);
            float r3 = _1740;
            float t = frac((_190_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_190_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

float paving_look(int2 p)
{
    float sat = 0.0f;
    int _2381;
    int _2393;
    for (int k = 0; k < 5; k++)
    {
        if (k == 1)
        {
            _2381 = 6;
        }
        else
        {
            _2381 = (k == 2) ? (-6) : 0;
        }
        if (k == 3)
        {
            _2393 = 3;
        }
        else
        {
            _2393 = (k == 4) ? (-3) : 0;
        }
        int2 o = int2(_2381, _2393);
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
    int2 p = q + _190_u_rect.xy;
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
    float _349;
    if (w == 0u)
    {
        _349 = 1.0f;
    }
    else
    {
        float _355;
        if (w == 1u)
        {
            _355 = 0.800000011920928955078125f;
        }
        else
        {
            _355 = (w == 2u) ? 0.5f : 0.25f;
        }
        _349 = _355;
    }
    return _349;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _448 = g_rcls != 3u;
    bool _455;
    if (_448)
    {
        _455 = from.z < 102.0f;
    }
    else
    {
        _455 = _448;
    }
    bool _461;
    if (_455)
    {
        _461 = dv.z > 0.0f;
    }
    else
    {
        _461 = _455;
    }
    if (_461)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _499 = rc != 4294967295u;
            bool _514;
            if (_499)
            {
                uint param_2 = rc;
                bool _506 = cls_of(param_2) == 4u;
                bool _513;
                if (!_506)
                {
                    int2 param_3 = rp;
                    _513 = roofed_at(param_3);
                }
                else
                {
                    _513 = _506;
                }
                _514 = _513;
            }
            else
            {
                _514 = _499;
            }
            if (_514)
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
        bool _564 = cls == 4u;
        bool _571;
        if (!_564)
        {
            int2 param_7 = sp;
            _571 = roofed_at(param_7);
        }
        else
        {
            _571 = _564;
        }
        bool _578;
        if (_571)
        {
            _578 = s.z < 106.0f;
        }
        else
        {
            _578 = _571;
        }
        if (_578 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _597 = rc_1 != 4294967295u;
            bool _611;
            if (_597)
            {
                uint param_10 = rc_1;
                bool _603 = cls_of(param_10) == 4u;
                bool _610;
                if (!_603)
                {
                    int2 param_11 = rp_1;
                    _610 = roofed_at(param_11);
                }
                else
                {
                    _610 = _603;
                }
                _611 = _610;
            }
            else
            {
                _611 = _597;
            }
            if (_611)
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
        bool _636 = (g_rcls == 3u) && (cls == 3u);
        bool _647;
        if (_636)
        {
            _647 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _647 = _636;
        }
        if (_647)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _666;
        if (raised)
        {
            _666 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _666 = raised;
        }
        if (_666)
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
            bool _709 = prev_wall != 4294967295u;
            bool _719;
            if (_709)
            {
                _719 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _719 = _709;
            }
            bool same = _719;
            bool _728;
            if (same)
            {
                _728 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _728 = same;
            }
            bool _737;
            if (_728)
            {
                _737 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _737 = _728;
            }
            if (_737)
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
        bool _2137 = c == 4294967295u;
        bool _2145;
        if (!_2137)
        {
            uint param_2 = c;
            _2145 = cls_of(param_2) != 2u;
        }
        else
        {
            _2145 = _2137;
        }
        if (_2145)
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

float3 fire_embers(float2 qf, float2 flame, float2 seed)
{
    float3 c = 0.0f.xxx;
    for (int j = 0; j < 5; j++)
    {
        float h1 = frac(sin(dot(seed + (float(j) * 7.13000011444091796875f).xx, float2(12.98980045318603515625f, 78.233001708984375f))) * 43758.546875f);
        float h2 = frac((h1 * 17.3099994659423828125f) + 0.2700000107288360595703125f);
        float period = 1.7999999523162841796875f + (h1 * 1.39999997615814208984375f);
        float t = frac((_190_u_params.z / period) + h2);
        float2 pos = flame + float2((((h1 - 0.5f) * 12.0f) + ((wind_dir().x * t) * 28.0f)) + (sin((t * 9.0f) + (h2 * 20.0f)) * 3.0f), (-6.0f) - (t * (40.0f + (h2 * 30.0f))));
        float2 d = qf - pos;
        float fade = (smoothstep(0.0f, 0.100000001490116119384765625f, t) * (1.0f - t)) * (1.0f - t);
        c += (((float3(1.0f, 0.60000002384185791015625f, 0.20000000298023223876953125f) * exp((-dot(d, d)) / 2.2000000476837158203125f)) * fade) * 1.39999997615814208984375f);
    }
    return c;
}

float fire_smoke(float2 qf, float2 flame)
{
    float2 v = qf - flame;
    float up = -v.y;
    if ((up < 8.0f) || (up > 190.0f))
    {
        return 0.0f;
    }
    float cx = ((wind_dir().x * up) * 0.4000000059604644775390625f) + (sin((up * 0.0500000007450580596923828125f) - (_190_u_params.z * 1.2999999523162841796875f)) * 4.0f);
    float width = 6.0f + (up * 0.25f);
    float body = exp(((-(v.x - cx)) * (v.x - cx)) / (width * width));
    float along = smoothstep(8.0f, 30.0f, up) * (1.0f - smoothstep(90.0f, 190.0f, up));
    float2 pw = qf + _190_u_weather.yz;
    float2 param = (pw + float2(0.0f, _190_u_params.z * 28.0f)) / 16.0f.xx;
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
    bool _821 = cls == 3u;
    bool _828;
    if (_821)
    {
        _828 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _828 = _821;
    }
    float _829;
    if (_828)
    {
        _829 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _829 = 1.0f;
    }
    float k = _829;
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

float wind_dust(float2 wp, float gust)
{
    float2 m = wp - ((wind_dir() * _190_u_params.z) * 90.0f);
    float2 param = m / 128.0f.xx;
    float param_1 = 32.0f;
    float2 param_2 = m / 32.0f.xx;
    float param_3 = 128.0f;
    float n = (fog_noise(param, param_1) * 0.64999997615814208984375f) + (fog_noise(param_2, param_3) * 0.3499999940395355224609375f);
    return smoothstep(0.5f, 0.85000002384185791015625f, n) * gust;
}

void frag_main()
{
    g_contact = false;
    g_ripple_grad = 0.0f.xx;
    g_water_grad = 0.0f.xx;
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _190_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _2484 = code == 4294967295u;
    bool _2492;
    if (!_2484)
    {
        _2492 = (_190_u_iparams.w & 8) != 0;
    }
    else
    {
        _2492 = _2484;
    }
    if (_2492)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _2507 = (_190_u_iparams.w & 32) != 0;
    bool _2513;
    if (_2507)
    {
        int2 param_1 = q;
        _2513 = roofed_at(param_1);
    }
    else
    {
        _2513 = _2507;
    }
    if (_2513)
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
    float _2545;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _2545 = leaf_of(param_4);
    }
    else
    {
        _2545 = 0.0f;
    }
    float leaf = _2545;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _190_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_190_u_iparams.w & 256) == 0) && (!indoor))
    {
        if (cls == 1u)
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
        bool _2890 = (wb & 1u) != 0u;
        bool _2911;
        if (!_2890)
        {
            bool _2898 = ((wb & 2u) != 0u) && calm;
            bool _2907;
            if (_2898)
            {
                _2907 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _2907 = _2898;
            }
            _2911 = _2907 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _2911 = _2890;
        }
        water = _2911;
    }
    bool _2920;
    if (water)
    {
        _2920 = (_190_u_iparams.w & 64) == 0;
    }
    else
    {
        _2920 = water;
    }
    if (_2920)
    {
        int2 param_27 = p;
        int2 param_28 = q;
        uint param_29 = code;
        float3 param_30 = src;
        float3 _2931 = water_surface(param_27, param_28, param_29, param_30);
        src = _2931;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    float _2940;
    if (natural)
    {
        float _2945;
        if (cls == 0u)
        {
            int2 param_31 = p;
            _2945 = paving_look(param_31);
        }
        else
        {
            _2945 = 0.0f;
        }
        _2940 = _2945;
    }
    else
    {
        _2940 = 1.0f;
    }
    float pave = _2940;
    bool _2960 = (cls == 0u) && (!indoor);
    bool _2966;
    if (_2960)
    {
        _2966 = _190_u_grade.w > 0.0f;
    }
    else
    {
        _2966 = _2960;
    }
    bool wet_floor = (_2966 && (!water)) && (pave > 0.00999999977648258209228515625f);
    bool _2981 = ((_190_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _2992;
    if (_2981)
    {
        _2992 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _2992 = _2981;
    }
    if (_2992)
    {
        float k = _190_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_190_u_iparams.y == 2)
    {
        float3 _3024;
        if (cls == 0u)
        {
            _3024 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _3032;
            if (cls == 1u)
            {
                _3032 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _3039;
                if (cls == 2u)
                {
                    _3039 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _3049 = (cls == 3u).xxx;
                    _3039 = float3(_3049.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _3049.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _3049.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _3032 = _3039;
            }
            _3024 = _3032;
        }
        float3 tint = _3024;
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
    for (int i_2 = 0; i_2 < (_190_u_iparams.z & 255); i_2++)
    {
        float4 lp = _190_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _3119 = cls == 3u;
        bool _3125;
        if (_3119)
        {
            _3125 = d.y < (-6.0f);
        }
        else
        {
            _3125 = _3119;
        }
        if (_3125)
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
        float fl = frac(_190_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_190_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_190_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_190_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _3215 = (_190_u_iparams.w & 1) == 0;
        bool _3223;
        if (_3215)
        {
            _3223 = i_2 < (_190_u_iparams.z >> 8);
        }
        else
        {
            _3223 = _3215;
        }
        bool _3230;
        if (_3223)
        {
            _3230 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _3230 = _3223;
        }
        if (_3230)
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
            bool _3288 = cls == 0u;
            bool _3296;
            if (_3288)
            {
                _3296 = (_190_u_iparams.w & 512) == 0;
            }
            else
            {
                _3296 = _3288;
            }
            if (_3296)
            {
                float3 param_42 = w;
                float3 param_43 = lw;
                float param_44 = jn;
                sh = min(sh, 1.0f - (0.85000002384185791015625f * critter_shadow(param_42, param_43, param_44)));
            }
        }
        acc += ((((_190_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _3343 = (((!water) && (cls == 0u)) && (!indoor)) && (pave > 0.00999999977648258209228515625f);
        bool _3351;
        if (_3343)
        {
            _3351 = (_190_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _3351 = _3343;
        }
        if (_3351)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_190_u_lcol[i_2].xyz * streak) * 0.1599999964237213134765625f) * _190_u_params.w) * pave);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_190_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + ((pool * 0.119999997317790985107421875f) * lerp(1.0f, sh, smoothstep(0.0199999995529651641845703125f, 0.0599999986588954925537109375f, att * strength))))) * catchlight) * _190_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _190_u_params.w))) * pave);
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _190_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_45 = float2((wp.x / 32.0f) + (_190_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_190_u_params.z * 1.10000002384185791015625f));
        float param_46 = 128.0f;
        float fine = fog_noise(param_45, param_46);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_190_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_190_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _190_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _190_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_190_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_190_u_params.w, _190_u_grade.w))));
        }
    }
    float smoke = 0.0f;
    for (int i_4 = 0; i_4 < (_190_u_iparams.z & 255); i_4++)
    {
        if (_190_u_lcol[i_4].w < 1.0f)
        {
            continue;
        }
        float4 lp_2 = _190_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_190_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _190_u_params.w)));
        bool _3693 = frac(_190_u_lcol[i_4].w) > 0.0500000007450580596923828125f;
        bool _3704;
        if (_3693)
        {
            _3704 = _190_u_lcol[i_4].x > (_190_u_lcol[i_4].z + 0.1500000059604644775390625f);
        }
        else
        {
            _3704 = _3693;
        }
        bool fire = _3704;
        bool _3713;
        if (fire)
        {
            _3713 = (_190_u_iparams.w & 1024) == 0;
        }
        else
        {
            _3713 = fire;
        }
        if (_3713 && (r2 < 25600.0f))
        {
            float2 param_47 = float2(q);
            float2 param_48 = flame;
            float2 param_49 = floor(flame + _190_u_weather.yz) * 0.00999999977648258209228515625f;
            glow += (fire_embers(param_47, param_48, param_49) * (0.5f + (0.5f * _190_u_params.w)));
            if (((!indoor) || (cls == 3u)) || (cls == 4u))
            {
                float2 param_50 = float2(q);
                float2 param_51 = flame;
                smoke = max(smoke, fire_smoke(param_50, param_51));
            }
        }
        bool _3761 = _190_u_weather.x > 0.0f;
        bool _3772;
        if (_3761)
        {
            _3772 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _3772 = _3761;
        }
        bool _3785;
        if (_3772)
        {
            bool _3776 = cls != 0u;
            bool _3783;
            if (_3776)
            {
                _3783 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _3783 = _3776;
            }
            _3785 = !_3783;
        }
        else
        {
            _3785 = _3772;
        }
        if (_3785)
        {
            glow += ((((_190_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _190_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _190_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_190_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _3844 = ((_190_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _3851;
    if (_3844)
    {
        _3851 = (_190_u_iparams.w & 2) == 0;
    }
    else
    {
        _3851 = _3844;
    }
    if (_3851)
    {
        float3 sd = normalize(_190_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_52 = w;
            float3 param_53 = w + (dir * _190_u_sundir.w);
            uint param_54 = code;
            int param_55 = 18;
            float param_56 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_52, param_53, param_54, param_55, param_56);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _3933;
        if (cls == 0u)
        {
            _3933 = 1.0f;
        }
        else
        {
            _3933 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _3933;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _190_u_params.y);
    }
    bool _3981 = cls == 4u;
    bool _3989;
    if (!_3981)
    {
        _3989 = (_190_u_iparams.w & 4) != 0;
    }
    else
    {
        _3989 = _3981;
    }
    float _3990;
    if (_3989)
    {
        _3990 = 0.0f;
    }
    else
    {
        float3 param_57 = w;
        uint param_58 = code;
        float param_59 = jn;
        _3990 = ambient_occlusion(param_57, param_58, param_59);
    }
    float ao = _3990;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_190_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_60 = w;
            uint param_61 = code;
            float param_62 = jn;
            float _4028 = contact_occlusion(param_60, param_61, param_62);
            float co = _4028;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _4039 = cls == 1u;
            bool _4052;
            if (!_4039)
            {
                bool _4044 = cls == 3u;
                bool _4051;
                if (_4044)
                {
                    _4051 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _4051 = _4044;
                }
                _4052 = _4051;
            }
            else
            {
                _4052 = _4039;
            }
            if (_4052)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _190_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += (((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _190_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _190_u_params.w))) * (1.0f - ao)) * pave);
    }
    bool _4112 = cls != 0u;
    bool _4119;
    if (_4112)
    {
        _4119 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _4119 = _4112;
    }
    bool revealed = _4119;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_190_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _190_u_weather.yz;
        float2 drift = float2(_190_u_params.z * 7.0f, _190_u_params.z * 2.5f);
        float2 param_63 = (pw_1 + drift) / 128.0f.xx;
        float param_64 = 32.0f;
        float2 param_65 = (pw_1 + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_66 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_63, param_64)) + (0.4000000059604644775390625f * fog_noise(param_65, param_66));
        float bank = 0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_190_u_weather.x * (0.119999997317790985107421875f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.180000007152557373046875f, _190_u_params.w)) * _190_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
    }
    if (smoke > 0.0f)
    {
        float3 smokec = (float3(0.62000000476837158203125f, 0.61000001430511474609375f, 0.60000002384185791015625f) * lerp(1.0f, 0.20000000298023223876953125f, _190_u_params.w)) * _190_u_grade.xyz;
        outc = lerp(outc, smokec, (smoke * 0.5f).xxx);
    }
    outc += glow;
    bool _4257 = ((_190_u_iparams.w & 256) == 0) && (!indoor);
    bool _4263;
    if (_4257)
    {
        _4263 = _190_u_grade.w <= 0.0f;
    }
    else
    {
        _4263 = _4257;
    }
    bool _4266 = _4263 && (cls != 4u);
    bool _4272;
    if (_4266)
    {
        _4272 = _190_u_weather.w > 0.0f;
    }
    else
    {
        _4272 = _4266;
    }
    if (_4272)
    {
        float2 param_67 = wind_wp;
        float param_68 = smoothstep(0.4000000059604644775390625f, 0.89999997615814208984375f, gust) * min(_190_u_weather.w, 3.0f);
        float dust = wind_dust(param_67, param_68);
        float3 dustc = float3(0.800000011920928955078125f, 0.7200000286102294921875f, 0.579999983310699462890625f) * _190_u_grade.xyz;
        outc = lerp(outc, dustc, (((dust * 0.070000000298023223876953125f) * (1.0f - (0.800000011920928955078125f * _190_u_params.w))) * (1.0f - _190_u_weather.x)).xxx);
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
