static const float4 _1130[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float _1549[4] = { 7.0f, 15.0f, 27.0f, 42.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _188_u_rect : packoffset(c0);
    float4 _188_u_sundir : packoffset(c1);
    float4 _188_u_grade : packoffset(c2);
    float4 _188_u_params : packoffset(c3);
    int4 _188_u_iparams : packoffset(c4);
    float4 _188_u_hd : packoffset(c5);
    float4 _188_u_lpos[64] : packoffset(c6);
    float4 _188_u_lcol[64] : packoffset(c70);
    float4 _188_u_weather : packoffset(c134);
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
    bool _167 = q.x < 0;
    bool _175;
    if (!_167)
    {
        _175 = q.y < 0;
    }
    else
    {
        _175 = _167;
    }
    bool _194;
    if (!_175)
    {
        _194 = q.x >= _188_u_rect.z;
    }
    else
    {
        _194 = _175;
    }
    bool _204;
    if (!_194)
    {
        _204 = q.y >= _188_u_rect.w;
    }
    else
    {
        _204 = _194;
    }
    if (_204)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _232 = q.x < 0;
    bool _239;
    if (!_232)
    {
        _239 = q.y < 0;
    }
    else
    {
        _239 = _232;
    }
    bool _248;
    if (!_239)
    {
        _248 = q.x >= _188_u_rect.z;
    }
    else
    {
        _248 = _239;
    }
    bool _257;
    if (!_248)
    {
        _257 = q.y >= _188_u_rect.w;
    }
    else
    {
        _257 = _248;
    }
    if (_257)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _268 = r != 4294967295u;
    bool _275;
    if (_268)
    {
        _275 = (r >> uint(31)) != 0u;
    }
    else
    {
        _275 = _268;
    }
    bool _282;
    if (_275)
    {
        _282 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _282 = _275;
    }
    return _282;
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
    float a = 0.3499999940395355224609375f + (0.5f * sin(_188_u_params.z * 0.0130000002682209014892578125f));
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
    float _1023 = fog_hash(param, param_1);
    float a = _1023;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1031 = fog_hash(param_2, param_3);
    float b = _1031;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1039 = fog_hash(param_4, param_5);
    float c = _1039;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1047 = fog_hash(param_6, param_7);
    float d = _1047;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _188_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_188_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_188_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_188_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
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
    float2 pw = float2(q) + _188_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _188_u_rect.xy;
    bool _1987 = code_at(param_3) != code;
    bool _2000;
    if (!_1987)
    {
        int2 param_4 = b - _188_u_rect.xy;
        _2000 = code_at(param_4) != code;
    }
    else
    {
        _2000 = _1987;
    }
    if (_2000)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2020 = leaf_of(param_5) < 0.25f;
    bool _2028;
    if (!_2020)
    {
        float3 param_6 = cb;
        _2028 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2028 = _2020;
    }
    if (_2028)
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
    float2 param = (wp + float2(_188_u_params.z * 9.0f, _188_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1130[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_188_u_params.z * _1130[i].z);
        float a = _1130[i].w * ((i < 3) ? 1.0f : gust);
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
    bool _1228 = c != 4294967295u;
    bool _1235;
    if (_1228)
    {
        uint param = c;
        _1235 = cls_of(param) == 0u;
    }
    else
    {
        _1235 = _1228;
    }
    bool _1243;
    if (_1235)
    {
        _1243 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1243 = _1235;
    }
    bool _1251;
    if (_1243)
    {
        _1251 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1251 = _1243;
    }
    return _1251;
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
    bool _1259 = c == 4294967295u;
    bool _1267;
    if (!_1259)
    {
        uint param_1 = c;
        _1267 = cls_of(param_1) != 0u;
    }
    else
    {
        _1267 = _1259;
    }
    if (_1267)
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
    float3 param_2 = u_color.Load(int3(q + _188_u_rect.xy, 0)).xyz;
    return !water_look(param_2);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src)
{
    float2 pw = float2(q) + _188_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1375 = water_waves(param);
    float2 grad = _1375;
    float h = g_wave_h;
    float2 d = float2(grad.x, grad.y * 2.0f) * 120.0f;
    d = clamp(d, (-2.5f).xx, 2.5f.xx);
    int2 qs = q + int2(floor(d + 0.5f.xx));
    int2 param_1 = qs;
    uint cs = code_at(param_1);
    bool whole = ((code >> uint(21)) & 1u) != 0u;
    bool _1411 = cs == code;
    bool _1429;
    if (!_1411)
    {
        bool _1421;
        if (whole)
        {
            uint param_2 = cs;
            _1421 = water_code(param_2);
        }
        else
        {
            _1421 = whole;
        }
        bool _1428;
        if (_1421)
        {
            _1428 = ((cs >> uint(21)) & 1u) != 0u;
        }
        else
        {
            _1428 = _1421;
        }
        _1429 = _1428;
    }
    else
    {
        _1429 = _1411;
    }
    if (_1429)
    {
        float2 param_3 = float2(p) + d;
        float3 moved = water_fetch(param_3);
        bool _1446;
        if (!whole)
        {
            float3 param_4 = moved;
            _1446 = water_look(param_4);
        }
        else
        {
            _1446 = whole;
        }
        if (_1446)
        {
            src = moved;
        }
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_188_u_params.y * (1.0f - _188_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += ((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l));
    if ((_188_u_iparams.w & 128) == 0)
    {
        float dist = 60.0f;
        for (int r = 0; (r < 4) && (dist > 59.0f); r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _1549[r]) + 0.5f.xx));
                int2 param_5 = q + o;
                if (land_at(param_5))
                {
                    dist = _1549[r];
                    break;
                }
            }
        }
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_188_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            src += ((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day)));
            float2 param_6 = (wp + float2(0.0f, _188_u_params.z * 3.0f)) / 32.0f.xx;
            float param_7 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_6, param_7));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            src = lerp(src, float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day)), (foam * 0.180000007152557373046875f).xxx);
        }
    }
    if (_188_u_grade.w > 0.0f)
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
            float _1710 = water_hash(param_8, param_9);
            float r1 = _1710;
            if (r1 > (0.25f + (0.75f * _188_u_grade.w)))
            {
                continue;
            }
            float2 param_10 = cell + 17.0f.xx;
            float2 param_11 = per;
            float _1729 = water_hash(param_10, param_11);
            float r2 = _1729;
            float2 param_12 = cell + 41.0f.xx;
            float2 param_13 = per;
            float _1738 = water_hash(param_12, param_13);
            float r3 = _1738;
            float t = frac((_188_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_188_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

int2 project(float3 w)
{
    return int2(floor(float2(w.x, (w.y * 0.5f) - w.z) + 0.5f.xx));
}

float leaf_at(int2 q)
{
    int2 p = q + _188_u_rect.xy;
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
    float _347;
    if (w == 0u)
    {
        _347 = 1.0f;
    }
    else
    {
        float _353;
        if (w == 1u)
        {
            _353 = 0.800000011920928955078125f;
        }
        else
        {
            _353 = (w == 2u) ? 0.5f : 0.25f;
        }
        _347 = _353;
    }
    return _347;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _446 = g_rcls != 3u;
    bool _453;
    if (_446)
    {
        _453 = from.z < 102.0f;
    }
    else
    {
        _453 = _446;
    }
    bool _459;
    if (_453)
    {
        _459 = dv.z > 0.0f;
    }
    else
    {
        _459 = _453;
    }
    if (_459)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _497 = rc != 4294967295u;
            bool _512;
            if (_497)
            {
                uint param_2 = rc;
                bool _504 = cls_of(param_2) == 4u;
                bool _511;
                if (!_504)
                {
                    int2 param_3 = rp;
                    _511 = roofed_at(param_3);
                }
                else
                {
                    _511 = _504;
                }
                _512 = _511;
            }
            else
            {
                _512 = _497;
            }
            if (_512)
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
        bool _562 = cls == 4u;
        bool _569;
        if (!_562)
        {
            int2 param_7 = sp;
            _569 = roofed_at(param_7);
        }
        else
        {
            _569 = _562;
        }
        bool _576;
        if (_569)
        {
            _576 = s.z < 106.0f;
        }
        else
        {
            _576 = _569;
        }
        if (_576 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _595 = rc_1 != 4294967295u;
            bool _609;
            if (_595)
            {
                uint param_10 = rc_1;
                bool _601 = cls_of(param_10) == 4u;
                bool _608;
                if (!_601)
                {
                    int2 param_11 = rp_1;
                    _608 = roofed_at(param_11);
                }
                else
                {
                    _608 = _601;
                }
                _609 = _608;
            }
            else
            {
                _609 = _595;
            }
            if (_609)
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
        bool _634 = (g_rcls == 3u) && (cls == 3u);
        bool _645;
        if (_634)
        {
            _645 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _645 = _634;
        }
        if (_645)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _664;
        if (raised)
        {
            _664 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _664 = raised;
        }
        if (_664)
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
            bool _707 = prev_wall != 4294967295u;
            bool _717;
            if (_707)
            {
                _717 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _717 = _707;
            }
            bool same = _717;
            bool _726;
            if (same)
            {
                _726 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _726 = same;
            }
            bool _735;
            if (_726)
            {
                _735 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _735 = _726;
            }
            if (_735)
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
        bool _2210 = c == 4294967295u;
        bool _2218;
        if (!_2210)
        {
            uint param_2 = c;
            _2218 = cls_of(param_2) != 2u;
        }
        else
        {
            _2218 = _2210;
        }
        if (_2218)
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
        float period = 1.39999997615814208984375f + (h1 * 1.2000000476837158203125f);
        float t = frac((_188_u_params.z / period) + h2);
        float2 pos = flame + float2((((h1 - 0.5f) * 12.0f) + ((wind_dir().x * t) * 28.0f)) + (sin((t * 9.0f) + (h2 * 20.0f)) * 3.0f), (-6.0f) - (t * (55.0f + (h2 * 40.0f))));
        float2 d = qf - pos;
        float fade = ((1.0f - t) * (1.0f - t)) * step(0.3499999940395355224609375f, h2 + (0.300000011920928955078125f * sin((_188_u_params.z * 0.89999997615814208984375f) + (h1 * 30.0f))));
        c += ((float3(1.0f, 0.550000011920928955078125f, 0.1500000059604644775390625f) * exp((-dot(d, d)) / 1.2999999523162841796875f)) * fade);
    }
    return c;
}

float fire_smoke(float2 qf, float2 flame)
{
    float2 v = qf - flame;
    float up = -v.y;
    if ((up < 8.0f) || (up > 140.0f))
    {
        return 0.0f;
    }
    float cx = ((wind_dir().x * up) * 0.4000000059604644775390625f) + (sin((up * 0.0500000007450580596923828125f) - (_188_u_params.z * 1.2999999523162841796875f)) * 4.0f);
    float width = 5.0f + (up * 0.20000000298023223876953125f);
    float body = exp(((-(v.x - cx)) * (v.x - cx)) / (width * width));
    float along = smoothstep(8.0f, 30.0f, up) * (1.0f - smoothstep(70.0f, 140.0f, up));
    float2 pw = qf + _188_u_weather.yz;
    float2 param = (pw + float2(0.0f, _188_u_params.z * 28.0f)) / 16.0f.xx;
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
    bool _819 = cls == 3u;
    bool _826;
    if (_819)
    {
        _826 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _826 = _819;
    }
    float _827;
    if (_826)
    {
        _827 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _827 = 1.0f;
    }
    float k = _827;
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

float3 wind_dust(float2 wp, float gust)
{
    float2 drift = (wind_dir() * _188_u_params.z) * 38.0f;
    float2 m = wp - drift;
    float2 cellsz = 64.0f.xx;
    float2 cell = floor(m / cellsz);
    float2 param = cell;
    float2 param_1 = float2(64.0f, 128.0f);
    float _2064 = water_hash(param, param_1);
    float r1 = _2064;
    if (r1 > (0.2199999988079071044921875f * gust))
    {
        return 0.0f.xxx;
    }
    float2 param_2 = cell + 7.0f.xx;
    float2 param_3 = float2(64.0f, 128.0f);
    float _2079 = water_hash(param_2, param_3);
    float r2 = _2079;
    float2 param_4 = cell + 13.0f.xx;
    float2 param_5 = float2(64.0f, 128.0f);
    float _2086 = water_hash(param_4, param_5);
    float r3 = _2086;
    float2 c0 = (cell + float2(r2, r3)) * cellsz;
    c0 += (float2(sin((_188_u_params.z * 1.2999999523162841796875f) + (r2 * 20.0f)), cos((_188_u_params.z * 1.10000002384185791015625f) + (r3 * 20.0f)) * 2.0f) * 6.0f);
    float life = (sin((_188_u_params.z * 0.699999988079071044921875f) + (r1 * 40.0f)) * 0.5f) + 0.5f;
    float2 d = (m - c0) * float2(1.0f, 0.5f);
    return (float3(0.75f, 0.699999988079071044921875f, 0.60000002384185791015625f) * exp((-dot(d, d)) / 1.39999997615814208984375f)) * life;
}

void frag_main()
{
    g_contact = false;
    g_ripple_grad = 0.0f.xx;
    g_water_grad = 0.0f.xx;
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _188_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _2482 = code == 4294967295u;
    bool _2490;
    if (!_2482)
    {
        _2490 = (_188_u_iparams.w & 8) != 0;
    }
    else
    {
        _2490 = _2482;
    }
    if (_2490)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _2505 = (_188_u_iparams.w & 32) != 0;
    bool _2511;
    if (_2505)
    {
        int2 param_1 = q;
        _2511 = roofed_at(param_1);
    }
    else
    {
        _2511 = _2505;
    }
    if (_2511)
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
    float _2543;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _2543 = leaf_of(param_4);
    }
    else
    {
        _2543 = 0.0f;
    }
    float leaf = _2543;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _188_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_188_u_iparams.w & 256) == 0) && (!indoor))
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
        else
        {
            bool _2608 = cls == 0u;
            bool _2615;
            if (_2608)
            {
                _2615 = ((code >> uint(21)) & 3u) == 0u;
            }
            else
            {
                _2615 = _2608;
            }
            if (_2615)
            {
                float3 param_13 = src;
                float grass = leaf_of(param_13);
                if (grass > 0.0f)
                {
                    float2 param_14 = wind_wp / 64.0f.xx;
                    float param_15 = 64.0f;
                    float wave = sin(((dot(wind_wp, wind_dir()) * 0.0900000035762786865234375f) - (_188_u_params.z * 3.2000000476837158203125f)) + (2.0f * fog_noise(param_14, param_15)));
                    float gusting = smoothstep(0.449999988079071044921875f, 0.85000002384185791015625f, gust);
                    src *= (1.0f + (((grass * 0.070000000298023223876953125f) * gusting) * wave));
                }
            }
        }
    }
    int2 param_16 = p + int2(2, 0);
    int2 param_17 = p - int2(2, 0);
    int2 param_18 = p + int2(2, 1);
    int2 param_19 = p - int2(2, 1);
    int2 param_20 = p + int2(2, -1);
    int2 param_21 = p - int2(2, -1);
    float gx = (0.5f * (luma(param_16) - luma(param_17))) + (0.25f * (((luma(param_18) - luma(param_19)) + luma(param_20)) - luma(param_21)));
    int2 param_22 = p + int2(0, 2);
    int2 param_23 = p - int2(0, 2);
    int2 param_24 = p + int2(1, 2);
    int2 param_25 = p - int2(1, 2);
    int2 param_26 = p + int2(-1, 2);
    int2 param_27 = p - int2(-1, 2);
    float gy = (0.5f * (luma(param_22) - luma(param_23))) + (0.25f * (((luma(param_24) - luma(param_25)) + luma(param_26)) - luma(param_27)));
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
                    int2 param_28 = q - int2(i, 0);
                    if (code_at(param_28) != code)
                    {
                        break;
                    }
                    dl = i;
                }
                for (int i_1 = 1; i_1 <= 20; i_1++)
                {
                    int2 param_29 = q + int2(i_1, 0);
                    if (code_at(param_29) != code)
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
        bool _2939 = (wb & 1u) != 0u;
        bool _2960;
        if (!_2939)
        {
            bool _2947 = ((wb & 2u) != 0u) && calm;
            bool _2956;
            if (_2947)
            {
                _2956 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _2956 = _2947;
            }
            _2960 = _2956 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _2960 = _2939;
        }
        water = _2960;
    }
    bool _2969;
    if (water)
    {
        _2969 = (_188_u_iparams.w & 64) == 0;
    }
    else
    {
        _2969 = water;
    }
    if (_2969)
    {
        int2 param_30 = p;
        int2 param_31 = q;
        uint param_32 = code;
        float3 param_33 = src;
        float3 _2980 = water_surface(param_30, param_31, param_32, param_33);
        src = _2980;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    bool _2992 = (cls == 0u) && (!indoor);
    bool _2998;
    if (_2992)
    {
        _2998 = _188_u_grade.w > 0.0f;
    }
    else
    {
        _2998 = _2992;
    }
    bool wet_floor = (_2998 && (!water)) && (!natural);
    bool _3013 = ((_188_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _3024;
    if (_3013)
    {
        _3024 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _3024 = _3013;
    }
    if (_3024)
    {
        float k = _188_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_188_u_iparams.y == 2)
    {
        float3 _3056;
        if (cls == 0u)
        {
            _3056 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _3063;
            if (cls == 1u)
            {
                _3063 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _3070;
                if (cls == 2u)
                {
                    _3070 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _3080 = (cls == 3u).xxx;
                    _3070 = float3(_3080.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _3080.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _3080.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _3063 = _3070;
            }
            _3056 = _3063;
        }
        float3 tint = _3056;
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
    for (int i_2 = 0; i_2 < (_188_u_iparams.z & 255); i_2++)
    {
        float4 lp = _188_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _3151 = cls == 3u;
        bool _3157;
        if (_3151)
        {
            _3157 = d.y < (-6.0f);
        }
        else
        {
            _3157 = _3151;
        }
        if (_3157)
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
        float fl = frac(_188_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_188_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_188_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_188_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _3247 = (_188_u_iparams.w & 1) == 0;
        bool _3255;
        if (_3247)
        {
            _3255 = i_2 < (_188_u_iparams.z >> 8);
        }
        else
        {
            _3255 = _3247;
        }
        bool _3262;
        if (_3255)
        {
            _3262 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _3262 = _3255;
        }
        if (_3262)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_34 = w;
            float3 param_35 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_36 = code;
            int param_37 = 16;
            float param_38 = jn;
            float3 param_39 = w;
            float3 param_40 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_41 = code;
            int param_42 = 16;
            float param_43 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_34, param_35, param_36, param_37, param_38) + trace(param_39, param_40, param_41, param_42, param_43));
            bool _3320 = cls == 0u;
            bool _3328;
            if (_3320)
            {
                _3328 = (_188_u_iparams.w & 512) == 0;
            }
            else
            {
                _3328 = _3320;
            }
            if (_3328)
            {
                float3 param_44 = w;
                float3 param_45 = lw;
                float param_46 = jn;
                sh = min(sh, 1.0f - (0.85000002384185791015625f * critter_shadow(param_44, param_45, param_46)));
            }
        }
        acc += ((((_188_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _3375 = (((!water) && (cls == 0u)) && (!indoor)) && (!natural);
        bool _3383;
        if (_3375)
        {
            _3383 = (_188_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _3383 = _3375;
        }
        if (_3383)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_188_u_lcol[i_2].xyz * streak) * sh) * 0.1599999964237213134765625f) * _188_u_params.w);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_188_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + (pool * 0.119999997317790985107421875f))) * catchlight) * sh) * _188_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _188_u_params.w)));
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _188_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_47 = float2((wp.x / 32.0f) + (_188_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_188_u_params.z * 1.10000002384185791015625f));
        float param_48 = 128.0f;
        float fine = fog_noise(param_47, param_48);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_188_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_188_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _188_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _188_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_188_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_188_u_params.w, _188_u_grade.w))));
        }
    }
    float smoke = 0.0f;
    for (int i_4 = 0; i_4 < (_188_u_iparams.z & 255); i_4++)
    {
        if (_188_u_lcol[i_4].w < 1.0f)
        {
            continue;
        }
        float4 lp_2 = _188_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_188_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _188_u_params.w)));
        bool _3717 = frac(_188_u_lcol[i_4].w) > 0.0500000007450580596923828125f;
        bool _3728;
        if (_3717)
        {
            _3728 = _188_u_lcol[i_4].x > (_188_u_lcol[i_4].z + 0.1500000059604644775390625f);
        }
        else
        {
            _3728 = _3717;
        }
        bool fire = _3728;
        bool _3737;
        if (fire)
        {
            _3737 = (_188_u_iparams.w & 1024) == 0;
        }
        else
        {
            _3737 = fire;
        }
        if (_3737 && (r2 < 25600.0f))
        {
            float2 param_49 = float2(q);
            float2 param_50 = flame;
            float2 param_51 = floor(flame + _188_u_weather.yz) * 0.00999999977648258209228515625f;
            glow += (fire_embers(param_49, param_50, param_51) * (0.5f + (0.5f * _188_u_params.w)));
            if (((!indoor) || (cls == 3u)) || (cls == 4u))
            {
                float2 param_52 = float2(q);
                float2 param_53 = flame;
                smoke = max(smoke, fire_smoke(param_52, param_53));
            }
        }
        bool _3785 = _188_u_weather.x > 0.0f;
        bool _3796;
        if (_3785)
        {
            _3796 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _3796 = _3785;
        }
        bool _3809;
        if (_3796)
        {
            bool _3800 = cls != 0u;
            bool _3807;
            if (_3800)
            {
                _3807 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _3807 = _3800;
            }
            _3809 = !_3807;
        }
        else
        {
            _3809 = _3796;
        }
        if (_3809)
        {
            glow += ((((_188_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _188_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _188_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_188_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _3868 = ((_188_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _3875;
    if (_3868)
    {
        _3875 = (_188_u_iparams.w & 2) == 0;
    }
    else
    {
        _3875 = _3868;
    }
    if (_3875)
    {
        float3 sd = normalize(_188_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_54 = w;
            float3 param_55 = w + (dir * _188_u_sundir.w);
            uint param_56 = code;
            int param_57 = 18;
            float param_58 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_54, param_55, param_56, param_57, param_58);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _3957;
        if (cls == 0u)
        {
            _3957 = 1.0f;
        }
        else
        {
            _3957 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _3957;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _188_u_params.y);
    }
    bool _4005 = cls == 4u;
    bool _4013;
    if (!_4005)
    {
        _4013 = (_188_u_iparams.w & 4) != 0;
    }
    else
    {
        _4013 = _4005;
    }
    float _4014;
    if (_4013)
    {
        _4014 = 0.0f;
    }
    else
    {
        float3 param_59 = w;
        uint param_60 = code;
        float param_61 = jn;
        _4014 = ambient_occlusion(param_59, param_60, param_61);
    }
    float ao = _4014;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_188_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_62 = w;
            uint param_63 = code;
            float param_64 = jn;
            float _4052 = contact_occlusion(param_62, param_63, param_64);
            float co = _4052;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _4063 = cls == 1u;
            bool _4076;
            if (!_4063)
            {
                bool _4068 = cls == 3u;
                bool _4075;
                if (_4068)
                {
                    _4075 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _4075 = _4068;
                }
                _4076 = _4075;
            }
            else
            {
                _4076 = _4063;
            }
            if (_4076)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _188_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += ((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _188_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _188_u_params.w))) * (1.0f - ao));
    }
    bool _4134 = cls != 0u;
    bool _4141;
    if (_4134)
    {
        _4141 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _4141 = _4134;
    }
    bool revealed = _4141;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_188_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _188_u_weather.yz;
        float2 drift = float2(_188_u_params.z * 7.0f, _188_u_params.z * 2.5f);
        float2 param_65 = (pw_1 + drift) / 128.0f.xx;
        float param_66 = 32.0f;
        float2 param_67 = (pw_1 + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_68 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_65, param_66)) + (0.4000000059604644775390625f * fog_noise(param_67, param_68));
        float bank = 0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_188_u_weather.x * (0.119999997317790985107421875f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.180000007152557373046875f, _188_u_params.w)) * _188_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
    }
    if (smoke > 0.0f)
    {
        float3 smokec = (float3(0.4199999868869781494140625f, 0.4000000059604644775390625f, 0.37999999523162841796875f) * lerp(1.0f, 0.25f, _188_u_params.w)) * _188_u_grade.xyz;
        outc = lerp(outc, smokec, (smoke * 0.2800000011920928955078125f).xxx);
    }
    outc += glow;
    bool _4278 = ((_188_u_iparams.w & 256) == 0) && (!indoor);
    bool _4284;
    if (_4278)
    {
        _4284 = _188_u_grade.w <= 0.0f;
    }
    else
    {
        _4284 = _4278;
    }
    bool _4287 = _4284 && (cls != 4u);
    bool _4293;
    if (_4287)
    {
        _4293 = _188_u_weather.w > 0.0f;
    }
    else
    {
        _4293 = _4287;
    }
    if (_4293)
    {
        float2 param_69 = wind_wp;
        float param_70 = min(gust * _188_u_weather.w, 3.0f);
        outc += (((wind_dust(param_69, param_70) * 0.2199999988079071044921875f) * (1.0f - (0.800000011920928955078125f * _188_u_params.w))) * (1.0f - _188_u_weather.x));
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
