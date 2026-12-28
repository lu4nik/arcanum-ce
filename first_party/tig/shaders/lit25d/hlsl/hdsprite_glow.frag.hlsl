cbuffer HdUniforms : register(b0, space3)
{
    int4 _31_u_size : packoffset(c0);
    float4 _31_u_world : packoffset(c1);
    float4 _31_u_veil : packoffset(c2);
    float4 _31_u_lamp[16] : packoffset(c3);
    float4 _31_u_num : packoffset(c19);
    float4 _31_u_flame[32] : packoffset(c20);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2D<float4> u_src : register(t0, space2);
SamplerState _u_src_sampler : register(s0, space2);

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

void frag_main()
{
    int2 q = int2(gl_FragCoord.xy);
    float3 sum = 0.0f.xxx;
    if (_31_u_size.z == 0)
    {
        float2 mid = (float2(q) * 4.0f) + 2.0f.xx;
        for (int i = 0; i < int(_31_u_num.x); i++)
        {
            float4 f = _31_u_flame[i];
            float2 far = abs(mid - f.xy);
            if (max(far.x, far.y) > (f.w + 3.0f))
            {
                continue;
            }
            float3 own = 0.0f.xxx;
            for (int k = 0; k < 16; k++)
            {
                int2 p = (q * int2(4, 4)) + int2(k & 3, k >> 2);
                bool _120 = p.x >= _31_u_size.x;
                bool _129;
                if (!_120)
                {
                    _129 = p.y >= _31_u_size.y;
                }
                else
                {
                    _129 = _120;
                }
                if (_129)
                {
                    continue;
                }
                if ((u_id.Load(int3(p, 0)).y & 65535u) == 0u)
                {
                    continue;
                }
                float3 c = u_src.Load(int3(p, 0)).xyz;
                float d = length((float2(p) + 0.5f.xx) - f.xy);
                float top = max(c.x, max(c.y, c.z));
                float fire = smoothstep(0.180000007152557373046875f, 0.4000000059604644775390625f, c.x - c.z);
                float near = 1.0f - smoothstep(12.0f, 20.0f, d);
                c *= lerp(1.0f.xxx, float3(1.0f, 0.7400000095367431640625f, 0.5f), fire.xxx);
                own += (((c * smoothstep(0.60000002384185791015625f, 0.89999997615814208984375f, top)) * max(fire, near)) * (1.0f - smoothstep(f.w * 0.699999988079071044921875f, f.w, d)));
            }
            sum = max(sum, (own * f.z) / 16.0f.xxx);
        }
    }
    else
    {
        int2 size = (_31_u_size.xy + int2(3, 3)) / int2(4, 4);
        bool2 _255 = (_31_u_size.z == 1).xx;
        int2 way = int2(_255.x ? int2(1, 0).x : int2(0, 1).x, _255.y ? int2(1, 0).y : int2(0, 1).y);
        float s = float(_31_u_size.w) / 3.0f;
        float n = 0.0f;
        int _266 = -_31_u_size.w;
        for (int i_1 = _266; i_1 <= _31_u_size.w; i_1++)
        {
            float w = exp((-float(i_1 * i_1)) / ((2.0f * s) * s)) - 0.010999999940395355224609375f;
            n += w;
            int2 p_1 = q + (way * i_1.xx);
            bool _303 = any(bool2(p_1.x < int2(0, 0).x, p_1.y < int2(0, 0).y));
            bool _311;
            if (!_303)
            {
                _311 = any(bool2(p_1.x >= size.x, p_1.y >= size.y));
            }
            else
            {
                _311 = _303;
            }
            if (_311)
            {
                continue;
            }
            sum += (u_src.Load(int3(p_1, 0)).xyz * w);
        }
        sum /= n.xxx;
    }
    frag = float4(sum, 1.0f);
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
