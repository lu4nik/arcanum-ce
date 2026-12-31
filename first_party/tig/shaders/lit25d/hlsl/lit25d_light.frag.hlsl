static const float4 _1333[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const int2 _1478[8] = { int2(2, 0), int2(-2, 0), int2(1, 2), int2(-1, -2), int2(-1, 2), int2(1, -2), int2(1, 0), int2(-1, 0) };
static const float _2113[4] = { 6.0f, 14.0f, 25.0f, 40.0f };
static const float _2131[4] = { 4.0f, 3.0f, 2.0f, 1.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _222_u_rect : packoffset(c0);
    float4 _222_u_sundir : packoffset(c1);
    float4 _222_u_grade : packoffset(c2);
    float4 _222_u_params : packoffset(c3);
    int4 _222_u_iparams : packoffset(c4);
    float4 _222_u_hd : packoffset(c5);
    float4 _222_u_lpos[64] : packoffset(c6);
    float4 _222_u_lcol[64] : packoffset(c70);
    float4 _222_u_weather : packoffset(c134);
    float4 _222_u_candle[64] : packoffset(c135);
    float4 _222_u_air : packoffset(c199);
    float4 _222_u_stack[16] : packoffset(c200);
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
    bool _199 = q.x < 0;
    bool _207;
    if (!_199)
    {
        _207 = q.y < 0;
    }
    else
    {
        _207 = _199;
    }
    bool _228;
    if (!_207)
    {
        _228 = q.x >= _222_u_rect.z;
    }
    else
    {
        _228 = _207;
    }
    bool _238;
    if (!_228)
    {
        _238 = q.y >= _222_u_rect.w;
    }
    else
    {
        _238 = _228;
    }
    if (_238)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _266 = q.x < 0;
    bool _273;
    if (!_266)
    {
        _273 = q.y < 0;
    }
    else
    {
        _273 = _266;
    }
    bool _282;
    if (!_273)
    {
        _282 = q.x >= _222_u_rect.z;
    }
    else
    {
        _282 = _273;
    }
    bool _291;
    if (!_282)
    {
        _291 = q.y >= _222_u_rect.w;
    }
    else
    {
        _291 = _282;
    }
    if (_291)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _302 = r != 4294967295u;
    bool _309;
    if (_302)
    {
        _309 = (r >> uint(31)) != 0u;
    }
    else
    {
        _309 = _302;
    }
    bool _316;
    if (_309)
    {
        _316 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _316 = _309;
    }
    return _316;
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
    float a = 0.3499999940395355224609375f + (0.5f * sin(_222_u_params.z * 0.0130000002682209014892578125f));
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
    float _1056 = fog_hash(param, param_1);
    float a = _1056;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1064 = fog_hash(param_2, param_3);
    float b = _1064;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1072 = fog_hash(param_4, param_5);
    float c = _1072;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1080 = fog_hash(param_6, param_7);
    float d = _1080;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _222_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_222_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_222_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_222_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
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
    float2 pw = float2(q) + _222_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float _dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(_dx));
    float f = _dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _222_u_rect.xy;
    bool _2590 = code_at(param_3) != code;
    bool _2603;
    if (!_2590)
    {
        int2 param_4 = b - _222_u_rect.xy;
        _2603 = code_at(param_4) != code;
    }
    else
    {
        _2603 = _2590;
    }
    if (_2603)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2623 = leaf_of(param_5) < 0.25f;
    bool _2631;
    if (!_2623)
    {
        float3 param_6 = cb;
        _2631 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2631 = _2623;
    }
    if (_2631)
    {
        return src;
    }
    return lerp(ca, cb, f.xxx);
}

float luma(int2 p)
{
    return dot(u_color.Load(int3(p, 0)).xyz, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
}

bool water_code(uint c)
{
    bool _1501 = c != 4294967295u;
    bool _1508;
    if (_1501)
    {
        uint param = c;
        _1508 = cls_of(param) == 0u;
    }
    else
    {
        _1508 = _1501;
    }
    bool _1516;
    if (_1508)
    {
        _1516 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1516 = _1508;
    }
    bool _1524;
    if (_1516)
    {
        _1524 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1524 = _1516;
    }
    return _1524;
}

float3 around(int2 p)
{
    uint _1447_dummy_parameter;
    int2 m = int2(spvTextureSize(u_color, uint(0), _1447_dummy_parameter)) - int2(1, 1);
    float3 sum = u_color.Load(int3(p, 0)).xyz;
    for (int i = 0; i < 8; i++)
    {
        sum += u_color.Load(int3(clamp(p + _1478[i], int2(0, 0), m), 0)).xyz;
    }
    return sum / 9.0f.xxx;
}

float open_water(int2 q, float reach)
{
    float land = 0.0f;
    for (int k = 0; k < 24; k++)
    {
        float r = (5.0f + (float(k / 8) * 6.0f)) * reach;
        float a = (float(k) * 0.785398185253143310546875f) + (float(k / 8) * 0.38999998569488525390625f);
        int2 t = q + int2(floor((float2(cos(a), sin(a) * 0.5f) * r) + 0.5f.xx));
        int2 param = t;
        uint c = code_at(param);
        bool _1801 = c != 4294967295u;
        bool _1808;
        if (_1801)
        {
            uint param_1 = c;
            _1808 = cls_of(param_1) == 0u;
        }
        else
        {
            _1808 = _1801;
        }
        bool _1815;
        if (_1808)
        {
            _1815 = ((c >> uint(21)) & 3u) == 0u;
        }
        else
        {
            _1815 = _1808;
        }
        bool _1826;
        if (_1815)
        {
            _1826 = ((u_gbuf.Load(int3(t, 0)).x >> uint(24)) & 1u) != 0u;
        }
        else
        {
            _1826 = _1815;
        }
        if (_1826)
        {
            land += 1.0f;
        }
    }
    return 1.0f - smoothstep(0.0f, 11.0f, land);
}

float shore_water(int2 p, int2 q)
{
    uint _1654_dummy_parameter;
    int2 m = int2(spvTextureSize(u_color, uint(0), _1654_dummy_parameter)) - int2(1, 1);
    float sum = 0.0f;
    for (int k = 0; k < 24; k++)
    {
        float r = 2.0f + (float(k / 8) * 3.0f);
        float a = (float(k) * 0.785398185253143310546875f) + (float(k / 8) * 0.38999998569488525390625f);
        int2 o = int2(floor((float2(cos(a), sin(a) * 0.60000002384185791015625f) * r) + 0.5f.xx));
        int2 param = q + o;
        uint c = code_at(param);
        uint param_1 = c;
        if (!water_code(param_1))
        {
            continue;
        }
        if (((c >> uint(21)) & 1u) != 0u)
        {
            sum += 1.0f;
            continue;
        }
        float3 v = u_color.Load(int3(clamp(p + o, int2(0, 0), m), 0)).xyz;
        sum += (smoothstep(0.87999999523162841796875f, 0.980000019073486328125f, v.y / max(v.x, 0.00999999977648258209228515625f)) * (1.0f - smoothstep(0.37999999523162841796875f, 0.4600000083446502685546875f, dot(v, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)))));
    }
    return smoothstep(0.3499999940395355224609375f, 0.85000002384185791015625f, sum / 24.0f);
}

float2 water_waves(float2 wp)
{
    float2 grad = 0.0f.xx;
    float2 ripple = 0.0f.xx;
    float h = 0.0f;
    float2 param = (wp + float2(_222_u_params.z * 9.0f, _222_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1333[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_222_u_params.z * _1333[i].z);
        float a = _1333[i].w * ((i < 3) ? 1.0f : gust);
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

float3 water_fetch(inout float2 sp)
{
    uint _1841_dummy_parameter;
    sp = clamp(sp, 0.0f.xx, float2(int2(spvTextureSize(u_color, uint(0), _1841_dummy_parameter)) - int2(2, 2)));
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

bool painted_water(float3 c)
{
    return c.z > (((c.x * _222_u_air.z) * 1.25f) + 0.01200000010430812835693359375f);
}

bool land_at(int2 q)
{
    int2 sp = q + _222_u_rect.xy;
    bool _1536 = any(bool2(sp.x < int2(0, 0).x, sp.y < int2(0, 0).y));
    bool _1546;
    if (!_1536)
    {
        uint _1543_dummy_parameter;
        int2 _1543 = int2(spvTextureSize(u_color, uint(0), _1543_dummy_parameter));
        _1546 = any(bool2(sp.x >= _1543.x, sp.y >= _1543.y));
    }
    else
    {
        _1546 = _1536;
    }
    if (_1546)
    {
        return false;
    }
    int2 param = q;
    uint c = code_at(param);
    bool _1555 = c == 4294967295u;
    bool _1563;
    if (!_1555)
    {
        uint param_1 = c;
        _1563 = cls_of(param_1) != 0u;
    }
    else
    {
        _1563 = _1555;
    }
    if (_1563)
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
    uint _1585_dummy_parameter;
    int2 m = int2(spvTextureSize(u_color, uint(0), _1585_dummy_parameter)) - int2(1, 1);
    float3 col = u_color.Load(int3(sp, 0)).xyz;
    if (((u_gbuf.Load(int3(q, 0)).x >> uint(25)) & 1u) == 0u)
    {
        float3 param_2 = col;
        return !water_look(param_2);
    }
    col += (((u_color.Load(int3(min((sp + int2(2, 0)), m), 0)).xyz + u_color.Load(int3(max((sp - int2(2, 0)), int2(0, 0)), 0)).xyz) + u_color.Load(int3(min((sp + int2(1, 2)), m), 0)).xyz) + u_color.Load(int3(max((sp - int2(1, 2)), int2(0, 0)), 0)).xyz);
    float3 param_3 = col;
    return !painted_water(param_3);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src, float much)
{
    float2 pw = float2(q) + _222_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1920 = water_waves(param);
    float2 grad = _1920;
    float h = g_wave_h;
    float2 d = clamp(float2(grad.x, grad.y * 2.0f) * 120.0f, (-2.5f).xx, 2.5f.xx) * much;
    bool _1943 = (_222_u_iparams.w & 131072) == 0;
    bool _1957;
    if (_1943)
    {
        int2 param_1 = q + int2(floor(d + 0.5f.xx));
        uint param_2 = code_at(param_1);
        _1957 = water_code(param_2);
    }
    else
    {
        _1957 = _1943;
    }
    if (_1957)
    {
        float2 param_3 = float2(p) + d;
        float3 _1965 = water_fetch(param_3);
        src = _1965;
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_222_u_params.y * (1.0f - _222_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += (((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l)) * much);
    if ((_222_u_iparams.w & 128) == 0)
    {
        float2 param_4 = (wp / 32.0f.xx) + 5.0f.xx;
        float param_5 = 128.0f;
        float2 param_6 = (wp / 32.0f.xx) + 71.0f.xx;
        float param_7 = 128.0f;
        float2 wander = float2(fog_noise(param_4, param_5), fog_noise(param_6, param_7)) - 0.5f.xx;
        float2 param_8 = (wp / 16.0f.xx) + 23.0f.xx;
        float param_9 = 256.0f;
        float2 param_10 = (wp / 16.0f.xx) + 97.0f.xx;
        float param_11 = 256.0f;
        wander += ((float2(fog_noise(param_8, param_9), fog_noise(param_10, param_11)) - 0.5f.xx) * 0.5f);
        int2 qw = q + int2(floor((wander * float2(18.0f, 9.0f)) + 0.5f.xx));
        float land = 0.0f;
        for (int r = 0; r < 4; r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _2113[r]) + 0.5f.xx));
                int2 param_12 = qw + o;
                if (land_at(param_12))
                {
                    land += _2131[r];
                }
            }
        }
        land = max(land - 2.0f, 0.0f);
        float _2148;
        if (land > 0.0f)
        {
            _2148 = lerp(46.0f, 2.0f, smoothstep(0.0f, 1.0f, sqrt(land / 42.0f)));
        }
        else
        {
            _2148 = 60.0f;
        }
        float dist = _2148;
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_222_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            g_foam += (((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day))) * much);
            float2 param_13 = (wp + float2(0.0f, _222_u_params.z * 3.0f)) / 32.0f.xx;
            float param_14 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_13, param_14));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            bool _2237 = foam > 0.0f;
            bool _2244;
            if (_2237)
            {
                _2244 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _2244 = _2237;
            }
            if (_2244)
            {
                int2 param_15 = q;
                float param_16 = 2.5f;
                foam *= smoothstep(0.800000011920928955078125f, 1.0f, open_water(param_15, param_16));
            }
            g_foam += ((((float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day))) * foam) * 0.2599999904632568359375f) * much);
        }
    }
    if (_222_u_grade.w > 0.0f)
    {
        float ring = 0.0f;
        float2 cellsz = 26.0f.xx;
        float2 per = float2(4096.0f, 8192.0f) / cellsz;
        float2 base = floor((wp / cellsz) - 0.5f.xx);
        for (int j = 0; j < 4; j++)
        {
            float2 cell = base + float2(float(j & 1), float(j >> 1));
            float2 param_17 = cell;
            float2 param_18 = per;
            float _2314 = water_hash(param_17, param_18);
            float r1 = _2314;
            if (r1 > (0.25f + (0.75f * _222_u_grade.w)))
            {
                continue;
            }
            float2 param_19 = cell + 17.0f.xx;
            float2 param_20 = per;
            float _2333 = water_hash(param_19, param_20);
            float r2 = _2333;
            float2 param_21 = cell + 41.0f.xx;
            float2 param_22 = per;
            float _2342 = water_hash(param_21, param_22);
            float r3 = _2342;
            float t = frac((_222_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_222_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

float paving_look(int2 p)
{
    float sat = 0.0f;
    int _3081;
    int _3093;
    for (int k = 0; k < 5; k++)
    {
        if (k == 1)
        {
            _3081 = 6;
        }
        else
        {
            _3081 = (k == 2) ? (-6) : 0;
        }
        if (k == 3)
        {
            _3093 = 3;
        }
        else
        {
            _3093 = (k == 4) ? (-3) : 0;
        }
        int2 o = int2(_3081, _3093);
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
    int2 p = q + _222_u_rect.xy;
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
    float _381;
    if (w == 0u)
    {
        _381 = 1.0f;
    }
    else
    {
        float _387;
        if (w == 1u)
        {
            _387 = 0.800000011920928955078125f;
        }
        else
        {
            _387 = (w == 2u) ? 0.5f : 0.25f;
        }
        _381 = _387;
    }
    return _381;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _479 = g_rcls != 3u;
    bool _486;
    if (_479)
    {
        _486 = from.z < 102.0f;
    }
    else
    {
        _486 = _479;
    }
    bool _492;
    if (_486)
    {
        _492 = dv.z > 0.0f;
    }
    else
    {
        _492 = _486;
    }
    if (_492)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _530 = rc != 4294967295u;
            bool _545;
            if (_530)
            {
                uint param_2 = rc;
                bool _537 = cls_of(param_2) == 4u;
                bool _544;
                if (!_537)
                {
                    int2 param_3 = rp;
                    _544 = roofed_at(param_3);
                }
                else
                {
                    _544 = _537;
                }
                _545 = _544;
            }
            else
            {
                _545 = _530;
            }
            if (_545)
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
        bool _595 = cls == 4u;
        bool _602;
        if (!_595)
        {
            int2 param_7 = sp;
            _602 = roofed_at(param_7);
        }
        else
        {
            _602 = _595;
        }
        bool _609;
        if (_602)
        {
            _609 = s.z < 106.0f;
        }
        else
        {
            _609 = _602;
        }
        if (_609 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _628 = rc_1 != 4294967295u;
            bool _642;
            if (_628)
            {
                uint param_10 = rc_1;
                bool _634 = cls_of(param_10) == 4u;
                bool _641;
                if (!_634)
                {
                    int2 param_11 = rp_1;
                    _641 = roofed_at(param_11);
                }
                else
                {
                    _641 = _634;
                }
                _642 = _641;
            }
            else
            {
                _642 = _628;
            }
            if (_642)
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
        bool _667 = (g_rcls == 3u) && (cls == 3u);
        bool _678;
        if (_667)
        {
            _678 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _678 = _667;
        }
        if (_678)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _697;
        if (raised)
        {
            _697 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _697 = raised;
        }
        if (_697)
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
            bool _740 = prev_wall != 4294967295u;
            bool _750;
            if (_740)
            {
                _750 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _750 = _740;
            }
            bool same = _750;
            bool _759;
            if (same)
            {
                _759 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _759 = same;
            }
            bool _768;
            if (_759)
            {
                _768 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _768 = _759;
            }
            if (_768)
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
        bool _2706 = c == 4294967295u;
        bool _2714;
        if (!_2706)
        {
            uint param_2 = c;
            _2714 = cls_of(param_2) != 2u;
        }
        else
        {
            _2714 = _2706;
        }
        if (_2714)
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
    float cx = ((wind_dir().x * up) * 0.4000000059604644775390625f) + (sin((up * 0.0500000007450580596923828125f) - (_222_u_params.z * 1.2999999523162841796875f)) * 4.0f);
    float width = 6.0f + (up * 0.25f);
    float body = exp(((-(v.x - cx)) * (v.x - cx)) / (width * width));
    float along = smoothstep(8.0f, 30.0f, up) * (1.0f - smoothstep(90.0f, 190.0f, up));
    float2 pw = qf + _222_u_weather.yz;
    float2 param = (pw + float2(0.0f, _222_u_params.z * 28.0f)) / 16.0f.xx;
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
    bool _852 = cls == 3u;
    bool _859;
    if (_852)
    {
        _859 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _859 = _852;
    }
    float _860;
    if (_859)
    {
        _860 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _860 = 1.0f;
    }
    float k = _860;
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
    bool _2838 = (up < (-3.0f)) || (up > 340.0f);
    bool _2847;
    if (!_2838)
    {
        _2847 = abs(v.x) > 260.0f;
    }
    else
    {
        _2847 = _2838;
    }
    if (_2847)
    {
        return 0.0f;
    }
    up = max(up, 0.0f);
    float t = _222_u_params.z + (seed * 61.0f);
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
    float t = _222_u_params.z + (seed * 97.0f);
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
    int2 q = p - _222_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _3184 = code == 4294967295u;
    bool _3192;
    if (!_3184)
    {
        _3192 = (_222_u_iparams.w & 8) != 0;
    }
    else
    {
        _3192 = _3184;
    }
    if (_3192)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _3207 = (_222_u_iparams.w & 32) != 0;
    bool _3213;
    if (_3207)
    {
        int2 param_1 = q;
        _3213 = roofed_at(param_1);
    }
    else
    {
        _3213 = _3207;
    }
    if (_3213)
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
    float _3245;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _3245 = leaf_of(param_4);
    }
    else
    {
        _3245 = 0.0f;
    }
    float leaf = _3245;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _222_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_222_u_iparams.w & 256) == 0) && (!indoor))
    {
        bool _3293 = cls == 1u;
        bool _3304;
        if (_3293)
        {
            _3304 = ((u_gbuf.Load(int3(q, 0)).x >> uint(24)) & 1u) != 0u;
        }
        else
        {
            _3304 = _3293;
        }
        if (_3304)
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
    float much = 0.0f;
    bool _3574 = (cls == 0u) && (!indoor);
    bool _3580;
    if (_3574)
    {
        uint param_27 = code;
        _3580 = water_code(param_27);
    }
    else
    {
        _3580 = _3574;
    }
    if (_3580)
    {
        if (((u_gbuf.Load(int3(q, 0)).x >> uint(25)) & 1u) != 0u)
        {
            int2 param_28 = p;
            float3 v = around(param_28);
            much = smoothstep(0.0f, 0.02500000037252902984619140625f, (v.z - ((v.x * _222_u_air.z) * 1.25f)) - 0.01200000010430812835693359375f);
        }
        else
        {
            float _3614;
            if (((code >> uint(21)) & 1u) != 0u)
            {
                int2 param_29 = q;
                float param_30 = 1.0f;
                _3614 = open_water(param_29, param_30);
            }
            else
            {
                int2 param_31 = p;
                int2 param_32 = q;
                _3614 = shore_water(param_31, param_32);
            }
            much = _3614;
        }
    }
    bool water = much > 0.00999999977648258209228515625f;
    bool _3639;
    if (water)
    {
        _3639 = (_222_u_iparams.w & 64) == 0;
    }
    else
    {
        _3639 = water;
    }
    if (_3639)
    {
        int2 param_33 = p;
        int2 param_34 = q;
        uint param_35 = code;
        float3 param_36 = src;
        float param_37 = much;
        float3 _3652 = water_surface(param_33, param_34, param_35, param_36, param_37);
        src = _3652;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    float _3661;
    if (natural)
    {
        float _3666;
        if (cls == 0u)
        {
            int2 param_38 = p;
            _3666 = paving_look(param_38);
        }
        else
        {
            _3666 = 0.0f;
        }
        _3661 = _3666;
    }
    else
    {
        _3661 = 1.0f;
    }
    float pave = _3661;
    bool _3681 = (cls == 0u) && (!indoor);
    bool _3687;
    if (_3681)
    {
        _3687 = _222_u_grade.w > 0.0f;
    }
    else
    {
        _3687 = _3681;
    }
    bool wet_floor = (_3687 && (!water)) && (pave > 0.00999999977648258209228515625f);
    bool _3702 = ((_222_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _3713;
    if (_3702)
    {
        _3713 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _3713 = _3702;
    }
    if (_3713)
    {
        float k = _222_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_222_u_iparams.y == 2)
    {
        float3 _3745;
        if (cls == 0u)
        {
            _3745 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _3752;
            if (cls == 1u)
            {
                _3752 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _3759;
                if (cls == 2u)
                {
                    _3759 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _3769 = (cls == 3u).xxx;
                    _3759 = float3(_3769.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _3769.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _3769.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _3752 = _3759;
            }
            _3745 = _3752;
        }
        float3 tint = _3745;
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
    for (int i_2 = 0; i_2 < (_222_u_iparams.z & 255); i_2++)
    {
        float4 lp = _222_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _3839 = cls == 3u;
        bool _3846;
        if (_3839)
        {
            _3846 = d.y < (-6.0f);
        }
        else
        {
            _3846 = _3839;
        }
        if (_3846)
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
        float fl = frac(_222_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_222_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_222_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_222_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _3936 = (_222_u_iparams.w & 1) == 0;
        bool _3944;
        if (_3936)
        {
            _3944 = i_2 < (_222_u_iparams.z >> 8);
        }
        else
        {
            _3944 = _3936;
        }
        bool _3951;
        if (_3944)
        {
            _3951 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _3951 = _3944;
        }
        if (_3951)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_39 = w;
            float3 param_40 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_41 = code;
            int param_42 = 16;
            float param_43 = jn;
            float3 param_44 = w;
            float3 param_45 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_46 = code;
            int param_47 = 16;
            float param_48 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_39, param_40, param_41, param_42, param_43) + trace(param_44, param_45, param_46, param_47, param_48));
            bool _4009 = cls == 0u;
            bool _4017;
            if (_4009)
            {
                _4017 = (_222_u_iparams.w & 512) == 0;
            }
            else
            {
                _4017 = _4009;
            }
            if (_4017)
            {
                float3 param_49 = w;
                float3 param_50 = lw;
                float param_51 = jn;
                sh = min(sh, 1.0f - (0.85000002384185791015625f * critter_shadow(param_49, param_50, param_51)));
            }
        }
        acc += ((((_222_u_lcol[i_2].xyz * att) * ndl) * sh) * lerp(1.0f, 0.25f, much));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _4064 = (((!water) && (cls == 0u)) && (!indoor)) && (pave > 0.00999999977648258209228515625f);
        bool _4072;
        if (_4064)
        {
            _4072 = (_222_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _4072 = _4064;
        }
        if (_4072)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_222_u_lcol[i_2].xyz * streak) * 0.1599999964237213134765625f) * _222_u_params.w) * pave);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_222_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + ((pool * 0.119999997317790985107421875f) * lerp(1.0f, sh, smoothstep(0.0199999995529651641845703125f, 0.0599999986588954925537109375f, att * strength))))) * catchlight) * _222_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _222_u_params.w))) * pave);
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _222_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_52 = float2((wp.x / 32.0f) + (_222_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_222_u_params.z * 1.10000002384185791015625f));
        float param_53 = 128.0f;
        float fine = fog_noise(param_52, param_53);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_222_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_222_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _222_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _222_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_222_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_222_u_params.w, _222_u_grade.w))));
        }
    }
    float smoke = 0.0f;
    for (int i_4 = 0; i_4 < (_222_u_iparams.z & 255); i_4++)
    {
        int lflags = int(_222_u_lcol[i_4].w);
        if ((lflags & 1) == 0)
        {
            continue;
        }
        float4 lp_2 = _222_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_222_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _222_u_params.w)));
        bool _4415 = (lflags & 2) == 0;
        bool _4423;
        if (_4415)
        {
            _4423 = frac(_222_u_lcol[i_4].w) > 0.0500000007450580596923828125f;
        }
        else
        {
            _4423 = _4415;
        }
        bool _4434;
        if (_4423)
        {
            _4434 = _222_u_lcol[i_4].x > (_222_u_lcol[i_4].z + 0.1500000059604644775390625f);
        }
        else
        {
            _4434 = _4423;
        }
        bool fire = _4434;
        bool _4443;
        if (fire)
        {
            _4443 = (_222_u_iparams.w & 1024) == 0;
        }
        else
        {
            _4443 = fire;
        }
        bool _4447 = _4443 && (r2 < 40000.0f);
        bool _4458;
        if (_4447)
        {
            _4458 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _4458 = _4447;
        }
        if (_4458)
        {
            float2 param_54 = float2(q);
            float2 param_55 = flame;
            smoke = max(smoke, fire_smoke(param_54, param_55));
        }
        bool _4474 = max(_222_u_weather.x, _222_u_air.x) > 0.0f;
        bool _4485;
        if (_4474)
        {
            _4485 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _4485 = _4474;
        }
        bool _4498;
        if (_4485)
        {
            bool _4489 = cls != 0u;
            bool _4496;
            if (_4489)
            {
                _4496 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _4496 = _4489;
            }
            _4498 = !_4496;
        }
        else
        {
            _4498 = _4485;
        }
        if (_4498)
        {
            glow += ((((_222_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * max(_222_u_weather.x, 0.550000011920928955078125f * _222_u_air.x)) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _222_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_222_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _4561 = ((_222_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _4568;
    if (_4561)
    {
        _4568 = (_222_u_iparams.w & 2) == 0;
    }
    else
    {
        _4568 = _4561;
    }
    if (_4568)
    {
        float3 sd = normalize(_222_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_56 = w;
            float3 param_57 = w + (dir * _222_u_sundir.w);
            uint param_58 = code;
            int param_59 = 18;
            float param_60 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_56, param_57, param_58, param_59, param_60);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _4651;
        if (cls == 0u)
        {
            _4651 = 1.0f;
        }
        else
        {
            _4651 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _4651;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _222_u_params.y);
    }
    bool _4698 = cls == 4u;
    bool _4706;
    if (!_4698)
    {
        _4706 = (_222_u_iparams.w & 4) != 0;
    }
    else
    {
        _4706 = _4698;
    }
    float _4707;
    if (_4706)
    {
        _4707 = 0.0f;
    }
    else
    {
        float3 param_61 = w;
        uint param_62 = code;
        float param_63 = jn;
        _4707 = ambient_occlusion(param_61, param_62, param_63);
    }
    float ao = _4707;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_222_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_64 = w;
            uint param_65 = code;
            float param_66 = jn;
            float _4745 = contact_occlusion(param_64, param_65, param_66);
            float co = _4745;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _4756 = cls == 1u;
            bool _4769;
            if (!_4756)
            {
                bool _4761 = cls == 3u;
                bool _4768;
                if (_4761)
                {
                    _4768 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _4768 = _4761;
                }
                _4769 = _4768;
            }
            else
            {
                _4769 = _4756;
            }
            if (_4769)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _222_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += (((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _222_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _222_u_params.w))) * (1.0f - ao)) * pave);
    }
    bool _4829 = cls != 0u;
    bool _4836;
    if (_4829)
    {
        _4836 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _4836 = _4829;
    }
    bool revealed = _4836;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    float3 veil = g_foam;
    outc += g_foam;
    if ((_222_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _222_u_weather.yz;
        float2 param_67 = float2(pw_1.x, pw_1.y + (0.60000002384185791015625f * max(w.z, 0.0f)));
        float param_68 = _222_u_params.z;
        float bank = 0.100000001490116119384765625f + (0.89999997615814208984375f * fog_wisps(param_67, param_68));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_222_u_weather.x * (0.0500000007450580596923828125f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.36000001430511474609375f, _222_u_params.w)) * _222_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
        veil = lerp(veil, fogc, amount.xxx);
    }
    bool _4942 = (_222_u_air.x > 0.0f) && fog_here;
    bool _4950;
    if (_4942)
    {
        _4950 = (_222_u_iparams.w & 4096) == 0;
    }
    else
    {
        _4950 = _4942;
    }
    if (_4950)
    {
        float2 pw_2 = float2(q) + _222_u_weather.yz;
        float2 param_69 = (pw_2 / 256.0f.xx) + float2(_222_u_params.z * 0.0199999995529651641845703125f, _222_u_params.z * 0.006000000052154064178466796875f);
        float param_70 = 16.0f;
        float2 param_71 = (pw_2 / 128.0f.xx) - float2(_222_u_params.z * 0.014999999664723873138427734375f, _222_u_params.z * 0.02199999988079071044921875f);
        float param_72 = 32.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_69, param_70)) + (0.4000000059604644775390625f * fog_noise(param_71, param_72));
        float amount_1 = _222_u_air.x * (0.0900000035762786865234375f + (0.23999999463558197021484375f * smoothstep(0.20000000298023223876953125f, 0.800000011920928955078125f, n_1)));
        float3 smogc = (float3(0.550000011920928955078125f, 0.4900000095367431640625f, 0.4099999964237213134765625f) * lerp(1.0f, 0.3400000035762786865234375f, _222_u_params.w)) * _222_u_grade.xyz;
        smogc += ((acc * 0.25f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, smogc, amount_1.xxx);
        veil = lerp(veil, smogc, amount_1.xxx);
    }
    if ((_222_u_iparams.w & 8192) == 0)
    {
        float coal = 0.0f;
        for (int i_5 = 0; i_5 < int(_222_u_air.y); i_5++)
        {
            float4 s = _222_u_stack[i_5];
            float2 param_73 = (float2(q) + 0.5f.xx) - s.xy;
            float param_74 = s.z;
            coal = max(coal, s.w * chimney_smoke(param_73, param_74));
        }
        if (coal > 0.0f)
        {
            float3 coalc = (lerp(float3(0.4600000083446502685546875f, 0.439999997615814208984375f, 0.4199999868869781494140625f), float3(0.699999988079071044921875f, 0.670000016689300537109375f, 0.62000000476837158203125f), (1.0f - coal).xxx) * lerp(1.0f, 0.3400000035762786865234375f, _222_u_params.w)) * _222_u_grade.xyz;
            outc = lerp(outc, coalc, min(coal * 1.0499999523162841796875f, 0.85000002384185791015625f).xxx);
            veil = lerp(veil, coalc, min(coal * 1.0499999523162841796875f, 0.85000002384185791015625f).xxx);
        }
    }
    if (smoke > 0.0f)
    {
        float3 smokec = (float3(0.62000000476837158203125f, 0.61000001430511474609375f, 0.60000002384185791015625f) * lerp(1.0f, 0.20000000298023223876953125f, _222_u_params.w)) * _222_u_grade.xyz;
        outc = lerp(outc, smokec, (smoke * 0.5f).xxx);
        veil = lerp(veil, smokec, (smoke * 0.5f).xxx);
    }
    outc += glow;
    if (((_222_u_iparams.w & 2048) == 0) && (cls != 4u))
    {
        int foot_1 = (int(code & 65535u) + _222_u_iparams.x) & 65535;
        if (foot_1 >= 32768)
        {
            foot_1 -= 65536;
        }
        float _5173;
        if (cls == 0u)
        {
            _5173 = -1000000.0f;
        }
        else
        {
            _5173 = float(foot_1) - ((cls == 3u) ? 24.0f : 4.0f);
        }
        float front = _5173;
        for (int i_6 = 0; i_6 < int(_222_u_weather.w); i_6++)
        {
            float4 c = _222_u_candle[i_6];
            float2 v_1 = (float2(q) + 0.5f.xx) - c.xy;
            float2 g = v_1 + float2(0.0f, 3.0f);
            float r2_1 = dot(g, g);
            bool _5219 = r2_1 > 1600.0f;
            bool _5227;
            if (!_5219)
            {
                _5227 = front > c.z;
            }
            else
            {
                _5227 = _5219;
            }
            if (_5227)
            {
                continue;
            }
            float breathe = 1.0f + (0.100000001490116119384765625f * sin((_222_u_params.z + (c.w * 97.0f)) * 7.30000019073486328125f));
            outc += ((float3(1.0f, 0.699999988079071044921875f, 0.3400000035762786865234375f) * ((0.2599999904632568359375f * exp((-r2_1) / 30.0f)) + (0.0900000035762786865234375f * exp((-r2_1) / 220.0f)))) * breathe);
            float2 param_75 = v_1;
            float param_76 = c.w;
            float4 f = candle_flame(param_75, param_76);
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
