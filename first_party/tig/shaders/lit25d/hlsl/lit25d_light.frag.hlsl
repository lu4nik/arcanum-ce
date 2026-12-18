cbuffer LitUniforms : register(b0, space3)
{
    int4 _120_u_rect : packoffset(c0);
    float4 _120_u_sundir : packoffset(c1);
    float4 _120_u_grade : packoffset(c2);
    float4 _120_u_params : packoffset(c3);
    int4 _120_u_iparams : packoffset(c4);
    float4 _120_u_hd : packoffset(c5);
    float4 _120_u_lpos[64] : packoffset(c6);
    float4 _120_u_lcol[64] : packoffset(c70);
    float4 _120_u_weather : packoffset(c134);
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
    bool _99 = q.x < 0;
    bool _107;
    if (!_99)
    {
        _107 = q.y < 0;
    }
    else
    {
        _107 = _99;
    }
    bool _126;
    if (!_107)
    {
        _126 = q.x >= _120_u_rect.z;
    }
    else
    {
        _126 = _107;
    }
    bool _136;
    if (!_126)
    {
        _136 = q.y >= _120_u_rect.w;
    }
    else
    {
        _136 = _126;
    }
    if (_136)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

bool roofed_at(int2 q)
{
    bool _164 = q.x < 0;
    bool _171;
    if (!_164)
    {
        _171 = q.y < 0;
    }
    else
    {
        _171 = _164;
    }
    bool _180;
    if (!_171)
    {
        _180 = q.x >= _120_u_rect.z;
    }
    else
    {
        _180 = _171;
    }
    bool _189;
    if (!_180)
    {
        _189 = q.y >= _120_u_rect.w;
    }
    else
    {
        _189 = _180;
    }
    if (_189)
    {
        return false;
    }
    uint r = u_gbuf.Load(int3(q, 0)).x;
    bool _200 = r != 4294967295u;
    bool _207;
    if (_200)
    {
        _207 = (r >> uint(31)) != 0u;
    }
    else
    {
        _207 = _200;
    }
    bool _214;
    if (_207)
    {
        _214 = ((r >> uint(16)) & 15u) != 2u;
    }
    else
    {
        _214 = _207;
    }
    return _214;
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

float luma(int2 p)
{
    return dot(u_color.Load(int3(p, 0)).xyz, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
}

int2 project(float3 w)
{
    return int2(floor(float2(w.x, (w.y * 0.5f) - w.z) + 0.5f.xx));
}

float leaf_at(int2 q)
{
    int2 p = q + _120_u_rect.xy;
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
    float _279;
    if (w == 0u)
    {
        _279 = 1.0f;
    }
    else
    {
        float _285;
        if (w == 1u)
        {
            _285 = 0.800000011920928955078125f;
        }
        else
        {
            _285 = (w == 2u) ? 0.5f : 0.25f;
        }
        _279 = _285;
    }
    return _279;
}

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    float prev_d = 0.0f;
    uint prev_wall = 4294967295u;
    float3 dv = to - from;
    bool _378 = g_rcls != 3u;
    bool _385;
    if (_378)
    {
        _385 = from.z < 102.0f;
    }
    else
    {
        _385 = _378;
    }
    bool _391;
    if (_385)
    {
        _391 = dv.z > 0.0f;
    }
    else
    {
        _391 = _385;
    }
    if (_391)
    {
        float tr = (104.0f - from.z) / dv.z;
        if ((tr > 0.0f) && (tr < 1.0f))
        {
            float3 sr = from + (dv * tr);
            float3 param = float3(sr.xy, 110.0f);
            int2 rp = project(param);
            int2 param_1 = rp;
            uint rc = code_at(param_1);
            bool _429 = rc != 4294967295u;
            bool _444;
            if (_429)
            {
                uint param_2 = rc;
                bool _436 = cls_of(param_2) == 4u;
                bool _443;
                if (!_436)
                {
                    int2 param_3 = rp;
                    _443 = roofed_at(param_3);
                }
                else
                {
                    _443 = _436;
                }
                _444 = _443;
            }
            else
            {
                _444 = _429;
            }
            if (_444)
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
        bool _494 = cls == 4u;
        bool _501;
        if (!_494)
        {
            int2 param_7 = sp;
            _501 = roofed_at(param_7);
        }
        else
        {
            _501 = _494;
        }
        bool _508;
        if (_501)
        {
            _508 = s.z < 106.0f;
        }
        else
        {
            _508 = _501;
        }
        if (_508 && (g_rcls != 3u))
        {
            float3 param_8 = float3(s.xy, 110.0f);
            int2 rp_1 = project(param_8);
            int2 param_9 = rp_1;
            uint rc_1 = code_at(param_9);
            bool _527 = rc_1 != 4294967295u;
            bool _541;
            if (_527)
            {
                uint param_10 = rc_1;
                bool _533 = cls_of(param_10) == 4u;
                bool _540;
                if (!_533)
                {
                    int2 param_11 = rp_1;
                    _540 = roofed_at(param_11);
                }
                else
                {
                    _540 = _533;
                }
                _541 = _540;
            }
            else
            {
                _541 = _527;
            }
            if (_541)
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
        bool _566 = (g_rcls == 3u) && (cls == 3u);
        bool _577;
        if (_566)
        {
            _577 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _577 = _566;
        }
        if (_577)
        {
            prev_wall = 4294967295u;
            continue;
        }
        bool _596;
        if (raised)
        {
            _596 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _596 = raised;
        }
        if (_596)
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
            bool _639 = prev_wall != 4294967295u;
            bool _649;
            if (_639)
            {
                _649 = min(da, (65536 - da)) < 40;
            }
            else
            {
                _649 = _639;
            }
            bool same = _649;
            bool _658;
            if (same)
            {
                _658 = (d > 0.0f) != (prev_d > 0.0f);
            }
            else
            {
                _658 = same;
            }
            bool _667;
            if (_658)
            {
                _667 = abs(d - prev_d) < 120.0f;
            }
            else
            {
                _667 = _658;
            }
            if (_667)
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
    bool _751 = cls == 3u;
    bool _758;
    if (_751)
    {
        _758 = ((c >> uint(22)) & 1u) != 0u;
    }
    else
    {
        _758 = _751;
    }
    float _759;
    if (_758)
    {
        _759 = g_contact ? 0.0f : 0.4000000059604644775390625f;
    }
    else
    {
        _759 = 1.0f;
    }
    float k = _759;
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
    float _955 = fog_hash(param, param_1);
    float a = _955;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _963 = fog_hash(param_2, param_3);
    float b = _963;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _971 = fog_hash(param_4, param_5);
    float c = _971;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _979 = fog_hash(param_6, param_7);
    float d = _979;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

void frag_main()
{
    g_contact = false;
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _120_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _1036 = code == 4294967295u;
    bool _1045;
    if (!_1036)
    {
        _1045 = (_120_u_iparams.w & 8) != 0;
    }
    else
    {
        _1045 = _1036;
    }
    if (_1045)
    {
        frag = float4(src, 1.0f);
        return;
    }
    bool _1060 = (_120_u_iparams.w & 32) != 0;
    bool _1066;
    if (_1060)
    {
        int2 param_1 = q;
        _1066 = roofed_at(param_1);
    }
    else
    {
        _1066 = _1060;
    }
    if (_1066)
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
    float _1098;
    if (cls == 1u)
    {
        float3 param_4 = src;
        _1098 = leaf_of(param_4);
    }
    else
    {
        _1098 = 0.0f;
    }
    float leaf = _1098;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_5 = q;
    float3 w = world_at(param_5);
    float2 param_6 = gl_FragCoord.xy;
    float jn = ign(param_6);
    int2 param_7 = p + int2(2, 0);
    int2 param_8 = p - int2(2, 0);
    int2 param_9 = p + int2(2, 1);
    int2 param_10 = p - int2(2, 1);
    int2 param_11 = p + int2(2, -1);
    int2 param_12 = p - int2(2, -1);
    float gx = (0.5f * (luma(param_7) - luma(param_8))) + (0.25f * (((luma(param_9) - luma(param_10)) + luma(param_11)) - luma(param_12)));
    int2 param_13 = p + int2(0, 2);
    int2 param_14 = p - int2(0, 2);
    int2 param_15 = p + int2(1, 2);
    int2 param_16 = p - int2(1, 2);
    int2 param_17 = p + int2(-1, 2);
    int2 param_18 = p - int2(-1, 2);
    float gy = (0.5f * (luma(param_13) - luma(param_14))) + (0.25f * (((luma(param_15) - luma(param_16)) + luma(param_17)) - luma(param_18)));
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
                    int2 param_19 = q - int2(i, 0);
                    if (code_at(param_19) != code)
                    {
                        break;
                    }
                    dl = i;
                }
                for (int i_1 = 1; i_1 <= 20; i_1++)
                {
                    int2 param_20 = q + int2(i_1, 0);
                    if (code_at(param_20) != code)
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
        bool _1408 = (wb & 1u) != 0u;
        bool _1431;
        if (!_1408)
        {
            bool _1416 = ((wb & 2u) != 0u) && calm;
            bool _1426;
            if (_1416)
            {
                _1426 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _1426 = _1416;
            }
            _1431 = _1426 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _1431 = _1408;
        }
        water = _1431;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    bool _1443 = (cls == 0u) && (!indoor);
    bool _1450;
    if (_1443)
    {
        _1450 = _120_u_grade.w > 0.0f;
    }
    else
    {
        _1450 = _1443;
    }
    bool wet_floor = (_1450 && (!water)) && (!natural);
    bool _1465 = ((_120_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _1476;
    if (_1465)
    {
        _1476 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _1476 = _1465;
    }
    if (_1476)
    {
        float k = _120_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_120_u_iparams.y == 2)
    {
        float3 _1508;
        if (cls == 0u)
        {
            _1508 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _1517;
            if (cls == 1u)
            {
                _1517 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _1524;
                if (cls == 2u)
                {
                    _1524 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _1534 = (cls == 3u).xxx;
                    _1524 = float3(_1534.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _1534.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _1534.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _1517 = _1524;
            }
            _1508 = _1517;
        }
        float3 tint = _1508;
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
    for (int i_2 = 0; i_2 < (_120_u_iparams.z & 255); i_2++)
    {
        float4 lp = _120_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _1608 = cls == 3u;
        bool _1615;
        if (_1608)
        {
            _1615 = d.y < (-6.0f);
        }
        else
        {
            _1615 = _1608;
        }
        if (_1615)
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
        float fl = frac(_120_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_120_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_120_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_120_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _1709 = (_120_u_iparams.w & 1) == 0;
        bool _1717;
        if (_1709)
        {
            _1717 = i_2 < (_120_u_iparams.z >> 8);
        }
        else
        {
            _1717 = _1709;
        }
        bool _1725;
        if (_1717)
        {
            _1725 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _1725 = _1717;
        }
        if (_1725)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_21 = w;
            float3 param_22 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_23 = code;
            int param_24 = 16;
            float param_25 = jn;
            float3 param_26 = w;
            float3 param_27 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_28 = code;
            int param_29 = 16;
            float param_30 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_21, param_22, param_23, param_24, param_25) + trace(param_26, param_27, param_28, param_29, param_30));
        }
        acc += ((((_120_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        if (water)
        {
            float2 dd = float2(q) - float2(lp.x, lp.y);
            float below = smoothstep(-4.0f, 20.0f, dd.y);
            float wide = 90.0f + (160.0f * _120_u_grade.w);
            float mirror = exp((((-dd.x) * dd.x) / wide) - ((dd.y * dd.y) / 16000.0f)) * below;
            glow += (((_120_u_lcol[i_2].xyz * mirror) * 0.4000000059604644775390625f) * (0.25f + (0.75f * max(_120_u_params.w, _120_u_grade.w))));
        }
        else
        {
            bool _1874 = ((cls == 0u) && (!indoor)) && (!natural);
            bool _1882;
            if (_1874)
            {
                _1882 = (_120_u_params.w > 0.0f) || wet_floor;
            }
            else
            {
                _1882 = _1874;
            }
            if (_1882)
            {
                float2 ls = float2(lp.x, lp.y);
                float2 dd_1 = float2(q) - ls;
                float below_1 = smoothstep(-4.0f, 10.0f, dd_1.y);
                float streak = exp((((-dd_1.x) * dd_1.x) / 60.0f) - ((dd_1.y * dd_1.y) / 3200.0f)) * below_1;
                glow += ((((_120_u_lcol[i_2].xyz * streak) * sh) * 0.1599999964237213134765625f) * _120_u_params.w);
                if (wet_floor)
                {
                    float mirror_1 = exp((((-dd_1.x) * dd_1.x) / 260.0f) - ((dd_1.y * dd_1.y) / 9000.0f)) * below_1;
                    float pool = exp((-dot(dd_1, dd_1)) / 3000.0f);
                    float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                    glow += (((((_120_u_lcol[i_2].xyz * ((mirror_1 * 0.3499999940395355224609375f) + (pool * 0.119999997317790985107421875f))) * catchlight) * sh) * _120_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _120_u_params.w)));
                }
            }
        }
    }
    for (int i_3 = 0; i_3 < (_120_u_iparams.z & 255); i_3++)
    {
        if (_120_u_lcol[i_3].w < 1.0f)
        {
            continue;
        }
        float4 lp_1 = _120_u_lpos[i_3];
        float2 flame = float2(lp_1.x, lp_1.y - lp_1.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_120_u_lcol[i_3].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _120_u_params.w)));
        bool _2066 = _120_u_weather.x > 0.0f;
        bool _2077;
        if (_2066)
        {
            _2077 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _2077 = _2066;
        }
        bool _2090;
        if (_2077)
        {
            bool _2081 = cls != 0u;
            bool _2088;
            if (_2081)
            {
                _2088 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _2088 = _2081;
            }
            _2090 = !_2088;
        }
        else
        {
            _2090 = _2077;
        }
        if (_2090)
        {
            glow += ((((_120_u_lcol[i_3].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _120_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _120_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_120_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _2150 = ((_120_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _2157;
    if (_2150)
    {
        _2157 = (_120_u_iparams.w & 2) == 0;
    }
    else
    {
        _2157 = _2150;
    }
    if (_2157)
    {
        float3 sd = normalize(_120_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.0350000001490116119384765625f));
            float3 param_31 = w;
            float3 param_32 = w + (dir * _120_u_sundir.w);
            uint param_33 = code;
            int param_34 = 18;
            float param_35 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_31, param_32, param_33, param_34, param_35);
        }
        sh_1 *= 0.33329999446868896484375f;
        sh_1 = lerp(sh_1, 1.0f, 0.60000002384185791015625f * leaf);
        float _2239;
        if (cls == 0u)
        {
            _2239 = 1.0f;
        }
        else
        {
            _2239 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _2239;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        facing = lerp(facing, 1.0f, leaf);
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _120_u_params.y);
    }
    bool _2287 = cls == 4u;
    bool _2295;
    if (!_2287)
    {
        _2295 = (_120_u_iparams.w & 4) != 0;
    }
    else
    {
        _2295 = _2287;
    }
    float _2296;
    if (_2295)
    {
        _2296 = 0.0f;
    }
    else
    {
        float3 param_36 = w;
        uint param_37 = code;
        float param_38 = jn;
        _2296 = ambient_occlusion(param_36, param_37, param_38);
    }
    float ao = _2296;
    outc *= (1.0f - ((0.37999999523162841796875f * ao) * (1.0f - (0.699999988079071044921875f * leaf))));
    if ((_120_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_39 = w;
            uint param_40 = code;
            float param_41 = jn;
            float _2334 = contact_occlusion(param_39, param_40, param_41);
            float co = _2334;
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            bool _2345 = cls == 1u;
            bool _2358;
            if (!_2345)
            {
                bool _2350 = cls == 3u;
                bool _2357;
                if (_2350)
                {
                    _2357 = ((code >> uint(22)) & 1u) == 0u;
                }
                else
                {
                    _2357 = _2350;
                }
                _2358 = _2357;
            }
            else
            {
                _2358 = _2345;
            }
            if (_2358)
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - (((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot) * (1.0f - leaf)));
            }
        }
    }
    if (!indoor)
    {
        outc *= _120_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += ((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _120_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _120_u_params.w))) * (1.0f - ao));
    }
    bool _2418 = cls != 0u;
    bool _2425;
    if (_2418)
    {
        _2425 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _2425 = _2418;
    }
    bool revealed = _2425;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_120_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw = float2(q) + _120_u_weather.yz;
        float2 drift = float2(_120_u_params.z * 7.0f, _120_u_params.z * 2.5f);
        float2 param_42 = (pw + drift) / 128.0f.xx;
        float param_43 = 32.0f;
        float2 param_44 = (pw + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_45 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_42, param_43)) + (0.4000000059604644775390625f * fog_noise(param_44, param_45));
        float bank = 0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_120_u_weather.x * (0.119999997317790985107421875f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.180000007152557373046875f, _120_u_params.w)) * _120_u_grade.xyz;
        fogc += ((acc * 0.300000011920928955078125f) / (1.0f + (dot(acc, 0.333000004291534423828125f.xxx) * 0.5f)).xxx);
        outc = lerp(outc, fogc, amount.xxx);
    }
    outc += glow;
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
