cbuffer HdUniforms : register(b0, space3)
{
    int4 _45_u_size : packoffset(c0);
    float4 _45_u_world : packoffset(c1);
    float4 _45_u_veil : packoffset(c2);
};

Texture2D<uint4> u_id : register(t0, space2);
SamplerState _u_id_sampler : register(s0, space2);
Texture2DArray<float4> u_orig : register(t1, space2);
SamplerState _u_orig_sampler : register(s1, space2);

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

uint id_at(int2 p)
{
    bool _26 = p.x < 0;
    bool _34;
    if (!_26)
    {
        _34 = p.y < 0;
    }
    else
    {
        _34 = _26;
    }
    bool _50;
    if (!_34)
    {
        _50 = p.x >= _45_u_size.x;
    }
    else
    {
        _50 = _34;
    }
    bool _59;
    if (!_50)
    {
        _59 = p.y >= _45_u_size.y;
    }
    else
    {
        _59 = _50;
    }
    if (_59)
    {
        return 0u;
    }
    return u_id.Load(int3(p, 0)).x;
}

uint shift_id(uint id, int2 o)
{
    int _80;
    if ((id >> uint(31)) != 0u)
    {
        _80 = -o.x;
    }
    else
    {
        _80 = o.x;
    }
    int sx = _80;
    return uint((int(id) + sx) + (o.y * 1024));
}

void frag_main()
{
    int2 p = int2(gl_FragCoord.xy);
    int2 param = p;
    uint c = id_at(param);
    if (c == 0u)
    {
        frag = 0.0f.xxxx;
        return;
    }
    float4 sum = 0.0f.xxxx;
    for (int j = -3; j <= 3; j++)
    {
        for (int i = -4; i <= 4; i++)
        {
            int2 o = int2(i * 3, j * 2);
            int2 param_1 = p + o;
            uint d = id_at(param_1);
            bool _158 = d == 0u;
            bool _179;
            if (!_158)
            {
                bool _168 = _45_u_world.w < 0.5f;
                bool _178;
                if (_168)
                {
                    uint param_2 = c;
                    int2 param_3 = o;
                    _178 = d != shift_id(param_2, param_3);
                }
                else
                {
                    _178 = _168;
                }
                _179 = _178;
            }
            else
            {
                _179 = _158;
            }
            if (_179)
            {
                continue;
            }
            float w = exp(((-float(o.x * o.x)) / 60.0f) - (float(o.y * o.y) / 15.0f));
            sum += (float4(u_orig.Load(int4(int3(int(d & 1023u), int((d >> uint(10)) & 1023u), int((d >> uint(20)) & 255u)), 0)).xyz, 1.0f) * w);
        }
    }
    frag = float4(sum.xyz / sum.w.xxx, 1.0f);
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
