#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// Inverse sampling map for typography printed on the outside of a convex sphere.
/// The source is compressed toward the optical center, so the rendered result
/// expands outward while remaining continuous at the edge of the lens.
[[ stitchable ]] float2 convexTypographySphere(
    float2 position,
    float2 size,
    float strength
) {
    float2 center = size * 0.5;
    float2 radius = max(size * float2(0.48, 0.46), float2(1.0));
    float2 point = (position - center) / radius;
    float radiusSquared = dot(point, point);

    if (radiusSquared >= 1.0) {
        return position;
    }

    float envelope = 1.0 - radiusSquared;
    float sourceScale = 1.0 - strength * envelope * envelope;
    return center + point * sourceScale * radius;
}

/// Layered, low-amplitude refraction that behaves like type viewed through
/// moving water. The center lyric band receives the strongest displacement;
/// the composition settles toward the top and bottom context lines.
[[ stitchable ]] float2 tidalRefraction(
    float2 position,
    float2 size,
    float time,
    float strength
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    float centerDistance = abs(uv.y - 0.5);
    float lyricBand = exp(-centerDistance * centerDistance * 18.0);
    float broadBand = exp(-centerDistance * centerDistance * 4.5);

    float longWave = sin(uv.y * 15.0 + time * 0.72);
    float crossWave = sin(uv.x * 8.0 - time * 0.46 + longWave * 0.7);
    float fineWave = sin((uv.x + uv.y) * 24.0 + time * 0.31);

    float2 offset;
    offset.x = (longWave * 0.018 * lyricBand + fineWave * 0.004 * broadBand) * safeSize.x;
    offset.y = (crossWave * 0.010 * lyricBand + longWave * 0.003 * broadBand) * safeSize.y;
    return position + offset * strength;
}

/// Samples the rendered word as a layer and pulls its pixels into restrained,
/// flowing ink trails. The original sample remains dominant, keeping the word
/// readable while its edges move like pigment suspended in water.
[[ stitchable ]] half4 liquidInkTrail(
    float2 position,
    SwiftUI::Layer layer,
    float2 size,
    float time,
    float progress
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    float centerBand = exp(-pow((uv.y - 0.5) * 3.2, 2.0));
    float wave = sin(uv.x * 13.0 + time * 0.82) * 0.55
               + sin(uv.y * 19.0 - time * 0.48) * 0.45;
    float pull = (18.0 + progress * 22.0) * centerBand;

    float2 displacement = float2(wave * 8.0, sin(uv.x * 9.0 - time * 0.66) * 4.0) * centerBand;
    half4 core = layer.sample(position + displacement);
    half4 trailA = layer.sample(position + displacement + float2(-pull, wave * 6.0));
    half4 trailB = layer.sample(position + displacement + float2(pull * 0.62, -wave * 4.0));
    half4 trailC = layer.sample(position + displacement + float2(-pull * 1.55, wave * 10.0));

    half4 color = core;
    color += trailA * half(0.22);
    color += trailB * half(0.12);
    color += trailC * half(0.07);
    return min(color, half4(1.0));
}

/// A high-contrast animated silver surface. The source alpha becomes the metal
/// silhouette while multiple narrow specular bands travel through the glyphs.
[[ stitchable ]] half4 mercuryChrome(
    float2 position,
    half4 source,
    float2 size,
    float time,
    float progress
) {
    if (source.a <= half(0.001)) {
        return source;
    }

    float2 uv = position / max(size, float2(1.0));
    float contour = sin(uv.y * 34.0 + sin(uv.x * 9.0 - time * 0.32) * 2.4 + time * 0.70);
    float broad = sin(uv.y * 11.0 - time * 0.44 + uv.x * 3.0);
    float silver = smoothstep(-0.48, 0.72, contour * 0.72 + broad * 0.42);
    float darkBand = smoothstep(0.30, 0.88, -contour);
    float sweepPosition = fract(time * 0.075 + progress * 0.14);
    float sweep = pow(max(0.0, 1.0 - abs(uv.x - sweepPosition) * 10.0), 4.0);

    float3 graphite = float3(0.055, 0.062, 0.075);
    float3 steel = float3(0.46, 0.49, 0.55);
    float3 pearl = float3(0.94, 0.95, 0.98);
    float3 metal = mix(graphite, steel, silver);
    metal = mix(metal, pearl, smoothstep(0.62, 0.96, silver));
    metal *= 1.0 - darkBand * 0.46;
    metal += sweep * 0.72;
    return half4(half3(min(metal, float3(1.0))) * source.a, source.a);
}

/// Slow, low-amplitude deformation keeps the chrome surface molten without
/// compromising legibility or producing duplicated text.
[[ stitchable ]] float2 mercuryWarp(
    float2 position,
    float2 size,
    float time,
    float progress
) {
    float2 uv = position / max(size, float2(1.0));
    float activeBand = exp(-pow((uv.y - 0.5) * 3.0, 2.0));
    float x = sin(uv.y * 17.0 + time * 0.58) * (3.0 + progress * 2.0);
    float y = sin(uv.x * 12.0 - time * 0.41) * 2.4;
    return position + float2(x, y) * activeBand;
}

inline float mercuryAlphaField(SwiftUI::Layer layer, float2 point, float radius) {
    float center = float(layer.sample(point).a) * 0.34;
    float cardinal = 0.0;
    cardinal += float(layer.sample(point + float2(radius, 0.0)).a);
    cardinal += float(layer.sample(point + float2(-radius, 0.0)).a);
    cardinal += float(layer.sample(point + float2(0.0, radius)).a);
    cardinal += float(layer.sample(point + float2(0.0, -radius)).a);

    float diagonalRadius = radius * 0.72;
    float diagonal = 0.0;
    diagonal += float(layer.sample(point + float2(diagonalRadius, diagonalRadius)).a);
    diagonal += float(layer.sample(point + float2(-diagonalRadius, diagonalRadius)).a);
    diagonal += float(layer.sample(point + float2(diagonalRadius, -diagonalRadius)).a);
    diagonal += float(layer.sample(point + float2(-diagonalRadius, -diagonalRadius)).a);
    return center + cardinal * 0.095 + diagonal * 0.070;
}

/// Turns the incoming glyph mask into a rounded mercury surface. A sampled
/// alpha field softens hard type corners, its derivatives form a normal map,
/// and that normal reflects an animated high-contrast studio environment.
[[ stitchable ]] half4 mercurySurface(
    float2 position,
    SwiftUI::Layer layer,
    float2 size,
    float time,
    float progress
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = position / safeSize;
    float wobbleX = sin(uv.y * 13.0 + time * 0.47) * (2.2 + progress * 1.8);
    float wobbleY = sin(uv.x * 11.0 - time * 0.38) * 1.8;
    float2 samplePoint = position + float2(wobbleX, wobbleY);

    float radius = 5.5 + sin(time * 0.31 + uv.x * 5.0) * 1.3;
    float field = mercuryAlphaField(layer, samplePoint, radius);
    float mask = smoothstep(0.105, 0.36, field);
    if (mask <= 0.002) {
        return half4(0.0);
    }

    float derivativeStep = 2.8;
    float fieldLeft = mercuryAlphaField(layer, samplePoint - float2(derivativeStep, 0.0), radius);
    float fieldRight = mercuryAlphaField(layer, samplePoint + float2(derivativeStep, 0.0), radius);
    float fieldUp = mercuryAlphaField(layer, samplePoint - float2(0.0, derivativeStep), radius);
    float fieldDown = mercuryAlphaField(layer, samplePoint + float2(0.0, derivativeStep), radius);
    float2 gradient = float2(fieldRight - fieldLeft, fieldDown - fieldUp);
    float3 normal = normalize(float3(-gradient.x * 7.5, -gradient.y * 7.5, 0.34));

    float3 lightA = normalize(float3(-0.48, -0.62, 0.82));
    float3 lightB = normalize(float3(0.72, 0.18, 0.68));
    float diffuseA = max(0.0, dot(normal, lightA));
    float diffuseB = max(0.0, dot(normal, lightB));
    float rim = pow(clamp(1.0 - normal.z, 0.0, 1.0), 1.7);
    float specularA = pow(diffuseA, 26.0);
    float specularB = pow(diffuseB, 42.0);

    float environment = 0.5 + 0.5 * sin(normal.y * 7.0 + uv.y * 18.0 - time * 0.34);
    float movingStrip = pow(max(0.0, 1.0 - abs(fract(uv.x - time * 0.055) - 0.5) * 8.0), 5.0);
    float3 blackChrome = float3(0.018, 0.022, 0.030);
    float3 silver = float3(0.56, 0.59, 0.65);
    float3 whiteMetal = float3(0.98, 0.985, 1.0);
    float3 color = mix(blackChrome, silver, environment * 0.82 + diffuseA * 0.32);
    color = mix(color, whiteMetal, specularA * 0.95 + specularB * 0.72 + movingStrip * 0.60);
    color += rim * float3(0.20, 0.22, 0.27);

    float edgeSoftness = smoothstep(0.0, 0.22, mask);
    return half4(half3(clamp(color, 0.0, 1.0)) * half(edgeSoftness), half(edgeSoftness));
}
