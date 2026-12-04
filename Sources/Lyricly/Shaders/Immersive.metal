#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// The immersive styles' pictures. Each is a function of place and slow time, evaluated for every pixel on
// the graphics processor, so it costs the same however intricate it is. Nothing here cuts or strobes:
// every term is continuous in time, and a word's pulse is a small, eased swell.

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float2 hash22(float2 p) {
    float n = hash21(p);
    return float2(n, hash21(p + n + 17.17));
}

static float vnoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i), b = hash21(i + float2(1.0, 0.0)), c = hash21(i + float2(0.0, 1.0)), d = hash21(i + float2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

static float fbm(float2 p) {
    float v = 0.0, a = 0.5;
    for (int i = 0; i < 5; i++) {
        v += a * vnoise(p);
        p = float2(1.6 * p.x + 1.2 * p.y, -1.2 * p.x + 1.6 * p.y);
        a *= 0.5;
    }
    return v;
}

static float3 hsv(float h, float s, float v) {
    float3 k = float3(1.0, 2.0 / 3.0, 1.0 / 3.0);
    float3 p = abs(fract(float3(h) + k) * 6.0 - 3.0);
    return v * mix(float3(1.0), clamp(p - 1.0, 0.0, 1.0), s);
}

/// A colour at a point on the turn. A spread of one is the whole spectrum; a smaller spread keeps to one
/// family of hues, swinging either side of its base.
static float3 turnColour(float x, float hueBase, float hueSpread, float chroma, float value) {
    float h = hueSpread > 0.99 ? fract(hueBase + x) : fract(hueBase + hueSpread * sin(6.2831853 * x));
    return hsv(h, chroma, value);
}

static float2 rotate(float2 p, float a) {
    float c = cos(a), s = sin(a);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

/// Liquid: coloured oils over a lamp. The flow is noise folded through itself twice, which gives the long
/// curling filaments of oil in water; bands of interference colour follow the flow like a film of oil;
/// drops ride on top, each a small lens. `beat` is seconds since the last word, which spreads one ring.
[[ stitchable ]] half4 liquidLight(float2 position, half4 color, float2 size, float time, float beat,
                                   float hueBase, float hueSpread, float chroma) {
    float m = min(size.x, size.y);
    float2 uv = (position - 0.5 * size) / m;
    float r = length(uv);
    float ringRadius = 0.05 + 0.60 * (1.0 - exp(-max(beat, 0.0) * 1.3));
    float ring = beat >= 0.0 ? exp(-pow((r - ringRadius) / 0.05, 2.0)) * exp(-beat * 1.4) : 0.0;
    float2 p = uv * 1.55 + (uv / max(r, 1e-4)) * ring * 0.07;

    float2 q = float2(fbm(p + float2(0.0, time * 0.050)), fbm(p + float2(5.2, 1.3) - float2(time * 0.041, 0.0)));
    float2 w = float2(fbm(p + 3.2 * q + float2(1.7, 9.2) + time * 0.031), fbm(p + 3.2 * q + float2(8.3, 2.8) - time * 0.027));
    float f = fbm(p + 3.4 * w);

    float film = f * 2.1 + length(w) * 1.25 + q.x * 0.7;
    float bands = 0.5 + 0.5 * cos(6.2831853 * (film * 1.7 + time * 0.018));
    float body = smoothstep(0.18, 0.92, f * 1.3 + 0.30 * length(w));
    float value = 0.10 + 0.90 * body * (0.62 + 0.38 * bands);
    float3 rgb = turnColour(film * 0.52 + time * 0.011, hueBase, hueSpread, chroma, value);
    // A second oil, lying across the first and showing where the first is thin.
    float3 under = turnColour(film * 0.52 + 0.42 + q.y * 0.5 + time * 0.011, hueBase, hueSpread, chroma * 0.9, 0.85);
    rgb = mix(under * (0.25 + 0.55 * (1.0 - bands)), rgb, smoothstep(0.25, 0.75, body));

    // Drops: cells drifting with the flow, each brighter at its rim, the way a bead of oil gathers light.
    float2 g = (uv + 0.35 * (q - 0.5)) * 5.0 + float2(time * 0.020, -time * 0.014);
    float2 cell = floor(g), local = fract(g);
    float nearest = 8.0; float2 nearestSeed = float2(0.0);
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            float2 offset = float2(float(x), float(y));
            float2 seed = hash22(cell + offset);
            if (seed.x < 0.45) { continue; }
            float2 centre = offset + 0.5 + 0.38 * sin(time * 0.13 * (0.5 + seed.yx) + 6.2831853 * seed);
            float d = length(centre - local) / (0.20 + 0.26 * seed.x);
            if (d < nearest) { nearest = d; nearestSeed = seed; }
        }
    }
    float drop = smoothstep(1.0, 0.86, nearest);
    float rim = smoothstep(0.55, 0.98, nearest) * drop;
    float3 dropColour = turnColour(film * 0.52 + 0.25 + nearestSeed.y * 0.35 + time * 0.011, hueBase, hueSpread, chroma, 1.0);
    float beaded = 1.0;
    // A bead is mostly clear: it tints what is under it, and gathers light along its edge.
    rgb = mix(rgb, rgb * 0.55 + dropColour * 0.45, drop * 0.60 * beaded);
    rgb += dropColour * pow(rim, 2.0) * 0.42 * beaded;
    rgb += float3(1.0) * pow(rim, 5.0) * 0.20 * beaded;

    // The word's ring passing through: a soft brightening, not a flash.
    rgb += turnColour(film * 0.52 + 0.5, hueBase, hueSpread, chroma * 0.6, 1.0) * ring * 0.22;
    // The lamp is brightest under the middle of the dish and the glass falls away at the edge.
    float2 edge = (position - 0.5 * size) / (0.5 * size);
    rgb *= 1.0 - 0.55 * smoothstep(0.55, 1.25, length(edge));
    return half4(half3(clamp(rgb, 0.0, 1.0)), 1.0);
}

/// Tunnel: falling down a six-sided shaft of light with no end. Depth is measured in doublings of the
/// distance from the far point, so the gates are evenly spaced all the way down and the shaft looks the same
/// at every scale, which is what makes the fall feel endless. The shaft turns as it goes, its panels
/// alternate, and their seams carry light. `bend` moves the far point; `pulse` is the swell of a sung word.
[[ stitchable ]] half4 tunnelFall(float2 position, half4 color, float2 size, float time, float pulse, float2 bend,
                                  float hueBase, float hueSpread, float chroma) {
    float m = min(size.x, size.y);
    float2 uv = (position - 0.5 * size) / m;
    // The far end leans one way and the mouth the other, which is what makes a tunnel feel like it turns.
    float lean = exp(-dot(uv, uv) * 2.6);
    float2 p = uv - bend * lean;
    float r = length(p) + 1e-4;
    float a = atan2(p.y, p.x);

    float sides = 6.0;
    float seg = 6.2831853 / sides;
    float down = -log(r);
    float turned = a + time * 0.040 + down * 0.42;
    float folded = fmod(turned + 100.0 * seg, seg) - 0.5 * seg;
    float wallDistance = r * cos(folded) / cos(0.5 * seg);

    float depth = -log(wallDistance) * 2.9 + time * 0.46;
    float gate = floor(depth), along = fract(depth);
    float wall = floor((turned + 100.0 * seg) / seg);
    float across = (folded + 0.5 * seg) / seg;

    // Panels in a chequer that spirals, because the walls turn with depth. Lit panels take the colour;
    // the others take its far side of the wheel, kept low, so nothing in the shaft is merely black.
    float lit = fmod(gate + wall, 2.0);
    float inset = smoothstep(0.0, 0.055, along) * smoothstep(1.0, 0.945, along) * smoothstep(0.0, 0.04, across) * smoothstep(1.0, 0.96, across);
    float where = gate * 0.047 + wall * 0.021 + time * 0.013;
    float3 bright = turnColour(where, hueBase, hueSpread, chroma, 1.0);
    float3 deep = turnColour(where + 0.46, hueBase, hueSpread, chroma, 0.34);
    // Each panel is ribbed, and brighter toward the listener, like a sheet catching light.
    float ribs = 0.80 + 0.20 * cos(6.2831853 * along * 3.0);
    float sheen = 0.60 + 0.40 * along;
    float3 rgb = mix(deep, bright * sheen, lit) * ribs * inset;

    // Seams of light between the panels, light running down the corners, and one slow wave travelling up.
    float cross = exp(-pow(min(along, 1.0 - along) / 0.022, 2.0));
    float corner = exp(-pow(min(across, 1.0 - across) / 0.020, 2.0));
    float3 seamColour = turnColour(where + 0.25, hueBase, hueSpread, chroma * 0.45, 1.0);
    rgb += seamColour * (cross * (0.55 + 0.45 * pulse) + corner * (0.50 + 0.50 * (0.5 + 0.5 * sin(depth * 3.14159 - time * 1.6))));
    float wave = exp(-pow((fract(depth * 0.2 - time * 0.09) - 0.5) / 0.09, 2.0));
    rgb += bright * wave * 0.32;

    // Distance takes the light, so the far end is dark, where the lyric is.
    float fog = smoothstep(0.012, 0.30, wallDistance);
    rgb *= 0.06 + 0.94 * fog;
    float2 edge = (position - 0.5 * size) / (0.5 * size);
    rgb *= 1.0 - 0.40 * smoothstep(0.80, 1.35, length(edge));
    return half4(half3(clamp(rgb, 0.0, 1.0)), 1.0);
}

/// Bloom: a mandala of lace that opens outward. The plane is folded into twelve mirrored petals, then
/// folded through itself again and again, which is where the filigree comes from: each pass turns one
/// curve into many. `opened` runs from nothing to one as the line is sung and is how far out the flower
/// is alight; `pulse` is the swell at its growing edge.
[[ stitchable ]] half4 bloomMandala(float2 position, half4 color, float2 size, float time, float opened, float pulse,
                                    float hueBase, float hueSpread, float chroma) {
    float m = min(size.x, size.y);
    float2 uv = (position - 0.5 * size) / m;
    float r = length(uv);
    float a = atan2(uv.y, uv.x) + time * 0.020;

    float petals = 12.0;
    float seg = 6.2831853 / petals;
    float fa = fabs(fmod(a + 100.0 * seg, seg) - 0.5 * seg);
    float breathe = 1.0 + 0.045 * sin(time * 0.23);
    float2 p = float2(cos(fa), sin(fa)) * r * 1.95 * breathe;

    // The folding. The constant drifts very slowly, so the lace grows and regrows without ever jumping.
    float2 c = float2(0.615 + 0.085 * sin(time * 0.047), 0.455 + 0.085 * cos(time * 0.039));
    float2 z = p;
    float threads = 0.0, nearest = 4.0, weight = 1.0, total = 0.0;
    for (int i = 0; i < 8; i++) {
        z = fabs(z) / max(dot(z, z), 0.02) - c;
        float d = length(z);
        threads += weight * exp(-5.0 * fabs(d - 0.72));
        nearest = min(nearest, fabs(z.x) + 0.6 * fabs(z.y));
        total += weight;
        weight *= 0.82;
        z = rotate(z, 0.35);
    }
    threads /= total;
    float lace = smoothstep(0.10, 0.62, threads);
    float filigree = exp(-nearest * 5.5);

    // Rings of the flower, counted outward; the line lights them one after another.
    float edge = opened * 0.70;
    float alight = smoothstep(edge + 0.05, edge - 0.03, r);
    float growing = exp(-pow((r - edge) / 0.045, 2.0));
    float glow = mix(0.13, 1.0, alight);

    float3 petal = turnColour(r * 0.85 + threads * 0.55 - time * 0.012, hueBase, hueSpread, chroma, 1.0);
    float3 strand = turnColour(r * 0.85 + 0.33 - time * 0.012, hueBase, hueSpread, chroma * 0.45, 1.0);
    float3 rgb = petal * lace * (0.36 + 0.64 * (0.5 + 0.5 * cos(10.0 * threads + r * 9.0 - time * 0.30)));
    rgb += strand * filigree * 0.95;
    // A second colour deep in the folds, so the flower is never one hue.
    rgb += turnColour(r * 0.85 + 0.62 + nearest * 0.4 - time * 0.012, hueBase, hueSpread, chroma, 1.0) * lace * exp(-nearest * 2.2) * 0.45;
    rgb *= glow;
    rgb += strand * growing * (0.10 + 0.22 * pulse) * (0.4 + 0.6 * lace);
    // Petal tips: the flower has an outline, it does not simply fade out.
    float rim = smoothstep(0.66, 0.60, r * (1.0 + 0.08 * cos(petals * a)));
    rgb *= mix(0.22, 1.0, rim);
    float2 frame = (position - 0.5 * size) / (0.5 * size);
    rgb *= 1.0 - 0.50 * smoothstep(0.75, 1.35, length(frame));
    return half4(half3(clamp(rgb, 0.0, 1.0)), 1.0);
}

/// Kaleidoscope: the song's cover folded into rings of mirrored wedges. Each doubling of the distance
/// from the centre is its own ring, turning its own way with its own count of wedges, and every ring looks
/// down on a different, slowly sliding part of the cover. The layer is the cover, filling the picture.
[[ stitchable ]] half4 kaleidoFold(float2 position, SwiftUI::Layer layer, float2 size, float time, float pulse) {
    float m = min(size.x, size.y);
    float2 centre = 0.5 * size;
    float2 uv = (position - centre) / m;
    float r = length(uv) + 1e-4;
    float a = atan2(uv.y, uv.x);

    // Rings, counted outward in even steps of scale. The innermost is the still centre.
    float octave = log(r * 9.5) / log(1.62);
    float ring = max(floor(octave), 0.0);
    float within = octave - floor(octave);
    float direction = fmod(ring, 2.0) < 0.5 ? 1.0 : -1.0;
    float wedges = 12.0 + 6.0 * fmod(ring, 3.0);
    float seg = 6.2831853 / wedges;

    float turned = a + direction * time * (0.024 + 0.005 * ring) + ring * 0.7;
    float folded = fabs(fmod(turned + 100.0 * seg, seg) - 0.5 * seg);
    float zoom = (0.80 + 0.26 * ring) * (1.0 + 0.05 * sin(time * 0.11 + ring * 1.3) + 0.03 * pulse);
    float2 q = float2(cos(folded), sin(folded)) * r * zoom;
    q = rotate(q, time * 0.031 * direction + ring);
    q += float2(cos(time * 0.071 + ring * 2.1), sin(time * 0.053 + ring * 1.7)) * 0.33;

    // Cut glass: the fold is faceted into small triangles, and each facet looks at its own spot on the
    // cover. A plain cover still breaks into a mosaic of its own colours; a detailed one shows through.
    float cut = 9.0 + 3.0 * fmod(ring, 2.0);
    float2 grid = float2(q.x + q.y * 0.57735, q.y * 1.1547) * cut;
    float2 gcell = floor(grid), gin = fract(grid);
    float upper = step(1.0, gin.x + gin.y);
    float2 facet = gcell + float2(upper * 0.5, upper * 0.25 + 0.13);
    float2 jitter = hash22(facet) - 0.5;
    // Distance to the nearest edge of the triangle, for the leading between facets.
    float2 tri = upper > 0.5 ? 1.0 - gin : gin;
    float lead = min(min(tri.x, tri.y), 1.0 - tri.x - tri.y);
    float shimmer = 0.5 + 0.5 * sin(time * (0.25 + 0.35 * hash21(facet + 3.1)) + 6.2831853 * hash21(facet));
    q += jitter * (0.22 + 0.10 * shimmer);

    // Onto the cover, laid edge to edge with every other copy flipped so it has no seams.
    float2 tile = fabs(fract(q * 0.5 + 0.25) * 2.0 - 1.0);
    float2 where = centre + (tile - 0.5) * m * 0.96;
    // The glass splits colour a little toward the edge, as real prisms do.
    float split = 0.004 * m * smoothstep(0.1, 0.7, r);
    float2 away = uv / r;
    half4 mid = layer.sample(where);
    half4 warm = layer.sample(where + away * split);
    half4 cool = layer.sample(where - away * split);
    float3 rgb = float3(float(warm.r), float(mid.g), float(cool.b));
    // A second, finer look at the cover laid over the first, so even a plain cover folds into detail.
    float2 fine = rotate(q * 2.6, 0.9 + ring) + float2(sin(time * 0.043), cos(time * 0.037)) * 0.6;
    float2 fineTile = fabs(fract(fine * 0.5 + 0.25) * 2.0 - 1.0);
    half4 second = layer.sample(centre + (fineTile - 0.5) * m * 0.96);
    float3 over = float3(float(second.r), float(second.g), float(second.b));
    rgb = mix(rgb, 1.0 - (1.0 - rgb) * (1.0 - over), 0.38);
    rgb = mix(rgb, rgb * over * 1.8, 0.22 * (0.5 + 0.5 * sin(time * 0.09 + ring)));

    // Each facet is a slightly different thickness of glass, and catches the light in its own time.
    rgb *= 0.78 + 0.34 * shimmer * (0.6 + 0.4 * hash21(facet + 7.7));
    rgb *= mix(0.55, 1.0, smoothstep(0.0, 0.07, lead));
    rgb += float3(1.0) * pow(shimmer, 6.0) * 0.10 * smoothstep(0.10, 0.30, lead);

    // Where two rings meet there is a seam: a shade, with a thread of light on it.
    float seam = min(within, 1.0 - within);
    rgb *= mix(0.62, 1.0, smoothstep(0.0, 0.05, seam));
    rgb += float3(1.0) * exp(-pow(seam / 0.010, 2.0)) * 0.20 * step(0.5, ring);
    rgb *= 1.0 + 0.06 * pulse;

    float2 frame = (position - centre) / centre;
    rgb *= 1.0 - 0.50 * smoothstep(0.80, 1.35, length(frame));
    return half4(half3(clamp(rgb, 0.0, 1.0)), 1.0);
}

// MARK: The lyric

/// Words that leave trails. The lyric's own layer is looked at again and again, each time a little larger
/// about `origin`, and each look is laid under the last in the next colour round: the word is followed by
/// a train of itself running outward. `amount` is how far the train runs, and swells with each sung
/// word. `split` parts the colours at the letters' edges, the way cut glass does.
[[ stitchable ]] half4 wordTrails(float2 position, SwiftUI::Layer layer, float2 size, float2 origin, float amount, float split,
                                  float time, float hueBase, float hueSpread, float chroma) {
    float2 d = position - origin;
    float len = length(d) + 1e-4;
    float2 dir = d / len;

    half4 base = layer.sample(position);
    float3 rgb = float3(float(base.r), float(base.g), float(base.b));
    float alpha = float(base.a);
    if (split > 0.01) {
        half4 warm = layer.sample(position + dir * split);
        half4 cool = layer.sample(position - dir * split);
        // Red is pushed one way and blue the other; where they do not overlap the letter has a coloured edge.
        rgb = float3(float(warm.r), float(base.g), float(cool.b));
        alpha = max(alpha, max(float(warm.r), float(cool.b)) * 0.9);
    }

    float3 trail = float3(0.0);
    float trailAlpha = 0.0;
    for (int k = 1; k <= 9; k++) {
        float step = float(k);
        float scale = 1.0 + amount * 0.055 * step * (1.0 + 0.10 * step);
        half4 echo = layer.sample(origin + d / scale);
        float weight = pow(0.74, step) * 0.80;
        float3 colour = turnColour(step * 0.075 + time * 0.03, hueBase, hueSpread, chroma, 1.0);
        // Only what is lit leaves a trail. The dark laid behind the words for reading is in this layer
        // too, and must not be drawn out into a train of its own.
        float a = max(float(echo.r), max(float(echo.g), float(echo.b))) * weight;
        trail += colour * a * (1.0 - trailAlpha);
        trailAlpha += a * (1.0 - trailAlpha);
    }
    float3 outRGB = rgb + trail * (1.0 - alpha);
    float outAlpha = alpha + trailAlpha * (1.0 - alpha);
    return half4(half3(clamp(outRGB, 0.0, 1.0)), half(clamp(outAlpha, 0.0, 1.0)));
}

/// Words afloat. The lyric is carried by the same slow currents as the oil beneath it: it leans and
/// stretches as the flow passes under, and settles again. Small enough always to be read.
[[ stitchable ]] float2 liquidWobble(float2 position, float2 size, float time, float strength) {
    float m = min(size.x, size.y);
    float2 uv = (position - 0.5 * size) / m;
    float2 flow = float2(fbm(uv * 2.4 + float2(0.0, time * 0.12)), fbm(uv * 2.4 + float2(5.2, 1.3) - float2(time * 0.10, 0.0))) - 0.5;
    float2 swell = float2(sin(uv.y * 7.0 + time * 0.80), cos(uv.x * 6.0 + time * 0.65));
    return position + (flow * 0.050 + swell * 0.006) * m * strength;
}
