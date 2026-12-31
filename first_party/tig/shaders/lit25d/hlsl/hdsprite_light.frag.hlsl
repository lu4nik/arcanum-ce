cbuffer HdUniforms : register(b0, space3)
{
    int4 _62_u_size : packoffset(c0);
    float4 _62_u_world : packoffset(c1);
    float4 _62_u_veil : packoffset(c2);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2DArray<float4> u_orig : register(t2, space2);
SamplerState _u_orig_sampler : register(s2, space2);
Texture2D<float4> u_lit : register(t0, space2);
SamplerState _u_lit_sampler : register(s0, space2);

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

uint2 id_at(int2 p)
{
    bool _45 = p.x < 0;
    bool _53;
    if (!_45)
    {
        _53 = p.y < 0;
    }
    else
    {
        _53 = _45;
    }
    bool _67;
    if (!_53)
    {
        _67 = p.x >= _62_u_size.x;
    }
    else
    {
        _67 = _53;
    }
    bool _76;
    if (!_67)
    {
        _76 = p.y >= _62_u_size.y;
    }
    else
    {
        _76 = _67;
    }
    if (_76)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

uint shift_id(uint id, int2 o)
{
    int _102;
    if ((id >> uint(31)) != 0u)
    {
        _102 = -o.x;
    }
    else
    {
        _102 = o.x;
    }
    int sx = _102;
    return uint((int(id) + sx) + (o.y * 1024));
}

float3 unveiled(int2 p)
{
    float4 l = u_lit.Load(int3(p, 0));
    return max(l.xyz - (_62_u_veil.xyz * (1.0f - l.w)), 0.0f.xxx);
}

float4 orig(uint id)
{
    return u_orig.Load(int4(int3(int(id & 1023u), int((id >> uint(10)) & 1023u), int((id >> uint(20)) & 255u)), 0));
}

float open_water(int2 p)
{
    float land = 0.0f;
    for (int k = 0; k < 24; k++)
    {
        float r = 5.0f + (float(k / 8) * 6.0f);
        float a = (float(k) * 0.785398185253143310546875f) + (float(k / 8) * 0.38999998569488525390625f);
        int2 t = p + int2(floor((float2(cos(a), sin(a) * 0.5f) * r) + 0.5f.xx));
        int2 param = t;
        bool _231 = id_at(param).y == 1u;
        bool _245;
        if (_231)
        {
            _245 = ((u_id.Load(int3(t, 0)).y >> uint(16)) & 7u) == 4u;
        }
        else
        {
            _245 = _231;
        }
        if (_245)
        {
            land += 1.0f;
        }
    }
    return 1.0f - smoothstep(0.0f, 11.0f, land);
}

float water_part(int2 p)
{
    uint bits = u_id.Load(int3(p, 0)).y >> uint(16);
    if ((bits & 3u) == 0u)
    {
        return 0.0f;
    }
    bool _274 = (bits & 1u) != 0u;
    bool _281;
    if (_274)
    {
        _281 = (bits & 8u) == 0u;
    }
    else
    {
        _281 = _274;
    }
    if (_281)
    {
        int2 param = p;
        return open_water(param);
    }
    bool painted = (bits & 8u) != 0u;
    float sum = 0.0f;
    float3 _all = 0.0f.xxx;
    for (int k = 0; k < 24; k++)
    {
        float r = (painted ? 1.0f : 2.0f) + (float(k / 8) * (painted ? 1.0f : 3.0f));
        float a = (float(k) * 0.785398185253143310546875f) + (float(k / 8) * 0.38999998569488525390625f);
        int2 t = p + int2(floor((float2(cos(a), sin(a) * 0.60000002384185791015625f) * r) + 0.5f.xx));
        int2 param_1 = t;
        uint2 d = id_at(param_1);
        bool _349 = d.x == 0u;
        bool _356;
        if (!_349)
        {
            _356 = d.y != 1u;
        }
        else
        {
            _356 = _349;
        }
        if (_356)
        {
            continue;
        }
        uint b = u_id.Load(int3(t, 0)).y >> uint(16);
        if ((b & 3u) == 0u)
        {
            continue;
        }
        uint param_2 = d.x;
        float3 v = orig(param_2).xyz;
        _all += float3(v.xz, 1.0f);
        if ((b & 1u) != 0u)
        {
            sum += 1.0f;
            continue;
        }
        sum += (smoothstep(0.87999999523162841796875f, 0.980000019073486328125f, v.y / max(v.x, 0.00999999977648258209228515625f)) * (1.0f - smoothstep(0.37999999523162841796875f, 0.4600000083446502685546875f, dot(v, float3(0.2989999949932098388671875f, 0.58700001239776611328125f, 0.114000000059604644775390625f)))));
    }
    if (painted)
    {
        return smoothstep(0.0f, 0.02500000037252902984619140625f, ((_all.y - (_all.x * 1.25f)) / max(_all.z, 1.0f)) - 0.01200000010430812835693359375f);
    }
    return smoothstep(0.3499999940395355224609375f, 0.85000002384185791015625f, sum / 24.0f);
}

void frag_main()
{
    int2 p = int2(gl_FragCoord.xy);
    int2 param = p;
    uint2 c = id_at(param);
    if (c.x == 0u)
    {
        frag = float4(1.0f, 1.0f, 1.0f, 0.0f);
        return;
    }
    float3 lit = 0.0f.xxx;
    float3 base = 0.0f.xxx;
    float n = 0.0f;
    for (int j = -2; j <= 2; j++)
    {
        for (int i = -2; i <= 2; i++)
        {
            int2 o = int2(i, j);
            int2 param_1 = p + o;
            uint2 d = id_at(param_1);
            bool _498 = d.x == 0u;
            bool _525;
            if (!_498)
            {
                bool _504 = c.y == 1u;
                bool _510;
                if (_504)
                {
                    _510 = d.y == 1u;
                }
                else
                {
                    _510 = _504;
                }
                bool _523;
                if (!_510)
                {
                    uint param_2 = c.x;
                    int2 param_3 = o;
                    _523 = d.x == shift_id(param_2, param_3);
                }
                else
                {
                    _523 = _510;
                }
                _525 = !_523;
            }
            else
            {
                _525 = _498;
            }
            if (_525)
            {
                continue;
            }
            float w = exp((-0.3499999940395355224609375f) * float((i * i) + (j * j)));
            int2 param_4 = p + o;
            lit += (unveiled(param_4) * w);
            uint param_5 = d.x;
            base += (orig(param_5).xyz * w);
            n += w;
        }
    }
    float3 ratio = clamp((lit + (0.0040000001899898052215576171875f * n).xxx) / (base + (0.0040000001899898052215576171875f * n).xxx), 0.0f.xxx, 4.0f.xxx);
    float miss = 0.0f;
    float m = 0.0f;
    for (int j_1 = -1; j_1 <= 1; j_1++)
    {
        for (int i_1 = -1; i_1 <= 1; i_1++)
        {
            int2 o_1 = int2(i_1, j_1);
            int2 param_6 = p + o_1;
            uint2 d_1 = id_at(param_6);
            bool _614 = d_1.x == 0u;
            bool _641;
            if (!_614)
            {
                bool _620 = c.y == 1u;
                bool _626;
                if (_620)
                {
                    _626 = d_1.y == 1u;
                }
                else
                {
                    _626 = _620;
                }
                bool _639;
                if (!_626)
                {
                    uint param_7 = c.x;
                    int2 param_8 = o_1;
                    _639 = d_1.x == shift_id(param_7, param_8);
                }
                else
                {
                    _639 = _626;
                }
                _641 = !_639;
            }
            else
            {
                _641 = _614;
            }
            if (_641)
            {
                continue;
            }
            uint param_9 = d_1.x;
            float3 want = orig(param_9).xyz * ratio;
            int2 param_10 = p + o_1;
            float3 e = abs(unveiled(param_10) - want);
            miss += (max(e.x, max(e.y, e.z)) / ((max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f) + (0.300000011920928955078125f * (1.0f - u_lit.Load(int3(p + o_1, 0)).w))));
            m += 1.0f;
        }
    }
    float _704;
    if (c.y == 1u)
    {
        int2 param_11 = p;
        _704 = water_part(param_11);
    }
    else
    {
        _704 = 0.0f;
    }
    float part = _704;
    miss *= lerp(1.0f, 0.449999988079071044921875f, part);
    bool alone = true;
    for (int j_2 = -1; j_2 <= 1; j_2++)
    {
        for (int i_2 = -1; i_2 <= 1; i_2++)
        {
            int2 param_12 = p + int2(i_2, j_2);
            uint d_2 = id_at(param_12).x;
            bool _745 = d_2 != 0u;
            bool _759;
            if (_745)
            {
                uint param_13 = d_2;
                int2 param_14 = -int2(i_2, j_2);
                _759 = shift_id(param_13, param_14) != c.x;
            }
            else
            {
                _759 = _745;
            }
            if (_759)
            {
                alone = false;
            }
        }
    }
    if (alone)
    {
        ratio.x = -ratio.x;
    }
    frag = float4(ratio, (1.0f - smoothstep(0.1599999964237213134765625f, 0.319999992847442626953125f, miss / m)) + (2.0f * floor((part * 15.0f) + 0.5f)));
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
