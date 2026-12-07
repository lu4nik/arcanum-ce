cbuffer LitUniforms : register(b0, space3)
{
    int4 _101_u_rect : packoffset(c0);
    float4 _101_u_sundir : packoffset(c1);
    float4 _101_u_grade : packoffset(c2);
    float4 _101_u_params : packoffset(c3);
    int4 _101_u_iparams : packoffset(c4);
    float4 _101_u_hd : packoffset(c5);
    float4 _101_u_lpos[64] : packoffset(c6);
    float4 _101_u_lcol[64] : packoffset(c70);
    float4 _101_u_weather : packoffset(c134);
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
    bool _80 = q.x < 0;
    bool _88;
    if (!_80)
    {
        _88 = q.y < 0;
    }
    else
    {
        _88 = _80;
    }
    bool _107;
    if (!_88)
    {
        _107 = q.x >= _101_u_rect.z;
    }
    else
    {
        _107 = _88;
    }
    bool _117;
    if (!_107)
    {
        _117 = q.y >= _101_u_rect.w;
    }
    else
    {
        _117 = _107;
    }
    if (_117)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

uint cls_of(uint c)
{
    return (c >> uint(16)) & 15u;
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

float trace(float3 from, float3 to, uint self_code, int steps, float j)
{
    float occ = 0.0f;
    bool raised = from.z > 0.5f;
    for (int i = 1; i < steps; i++)
    {
        float t = ((float(i) + j) - 0.5f) / float(steps);
        float3 s = lerp(from, to, t.xxx);
        float3 param = s;
        int2 sp = project(param);
        int2 param_1 = sp;
        uint c = code_at(param_1);
        if ((c == 4294967295u) || (c == self_code))
        {
            continue;
        }
        uint param_2 = c;
        uint cls = cls_of(param_2);
        if (((cls == 0u) || (cls == 4u)) || (cls == 15u))
        {
            continue;
        }
        int2 param_3 = sp;
        float3 o = world_at(param_3);
        uint param_4 = c;
        cls = cls_of(param_4);
        bool _270 = (g_rcls == 3u) && (cls == 3u);
        bool _281;
        if (_270)
        {
            _281 = length(o.xy - from.xy) < 90.0f;
        }
        else
        {
            _281 = _270;
        }
        if (_281)
        {
            continue;
        }
        bool _300;
        if (raised)
        {
            _300 = abs(o.y - from.y) < ((cls == 1u) ? 46.0f : 16.0f);
        }
        else
        {
            _300 = raised;
        }
        if (_300)
        {
            continue;
        }
        float dy = abs(o.y - s.y);
        float th = (cls == 3u) ? 22.3999996185302734375f : 14.0f;
        occ = max(occ, 1.0f - smoothstep(th * 0.4000000059604644775390625f, th, dy));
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
    return 1.0f - smoothstep(8.3999996185302734375f, 19.6000003814697265625f, abs(o.y - s.y));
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
    float _548 = fog_hash(param, param_1);
    float a = _548;
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _556 = fog_hash(param_2, param_3);
    float b = _556;
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _564 = fog_hash(param_4, param_5);
    float c = _564;
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _572 = fog_hash(param_6, param_7);
    float d = _572;
    return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

void frag_main()
{
    int2 p = int2(gl_FragCoord.xy);
    float3 src = u_color.Load(int3(p, 0)).xyz;
    float stone = smoothstep(0.0599999986588954925537109375f, 0.319999992847442626953125f, dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)));
    int2 q = p - _101_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _631 = code == 4294967295u;
    bool _640;
    if (!_631)
    {
        _640 = (_101_u_iparams.w & 8) != 0;
    }
    else
    {
        _640 = _631;
    }
    if (_640)
    {
        frag = float4(src, 1.0f);
        return;
    }
    uint param_1 = code;
    if (cls_of(param_1) == 15u)
    {
        frag = float4(src, 1.0f);
        return;
    }
    uint param_2 = code;
    uint cls = cls_of(param_2);
    g_rcls = cls;
    bool indoor = ((code >> uint(20)) & 1u) != 0u;
    int2 param_3 = q;
    float3 w = world_at(param_3);
    float2 param_4 = gl_FragCoord.xy;
    float jn = ign(param_4);
    int2 param_5 = p + int2(2, 0);
    int2 param_6 = p - int2(2, 0);
    int2 param_7 = p + int2(2, 1);
    int2 param_8 = p - int2(2, 1);
    int2 param_9 = p + int2(2, -1);
    int2 param_10 = p - int2(2, -1);
    float gx = (0.5f * (luma(param_5) - luma(param_6))) + (0.25f * (((luma(param_7) - luma(param_8)) + luma(param_9)) - luma(param_10)));
    int2 param_11 = p + int2(0, 2);
    int2 param_12 = p - int2(0, 2);
    int2 param_13 = p + int2(1, 2);
    int2 param_14 = p - int2(1, 2);
    int2 param_15 = p + int2(-1, 2);
    int2 param_16 = p - int2(-1, 2);
    float gy = (0.5f * (luma(param_11) - luma(param_12))) + (0.25f * (((luma(param_13) - luma(param_14)) + luma(param_15)) - luma(param_16)));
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
                    int2 param_17 = q - int2(i, 0);
                    if (code_at(param_17) != code)
                    {
                        break;
                    }
                    dl = i;
                }
                for (int i_1 = 1; i_1 <= 20; i_1++)
                {
                    int2 param_18 = q + int2(i_1, 0);
                    if (code_at(param_18) != code)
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
        bool _976 = (wb & 1u) != 0u;
        bool _999;
        if (!_976)
        {
            bool _984 = ((wb & 2u) != 0u) && calm;
            bool _994;
            if (_984)
            {
                _994 = src.y >= (src.x * 0.949999988079071044921875f);
            }
            else
            {
                _994 = _984;
            }
            _999 = _994 && (l < 0.4199999868869781494140625f);
        }
        else
        {
            _999 = _976;
        }
        water = _999;
    }
    bool natural = ((code >> uint(23)) & 1u) != 0u;
    bool _1011 = (cls == 0u) && (!indoor);
    bool _1018;
    if (_1011)
    {
        _1018 = _101_u_grade.w > 0.0f;
    }
    else
    {
        _1018 = _1011;
    }
    bool wet_floor = (_1018 && (!water)) && (!natural);
    bool _1033 = ((_101_u_grade.w > 0.0f) && (!indoor)) && (!water);
    bool _1044;
    if (_1033)
    {
        _1044 = ((cls == 0u) || (cls == 3u)) || (cls == 4u);
    }
    else
    {
        _1044 = _1033;
    }
    if (_1044)
    {
        float k = _101_u_grade.w * ((cls == 0u) ? 1.0f : 0.5f);
        float l_1 = dot(src, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f));
        src = lerp(src, lerp(l_1.xxx, src, 1.17999994754791259765625f.xxx) * 0.699999988079071044921875f, k.xxx);
    }
    if (_101_u_iparams.y == 2)
    {
        float3 _1076;
        if (cls == 0u)
        {
            _1076 = float3(0.100000001490116119384765625f, 0.1500000059604644775390625f, 0.4000000059604644775390625f);
        }
        else
        {
            float3 _1085;
            if (cls == 1u)
            {
                _1085 = float3(1.0f, 0.800000011920928955078125f, 0.300000011920928955078125f);
            }
            else
            {
                float3 _1093;
                if (cls == 2u)
                {
                    _1093 = float3(1.0f, 0.300000011920928955078125f, 0.300000011920928955078125f);
                }
                else
                {
                    bool3 _1103 = (cls == 3u).xxx;
                    _1093 = float3(_1103.x ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).x : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).x, _1103.y ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).y : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).y, _1103.z ? float3(0.300000011920928955078125f, 1.0f, 0.4000000059604644775390625f).z : float3(0.699999988079071044921875f, 0.4000000059604644775390625f, 1.0f).z);
                }
                _1085 = _1093;
            }
            _1076 = _1085;
        }
        float3 tint = _1076;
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
    for (int i_2 = 0; i_2 < (_101_u_iparams.z & 255); i_2++)
    {
        float4 lp = _101_u_lpos[i_2];
        float3 lw = float3(lp.x, lp.y * 2.0f, lp.z);
        float3 d = lw - w;
        bool _1177 = cls == 3u;
        bool _1184;
        if (_1177)
        {
            _1184 = d.y < (-6.0f);
        }
        else
        {
            _1184 = _1177;
        }
        if (_1184)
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
        float fl = frac(_101_u_lcol[i_2].w);
        float fi = (lp.x * 0.0130000002682209014892578125f) + (lp.y * 0.007000000216066837310791015625f);
        att *= (1.0f + (fl * ((0.60000002384185791015625f * sin((_101_u_params.z * 6.099999904632568359375f) + (fi * 1.7000000476837158203125f))) + (0.4000000059604644775390625f * sin((_101_u_params.z * 13.69999980926513671875f) + (fi * 3.900000095367431640625f))))));
        float ndl = (max(dot(n, d / max(dist, 1.0f).xxx), 0.0f) * 0.85000002384185791015625f) + 0.1500000059604644775390625f;
        float strength = dot(_101_u_lcol[i_2].xyz, 0.333000004291534423828125f.xxx);
        float sh = 1.0f;
        bool _1278 = (_101_u_iparams.w & 1) == 0;
        bool _1286;
        if (_1278)
        {
            _1286 = i_2 < (_101_u_iparams.z >> 8);
        }
        else
        {
            _1286 = _1278;
        }
        bool _1294;
        if (_1286)
        {
            _1294 = (att * strength) > 0.0199999995529651641845703125f;
        }
        else
        {
            _1294 = _1286;
        }
        if (_1294)
        {
            float3 side = normalize(float3(-d.y, d.x, 0.0f) + 9.9999997473787516355514526367188e-05f.xxx) * 7.0f;
            float3 param_19 = w;
            float3 param_20 = lerp(w, lw + ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_21 = code;
            int param_22 = 16;
            float param_23 = jn;
            float3 param_24 = w;
            float3 param_25 = lerp(w, lw - ((side * (jn - 0.5f)) * 2.0f), 0.89999997615814208984375f.xxx);
            uint param_26 = code;
            int param_27 = 16;
            float param_28 = frac(jn + 0.5f);
            sh = 0.5f * (trace(param_19, param_20, param_21, param_22, param_23) + trace(param_24, param_25, param_26, param_27, param_28));
        }
        acc += ((((_101_u_lcol[i_2].xyz * att) * ndl) * sh) * (water ? 0.25f : 1.0f));
        shade = max(shade, ((1.0f - sh) * att) * strength);
        if (water)
        {
            float2 dd = float2(q) - float2(lp.x, lp.y);
            float below = smoothstep(-4.0f, 20.0f, dd.y);
            float wide = 90.0f + (160.0f * _101_u_grade.w);
            float mirror = exp((((-dd.x) * dd.x) / wide) - ((dd.y * dd.y) / 16000.0f)) * below;
            glow += (((_101_u_lcol[i_2].xyz * mirror) * 0.4000000059604644775390625f) * (0.25f + (0.75f * max(_101_u_params.w, _101_u_grade.w))));
        }
        else
        {
            bool _1444 = ((cls == 0u) && (!indoor)) && (!natural);
            bool _1452;
            if (_1444)
            {
                _1452 = (_101_u_params.w > 0.0f) || wet_floor;
            }
            else
            {
                _1452 = _1444;
            }
            if (_1452)
            {
                float2 ls = float2(lp.x, lp.y);
                float2 dd_1 = float2(q) - ls;
                float below_1 = smoothstep(-4.0f, 10.0f, dd_1.y);
                float streak = exp((((-dd_1.x) * dd_1.x) / 60.0f) - ((dd_1.y * dd_1.y) / 3200.0f)) * below_1;
                glow += ((((_101_u_lcol[i_2].xyz * streak) * sh) * 0.1599999964237213134765625f) * _101_u_params.w);
                if (wet_floor)
                {
                    float mirror_1 = exp((((-dd_1.x) * dd_1.x) / 260.0f) - ((dd_1.y * dd_1.y) / 9000.0f)) * below_1;
                    float pool = exp((-dot(dd_1, dd_1)) / 3000.0f);
                    float catchlight = 0.449999988079071044921875f + (0.550000011920928955078125f * stone);
                    glow += (((((_101_u_lcol[i_2].xyz * ((mirror_1 * 0.3499999940395355224609375f) + (pool * 0.119999997317790985107421875f))) * catchlight) * sh) * _101_u_grade.w) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _101_u_params.w)));
                }
            }
        }
    }
    for (int i_3 = 0; i_3 < (_101_u_iparams.z & 255); i_3++)
    {
        if (_101_u_lcol[i_3].w < 1.0f)
        {
            continue;
        }
        float4 lp_1 = _101_u_lpos[i_3];
        float2 flame = float2(lp_1.x, lp_1.y - lp_1.z);
        float2 dd_2 = float2(q) - flame;
        float r2 = dot(dd_2, dd_2);
        glow += ((_101_u_lcol[i_3].xyz * ((exp((-r2) / 260.0f) * 0.3499999940395355224609375f) + (exp((-r2) / 2400.0f) * 0.119999997317790985107421875f))) * (0.3499999940395355224609375f + (0.64999997615814208984375f * _101_u_params.w)));
        bool _1636 = _101_u_weather.x > 0.0f;
        bool _1647;
        if (_1636)
        {
            _1647 = ((!indoor) || (cls == 3u)) || (cls == 4u);
        }
        else
        {
            _1647 = _1636;
        }
        bool _1660;
        if (_1647)
        {
            bool _1651 = cls != 0u;
            bool _1658;
            if (_1651)
            {
                _1658 = ((code >> uint(21)) & 1u) != 0u;
            }
            else
            {
                _1658 = _1651;
            }
            _1660 = !_1658;
        }
        else
        {
            _1660 = _1647;
        }
        if (_1660)
        {
            glow += ((((_101_u_lcol[i_3].xyz * exp((-r2) / 16000.0f)) * 0.20000000298023223876953125f) * _101_u_weather.x) * (0.4000000059604644775390625f + (0.60000002384185791015625f * _101_u_params.w)));
        }
    }
    float3 m = acc * (0.699999988079071044921875f / max(_101_u_params.x, 0.3499999940395355224609375f));
    m /= (1.0f.xxx + (m * 0.699999988079071044921875f));
    float3 outc = (src * (1.0f.xxx + (m * 1.5f))) * (1.0f - (0.449999988079071044921875f * min(shade * 1.60000002384185791015625f, 1.0f)));
    bool _1720 = ((_101_u_params.y > 0.0f) && (cls != 4u)) && (!indoor);
    bool _1727;
    if (_1720)
    {
        _1727 = (_101_u_iparams.w & 2) == 0;
    }
    else
    {
        _1727 = _1720;
    }
    if (_1727)
    {
        float3 sd = normalize(_101_u_sundir.xyz);
        float3 t1 = normalize(cross(sd, float3(0.0f, 0.0f, 1.0f)));
        float3 t2 = cross(sd, t1);
        float sh_1 = 0.0f;
        for (int k_1 = 0; k_1 < 3; k_1++)
        {
            float ang = (float(k_1) + jn) * 2.094395160675048828125f;
            float3 dir = normalize(sd + (((t1 * cos(ang)) + (t2 * sin(ang))) * 0.070000000298023223876953125f));
            float3 param_29 = w;
            float3 param_30 = w + (dir * _101_u_sundir.w);
            uint param_31 = code;
            int param_32 = 18;
            float param_33 = frac(jn + (float(k_1) * 0.333000004291534423828125f));
            sh_1 += trace(param_29, param_30, param_31, param_32, param_33);
        }
        sh_1 *= 0.33329999446868896484375f;
        float _1806;
        if (cls == 0u)
        {
            _1806 = 1.0f;
        }
        else
        {
            _1806 = 0.800000011920928955078125f + (0.4000000059604644775390625f * max(dot(n, sd), 0.0f));
        }
        float facing = _1806;
        if (cls == 2u)
        {
            float3 fill = normalize(float3(-sd.x, 1.0f, 0.89999997615814208984375f));
            facing = (0.550000011920928955078125f + (0.5f * max(dot(n, sd), 0.0f))) + (0.37999999523162841796875f * max(dot(n, fill), 0.0f));
        }
        outc *= lerp(1.0f, facing * lerp(0.60000002384185791015625f, 1.0f, sh_1), _101_u_params.y);
    }
    bool _1851 = cls == 4u;
    bool _1859;
    if (!_1851)
    {
        _1859 = (_101_u_iparams.w & 4) != 0;
    }
    else
    {
        _1859 = _1851;
    }
    float _1860;
    if (_1859)
    {
        _1860 = 0.0f;
    }
    else
    {
        float3 param_34 = w;
        uint param_35 = code;
        float param_36 = jn;
        _1860 = ambient_occlusion(param_34, param_35, param_36);
    }
    float ao = _1860;
    outc *= (1.0f - (0.37999999523162841796875f * ao));
    if ((_101_u_iparams.w & 16) == 0)
    {
        if (cls == 0u)
        {
            float3 param_37 = w;
            uint param_38 = code;
            float param_39 = jn;
            float co = contact_occlusion(param_37, param_38, param_39);
            outc *= (1.0f - (0.449999988079071044921875f * co));
            ao = max(ao, co);
        }
        else
        {
            if ((cls == 1u) || (cls == 3u))
            {
                float foot = 1.0f - smoothstep(0.0f, (cls == 3u) ? 34.0f : 12.0f, max(w.z, 0.0f));
                outc *= (1.0f - ((((cls == 3u) ? 0.2800000011920928955078125f : 0.2199999988079071044921875f) * foot) * foot));
            }
        }
    }
    if (!indoor)
    {
        outc *= _101_u_grade.xyz;
    }
    if (wet_floor)
    {
        outc += ((((float3(0.0350000001490116119384765625f, 0.039999999105930328369140625f, 0.0500000007450580596923828125f) * _101_u_grade.w) * stone) * (1.0f - (0.699999988079071044921875f * _101_u_params.w))) * (1.0f - ao));
    }
    bool _1965 = cls != 0u;
    bool _1972;
    if (_1965)
    {
        _1972 = ((code >> uint(21)) & 1u) != 0u;
    }
    else
    {
        _1972 = _1965;
    }
    bool revealed = _1972;
    bool fog_here = ((((!indoor) || (cls == 1u)) || (cls == 3u)) || (cls == 4u)) && (!revealed);
    if ((_101_u_weather.x > 0.0f) && fog_here)
    {
        float2 pw = float2(q) + _101_u_weather.yz;
        float2 drift = float2(_101_u_params.z * 7.0f, _101_u_params.z * 2.5f);
        float2 param_40 = (pw + drift) / 128.0f.xx;
        float param_41 = 32.0f;
        float2 param_42 = (pw + (drift * 1.7999999523162841796875f)) / 64.0f.xx;
        float param_43 = 64.0f;
        float n_1 = (0.60000002384185791015625f * fog_noise(param_40, param_41)) + (0.4000000059604644775390625f * fog_noise(param_42, param_43));
        float bank = 0.3499999940395355224609375f + (0.64999997615814208984375f * smoothstep(0.25f, 0.800000011920928955078125f, n_1));
        float low = exp((-max(w.z, 0.0f)) / 55.0f);
        float amount = clamp(_101_u_weather.x * (0.119999997317790985107421875f + ((0.62000000476837158203125f * bank) * low)), 0.0f, 0.800000011920928955078125f);
        float3 fogc = (float3(0.60000002384185791015625f, 0.63999998569488525390625f, 0.680000007152557373046875f) * lerp(1.0f, 0.180000007152557373046875f, _101_u_params.w)) * _101_u_grade.xyz;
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
