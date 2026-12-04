#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// Camera and pen for the two "edit" styles: Source (a lens close on a line of code) and Collage (the
// song's cover redrawn in ballpoint on notebook paper).

static float editHash(float2 p) {
    p = fract(p * float2(127.1, 311.7));
    p += dot(p, p + 34.45);
    return fract(p.x * p.y);
}

static float editNoise(float2 p) {
    float2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = editHash(i), b = editHash(i + float2(1.0, 0.0)), c = editHash(i + float2(0.0, 1.0)), d = editHash(i + float2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

/// A lens held close. Sharp inside `reach` of `focus` and softer the further out; `smear` drags the whole
/// picture along a vector, as a camera does when it is swung; `fringe` parts red from blue toward the
/// edge of the glass; `vignette` lets the corners fall away.
[[ stitchable ]] half4 lensFocus(float2 position, SwiftUI::Layer layer, float2 size, float2 focus, float2 reach, float blur,
                                 float2 smear, float fringe, float vignette) {
    float2 d = (position - focus) / max(reach, float2(1.0));
    float away = smoothstep(0.55, 2.1, length(d));
    float radius = blur * away;
    float moving = length(smear);

    // Red and blue are looked up a little further out and a little further in than green, through the same
    // softness and the same drag, so the colours part cleanly instead of smearing against each other.
    float2 out = position - focus;
    float2 split = fringe > 0.01 ? out / (length(out) + 1e-3) * fringe * (0.25 + away) : float2(0.0);
    half4 colour;
    half warm, cool, edge;
    if (radius < 0.35 && moving < 0.5) {
        colour = layer.sample(position);
        half4 w = layer.sample(position + split), c = layer.sample(position - split);
        warm = w.r; cool = c.b; edge = max(w.a, c.a);
    } else {
        half4 sum = half4(0.0h);
        half sumWarm = 0.0h, sumCool = 0.0h, sumEdge = 0.0h;
        const int taps = 16;
        float jitter = editHash(position * 0.71) * 6.2831853;
        for (int i = 0; i < taps; i++) {
            float f = (float(i) + 0.5) / float(taps);
            float a = float(i) * 2.39996323 + jitter;
            float2 at = position + float2(cos(a), sin(a)) * sqrt(f) * radius + smear * (f - 0.5);
            sum += layer.sample(at);
            if (fringe > 0.01) {
                half4 w = layer.sample(at + split), c = layer.sample(at - split);
                sumWarm += w.r; sumCool += c.b; sumEdge += max(w.a, c.a);
            }
        }
        colour = sum / half(taps);
        warm = sumWarm / half(taps); cool = sumCool / half(taps); edge = sumEdge / half(taps);
    }
    if (fringe > 0.01) {
        colour.r = mix(colour.r, warm, 0.6h);
        colour.b = mix(colour.b, cool, 0.6h);
        colour.a = max(colour.a, edge * 0.6h);
    }

    float2 q = position / size - 0.5;
    float shade = 1.0 - vignette * smoothstep(0.22, 0.82, length(q * float2(1.0, 1.12)));
    colour.rgb *= half(shade);
    return colour;
}

static float inkLuma(SwiftUI::Layer layer, float2 p) {
    half4 c = layer.sample(p);
    return dot(float3(float(c.r), float(c.g), float(c.b)), float3(0.299, 0.587, 0.114));
}

/// Rows of pen strokes at one angle: `spacing` apart, wavering a little, lifted off the paper in places.
static float hatch(float2 p, float2 dir, float spacing, float width, float seed) {
    float across = dot(p, float2(-dir.y, dir.x)) / spacing + editNoise(p * 0.006 + seed) * 0.7;
    float along = dot(p, dir) / spacing;
    float line = 1.0 - smoothstep(width, width + 0.16, abs(fract(across) - 0.5));
    float row = floor(across);
    // A stroke is not a ruled line: its pressure varies and it stops and starts.
    float pressure = 0.55 + 0.45 * editNoise(float2(along * 0.35 + seed, row * 3.7));
    float lifted = smoothstep(0.24, 0.38, editNoise(float2(along * 0.11 + row * 1.9, row * 0.7 + seed)));
    return line * pressure * lifted;
}

/// The layer redrawn in ballpoint: outlines where the picture changes, and hatching that thickens as it
/// darkens, crossing itself in the deepest shade. Only ink comes back; the paper shows through.
/// `boil` reseeds the pen's waver, a few times a second, the way a redrawn frame never quite matches.
[[ stitchable ]] half4 inkSketch(float2 position, SwiftUI::Layer layer, float2 size, half4 ink, float weight, float boil) {
    float unit = max(0.75, size.y / 1100.0);
    float2 wobble = (float2(editNoise(position * 0.016 + boil * 3.1), editNoise(position * 0.016 + 40.0 - boil * 2.3)) - 0.5) * 3.4 * unit;
    float2 p = position + wobble;

    float r = 1.25 * unit;
    float tl = inkLuma(layer, p + float2(-r, -r)), tc = inkLuma(layer, p + float2(0.0, -r)), tr = inkLuma(layer, p + float2(r, -r));
    float ml = inkLuma(layer, p + float2(-r, 0.0)), mc = inkLuma(layer, p), mr = inkLuma(layer, p + float2(r, 0.0));
    float bl = inkLuma(layer, p + float2(-r, r)), bc = inkLuma(layer, p + float2(0.0, r)), br = inkLuma(layer, p + float2(r, r));
    float gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl);
    float gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr);
    float edge = smoothstep(0.30, 0.66, length(float2(gx, gy)) * weight);
    // A second, looser pass a little off the first: a pen goes over its outlines twice.
    float2 p2 = p + float2(1.7, -1.3) * unit;
    float e2x = inkLuma(layer, p2 + float2(r, 0.0)) - inkLuma(layer, p2 - float2(r, 0.0));
    float e2y = inkLuma(layer, p2 + float2(0.0, r)) - inkLuma(layer, p2 - float2(0.0, r));
    edge = max(edge, 0.42 * smoothstep(0.16, 0.40, length(float2(e2x, e2y)) * weight * 1.6));

    float tone = (tl + tc + tr + ml + mc + mr + bl + bc + br) / 9.0;
    float spacing = 5.6 * unit;
    float shade = 0.0;
    shade = max(shade, hatch(p, float2(0.819, -0.574), spacing, 0.10, boil) * smoothstep(0.62, 0.44, tone) * 0.55);
    shade = max(shade, hatch(p, float2(0.574, 0.819), spacing * 0.86, 0.11, boil + 7.0) * smoothstep(0.42, 0.26, tone) * 0.68);
    shade = max(shade, hatch(p, float2(0.985, 0.174), spacing * 0.64, 0.14, boil + 13.0) * smoothstep(0.24, 0.09, tone) * 0.82);

    float a = clamp(max(edge, shade), 0.0, 1.0) * float(ink.a);
    return half4(ink.rgb / max(ink.a, 0.001h) * half(a), half(a));
}

/// Lettering cut from the grooves of a record, and always readable. The layer holds plain letters; what
/// comes back is those letters as a faint solid body with concentric rings about `centre` drawn across
/// it. A wave passing outward (`wave` is its radius, `width` its thickness, `strength` how hard it hits)
/// never breaks a letter: it colours the rings it crosses, and throws short dashes of the same rings a
/// little way round the circle, into the empty sheet beside the letters.
[[ stitchable ]] half4 ringType(float2 position, SwiftUI::Layer layer, float2 size, float2 centre, float spacing, half4 ink,
                                float wave, float width, float strength, float time, half4 c1, half4 c2, half4 c3, half4 c4) {
    float2 d = position - centre;
    float r = length(d);
    float theta = atan2(d.y, d.x);
    float ring = floor(r / spacing);
    float within = fract(r / spacing);
    float line = smoothstep(0.0, 0.08, within) * (1.0 - smoothstep(0.66, 0.76, within));
    float h = editHash(float2(ring, 7.0));
    float band = exp(-pow((r - wave) / max(width, 1.0), 2.0)) * strength;

    float pick = floor(fract(h * 7.31) * 4.0);
    half4 tint = pick < 1.0 ? c1 : (pick < 2.0 ? c2 : (pick < 3.0 ? c3 : c4));

    // The letter itself, where it stands.
    float body = float(layer.sample(position).a);
    float bodyAlpha = body * (line + (1.0 - line) * 0.36);
    half3 bodyColour = mix(ink.rgb, tint.rgb, half(line * smoothstep(0.10, 0.42, band) * 0.9));

    // Sparks: the same ring a little further round, in dashes, only where the sheet is empty.
    float turn = band * ((h - 0.5) * 1.5 + sin(time * (1.0 + h * 2.0) + h * 6.2831853) * 0.22);
    float angle = theta - turn;
    float thrown = float(layer.sample(centre + float2(cos(angle), sin(angle)) * r).a);
    float count = 4.0 + floor(h * 10.0);
    float dash = step(fract(angle * count / 6.2831853 + h), 0.42);
    float spark = thrown * line * dash * smoothstep(0.08, 0.36, band) * (1.0 - body) * 0.9;

    float a = bodyAlpha + spark * (1.0 - bodyAlpha);
    half3 rgb = bodyColour * half(bodyAlpha) + tint.rgb * half(spark * (1.0 - bodyAlpha));
    return half4(rgb, half(a));
}

/// A hand that cannot draw the same line twice: everything is pushed about by a slow waver and a fine
/// tremor, both reseeded whenever `boil` changes.
[[ stitchable ]] float2 handWobble(float2 position, float2 size, float amount, float boil) {
    float2 p = position / max(size.y, 1.0) * 13.0;
    float2 slow = float2(editNoise(p + boil * 7.3), editNoise(p + 31.7 - boil * 5.1)) - 0.5;
    float2 fine = float2(editNoise(p * 3.3 + boil * 2.1), editNoise(p * 3.3 + 9.0 - boil * 1.7)) - 0.5;
    return position + (slow + fine * 0.42) * amount;
}

/// A page of type seen through a swelling glass: the middle is brought forward and the edges left where
/// they are. It only ever looks inward, so nothing from outside the page is asked for.
[[ stitchable ]] float2 typeHall(float2 position, float2 size, float2 centre, float depth) {
    float2 d = (position - centre) / (size * 0.5);
    float inner = 1.0 - clamp(dot(d, d) * 0.62, 0.0, 1.0);
    return centre + d * (1.0 - depth * 0.46 * inner * inner) * size * 0.5;
}

/// A picture seen through thick, slowly moving glass: a broad drift, a finer shiver, and three lenses
/// wandering across it that draw the picture in toward their middles.
[[ stitchable ]] float2 glassFlow(float2 position, float2 size, float time, float strength) {
    float m = min(size.x, size.y);
    float2 uv = (position - 0.5 * size) / m;
    float2 broad = float2(editNoise(uv * 1.5 + float2(0.0, time * 0.10)), editNoise(uv * 1.5 + float2(4.1, 2.3) - float2(time * 0.08, 0.0))) - 0.5;
    float2 fine = float2(editNoise(uv * 4.2 + time * 0.13), editNoise(uv * 4.2 + 7.7 - time * 0.11)) - 0.5;
    float2 off = broad + fine * 0.22;
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        float2 c = float2(0.62 * sin(time * 0.07 * (k + 1.0) + k * 2.1), 0.36 * cos(time * 0.06 * (k + 1.3) + k * 1.7));
        float2 d = uv - c;
        off -= d * exp(-dot(d, d) / 0.05) * 1.25;
    }
    return position + off * strength;
}
