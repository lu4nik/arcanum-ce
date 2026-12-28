cbuffer LitUniforms : register(b0, space3)
{
    int4 _55_u_rect : packoffset(c0);
    float4 _55_u_sundir : packoffset(c1);
    float4 _55_u_grade : packoffset(c2);
    float4 _55_u_params : packoffset(c3);
    int4 _55_u_iparams : packoffset(c4);
    float4 _55_u_hd : packoffset(c5);
    float4 _55_u_lpos[64] : packoffset(c6);
    float4 _55_u_lcol[64] : packoffset(c70);
    float4 _55_u_weather : packoffset(c134);
};

Texture2D<uint4> u_gbuf : register(t2, space2);
SamplerState _u_gbuf_sampler : register(s2, space2);
Texture2DArray<float4> u_atlas : register(t3, space2);
SamplerState _u_atlas_sampler : register(s3, space2);
Texture2D<float4> u_up : register(t0, space2);
SamplerState _u_up_sampler : register(s0, space2);
Texture2D<float4> u_lit : register(t1, space2);
SamplerState _u_lit_sampler : register(s1, space2);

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

uint3 spvTextureSize(Texture2DArray<float4> Tex, uint Level, out uint Param)
{
    uint3 ret;
    Tex.GetDimensions(Level, ret.x, ret.y, ret.z, Param);
    return ret;
}

uint code_at(int2 q)
{
    bool _35 = q.x < 0;
    bool _43;
    if (!_35)
    {
        _43 = q.y < 0;
    }
    else
    {
        _43 = _35;
    }
    bool _61;
    if (!_43)
    {
        _61 = q.x >= _55_u_rect.z;
    }
    else
    {
        _61 = _43;
    }
    bool _71;
    if (!_61)
    {
        _71 = q.y >= _55_u_rect.w;
    }
    else
    {
        _71 = _61;
    }
    if (_71)
    {
        return 4294967295u;
    }
    return u_gbuf.Load(int3(q, 0)).x & 16777215u;
}

float4 atlas_hd(float2 uv, float layer)
{
    uint _98_dummy_parameter;
    float h = float(int3(spvTextureSize(u_atlas, uint(0), _98_dummy_parameter)).y) * 0.5f;
    float v = clamp(uv.y * h, 0.5f, h - 0.5f) / (2.0f * h);
    return u_atlas.Sample(_u_atlas_sampler, float3(uv.x, v, layer));
}

float4 atlas_orig(int2 t, float layer)
{
    bool _127 = t.x < 0;
    bool _134;
    if (!_127)
    {
        _134 = t.y < 0;
    }
    else
    {
        _134 = _127;
    }
    bool _142;
    if (!_134)
    {
        _142 = t.x >= 78;
    }
    else
    {
        _142 = _134;
    }
    bool _150;
    if (!_142)
    {
        _150 = t.y >= 40;
    }
    else
    {
        _150 = _142;
    }
    if (_150)
    {
        return 0.0f.xxxx;
    }
    uint _159_dummy_parameter;
    int2 sz = int3(spvTextureSize(u_atlas, uint(0), _159_dummy_parameter)).xy;
    int k = sz.x / 78;
    return u_atlas.Load(int4(int3((t.x * k) + (k / 2), ((sz.y / 2) + (t.y * k)) + (k / 2), int(layer)), 0));
}

void frag_main()
{
    int2 p3 = int2(gl_FragCoord.xy);
    float4 up = u_up.Load(int3(p3, 0));
    float scale = _55_u_hd.z;
    float2 p1f = (float2(p3) + 0.5f.xx) / scale.xx;
    int2 p1 = int2(p1f);
    int2 q = p1 - _55_u_rect.xy;
    int2 param = q;
    uint code = code_at(param);
    bool _237 = code == 4294967295u;
    bool _247;
    if (!_237)
    {
        _247 = ((code >> uint(16)) & 15u) != 0u;
    }
    else
    {
        _247 = _237;
    }
    bool _255;
    if (!_247)
    {
        _255 = (code & 65535u) == 0u;
    }
    else
    {
        _255 = _247;
    }
    if (_255)
    {
        frag = up;
        return;
    }
    for (int j = -1; j <= 1; j++)
    {
        for (int i = -1; i <= 1; i++)
        {
            int2 param_1 = q + int2(i, j);
            uint c = code_at(param_1);
            bool _289 = c == 4294967295u;
            bool _297;
            if (!_289)
            {
                _297 = ((c >> uint(16)) & 15u) != 0u;
            }
            else
            {
                _297 = _289;
            }
            bool _304;
            if (!_297)
            {
                _304 = (c & 65535u) == 0u;
            }
            else
            {
                _304 = _297;
            }
            if (_304)
            {
                frag = up;
                return;
            }
        }
    }
    float layer = float((code & 65535u) - 1u);
    float2 c0 = _55_u_hd.xy + float2(39.0f, 20.0f);
    float2 d = (float2(q) + frac(p1f)) - c0;
    float a = round(((d.x / 40.0f) + (d.y / 20.0f)) * 0.5f);
    float b = round(((d.y / 20.0f) - (d.x / 40.0f)) * 0.5f);
    float2 center = (c0 + (float2(40.0f, 20.0f) * a)) + (float2(-40.0f, 20.0f) * b);
    float2 local = ((float2(q) + frac(p1f)) - center) + float2(39.0f, 20.0f);
    float2 uv = local / float2(78.0f, 40.0f);
    bool _385 = any(bool2(uv.x < 0.0f.xx.x, uv.y < 0.0f.xx.y));
    bool _394;
    if (!_385)
    {
        _394 = any(bool2(uv.x > 1.0f.xx.x, uv.y > 1.0f.xx.y));
    }
    else
    {
        _394 = _385;
    }
    if (_394)
    {
        frag = up;
        return;
    }
    float2 param_2 = uv;
    float param_3 = layer;
    float4 hd = atlas_hd(param_2, param_3);
    if (hd.w < 0.5f)
    {
        frag = up;
        return;
    }
    int2 t0 = int2(floor(local));
    float3 lit = 0.0f.xxx;
    float3 base = 0.0f.xxx;
    float n = 0.0f;
    for (int j_1 = -2; j_1 <= 2; j_1++)
    {
        for (int i_1 = -2; i_1 <= 2; i_1++)
        {
            int2 o = int2(i_1, j_1);
            int2 param_4 = q + o;
            if (code_at(param_4) != code)
            {
                continue;
            }
            int2 param_5 = t0 + o;
            float param_6 = layer;
            float4 b_1 = atlas_orig(param_5, param_6);
            if (b_1.w < 0.5f)
            {
                continue;
            }
            float w = exp((-0.3499999940395355224609375f) * float((i_1 * i_1) + (j_1 * j_1)));
            lit += (u_lit.Load(int3(p1 + o, 0)).xyz * w);
            base += (b_1.xyz * w);
            n += w;
        }
    }
    if (n <= 0.0f)
    {
        frag = up;
        return;
    }
    float3 ratio = clamp((lit + (0.0040000001899898052215576171875f * n).xxx) / (base + (0.0040000001899898052215576171875f * n).xxx), 0.0f.xxx, 3.0f.xxx);
    float miss = 0.0f;
    float m = 0.0f;
    for (int j_2 = -1; j_2 <= 1; j_2++)
    {
        for (int i_2 = -1; i_2 <= 1; i_2++)
        {
            int2 o_1 = int2(i_2, j_2);
            int2 param_7 = t0 + o_1;
            float param_8 = layer;
            float4 b_2 = atlas_orig(param_7, param_8);
            if (b_2.w < 0.5f)
            {
                continue;
            }
            float3 want = b_2.xyz * ratio;
            float3 e = abs(u_lit.Load(int3(p1 + o_1, 0)).xyz - want);
            miss += (max(e.x, max(e.y, e.z)) / (max(want.x, max(want.y, want.z)) + 0.0599999986588954925537109375f));
            m += 1.0f;
        }
    }
    float keep = smoothstep(0.14000000059604644775390625f, 0.2800000011920928955078125f, miss / max(m, 1.0f));
    frag = float4(lerp(clamp(hd.xyz * ratio, 0.0f.xxx, 1.0f.xxx), up.xyz, keep.xxx), 1.0f);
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
