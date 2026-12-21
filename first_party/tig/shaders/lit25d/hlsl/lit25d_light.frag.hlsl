static const float4 _1114[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float _1533[4] = { 7.0f, 15.0f, 27.0f, 42.0f };

cbuffer LitUniforms : register(b0, space3)
{
    int4 _172_u_rect : packoffset(c0);
    float4 _172_u_sundir : packoffset(c1);
    float4 _172_u_grade : packoffset(c2);
    float4 _172_u_params : packoffset(c3);
    int4 _172_u_iparams : packoffset(c4);
    float4 _172_u_hd : packoffset(c5);
    float4 _172_u_lpos[64] : packoffset(c6);
    float4 _172_u_lcol[64] : packoffset(c70);
    float4 _172_u_weather : packoffset(c134);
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
    bool _151 = q.x < 0;
    bool _159;
    if (!_151)
    {
        _159 = q.y < 0;
    }
    else
    {
        _159 = _151;
    }
    bool _178;
    if (!_159)
    {
        _178 = q.x >= _172_u_rect.z;
    }
    else
    {
        _178 = _159;
    }
    bool _188;
    if (!_178)
    {
        _188 = q.y >= _172_u_rect.w;
    }
    else
    {
        _188 = _178;
    }
    if (_188)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _216 = q.x < 0;
    bool _223;
    if (!_216)
    {
        _223 = q.y < 0;
    }
    else
    {
        _223 = _216;
    }
    bool _232;
    if (!_223)
    {
        _232 = q.x >= _172_u_rect.z;
    }
    else
    {
        _232 = _223;
    }
    bool _241;
    if (!_232)
    {
        _241 = q.y >= _172_u_rect.w;
    }
    else
    {
        _241 = _232;
    }
    if (_241)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _252 = r != 4294967295u;
    bool _259;
    if (_252)
    {
        _259 = (r >> uint(31)) != 0u;
    }
    else
    {
        _259 = _252;
    }
    bool _266;
    if (_259)
    {
        _266 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _266 = _259;
    }
    return _266;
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
    float a = 0.3499999940395355224609375f + (0.5f * sin(_172_u_params.z * 0.0130000002682209014892578125f));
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
    float _1007 = fog_hash(param, param_1);
    float a = _1007;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _1015 = fog_hash(param_2, param_3);
    float b = _1015;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _1023 = fog_hash(param_4, param_5);
    float c = _1023;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _1031 = fog_hash(param_6, param_7);
    float d = _1031;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

float wind_gust(float2 wp)
{
    float2 drift = (wind_dir() * _172_u_params.z) * 55.0f;
    float2 param = (wp - drift) / 256.0f.xx;
    float param_1 = 16.0f;
    return fog_noise(param, param_1);
}

float wind_sway(float2 wp, float tall)
{
    float2 param = wp;
    float g = wind_gust(param);
    float body = sin(((_172_u_params.z * 1.60000002384185791015625f) + (wp.x * 0.0040000001899898052215576171875f)) + (wp.y * 0.00200000009499490261077880859375f));
    float flutter = sin(((_172_u_params.z * 7.30000019073486328125f) + (wp.x * 0.0900000035762786865234375f)) + (wp.y * 0.0500000007450580596923828125f)) * sin((_172_u_params.z * 4.099999904632568359375f) + (wp.y * 0.070000000298023223876953125f));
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
    float2 pw = float2(q) + _172_u_weather.yz;
    float2 param_1 = float2(pw.x, pw.y * 2.0f);
    float param_2 = tall;
    float dx = clamp(wind_sway(param_1, param_2), -3.0f, 3.0f);
    int ix = int(floor(dx));
    float f = dx - float(ix);
    int2 a = p + int2(ix, 0);
    int2 b = a + int2(1, 0);
    int2 param_3 = a - _172_u_rect.xy;
    bool _1971 = code_at(param_3) != code;
    bool _1984;
    if (!_1971)
    {
        int2 param_4 = b - _172_u_rect.xy;
        _1984 = code_at(param_4) != code;
    }
    else
    {
        _1984 = _1971;
    }
    if (_1984)
    {
        return src;
    }
    float3 ca = u_color.Load(int3(a, 0)).xyz;
    float3 cb = u_color.Load(int3(b, 0)).xyz;
    float3 param_5 = ca;
    bool _2004 = leaf_of(param_5) < 0.25f;
    bool _2012;
    if (!_2004)
    {
        float3 param_6 = cb;
        _2012 = leaf_of(param_6) < 0.25f;
    }
    else
    {
        _2012 = _2004;
    }
    if (_2012)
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
    float2 param = (wp + float2(_172_u_params.z * 9.0f, _172_u_params.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * fog_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _1114[i].xy * 0.001533980830572545528411865234375f;
        float ph = dot(k, wp) - (_172_u_params.z * _1114[i].z);
        float a = _1114[i].w * ((i < 3) ? 1.0f : gust);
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
    bool _1212 = c != 4294967295u;
    bool _1219;
    if (_1212)
    {
        uint param = c;
        _1219 = cls_of(param) == 0u;
    }
    else
    {
        _1219 = _1212;
    }
    bool _1227;
    if (_1219)
    {
        _1227 = ((c >> uint(20)) & 1u) == 0u;
    }
    else
    {
        _1227 = _1219;
    }
    bool _1235;
    if (_1227)
    {
        _1235 = ((c >> uint(21)) & 3u) != 0u;
    }
    else
    {
        _1235 = _1227;
    }
    return _1235;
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
    bool _1243 = c == 4294967295u;
    bool _1251;
    if (!_1243)
    {
        uint param_1 = c;
        _1251 = cls_of(param_1) != 0u;
    }
    else
    {
        _1251 = _1243;
    }
    if (_1251)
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
    float3 param_2 = u_color.Load(int3(q + _172_u_rect.xy, 0)).xyz;
    return !water_look(param_2);
}

float water_hash(inout float2 c, float2 period)
{
    c = mod(c, period);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float3 water_surface(int2 p, int2 q, uint code, inout float3 src)
{
    float2 pw = float2(q) + _172_u_weather.yz;
    float2 wp = float2(pw.x, pw.y * 2.0f);
    float2 param = wp;
    float2 _1359 = water_waves(param);
    float2 grad = _1359;
    float h = g_wave_h;
    float2 d = float2(grad.x, grad.y * 2.0f) * 120.0f;
    d = clamp(d, (-2.5f).xx, 2.5f.xx);
    int2 qs = q + int2(floor(d + 0.5f.xx));
    int2 param_1 = qs;
    uint cs = code_at(param_1);
    bool whole = ((code >> uint(21)) & 1u) != 0u;
    bool _1395 = cs == code;
    bool _1413;
    if (!_1395)
    {
        bool _1405;
        if (whole)
        {
            uint param_2 = cs;
            _1405 = water_code(param_2);
        }
        else
        {
            _1405 = whole;
        }
        bool _1412;
        if (_1405)
        {
            _1412 = ((cs >> uint(21)) & 1u) != 0u;
        }
        else
        {
            _1412 = _1405;
        }
        _1413 = _1412;
    }
    else
    {
        _1413 = _1395;
    }
    if (_1413)
    {
        float2 param_3 = float2(p) + d;
        float3 moved = water_fetch(param_3);
        bool _1430;
        if (!whole)
        {
            float3 param_4 = moved;
            _1430 = water_look(param_4);
        }
        else
        {
            _1430 = whole;
        }
        if (_1430)
        {
            src = moved;
        }
    }
    float l = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
    float2 lit = g_ripple_grad + ((grad - g_ripple_grad) * 0.25f);
    float slope = dot(lit, float2(-0.550000011920928955078125f, -0.829999983310699462890625f)) * 140.0f;
    float day = max(_172_u_params.y * (1.0f - _172_u_params.w), 0.25f);
    src *= (1.0f + (0.0199999995529651641845703125f * h));
    src += ((((float3(0.550000011920928955078125f, 0.62000000476837158203125f, 0.680000007152557373046875f) * clamp(slope, -0.5f, 0.800000011920928955078125f)) * 0.0500000007450580596923828125f) * day) * (0.60000002384185791015625f + l));
    if ((_172_u_iparams.w & 128) == 0)
    {
        float dist = 60.0f;
        for (int r = 0; (r < 4) && (dist > 59.0f); r++)
        {
            for (int k = 0; k < 8; k++)
            {
                float a = (float(k) * 0.785398185253143310546875f) + (float(r) * 0.38999998569488525390625f);
                int2 o = int2(floor((float2(cos(a), sin(a) * 0.5f) * _1533[r]) + 0.5f.xx));
                int2 param_5 = q + o;
                if (land_at(param_5))
                {
                    dist = _1533[r];
                    break;
                }
            }
        }
        if (dist < 59.0f)
        {
            float near = 1.0f - smoothstep(10.0f, 50.0f, dist);
            float jit = 3.0f * sin((wp.x * 0.02099999971687793731689453125f) + (wp.y * 0.0130000002682209014892578125f));
            float c = sin((((dist + jit) * 0.2855993211269378662109375f) + (_172_u_params.z * 1.7000000476837158203125f)) + (h * 0.60000002384185791015625f));
            float crest = smoothstep(0.550000011920928955078125f, 1.0f, c) * near;
            src += ((float3(0.0500000007450580596923828125f, 0.0599999986588954925537109375f, 0.0599999986588954925537109375f) * crest) * (0.4000000059604644775390625f + (0.60000002384185791015625f * day)));
            float2 param_6 = (wp + float2(0.0f, _172_u_params.z * 3.0f)) / 32.0f.xx;
            float param_7 = 128.0f;
            float bit = smoothstep(0.550000011920928955078125f, 0.800000011920928955078125f, fog_noise(param_6, param_7));
            float foam = (smoothstep(0.800000011920928955078125f, 1.0f, c) * (1.0f - smoothstep(4.0f, 18.0f, dist))) * bit;
            src = lerp(src, float3(0.7799999713897705078125f, 0.819999992847442626953125f, 0.839999973773956298828125f) * (0.3499999940395355224609375f + (0.64999997615814208984375f * day)), (foam * 0.180000007152557373046875f).xxx);
        }
    }
    if (_172_u_grade.w > 0.0f)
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
            float _1694 = water_hash(param_8, param_9);
            float r1 = _1694;
            if (r1 > (0.25f + (0.75f * _172_u_grade.w)))
            {
                continue;
            }
            float2 param_10 = cell + 17.0f.xx;
            float2 param_11 = per;
            float _1713 = water_hash(param_10, param_11);
            float r2 = _1713;
            float2 param_12 = cell + 41.0f.xx;
            float2 param_13 = per;
            float _1722 = water_hash(param_12, param_13);
            float r3 = _1722;
            float t = frac((_172_u_params.z * 0.89999997615814208984375f) + (r1 * 7.0f));
            float2 c0 = (cell + float2(r2, r3)) * cellsz;
            float2 dd = wp - c0;
            float rad = 1.5f + (t * 12.0f);
            float e = length(dd) - rad;
            ring += (((exp(((-e) * e) / 5.0f) - (0.300000011920928955078125f * exp(((-(e + 3.0f)) * (e + 3.0f)) / 5.0f))) * (1.0f - t)) * (1.0f - t));
        }
        src += (((float3(0.20000000298023223876953125f, 0.2199999988079071044921875f, 0.23999999463558197021484375f) * clamp(ring, -0.5f, 1.0f)) * (0.5f + (0.5f * day))) * min(_172_u_grade.w * 3.0f, 1.0f));
    }
    return src;
}

int2 project(float3 w)
{
    return int2(floor(float2(w.x, (w.y * 0.5f) - w.z) + 0.5f.xx));
}

float leaf_at(int2 q)
{
    int2 p = q + _172_u_rect.xy;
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
    float _331;
    if (w == 0u)
    {
        _331 = 1.0f;
    }
    else
    {
        float _337;
        if (w == 1u)
        {
            _337 = 0.800000011920928955078125f;
        }
        else
        {
            _337 = (w == 2u) ? 0.5f : 0.25f;
        }
        _331 = _337;
    }
    return _331;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _430 = g_rcls != 3u;
    bool _437;
    if (_430)
    {
        _437 = from.z < 102.0f;
    }
    else
    {
        _437 = _430;
    }
    bool _443;
    if (_437)
    {
        _443 = dv.z > 0.0f;
    }
    else
    {
        _443 = _437;
    }
    if (_443)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _481 = rc != 4294967295u;
            bool _496;
            if (_481)
            {
                uint param_2 = rc;
                bool _488 = cls_of(param_2) == 4u;
                bool _495;
                if (!_488)
                {
                    int2 param_3 = rp;
                    _495 = roofed_at(param_3);
                }
                else
                {
                    _495 = _488;
                }
                _496 = _495;
            }
            else
            {
                _496 = _481;
            }
            if (_496)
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
        bool _546 = cls == 4u;
        bool _553;
        if (!_546)
        {
            int2 param_7 = sp;
            _553 = roofed_at(param_7);
        }
        else
        {
            _553 = _546;
        }
        bool _560;
        if (_553)
        {
            _560 = s.z < 106.0f;
        }
        else
        {
            _560 = _553;
        }
        if (_560 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _579 = rc_1 != 4294967295u;
            bool _593;
            if (_579)
            {
                uint param_10 = rc_1;
                bool _585 = cls_of(param_10) == 4u;
                bool _592;
                if (!_585)
                {
                    int2 param_11 = rp_1;
                    _592 = roofed_at(param_11);
                }
                else
                {
                    _592 = _585;
                }
                _593 = _592;
            }
            else
            {
                _593 = _579;
            }
            if (_593)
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
        bool _618 = (g_rcls == 3u) && (cls == 3u);
        bool _629;
        if (_618)
        {
            _629 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _629 = _618;
        }
        if (_629)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _648;
        if (raised)
        {
            _648 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _648 = raised;
        }
        if (_648)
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
            bool _691 = prev_wall != 4294967295u;
            bool _701;
            if (_691)
            {
                _701 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _701 = _691;
            }
            bool same = _701;
            bool _710;
            if (same)
            {
                _710 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _710 = same;
            }
            bool _719;
            if (_710)
            {
                _719 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _719 = _710;
            }
            if (_719)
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
    bool _803 = cls == 3u;
    bool _810;
    if (_803)
    {
        _810 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _810 = _803;
    }
    float _811;
    if (_810)
    {
        _811 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _811 = 1.0f;
    }
    float k = _811;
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
    float2 drift = (wind_dir() * _172_u_params.z) * 38.0f;
    float2 m = wp - drift;
    float2 cellsz = 64.0f.xx;
    float2 cell = floor(m / cellsz);
    float2 param = cell;
    float2 param_1 = float2(64.0f, 128.0f);
    float _2048 = water_hash(param, param_1);
    float r1 = _2048;
    if (r1 > (0.2199999988079071044921875f * gust))
    {
        return 0.0f.xxx;
    }
    float2 param_2 = cell + 7.0f.xx;
    float2 param_3 = float2(64.0f, 128.0f);
    float _2063 = water_hash(param_2, param_3);
    float r2 = _2063;
    float2 param_4 = cell + 13.0f.xx;
    float2 param_5 = float2(64.0f, 128.0f);
    float _2070 = water_hash(param_4, param_5);
    float r3 = _2070;
    float2 c0 = (cell + float2(r2, r3)) * cellsz;
    c0 += (float2(sin((_172_u_params.z * 1.2999999523162841796875f) + (r2 * 20.0f)), cos((_172_u_params.z * 1.10000002384185791015625f) + (r3 * 20.0f)) * 2.0f) * 6.0f);
    float life = (sin((_172_u_params.z * 0.699999988079071044921875f) + (r1 * 40.0f)) * 0.5f) + 0.5f;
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
    int2 q = p - _172_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _2166 = code == 4294967295u;
    bool _2174;
    if (!_2166)
    {
        _2174 = (_172_u_iparams.w & 8) != 0;
    }
    else
    {
        _2174 = _2166;
    }
    if (_2174)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _2189 = (_172_u_iparams.w & 32) != 0;
    bool _2195;
    if (_2189)
    {
        int2 param_1 = q;
        _2195 = roofed_at(param_1);
    }
    else
    {
        _2195 = _2189;
    }
    if (_2195)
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
    float _2227;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _2227 = leaf_of(param_4);
    }
    else
    {
        _2227 = 0.0f;
    }
    float leaf = _2227;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    float2 wind_wp = float2(q) + _172_u_weather.yz;
    wind_wp.y *= 2.0f;
    float2 param_7 = wind_wp;
    float gust = wind_gust(param_7);
    if (((_172_u_iparams.w & 256) == 0) && (!indoor))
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
            bool _2292 = cls == 0u;
            bool _2299;
            if (_2292)
            {
                _2299 = ((code >> uint(21)) & 3u) == 0u;
            }
            else
            {
                _2299 = _2292;
            }
            if (_2299)
            {
                float3 param_13 = src;
                float grass = leaf_of(param_13);
                if (grass > 0.0f)
                {
                    float2 param_14 = wind_wp / 64.0f.xx;
                    float param_15 = 64.0f;
                    float wave = sin(((dot(wind_wp, wind_dir()) * 0.0900000035762786865234375f) - (_172_u_params.z * 3.2000000476837158203125f)) + (2.0f * fog_noise(param_14, param_15)));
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
        bool _2624 = (wb & 1u) != 0u;
        bool _2645;
        if (!_2624)
        {
            bool _2632 = ((wb & 2u) != 0u) && calm;
            bool _2641;
            if (_2632)
            {
                _2641 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _2641 = _2632;
            }
            _2645 = _2641 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _2645 = _2624;
        }
        water = _2645;
    }
    bool _2654;
    if (water)
    {
        _2654 = (_172_u_iparams.w & 64) == 0;
    }
    else
    {
        _2654 = water;
    }
    if (_2654)
    {
        int2 param_30 = p;
        int2 param_31 = q;
        uint param_32 = code;
        float3 param_33 = src;
        float3 _2665 = water_surface(param_30, param_31, param_32, param_33);
        src = _2665;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    bool _2677 = (cls == 0u) && (!indoor);
    bool _2683;
    if (_2677)
    {
        _2683 = _172_u_grade.w > 0.0f;
    }
    else
    {
        _2683 = _2677;
    }
    bool wet_floor = (_2683 && (!water)) && (!natural);
    bool _2698 = ((_172_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _2709;
    if (_2698)
    {
        _2709 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _2709 = _2698;
    }
    if (_2709)
    {
        float k = _172_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_172_u_iparams.y == 2)
    {
        float3 _2741;
        if (cls == 0u)
        {
            _2741 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _2749;
            if (cls == 1u)
            {
                _2749 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _2756;
                if (cls == 2u)
                {
                    _2756 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _2766 = (cls == 3u).xxx;
                    _2756 = float3(_2766.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _2766.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _2766.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _2749 = _2756;
            }
            _2741 = _2749;
        }
        float3 tint = _2741;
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
    for (int i_2 = 0; i_2 < (_172_u_iparams.z & 255); i_2++)
    {
        float4 lp = _172_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _2837 = cls == 3u;
        bool _2844;
        if (_2837)
        {
            _2844 = d.y < (-6.0f);
        }
        else
        {
            _2844 = _2837;
        }
        if (_2844)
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
        float fl = frac(_172_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_172_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_172_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_172_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _2934 = (_172_u_iparams.w & 1) == 0;
        bool _2942;
        if (_2934)
        {
            _2942 = i_2 < (_172_u_iparams.z >> 8);
        }
        else
        {
            _2942 = _2934;
        }
        bool _2949;
        if (_2942)
        {
            _2949 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _2949 = _2942;
        }
        if (_2949)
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
        }
        acc += ((((_172_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        bool _3039 = (((!water) && (cls == 0u)) && (!indoor)) && (!natural);
        bool _3047;
        if (_3039)
        {
            _3047 = (_172_u_params.w > 0.0f) || wet_floor;
        }
        else
        {
            _3047 = _3039;
        }
        if (_3047)
        {
            float2 ls = float2(lp.x, lp.y);
            float2 dd = float2(q) - ls;
            float below = smoothstep(-4.0f, 10.0f, dd.y);
            float streak = exp((((-dd.x) * dd.x) / 60.0f) - ((dd.y * dd.y) / 3200.0f)) * below;
            glow += ((((_172_u_lcol[i_2].xyz * streak) * sh) * 0.1599999964237213134765625f) * _172_u_params.w);
            if (wet_floor)
            {
                float mirror = exp((((-dd.x) * dd.x) / 260.0f) - ((dd.y * dd.y) / 9000.0f)) * below;
                float pool = exp((-dot(dd, dd)) / 3000.0f);
                float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                glow += (((((_172_u_lcol[i_2].xyz * ((mirror * 0.3499999940395355224609375f) + (pool * 0.119999997317790985107421875f))) * catchlight) * sh) * _172_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _172_u_params.w)));
            }
        }
    }
    if (water)
    {
        float2 pw = float2(q) + _172_u_weather.yz;
        float2 wp = float2(pw.x, pw.y * 2.0f);
        float sway = clamp((g_ripple_grad.x * 160.0f) + (g_water_grad.x * 40.0f), -4.0f, 4.0f);
        float2 param_44 = float2((wp.x / 32.0f) + (_172_u_params.z * 0.300000011920928955078125f), (wp.y / 8.0f) - (_172_u_params.z * 1.10000002384185791015625f));
        float param_45 = 128.0f;
        float fine = fog_noise(param_44, param_45);
        float glint = 0.20000000298023223876953125f + (1.60000002384185791015625f * smoothstep(0.4000000059604644775390625f, 0.75f, fine));
        if ((_172_u_iparams.w & 64) != 0)
        {
            sway = 0.0f;
            glint = 1.0f;
        }
        for (int i_3 = 0; i_3 < (_172_u_iparams.z & 255); i_3++)
        {
            float4 lp_1 = _172_u_lpos[i_3];
            float2 dd_1 = float2(q) - float2(lp_1.x, lp_1.y);
            dd_1.x += (sway * smoothstep(0.0f, 60.0f, dd_1.y));
            float wide = 90.0f + (160.0f * _172_u_grade.w);
            if ((dd_1.x * dd_1.x) > (wide * 12.0f))
            {
                continue;
            }
            float below_1 = smoothstep(-4.0f, 20.0f, dd_1.y);
            float mirror_1 = exp((((-dd_1.x) * dd_1.x) / wide) - ((dd_1.y * dd_1.y) / 16000.0f)) * below_1;
            glow += ((((_172_u_lcol[i_3].xyz * mirror_1) * 0.4000000059604644775390625f) * glint) * (0.25f + (0.75f * max(_172_u_params.w, _172_u_grade.w))));
        }
    }
    for (int i_4 = 0; i_4 < (_172_u_iparams.z & 255); i_4++)
    {
        if (_172_u_lcol[i_4].w < 1.0f)
        {
            continue;
        }
        float4 lp_2 = _172_u_lpos[i_4];
        float2 flame = float2(lp_2.x, lp_2.y - lp_2.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_172_u_lcol[i_4].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _172_u_params.w)));
        bool _3378 = _172_u_weather.x > 0.0f;
        bool _3389;
        if (_3378)
        {
            _3389 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _3389 = _3378;
        }
        bool _3402;
        if (_3389)
        {
            bool _3393 = cls != 0u;
            bool _3400;
            if (_3393)
            {
                _3400 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _3400 = _3393;
            }
            _3402 = !_3400;
        }
        else
        {
            _3402 = _3389;
        }
        if (_3402)
        {
            glow += ((((_172_u_lcol[i_4].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _172_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _172_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_172_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _3461 = ((_172_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _3468;
    if (_3461)
    {
        _3468 = (_172_u_iparams.w & 2) == 0;
    }
    else
    {
        _3468 = _3461;
    }
    if (_3468)
    {
        float3 sd = normalize(_172_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_46 = w;
            float3 param_47 = w + (dir * _172_u_sundir.w);
            uint param_48 = code;
            int param_49 = 18;
            float param_50 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_46, param_47, param_48, param_49, param_50);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _3550;
        if (cls == 0u)
        {
            _3550 = 1.0f;
        }
        else
        {
            _3550 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _3550;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _172_u_params.y);
    }
    bool _3598 = cls == 4u;
    bool _3606;
    if (!_3598)
    {
        _3606 = (_172_u_iparams.w & 4) != 0;
    }
    else
    {
        _3606 = _3598;
    }
    float _3607;
    if (_3606)
    {
        _3607 = 0.0f;
    }
    else
    {
        float3 param_51 = w;
        uint param_52 = code;
        float param_53 = jn;
        _3607 = ambient_occlusion(param_51, param_52, param_53);
    }
    float ao = _3607;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_172_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_54 = w;
            uint param_55 = code;
            float param_56 = jn;
            float _3645 = contact_occlusion(param_54, param_55, param_56);
            float co = _3645;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _3656 = cls == 1u;
            bool _3669;
            if (!_3656)
            {
                bool _3661 = cls == 3u;
                bool _3668;
                if (_3661)
                {
                    _3668 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _3668 = _3661;
                }
                _3669 = _3668;
            }
            else
            {
                _3669 = _3656;
            }
            if (_3669)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _172_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += ((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _172_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _172_u_params.w))) * (1.0f - ao));
    }
    bool _3727 = cls != 0u;
    bool _3734;
    if (_3727)
    {
        _3734 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _3734 = _3727;
    }
    bool revealed = _3734;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_172_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw_1 = float2(q) + _172_u_weather.yz;
        float2 drift = float2(_172_u_params.z * 7.0f, _172_u_params.z * 2.5f);
        float2 param_57 = (pw_1 + drift) / 128.0f.xx;
        float param_58 = 32.0f;
        float2 param_59 = (pw_1 + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_60 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_57, param_58)) + (0.4000000059604644775390625f * fog_noise(param_59, param_60));
        float bank = 0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_172_u_weather.x * (0.119999997317790985107421875f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.180000007152557373046875f, _172_u_params.w)) * _172_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
    }
    outc += glow;
    bool _3851 = ((_172_u_iparams.w & 256) == 0) && (!indoor);
    bool _3857;
    if (_3851)
    {
        _3857 = _172_u_grade.w <= 0.0f;
    }
    else
    {
        _3857 = _3851;
    }
    bool _3860 = _3857 && (cls != 4u);
    bool _3866;
    if (_3860)
    {
        _3866 = _172_u_weather.w > 0.0f;
    }
    else
    {
        _3866 = _3860;
    }
    if (_3866)
    {
        float2 param_61 = wind_wp;
        float param_62 = min(gust * _172_u_weather.w, 3.0f);
        outc += (((wind_dust(param_61, param_62) * 0.2199999988079071044921875f) * (1.0f - (0.800000011920928955078125f * _172_u_params.w))) * (1.0f - _172_u_weather.x));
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
