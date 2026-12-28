cbuffer HdUniforms : register(b0, space3)
{
    int4 _50_u_size : packoffset(c0);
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
    return u_id.Load(int3(p, 0)).xy;
}

uint shift_id(uint id, int2 o)
{
    int _86;
    if ((id >> uint(31)) != 0u)
    {
        _86 = -o.x;
    }
    else
    {
        _86 = o.x;
    }
    int sx = _86;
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
            bool _194 = d.x == 0u;
            bool _221;
            if (!_194)
            {
                bool _200 = c.y == 1u;
                bool _206;
                if (_200)
                {
                    _206 = d.y == 1u;
                }
                else
                {
                    _206 = _200;
                }
                bool _219;
                if (!_206)
                {
                    uint param_2 = c.x;
                    int2 param_3 = o;
                    _219 = d.x == shift_id(param_2, param_3);
                }
                else
                {
                    _219 = _206;
                }
                _221 = !_219;
            }
            else
            {
                _221 = _194;
            }
            if (_221)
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
            bool _317 = d_1.x == 0u;
            bool _344;
            if (!_317)
            {
                bool _323 = c.y == 1u;
                bool _329;
                if (_323)
                {
                    _329 = d_1.y == 1u;
                }
                else
                {
                    _329 = _323;
                }
                bool _342;
                if (!_329)
                {
                    uint param_6 = c.x;
                    int2 param_7 = o_1;
                    _342 = d_1.x == shift_id(param_6, param_7);
                }
                else
                {
                    _342 = _329;
                }
                _344 = !_342;
            }
            else
            {
                _344 = _317;
            }
            if (_344)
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
