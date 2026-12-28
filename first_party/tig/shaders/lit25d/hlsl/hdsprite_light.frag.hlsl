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
    float bb = 0.0f;
    float bl = 0.0f;
    float n = 0.0f;
    for (int j = -2; j <= 2; j++)
    {
        for (int i = -2; i <= 2; i++)
        {
            int2 o = int2(i, j);
            int2 param_1 = p + o;
            uint2 d = id_at(param_1);
            bool _196 = d.x == 0u;
            bool _223;
            if (!_196)
            {
                bool _202 = c.y == 1u;
                bool _208;
                if (_202)
                {
                    _208 = d.y == 1u;
                }
                else
                {
                    _208 = _202;
                }
                bool _221;
                if (!_208)
                {
                    uint param_2 = c.x;
                    int2 param_3 = o;
                    _221 = d.x == shift_id(param_2, param_3);
                }
                else
                {
                    _221 = _208;
                }
                _223 = !_221;
            }
            else
            {
                _223 = _196;
            }
            if (_223)
            {
                continue;
            }
            float w = exp((-0.3499999940395355224609375f) * float((i * i) + (j * j)));
            float3 l = u_lit.Load(int3(p + o, 0)).xyz;
            uint param_4 = d.x;
            float3 b = orig(param_4).xyz;
            lit += (l * w);
            base += (b * w);
            bb += (w * dot(b, b));
            bl += (w * dot(b, l));
            n += w;
        }
    }
    float3 ratio = clamp((lit + (0.0040000001899898052215576171875f * n).xxx) / (base + (0.0040000001899898052215576171875f * n).xxx), 0.0f.xxx, 4.0f.xxx);
    float even = dot(ratio, 0.3333333432674407958984375f.xxx);
    float gain = (((bl / n) - (dot(base, lit) / (n * n))) + (0.00039999998989515006542205810546875f * even)) / (((bb / n) - (dot(base, base) / (n * n))) + 0.00039999998989515006542205810546875f);
    float3 veil = (lit - (base * gain)) / n.xxx;
    bool _355 = gain > (0.300000011920928955078125f * even);
    bool _369;
    if (_355)
    {
        _369 = min(veil.x, min(veil.y, veil.z)) > (-0.0199999995529651641845703125f);
    }
    else
    {
        _369 = _355;
    }
    bool veiled = _369;
    float miss = 0.0f;
    float miss2 = 0.0f;
    float m = 0.0f;
    for (int j_1 = -1; j_1 <= 1; j_1++)
    {
        for (int i_1 = -1; i_1 <= 1; i_1++)
        {
            int2 o_1 = int2(i_1, j_1);
            int2 param_5 = p + o_1;
            uint2 d_1 = id_at(param_5);
            bool _402 = d_1.x == 0u;
            bool _429;
            if (!_402)
            {
                bool _408 = c.y == 1u;
                bool _414;
                if (_408)
                {
                    _414 = d_1.y == 1u;
                }
                else
                {
                    _414 = _408;
                }
                bool _427;
                if (!_414)
                {
                    uint param_6 = c.x;
                    int2 param_7 = o_1;
                    _427 = d_1.x == shift_id(param_6, param_7);
                }
                else
                {
                    _427 = _414;
                }
                _429 = !_427;
            }
            else
            {
                _429 = _402;
            }
            if (_429)
            {
                continue;
            }
            uint param_8 = d_1.x;
            float3 want = orig(param_8).xyz * ratio;
            float3 l_1 = u_lit.Load(int3(p + o_1, 0)).xyz;
            float3 e = abs(l_1 - want);
            miss += (max(e.x, max(e.y, e.z)) / (max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f));
            uint param_9 = d_1.x;
            want = max((orig(param_9).xyz * gain) + veil, 0.0f.xxx);
            e = abs(l_1 - want);
            miss2 += (max(e.x, max(e.y, e.z)) / (max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f));
            m += 1.0f;
        }
    }
    if (veiled)
    {
        miss = min(miss, miss2);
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
