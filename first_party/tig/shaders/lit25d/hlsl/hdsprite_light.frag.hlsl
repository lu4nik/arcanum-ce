cbuffer HdUniforms : register(b0, space3)
{
    int4 _55_u_size : packoffset(c0);
    float4 _55_u_world : packoffset(c1);
    float4 _55_u_veil : packoffset(c2);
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
    bool _38 = p.x < 0;
    bool _46;
    if (!_38)
    {
        _46 = p.y < 0;
    }
    else
    {
        _46 = _38;
    }
    bool _60;
    if (!_46)
    {
        _60 = p.x >= _55_u_size.x;
    }
    else
    {
        _60 = _46;
    }
    bool _69;
    if (!_60)
    {
        _69 = p.y >= _55_u_size.y;
    }
    else
    {
        _69 = _60;
    }
    if (_69)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

uint shift_id(uint id, int2 o)
{
    int _95;
    if ((id >> uint(31)) != 0u)
    {
        _95 = -o.x;
    }
    else
    {
        _95 = o.x;
    }
    int sx = _95;
    return uint((int(id) + sx) + (o.y * 1024));
}

float3 unveiled(int2 p)
{
    float4 l = u_lit.Load(int3(p, 0));
    return max(l.xyz - (_55_u_veil.xyz * (1.0f - l.w)), 0.0f.xxx);
}

float4 orig(uint id)
{
    return u_orig.Load(int4(int3(int(id & 1023u), int((id >> uint(10)) & 1023u), int((id >> uint(20)) & 255u)), 0));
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
            bool _228 = d.x == 0u;
            bool _255;
            if (!_228)
            {
                bool _234 = c.y == 1u;
                bool _240;
                if (_234)
                {
                    _240 = d.y == 1u;
                }
                else
                {
                    _240 = _234;
                }
                bool _253;
                if (!_240)
                {
                    uint param_2 = c.x;
                    int2 param_3 = o;
                    _253 = d.x == shift_id(param_2, param_3);
                }
                else
                {
                    _253 = _240;
                }
                _255 = !_253;
            }
            else
            {
                _255 = _228;
            }
            if (_255)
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
            bool _345 = d_1.x == 0u;
            bool _372;
            if (!_345)
            {
                bool _351 = c.y == 1u;
                bool _357;
                if (_351)
                {
                    _357 = d_1.y == 1u;
                }
                else
                {
                    _357 = _351;
                }
                bool _370;
                if (!_357)
                {
                    uint param_7 = c.x;
                    int2 param_8 = o_1;
                    _370 = d_1.x == shift_id(param_7, param_8);
                }
                else
                {
                    _370 = _357;
                }
                _372 = !_370;
            }
            else
            {
                _372 = _345;
            }
            if (_372)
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
    bool _434 = c.y == 1u;
    bool _446;
    if (_434)
    {
        _446 = ((u_id.Load(int3(p, 0)).y >> uint(16)) & 3u) != 0u;
    }
    else
    {
        _446 = _434;
    }
    if (_446)
    {
        miss *= 0.699999988079071044921875f;
    }
    frag = float4(ratio, 1.0f - smoothstep(0.1599999964237213134765625f, 0.319999992847442626953125f, miss / m));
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
