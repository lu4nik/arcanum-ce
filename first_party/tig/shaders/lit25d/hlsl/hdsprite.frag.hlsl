cbuffer HdUniforms : register(b0, space3)
{
    int4 _83_u_size : packoffset(c0);
    float4 _83_u_world : packoffset(c1);
    float4 _83_u_veil : packoffset(c2);
};

Texture2D<uint4> u_id : register(t1, space2);
SamplerState _u_id_sampler : register(s1, space2);
Texture2DArray<float4> u_hd : register(t3, space2);
SamplerState _u_hd_sampler : register(s3, space2);
Texture2D<float4> u_up : register(t0, space2);
SamplerState _u_up_sampler : register(s0, space2);
Texture2D<float4> u_ground_own : register(t4, space2);
SamplerState _u_ground_own_sampler : register(s4, space2);
Texture2D<float4> u_ground_all : register(t5, space2);
SamplerState _u_ground_all_sampler : register(s5, space2);
Texture2D<float4> u_ratio : register(t2, space2);
SamplerState _u_ratio_sampler : register(s2, space2);
Texture2D<float4> u_lit : register(t6, space2);
SamplerState _u_lit_sampler : register(s6, space2);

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
    bool _66 = p.x < 0;
    bool _74;
    if (!_66)
    {
        _74 = p.y < 0;
    }
    else
    {
        _74 = _66;
    }
    bool _88;
    if (!_74)
    {
        _88 = p.x >= _83_u_size.x;
    }
    else
    {
        _88 = _74;
    }
    bool _97;
    if (!_88)
    {
        _97 = p.y >= _83_u_size.y;
    }
    else
    {
        _97 = _88;
    }
    if (_97)
    {
        return uint2(0u, 0u);
    }
    return u_id.Load(int3(p, 0)).xy & uint2(4294967295u, 65535u);
}

float4 hd(uint id, int2 sub)
{
    int _149;
    if ((id >> uint(31)) != 0u)
    {
        _149 = 2 - sub.x;
    }
    else
    {
        _149 = sub.x;
    }
    int hx = _149;
    return u_hd.Load(int4(int3((int(id & 1023u) * 3) + hx, (int((id >> uint(10)) & 1023u) * 3) + sub.y, int((id >> uint(20)) & 255u)), 0));
}

uint ground_at(int2 p)
{
    bool _213 = p.x < 0;
    bool _220;
    if (!_213)
    {
        _220 = p.y < 0;
    }
    else
    {
        _220 = _213;
    }
    bool _229;
    if (!_220)
    {
        _229 = p.x >= _83_u_size.x;
    }
    else
    {
        _229 = _220;
    }
    bool _238;
    if (!_229)
    {
        _238 = p.y >= _83_u_size.y;
    }
    else
    {
        _238 = _229;
    }
    if (_238)
    {
        return 0u;
    }
    uint2 d = u_id.Load(int3(p, 0)).xy;
    bool _251 = d.x != 0u;
    bool _258;
    if (_251)
    {
        _258 = (d.y & 65535u) == 1u;
    }
    else
    {
        _258 = _251;
    }
    uint _259;
    if (_258)
    {
        _259 = d.y >> uint(16);
    }
    else
    {
        _259 = 0u;
    }
    return _259;
}

float hash(inout float2 c, float period)
{
    c = mod(c, period.xx);
    return frac(sin(dot(c, float2(127.09999847412109375f, 311.70001220703125f))) * 43758.546875f);
}

float _noise(float2 p, float period)
{
    float2 i = floor(p);
    float2 f = frac(p);
    f = (f * f) * (3.0f.xx - (f * 2.0f));
    float2 param = i;
    float param_1 = period;
    float _305 = hash(param, param_1);
    float2 param_2 = i + float2(1.0f, 0.0f);
    float param_3 = period;
    float _314 = hash(param_2, param_3);
    float2 param_4 = i + float2(0.0f, 1.0f);
    float param_5 = period;
    float _324 = hash(param_4, param_5);
    float2 param_6 = i + 1.0f.xx;
    float param_7 = period;
    float _331 = hash(param_6, param_7);
    return lerp(lerp(_305, _314, f.x), lerp(_324, _331, f.x), f.y);
}

float2 bend(inout float2 w)
{
    w *= float2(1.0f, 2.0f);
    float2 param = w / 128.0f.xx;
    float param_1 = 32.0f;
    float2 param_2 = (w / 128.0f.xx) + 13.0f.xx;
    float param_3 = 32.0f;
    float2 b = float2(_noise(param, param_1), _noise(param_2, param_3)) - 0.5f.xx;
    float2 param_4 = (w / 64.0f.xx) + 31.0f.xx;
    float param_5 = 64.0f;
    float2 param_6 = (w / 64.0f.xx) + 47.0f.xx;
    float param_7 = 64.0f;
    b += ((float2(_noise(param_4, param_5), _noise(param_6, param_7)) - 0.5f.xx) * 0.4000000059604644775390625f);
    return b * float2(28.0f, 14.0f);
}

float4 ground_mean(Texture2D<float4> tex, SamplerState _tex_sampler, inout float2 at)
{
    at -= 0.5f.xx;
    int2 i = int2(floor(at));
    float2 f = at - float2(i);
    float4 sum = 0.0f.xxxx;
    float _385;
    float _398;
    for (int k = 0; k < 4; k++)
    {
        int2 o = int2(k & 1, k >> 1);
        int2 t = clamp(i + o, int2(0, 0), _83_u_size.xy - int2(1, 1));
        if ((k & 1) != 0)
        {
            _385 = f.x;
        }
        else
        {
            _385 = 1.0f - f.x;
        }
        if ((k >> 1) != 0)
        {
            _398 = f.y;
        }
        else
        {
            _398 = 1.0f - f.y;
        }
        sum += (tex.Load(int3(t, 0)) * (_385 * _398));
    }
    return sum;
}

uint shift_id(uint id, int2 o)
{
    int _123;
    if ((id >> uint(31)) != 0u)
    {
        _123 = -o.x;
    }
    else
    {
        _123 = o.x;
    }
    int sx = _123;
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
        bool _534 = c.y == 1u;
        bool _543;
        if (_534)
        {
            int2 param_3 = p;
            _543 = (ground_at(param_3) & 4u) != 0u;
        }
        else
        {
            _543 = _534;
        }
        if (_543)
        {
            float2 param_4 = (float2(p3) / 3.0f.xx) + _83_u_world.xy;
            float2 _557 = bend(param_4);
            float2 b = _557;
            for (int k = 0; k < 3; k++)
            {
                int2 t3 = p3 + int2(floor((b * 3.0f) + 0.5f.xx));
                int2 t = t3 / int2(3, 3);
                bool _581 = t3.x >= 0;
                bool _587;
                if (_581)
                {
                    _587 = t3.y >= 0;
                }
                else
                {
                    _587 = _581;
                }
                bool _595;
                if (_587)
                {
                    int2 param_5 = t;
                    _595 = (ground_at(param_5) & 4u) != 0u;
                }
                else
                {
                    _595 = _587;
                }
                if (_595)
                {
                    int2 param_6 = t;
                    uint param_7 = id_at(param_6).x;
                    int2 param_8 = t3 - (t * int2(3, 3));
                    own = hd(param_7, param_8);
                    float2 at = (float2(t3) + 0.5f.xx) / 3.0f.xx;
                    float2 r = (((float2(p3) / 3.0f.xx) + _83_u_world.xy) * float2(1.0f, 2.0f)) / 16.0f.xx;
                    float2 param_9 = r;
                    float param_10 = 256.0f;
                    float2 param_11 = r + 91.0f.xx;
                    float param_12 = 256.0f;
                    float2 rag = (float2(_noise(param_9, param_10), _noise(param_11, param_12)) - 0.5f.xx) * float2(18.0f, 9.0f);
                    float4 mean = u_ground_own.Load(int3(t, 0));
                    float2 param_13 = at + rag;
                    float4 _662 = ground_mean(u_ground_all, _u_ground_all_sampler, param_13);
                    float4 _all = _662;
                    if (_all.w > 0.9900000095367431640625f)
                    {
                        float4 _669 = own;
                        float3 _678 = max((_669.xyz + _all.xyz) - mean.xyz, 0.0f.xxx);
                        own.x = _678.x;
                        own.y = _678.y;
                        own.z = _678.z;
                    }
                    break;
                }
                b *= 0.5f;
            }
        }
        float2 f = ((float2(sub) + 0.5f.xx) / 3.0f.xx) - 0.5f.xx;
        int2 s = int2((f.x < 0.0f) ? (-1) : 1, (f.y < 0.0f) ? (-1) : 1);
        float2 a = abs(f);
        float4 sum = 0.0f.xxxx;
        float n = 0.0f;
        float veil = 0.0f;
        float _780;
        float _793;
        for (int k_1 = 0; k_1 < 4; k_1++)
        {
            int2 o = int2((k_1 & 1) * s.x, (k_1 >> 1) * s.y);
            int2 param_14 = p + o;
            uint2 d = id_at(param_14);
            bool _745 = d.x == 0u;
            bool _772;
            if (!_745)
            {
                bool _751 = c.y == 1u;
                bool _757;
                if (_751)
                {
                    _757 = d.y == 1u;
                }
                else
                {
                    _757 = _751;
                }
                bool _770;
                if (!_757)
                {
                    uint param_15 = c.x;
                    int2 param_16 = o;
                    _770 = d.x == shift_id(param_15, param_16);
                }
                else
                {
                    _770 = _757;
                }
                _772 = !_770;
            }
            else
            {
                _772 = _745;
            }
            if (_772)
            {
                continue;
            }
            if ((k_1 & 1) != 0)
            {
                _780 = a.x;
            }
            else
            {
                _780 = 1.0f - a.x;
            }
            if ((k_1 >> 1) != 0)
            {
                _793 = a.y;
            }
            else
            {
                _793 = 1.0f - a.y;
            }
            float w = _780 * _793;
            sum += (u_ratio.Load(int3(p + o, 0)) * w);
            veil += (w * (1.0f - u_lit.Load(int3(p + o, 0)).w));
            n += w;
        }
        sum /= n.xxxx;
        veil /= n;
        own = float4(lerp(up, clamp((own.xyz * sum.xyz) + (_83_u_veil.xyz * veil), 0.0f.xxx, 1.0f.xxx), sum.w.xxx), own.w);
    }
    float4 front = 0.0f.xxxx;
    float4 back = 0.0f.xxxx;
    uint front_order = c.y;
    float _985;
    for (int j = -1; j <= 1; j++)
    {
        for (int i = -1; i <= 1; i++)
        {
            int2 o_1 = int2(i, j);
            int2 param_17 = p + o_1;
            uint2 d_1 = id_at(param_17);
            if (d_1.x == 0u)
            {
                continue;
            }
            uint param_18 = d_1.x;
            int2 param_19 = -o_1;
            uint here = shift_id(param_18, param_19);
            if (here == c.x)
            {
                continue;
            }
            bool over = d_1.y > c.y;
            if (c.x != 0u)
            {
                uint param_20 = here;
                if (solid(param_20))
                {
                    over = false;
                }
                else
                {
                    uint param_21 = c.x;
                    int2 param_22 = o_1;
                    uint param_23 = shift_id(param_21, param_22);
                    if (solid(param_23))
                    {
                        over = true;
                    }
                }
            }
            bool _962;
            if (over)
            {
                bool _953 = front.w == 0.0f;
                bool _961;
                if (!_953)
                {
                    _961 = d_1.y > front_order;
                }
                else
                {
                    _961 = _953;
                }
                _962 = _961;
            }
            else
            {
                _962 = over;
            }
            bool is_front = _962;
            bool _964 = !is_front;
            bool _972;
            if (_964)
            {
                _972 = (own.w > 0.9900000095367431640625f) || over;
            }
            else
            {
                _972 = _964;
            }
            if (_972)
            {
                continue;
            }
            uint param_24 = here;
            int2 param_25 = sub;
            float4 h = hd(param_24, param_25);
            if (is_front)
            {
                _985 = 0.0199999995529651641845703125f;
            }
            else
            {
                _985 = back.w;
            }
            if (h.w <= _985)
            {
                continue;
            }
            float4 r_1 = u_ratio.Load(int3(p + o_1, 0));
            float v = 1.0f - u_lit.Load(int3(p + o_1, 0)).w;
            h = float4(clamp((h.xyz * r_1.xyz) + (_83_u_veil.xyz * v), 0.0f.xxx, 1.0f.xxx), h.w * r_1.w);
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
