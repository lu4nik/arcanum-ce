static const float4 _363[7] = { float4(11.0f, 7.0f, 0.550000011920928955078125f, 1.0f), float4(-8.0f, 13.0f, 0.430000007152557373046875f, 0.800000011920928955078125f), float4(5.0f, -17.0f, 0.37000000476837158203125f, 0.550000011920928955078125f), float4(37.0f, -21.0f, 1.2999999523162841796875f, 0.300000011920928955078125f), float4(-29.0f, -41.0f, 1.7000000476837158203125f, 0.25f), float4(67.0f, 53.0f, 2.400000095367431640625f, 0.119999997317790985107421875f), float4(-83.0f, 31.0f, 2.900000095367431640625f, 0.100000001490116119384765625f) };
static const float3 _633[9] = { 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx, 0.0f.xxx };

cbuffer HdUniforms : register(b0, space3)
{
    int4 _84_u_size : packoffset(c0);
    float4 _84_u_world : packoffset(c1);
    float4 _84_u_veil : packoffset(c2);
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
    bool _67 = p.x < 0;
    bool _75;
    if (!_67)
    {
        _75 = p.y < 0;
    }
    else
    {
        _75 = _67;
    }
    bool _89;
    if (!_75)
    {
        _89 = p.x >= _84_u_size.x;
    }
    else
    {
        _89 = _75;
    }
    bool _98;
    if (!_89)
    {
        _98 = p.y >= _84_u_size.y;
    }
    else
    {
        _98 = _89;
    }
    if (_98)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

uint water_kind(int2 p)
{
    bool _418 = p.x < 0;
    bool _425;
    if (!_418)
    {
        _425 = p.y < 0;
    }
    else
    {
        _425 = _418;
    }
    bool _434;
    if (!_425)
    {
        _434 = p.x >= _84_u_size.x;
    }
    else
    {
        _434 = _425;
    }
    bool _443;
    if (!_434)
    {
        _443 = p.y >= _84_u_size.y;
    }
    else
    {
        _443 = _434;
    }
    if (_443)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _455 = d.x == 0u;
    bool _463;
    if (!_455)
    {
        _463 = (d.y & 65535u) != 1u;
    }
    else
    {
        _463 = _455;
    }
    if (_463)
    {
        return 0u;
    }
    uint bits = (d.y >> uint(16)) & 3u;
    return ((bits & 1u) != 0u) ? 1u : bits;
}

uint shift_id(uint id, int2 o)
{
    int _124;
    if ((id >> uint(31)) != 0u)
    {
        _124 = -o.x;
    }
    else
    {
        _124 = o.x;
    }
    int sx = _124;
    return uint((int(id) + sx) + (o.y * 1024));
}

float4 orig(uint id)
{
    return u_orig.Load(int4(int3(int(id & 1023u), int((id >> uint(10)) & 1023u), int((id >> uint(20)) & 255u)), 0));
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
    float2 param = (wp + float2(_84_u_world.z * 9.0f, _84_u_world.z * 4.0f)) / 256.0f.xx;
    float param_1 = 16.0f;
    float gust = 0.3499999940395355224609375f + (0.64999997615814208984375f * wave_noise(param, param_1));
    for (int i = 0; i < 7; i++)
    {
        float2 k = _363[i].xy * 0.001533980830572545528411865234375f;
        grad += (k * ((_363[i].w * ((i < 3) ? 1.0f : gust)) * cos(dot(k, wp) - (_84_u_world.z * _363[i].z))));
    }
    return clamp(float2(grad.x, grad.y * 2.0f) * 120.0f, (-2.5f).xx, 2.5f.xx);
}

float3 moved_at(int2 p, uint id)
{
    int2 param = p;
    uint kind = water_kind(param);
    if (kind == 0u)
    {
        uint param_1 = id;
        return orig(param_1).xyz;
    }
    float2 param_2 = float2(p) + _84_u_world.xy;
    float2 d = water_shift(param_2);
    int2 param_3 = p + int2(floor(d + 0.5f.xx));
    if (water_kind(param_3) != kind)
    {
        uint param_4 = id;
        return orig(param_4).xyz;
    }
    float2 at = float2(p) + d;
    int2 i0 = int2(floor(at));
    float2 f = at - float2(i0);
    float3 sum = 0.0f.xxx;
    float n = 0.0f;
    float _568;
    float _581;
    for (int k = 0; k < 4; k++)
    {
        int2 t = i0 + int2(k & 1, k >> 1);
        int2 param_5 = t;
        if (water_kind(param_5) != kind)
        {
            continue;
        }
        if ((k & 1) != 0)
        {
            _568 = f.x;
        }
        else
        {
            _568 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _581 = f.y;
        }
        else
        {
            _581 = 1.0f - f.y;
        }
        float w = _568 * _581;
        int2 param_6 = t;
        uint param_7 = id_at(param_6).x;
        sum += (orig(param_7).xyz * w);
        n += w;
    }
    float3 _611;
    if (n > 0.00999999977648258209228515625f)
    {
        _611 = sum / n.xxx;
    }
    else
    {
        uint param_8 = id;
        _611 = orig(param_8).xyz;
    }
    return _611;
}

float3 unveiled(int2 p)
{
    float4 l = u_lit.Load(int3(p, 0));
    return max(l.xyz - (_84_u_veil.xyz * (1.0f - l.w)), 0.0f.xxx);
}

float4 compare(int2 p, uint2 c, bool moved)
{
    float3 lit = 0.0f.xxx;
    float3 base = 0.0f.xxx;
    float n = 0.0f;
    float3 pic[9] = _633;
    float3 _696;
    for (int j = -2; j <= 2; j++)
    {
        for (int i = -2; i <= 2; i++)
        {
            int2 o = int2(i, j);
            int2 param = p + o;
            uint2 d = id_at(param);
            bool _663 = d.x == 0u;
            bool _690;
            if (!_663)
            {
                bool _669 = c.y == 1u;
                bool _675;
                if (_669)
                {
                    _675 = d.y == 1u;
                }
                else
                {
                    _675 = _669;
                }
                bool _688;
                if (!_675)
                {
                    uint param_1 = c.x;
                    int2 param_2 = o;
                    _688 = d.x == shift_id(param_1, param_2);
                }
                else
                {
                    _688 = _675;
                }
                _690 = !_688;
            }
            else
            {
                _690 = _663;
            }
            if (_690)
            {
                continue;
            }
            if (moved)
            {
                int2 param_3 = p + o;
                uint param_4 = d.x;
                _696 = moved_at(param_3, param_4);
            }
            else
            {
                uint param_5 = d.x;
                _696 = orig(param_5).xyz;
            }
            float3 b = _696;
            bool _716 = abs(i) < 2;
            bool _722;
            if (_716)
            {
                _722 = abs(j) < 2;
            }
            else
            {
                _722 = _716;
            }
            if (_722)
            {
                pic[(((j + 1) * 3) + i) + 1] = b;
            }
            float w = exp((-0.3499999940395355224609375f) * float((i * i) + (j * j)));
            int2 param_6 = p + o;
            lit += (unveiled(param_6) * w);
            base += (b * w);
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
            int2 param_7 = p + o_1;
            uint2 d_1 = id_at(param_7);
            bool _813 = d_1.x == 0u;
            bool _840;
            if (!_813)
            {
                bool _819 = c.y == 1u;
                bool _825;
                if (_819)
                {
                    _825 = d_1.y == 1u;
                }
                else
                {
                    _825 = _819;
                }
                bool _838;
                if (!_825)
                {
                    uint param_8 = c.x;
                    int2 param_9 = o_1;
                    _838 = d_1.x == shift_id(param_8, param_9);
                }
                else
                {
                    _838 = _825;
                }
                _840 = !_838;
            }
            else
            {
                _840 = _813;
            }
            if (_840)
            {
                continue;
            }
            float3 want = pic[(((j_1 + 1) * 3) + i_1) + 1] * ratio;
            int2 param_10 = p + o_1;
            float3 e = abs(unveiled(param_10) - want);
            miss += (max(e.x, max(e.y, e.z)) / ((max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f) + (0.300000011920928955078125f * (1.0f - u_lit.Load(int3(p + o_1, 0)).w))));
            m += 1.0f;
        }
    }
    return float4(ratio, miss / m);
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
    uint _934;
    if (c.y == 1u)
    {
        int2 param_1 = p;
        _934 = water_kind(param_1);
    }
    else
    {
        _934 = 0u;
    }
    uint kind = _934;
    int2 param_2 = p;
    uint2 param_3 = c;
    bool param_4 = kind == 1u;
    float4 r = compare(param_2, param_3, param_4);
    float moved = (kind == 1u) ? 2.0f : 0.0f;
    if (kind == 2u)
    {
        int2 param_5 = p;
        uint2 param_6 = c;
        bool param_7 = true;
        float4 r2 = compare(param_5, param_6, param_7);
        if (r2.w < r.w)
        {
            r = r2;
            moved = 2.0f;
        }
    }
    if (moved > 0.0f)
    {
        r.w *= 0.449999988079071044921875f;
    }
    else
    {
        if (kind != 0u)
        {
            r.w *= 0.699999988079071044921875f;
        }
    }
    frag = float4(r.xyz, (1.0f - smoothstep(0.1599999964237213134765625f, 0.319999992847442626953125f, r.w)) + moved);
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
