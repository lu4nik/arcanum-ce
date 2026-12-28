cbuffer HdUniforms : register(b0, space3)
{
    int4 _55_u_size : packoffset(c0);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2DArray<float4> u_hd : register(t3, space2);
SamplerState _u_hd_sampler : register(s3, space2);
Texture2D<float4> u_up : register(t0, space2);
SamplerState _u_up_sampler : register(s0, space2);
Texture2D<float4> u_ratio : register(t2, space2);
SamplerState _u_ratio_sampler : register(s2, space2);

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
    return u_id.Load(int3(p, 0)).xy;
}

float4 hd(uint id, int2 sub)
{
    int _117;
    if ((id >> uint(31)) != 0u)
    {
        _117 = 2 - sub.x;
    }
    else
    {
        _117 = sub.x;
    }
    int hx = _117;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint shift_id(uint id, int2 o)
{
    int _91;
    if ((id >> uint(31)) != 0u)
    {
        _91 = -o.x;
    }
    else
    {
        _91 = o.x;
    }
    int sx = _91;
    return uint((int(id) + sx) + (o.y * 1024));
}

bool solid(uint id)
{
    uint param = id;
    int2 param_1 = int2(1, 1);
    return (int((hd(param, param_1).w * 255.0f) + 0.5f) & 1) != 0;
}

void frag_main()
{
    int2 p3 = int2(gl_FragCoord.xy);
    int2 p = p3 / int2(3, 3);
    int2 sub = p3 - (p * int2(3, 3));
    float3 up = u_up.Load(int3(p3, 0)).xyz;
    int2 param = p;
    uint2 c = id_at(param);
    if (c.y == 0u)
    {
        frag = float4(up, 1.0f);
        return;
    }
    float4 own = 0.0f.xxxx;
    if (c.x != 0u)
    {
        uint param_1 = c.x;
        int2 param_2 = sub;
        own = hd(param_1, param_2);
        float2 f = ((float2(sub) + 0.5f.xx) / 3.0f.xx) - 0.5f.xx;
        int2 s = int2((f.x < 0.0f) ? (-1) : 1, (f.y < 0.0f) ? (-1) : 1);
        float2 a = abs(f);
        float4 sum = 0.0f.xxxx;
        float n = 0.0f;
        float _334;
        float _347;
        for (int k = 0; k < 4; k++)
        {
            int2 o = int2((k & 1) * s.x, (k >> 1) * s.y);
            int2 param_3 = p + o;
            uint2 d = id_at(param_3);
            bool _299 = d.x == 0u;
            bool _326;
            if (!_299)
            {
                bool _305 = c.y == 1u;
                bool _311;
                if (_305)
                {
                    _311 = d.y == 1u;
                }
                else
                {
                    _311 = _305;
                }
                bool _324;
                if (!_311)
                {
                    uint param_4 = c.x;
                    int2 param_5 = o;
                    _324 = d.x == shift_id(param_4, param_5);
                }
                else
                {
                    _324 = _311;
                }
                _326 = !_324;
            }
            else
            {
                _326 = _299;
            }
            if (_326)
            {
                continue;
            }
            if ((k & 1) != 0)
            {
                _334 = a.x;
            }
            else
            {
                _334 = 1.0f - a.x;
            }
            if ((k >> 1) != 0)
            {
                _347 = a.y;
            }
            else
            {
                _347 = 1.0f - a.y;
            }
            float w = _334 * _347;
            sum += (u_ratio.Load(int3(p + o, 0)) * w);
            n += w;
        }
        sum /= n.xxxx;
        own = float4(lerp(up, clamp(own.xyz * sum.xyz, 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _518;
    for (int j = -1; j <= 1; j++)
    {
        for (int i = -1; i <= 1; i++)
        {
            int2 o_1 = int2(i, j);
            int2 param_6 = p + o_1;
            uint2 d_1 = id_at(param_6);
            if (d_1.x == 0u)
            {
                continue;
            }
            uint param_7 = d_1.x;
            int2 param_8 = -o_1;
            uint here = shift_id(param_7, param_8);
            if (here == c.x)
            {
                continue;
            }
            bool over = d_1.y > c.y;
            if (c.x != 0u)
            {
                uint param_9 = here;
                if (solid(param_9))
                {
                    over = false;
                }
                else
                {
                    uint param_10 = c.x;
                    int2 param_11 = o_1;
                    uint param_12 = shift_id(param_10, param_11);
                    if (solid(param_12))
                    {
                        over = true;
                    }
                }
            }
            bool _494;
            if (over)
            {
                bool _485 = front.w == 0.0f;
                bool _493;
                if (!_485)
                {
                    _493 = d_1.y > front_order;
                }
                else
                {
                    _493 = _485;
                }
                _494 = _493;
            }
            else
            {
                _494 = over;
            }
            bool is_front = _494;
            bool _496 = !is_front;
            bool _505;
            if (_496)
            {
                _505 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _505 = _496;
            }
            if (_505)
            {
                continue;
            }
            uint param_13 = here;
            int2 param_14 = sub;
            float4 h = hd(param_13, param_14);
            if (is_front)
            {
                _518 = 0.0199999995529651641845703125f;
            }
            else
            {
                _518 = back.w;
            }
            if (h.w <= _518)
            {
                continue;
            }
            float4 r = u_ratio.Load(int3(p + o_1, 0));
            h = float4(clamp(h.xyz * r.xyz, 0.0f.xxx, 1.0f.xxx), h.w * r.w);
            if (is_front)
            {
                front = h;
                front_order = d_1.y;
            }
            else
            {
                back = h;
            }
        }
    }
    float3 res = up;
    if (c.x != 0u)
    {
        res = lerp(res, back.xyz, back.w.xxx);
        res = lerp(res, own.xyz, own.w.xxx);
    }
    res = lerp(res, front.xyz, front.w.xxx);
    frag = float4(res, 1.0f);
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
