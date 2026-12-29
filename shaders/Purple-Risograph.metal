#include <metal_stdlib>
using namespace metal;

struct ChromaFrame {
    float time;
    float aspect;
    float2 focus;
    float focusRadius;
    float4 resolution;
};

struct RisographVertex {
    float4 position [[position]];
};

vertex RisographVertex chromaVertex(uint vertexID [[vertex_id]]) {
    float2 point = float2((vertexID << 1) & 2, vertexID & 2);
    return { float4(point * 2.0 - 1.0, 0.0, 1.0) };
}

static float3 risographInk(float luminance) {
    const float3 deepPurple = float3(0.09, 0.03, 0.19);
    const float3 purple = float3(0.30, 0.13, 0.77);
    const float3 coral = float3(1.0, 0.35, 0.40);
    const float3 paper = float3(0.96, 0.95, 0.91);
    float3 ink = mix(deepPurple, purple, smoothstep(0.08, 0.35, luminance));
    ink = mix(ink, coral, smoothstep(0.38, 0.62, luminance));
    return mix(ink, paper, smoothstep(0.72, 0.94, luminance));
}

fragment float4 chromaFragment(
    RisographVertex in [[stage_in]],
    constant ChromaFrame &frame [[buffer(0)]],
    texture2d<float> chromaArtworkTexture [[texture(4)]],
    sampler chromaSampler [[sampler(0)]]) {
    const float3 paper = float3(0.96, 0.95, 0.91);
    const float3 coral = float3(1.0, 0.35, 0.40);
    float2 size = max(frame.resolution.xy, float2(1.0));
    float2 uv = float2(in.position.x / size.x, 1.0 - in.position.y / size.y);
    float3 color = paper;

    float dotFade = 1.0 - smoothstep(0.025, 0.15, uv.y);
    float2 paperCell = fract(in.position.xy / 8.0) - 0.5;
    float paperDot = 1.0 - smoothstep(0.20, 0.25, length(paperCell));
    color = mix(color, coral, paperDot * dotFade * 0.9);

    float coverWidth = frame.focusRadius * min(size.x, size.y) / size.x;
    float coverHeight = frame.focusRadius * min(size.x, size.y) / size.y;
    float2 coverUV = (uv - frame.focus) / max(float2(coverWidth, coverHeight), float2(0.001)) + 0.5;
    bool onCover = all(coverUV >= 0.0) && all(coverUV <= 1.0);

    if (onCover) {
        float2 sampleUV = float2(coverUV.x, 1.0 - coverUV.y);
        float3 artwork = chromaArtworkTexture.sample(chromaSampler, sampleUV).rgb;
        float luminance = dot(artwork, float3(0.2126, 0.7152, 0.0722));
        float3 printed = risographInk(luminance);

        float2 artworkSize = float2(chromaArtworkTexture.get_width(), chromaArtworkTexture.get_height());
        float2 halftoneCell = fract((coverUV * artworkSize) / 8.0) - 0.5;
        float dotRadius = mix(0.08, 0.40, smoothstep(0.2, 0.85, luminance));
        float halftone = 1.0 - smoothstep(dotRadius - 0.04, dotRadius + 0.04, length(halftoneCell));
        color = mix(printed, coral, halftone * 0.8);
    }

    return float4(color, 1.0);
}
