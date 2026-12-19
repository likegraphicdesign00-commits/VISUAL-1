#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct Uniforms {
    float time;
    float visualType; // 0 = Bansz, 1 = Agüero, 2 = Mario
    float3 fillColor;
    float3 strokeColor;
    float beatPulse;
};

vertex VertexOut vertex_main(uint vertexID [[vertex_id]]) {
    float2 positions[4] = {
        float2(-1.0, -1.0), float2( 1.0, -1.0),
        float2(-1.0,  1.0), float2( 1.0,  1.0)
    };
    float2 uvs[4] = {
        float2(0.0, 1.0), float2(1.0, 1.0),
        float2(0.0, 0.0), float2(1.0, 0.0)
    };
    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    out.uv = uvs[vertexID];
    return out;
}

fragment float4 fragment_visual(VertexOut in [[stage_in]],
                                constant Uniforms &u [[buffer(0)]],
                                texture2d<float> textTex [[texture(0)]]) {
    constexpr sampler s(mag_filter::linear, min_filter::linear, address::repeat);
    float2 uv = in.uv;

    // Zoom punch al ritmo
    float zoom = 1.0 - (u.beatPulse * 0.04);
    uv = (uv - 0.5) * zoom + 0.5;

    // Desplazamiento diagonal / onda por visual
    if (u.visualType == 0.0) {
        uv.x += u.time * 0.15 + uv.y * 0.25;
    } else if (u.visualType == 1.0) {
        uv.x += sin(uv.y * 18.0 + u.time * 12.0) * 0.015 * u.beatPulse;
    } else {
        float angle = u.time * 0.2;
        float ca = cos(angle), sa = sin(angle);
        float2 p = uv - 0.5;
        uv = float2(p.x * ca - p.y * sa, p.x * sa + p.y * ca) + 0.5;
    }

    // Aberración cromática (RGB split) en los golpes
    float split = 0.008 * u.beatPulse;
    float r = textTex.sample(s, uv + float2(split, 0.0)).r;
    float g = textTex.sample(s, uv).g;
    float b = textTex.sample(s, uv - float2(split, 0.0)).b;

    float3 col = mix(u.strokeColor, u.fillColor, float3(r, g, b));
    return float4(col, 1.0);
}
