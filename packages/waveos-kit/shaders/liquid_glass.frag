#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;              // logical size in px
    float radius;           // corner radius in px
    float smoothing;        // squircle superellipse factor (default ~0.73)
    float bevelHeight;      // curved refractive rim width in px
    float refraction;       // max inward UV displacement in px
    float dispersion;       // RGB chromatic dispersion offset in px
    float saturation;       // backdrop vibrancy multiplier
    float contrast;         // backdrop contrast multiplier
    float specularStrength; // rim specular glint intensity
    float rimWidth;         // core specular rim width in px
    float innerShadow;      // top-lit inner bevel shadow strength
    float darkMode;         // 0.0 = Light, 1.0 = Dark
    float hasBackdrop;      // 1.0 = sample live backdrop texture, 0.0 = overlay-only
    float reducedTransp;    // 1.0 = solid opaque accessibility fallback
    vec4 tintColor;         // RGBA glass tint
    vec4 solidFallback;     // RGBA opaque fallback when reducedTransp == 1
    vec4 hairlineColor;     // 1px outer hairline border
    vec2 lightDir;          // normalized directional light vector (default top-left)
    float frost;            // milky frosted haze strength (0..1)
    float grain;            // fine frosted micro-grain intensity
    float pixelRatio;       // device pixel ratio for crisp grain sizing
    float blurRadius;       // informational: backdrop blur radius applied upstream
};

layout(binding = 1) uniform sampler2D backdropTex;

// G2-smooth squircle SDF (superellipse-blended rounded box) + analytical outward normal.
// Negative inside, positive outside.
float squircleSDF(vec2 p, vec2 halfSize, float r, float smoothK, out vec2 outward)
{
    float minHalf = min(halfSize.x, halfSize.y);
    float rc = clamp(r, 0.0, minHalf);

    // Superellipse exponent: smoothK = 0 -> circular arc (n = 2.0),
    // smoothK = 0.73 -> continuous squircle curvature (n ~= 4.2).
    float n = mix(2.0, 5.0, clamp(smoothK, 0.0, 1.0));

    vec2 inner = max(halfSize - vec2(rc), vec2(0.0));
    vec2 q = abs(p) - inner;
    vec2 sgn = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);

    if (q.x > 0.0 && q.y > 0.0 && rc > 0.001) {
        vec2 u = q / rc;
        float lp = pow(pow(u.x, n) + pow(u.y, n), 1.0 / n);
        float d = (lp - 1.0) * rc;

        // Analytical gradient of the Lp norm for smooth normal across the squircle corner
        vec2 grad = vec2(
            pow(max(u.x, 1e-5), n - 1.0),
            pow(max(u.y, 1e-5), n - 1.0)
        );
        float gl = length(grad);
        outward = (gl > 1e-5 ? (grad / gl) : normalize(u)) * sgn;
        return d;
    }

    // Flat sides
    if (q.x > q.y) {
        outward = vec2(sgn.x, 0.0);
        return q.x - rc;
    } else {
        outward = vec2(0.0, sgn.y);
        return q.y - rc;
    }
}

vec3 adjustVibrancy(vec3 rgb, float sat, float con)
{
    float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    vec3 saturated = mix(vec3(luma), rgb, sat);
    return clamp((saturated - 0.5) * con + 0.5, 0.0, 1.0);
}

// Cheap hash for statically-positioned frosted micro-grain.
float hash12(vec2 p)
{
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Frosted backdrop blur: centre-weighted, golden-angle disc of 12 texture taps
// (plus the centre sample) in the glass surface's own pixel space. Sampling UVs
// are clamped to the captured rect, which is harmless because the refracting
// bevel also pulls its samples inward along the rim.
vec3 blurredBackdrop(vec2 uv, float radiusPx)
{
    vec2 invSize = 1.0 / max(size, vec2(1.0));
    vec2 cuv = clamp(uv, vec2(0.002), vec2(0.998));
    vec3 center = texture(backdropTex, cuv).rgb;
    if (radiusPx <= 0.5) {
        return center;
    }

    const int N = 12;
    vec3 sum = center;
    float wsum = 1.0;
    for (int i = 0; i < N; ++i) {
        float fi = float(i) + 0.5;
        float rr = sqrt(fi / float(N)) * radiusPx;   // uniform-area disc
        float a = fi * 2.39996323;                   // golden angle
        vec2 off = vec2(cos(a), sin(a)) * rr * invSize;
        vec3 s = texture(backdropTex, clamp(cuv + off, vec2(0.002), vec2(0.998))).rgb;
        float w = 1.0 - 0.55 * (rr / radiusPx);
        sum += s * w;
        wsum += w;
    }
    return sum / wsum;
}

void main()
{
    vec2 pos = qt_TexCoord0 * size;
    vec2 halfSize = size * 0.5;
    vec2 p = pos - halfSize;

    vec2 outward;
    float d = squircleSDF(p, halfSize, radius, smoothing, outward);

    // Anti-aliased coverage
    float aa = max(fwidth(d), 0.75);
    float coverage = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    if (coverage <= 0.001) {
        discard;
    }

    float inward = max(-d, 0.0);

    // Accessibility fallback: solid crisp surface + 1px hairline
    if (reducedTransp > 0.5) {
        vec3 base = solidFallback.rgb;
        float edgeMask = 1.0 - smoothstep(0.0, 1.25, inward);
        vec3 col = mix(base, hairlineColor.rgb, edgeMask * hairlineColor.a);
        fragColor = vec4(col, solidFallback.a) * coverage * qt_Opacity;
        return;
    }

    // Curved quarter-circle bevel refraction profile
    float minHalf = min(halfSize.x, halfSize.y);
    float bevel = min(bevelHeight, minHalf * 0.55);
    float refractPx = min(refraction, minHalf * 0.9);

    float across = 1.0 - clamp(inward / max(bevel, 0.001), 0.0, 1.0);
    // Smooth spherical lens thickness derivative -> strong bend near outer edge, flat in center
    float lensCurve = bevel > 0.001 ? (1.0 - sqrt(max(1.0 - across * across, 0.0))) : 0.0;
    vec2 dispPx = -outward * (refractPx * lensCurve);

    vec3 glassRgb = tintColor.rgb;
    float glassAlpha = tintColor.a;

    if (hasBackdrop > 0.5) {
        vec2 invSize = 1.0 / max(size, vec2(1.0));
        vec2 baseUv = qt_TexCoord0 + dispPx * invSize;

        // Frosted backdrop blur (radius driven by the Backdrop Blur control)
        float blurPx = clamp(blurRadius, 0.0, 96.0);

        // Subtle chromatic dispersion along high-curvature bevel: blur each
        // channel at its own slightly displaced sample point.
        vec2 dispOffset = -outward * (dispersion * lensCurve) * invSize;
        vec3 refracted;
        if (dispersion * lensCurve > 0.05) {
            vec2 uvR = baseUv + dispOffset;
            vec2 uvB = baseUv - dispOffset;
            refracted = vec3(
                blurredBackdrop(uvR, blurPx).r,
                blurredBackdrop(baseUv, blurPx).g,
                blurredBackdrop(uvB, blurPx).b
            );
        } else {
            refracted = blurredBackdrop(baseUv, blurPx);
        }

        refracted = adjustVibrancy(refracted, saturation, contrast);

        // Frost haze: milky light scatter that desaturates and lifts the
        // backdrop, keeping the surface visibly frosted in both themes.
        float frostAmt = clamp(frost, 0.0, 1.0);
        vec3 hazeColor = mix(vec3(1.0), vec3(0.78, 0.83, 0.94), darkMode);
        float hazeStrength = frostAmt * mix(0.24, 0.17, darkMode);
        refracted = mix(refracted, hazeColor, hazeStrength);

        // Frosted micro-grain (1 device pixel hash, subtle sparkle/clouding)
        float grainNoise = hash12(floor(pos * max(pixelRatio, 0.5))) - 0.5;
        refracted += grainNoise * grain * 2.0;

        // Blend glass body tint over refracted backdrop
        glassRgb = mix(refracted, tintColor.rgb, tintColor.a);
        glassAlpha = 1.0;
    }

    // Directional specular rim glint + luminous bleed (top-left & bottom-right catch light)
    vec2 L = normalize(lightDir);
    float align = dot(outward, -L);
    float primaryCatch = max(align, 0.0);
    float secondaryCatch = max(-align, 0.0) * 0.45;
    float directional = primaryCatch * primaryCatch + secondaryCatch * secondaryCatch;

    float coreRim = 1.0 - smoothstep(0.0, max(rimWidth, 0.5), inward);
    float rimBleed = (1.0 - smoothstep(0.0, max(rimWidth * 4.5, 2.0), inward)) * 0.24;
    float glint = clamp(specularStrength * (0.28 + 0.72 * directional) * (coreRim + rimBleed), 0.0, 1.0);

    vec3 glintColor = mix(vec3(1.0), vec3(0.86, 0.90, 0.98), darkMode);
    if (hasBackdrop > 0.5) {
        glassRgb = mix(glassRgb, glintColor, glint);
    } else {
        glassRgb = mix(glassRgb, glintColor, glint);
        glassAlpha = max(glassAlpha, glint * 0.85);
    }

    // Subtle inner bevel shadow directly beneath the top-lit rim
    float topFacing = max(dot(outward, vec2(0.0, -1.0)), 0.0);
    float shadowBand = (1.0 - smoothstep(0.0, max(bevel * 0.85, 4.0), max(inward - rimWidth, 0.0))) * topFacing;
    glassRgb *= 1.0 - innerShadow * shadowBand;

    // Subtle outer hairline to keep contrast over matching wallpapers
    float hairlineMask = 1.0 - smoothstep(0.0, 1.0, inward);
    glassRgb = mix(glassRgb, hairlineColor.rgb, hairlineMask * hairlineColor.a * 0.65);

    // Premultiplied alpha output for Qt Quick ShaderEffect
    float outAlpha = glassAlpha * coverage * qt_Opacity;
    fragColor = vec4(glassRgb * outAlpha, outAlpha);
}
