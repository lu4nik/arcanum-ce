cbuffer HdUniforms : register(b0, space3)
{
    int4 _50_u_size : packoffset(c0);
    float4 _50_u_world : packoffset(c1);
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
    bool _33 = p.x < 0;
    bool _41;
    if (!_33)
    {
        _41 = p.y < 0;
    }
    else
    {
        _41 = _33;
    }
    bool _55;
    if (!_41)
    {
        _55 = p.x >= _50_u_size.x;
    }
    else
    {
        _55 = _41;
    }
    bool _64;
    if (!_55)
    {
        _64 = p.y >= _50_u_size.y;
    }
    else
    {
        _64 = _55;
    }
    if (_64)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

uint shift_id(uint id, int2 o)
{
    int _90;
    if ((id >> uint(31)) != 0u)
    {
        _90 = -o.x;
    }
    else
    {
        _90 = o.x;
    }
    int sx = _90;
    return uint((int(id) + sx) + (o.y * 1024));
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
            bool _198 = d.x == 0u;
            bool _225;
            if (!_198)
            {
                bool _204 = c.y == 1u;
                bool _210;
                if (_204)
                {
                    _210 = d.y == 1u;
                }
                else
                {
                    _210 = _204;
                }
                bool _223;
                if (!_210)
                {
                    uint param_2 = c.x;
                    int2 param_3 = o;
                    _223 = d.x == shift_id(param_2, param_3);
                }
                else
                {
                    _223 = _210;
                }
                _225 = !_223;
            }
            else
            {
                _225 = _198;
            }
            if (_225)
            {
                continue;
            }
            float w = exp((-0.3499999940395355224609375f) * float((i * i) + (j * j)));
            lit += (u_lit.Load(int3(p + o, 0)).xyz * w);
            uint param_4 = d.x;
            base += (orig(param_4).xyz * w);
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
            int2 param_5 = p + o_1;
            uint2 d_1 = id_at(param_5);
            bool _321 = d_1.x == 0u;
            bool _348;
            if (!_321)
            {
                bool _327 = c.y == 1u;
                bool _333;
                if (_327)
                {
                    _333 = d_1.y == 1u;
                }
                else
                {
                    _333 = _327;
                }
                bool _346;
                if (!_333)
                {
                    uint param_6 = c.x;
                    int2 param_7 = o_1;
                    _346 = d_1.x == shift_id(param_6, param_7);
                }
                else
                {
                    _346 = _333;
                }
                _348 = !_346;
            }
            else
            {
                _348 = _321;
            }
            if (_348)
            {
                continue;
            }
            uint param_8 = d_1.x;
            float3 want = orig(param_8).xyz * ratio;
            float3 e = abs(u_lit.Load(int3(p + o_1, 0)).xyz - want);
            miss += (max(e.x, max(e.y, e.z)) / (max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f));
            m += 1.0f;
        }
    }
    bool _401 = c.y == 1u;
    bool _414;
    if (_401)
    {
        _414 = ((u_id.Load(int3(p, 0)).y >> uint(16)) & 3u) != 0u;
    }
    else
    {
        _414 = _401;
    }
    if (_414)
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
