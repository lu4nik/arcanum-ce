cbuffer HdUniforms : register(b0, space3)
{
    int4 _51_u_size : packoffset(c0);
    float4 _51_u_world : packoffset(c1);
    float4 _51_u_veil : packoffset(c2);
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

uint2 id_at(int2 p)
{
    bool _32 = p.x < 0;
    bool _40;
    if (!_32)
    {
        _40 = p.y < 0;
    }
    else
    {
        _40 = _32;
    }
    bool _56;
    if (!_40)
    {
        _56 = p.x >= _51_u_size.x;
    }
    else
    {
        _56 = _40;
    }
    bool _65;
    if (!_56)
    {
        _65 = p.y >= _51_u_size.y;
    }
    else
    {
        _65 = _56;
    }
    if (_65)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy;
}

bool ground(uint2 d)
{
    bool _84 = d.x != 0u;
    bool _92;
    if (_84)
    {
        _92 = (d.y & 65535u) == 1u;
    }
    else
    {
        _92 = _84;
    }
    bool _102;
    if (_92)
    {
        _102 = ((d.y >> uint(16)) & 4u) != 0u;
    }
    else
    {
        _102 = _92;
    }
    return _102;
}

uint shift_id(uint id, int2 o)
{
    int _110;
    if ((id >> uint(31)) != 0u)
    {
        _110 = -o.x;
    }
    else
    {
        _110 = o.x;
    }
    int sx = _110;
    return uint((int(id) + sx) + (o.y * 1024));
}

void frag_main()
{
    int2 p = int2(gl_FragCoord.xy);
    int2 param = p;
    uint2 c = id_at(param);
    uint2 param_1 = c;
    if (!ground(param_1))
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
            int2 param_2 = p + o;
            uint2 d = id_at(param_2);
            uint2 param_3 = d;
            bool _192 = !ground(param_3);
            bool _215;
            if (!_192)
            {
                bool _202 = _51_u_world.w < 0.5f;
                bool _214;
                if (_202)
                {
                    uint param_4 = c.x;
                    int2 param_5 = o;
                    _214 = d.x != shift_id(param_4, param_5);
                }
                else
                {
                    _214 = _202;
                }
                _215 = _214;
            }
            else
            {
                _215 = _192;
            }
            if (_215)
            {
                continue;
            }
            float w = exp(((-float(o.x * o.x)) / 60.0f) - (float(o.y * o.y) / 15.0f));
            sum += (float4(u_orig.Load(int4(int3(int(d.x & 1023u), int((d.x >> uint(10)) & 1023u), int((d.x >> uint(20)) & 255u)), 0)).xyz, 1.0f) * w);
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
