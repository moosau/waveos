#version 440
// The superellipse lens, dispersion, reflection rim and ambient-occlusion model is
// ported from Cutefish Compositor (Copyright 2026 Reion Wong, BSD-3-Clause; see NOTICE
// and shared/design/LICENSE-Cutefish-BSD-3-Clause.txt).

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;              // logical size in px
    float radius;           // corner radius in px
    float smoothing;        // squircle superellipse factor (0.73 = continuous corners)
    float bevelHeight;      // curved refractive rim width in px
    float refraction;       // max inward UV displacement in px
    float dispersion;       // RGB chromatic dispersion offset in px
    float saturation;       // backdrop vibrancy multiplier
    float contrast;         // backdrop contrast multiplier
    float specularStrength; // live-mode rim specular glint intensity
    float rimWidth;         // core rim width in px
    float innerShadow;      // live-mode top-lit inner bevel shadow strength
    float darkMode;         // 0.0 = Light, 1.0 = Dark
    float hasBackdrop;      // 1.0 = sample live backdrop texture, 0.0 = overlay-only
    float reducedTransp;    // 1.0 = solid opaque accessibility fallback
    vec4 tintColor;         // RGBA glass tint / fill
    vec4 solidFallback;     // RGBA opaque fallback when reducedTransp == 1
    vec4 hairlineColor;     // 1px outer border
    vec2 lightDir;          // normalized directional light vector (default top-left)
    float frost;            // milky frosted haze strength (0..1, live mode)
    float grain;            // fine frosted micro-grain intensity (live mode)
    float pixelRatio;       // device pixel ratio for crisp grain sizing
    float blurRadius;       // backdrop blur radius in px (live mode)

    // Authored face parameters (overlay mode), matching WaveOS.Design's glass face.
    vec4 sheenColor;        // light running down from the top
    float sheenReach;       // how far down the glass the sheen reaches (0..1)
    vec4 rimBrightColor;    // rim colour where it catches the light
    vec4 rimDimColor;       // rim colour on the far side
    float rimOneSided;      // 1.0 = lit from the top left only
    float innerWidth;       // fainter band just inside the rim
    vec4 innerBrightColor;
    vec4 innerDimColor;
    vec4 innerShadowColor;  // shadow the raised top rim casts inside the glass
    float innerShadowDepth;
    vec4 innerGlowColor;    // light caught along the bottom and sides
    float innerGlowDepth;
    float useAuthoredRim;   // 1.0 = use authored face parameters

    // Cutefish lens model: superellipse refraction, chromatic split, reflection rim, AO.
    vec2 lensLight;         // xy of the light direction; z is 0.38 in the shader
    float lensDepth;        // surface depth in px
    float lensIor;          // index of refraction
    float lensProfile;      // superellipse surface exponent
    float lensChroma;       // red/blue split as a fraction of displacement
    float lensShininess;    // specular exponent
    float lensSheen;        // sheen strength
    float lensAmbient;      // ambient occlusion strength
    float lensAmbientRadius;// ambient occlusion radius in px
    float lensRim;          // rim intensity (0..1)
    float lensRimReflects;  // 1.0 = reflection rim
};

layout(binding = 1) uniform sampler2D backdropTex;

// WaveOS's continuous corners (shared/design/src/Squircle.h): each corner a curve, a
// circular arc of the requested radius and a curve again, reaching (1 + smoothing) times
// the radius along each side. The smoothing gives way where the sides are too short, so a
// capsule's ends are true half circles. This is the same construction as
// windows/glass/shaders/glass_core.frag, so the GPU glass and Qt's SquircleRect agree.
vec2 squircleCornerCurve(float t, float e, float a, float b, float c, float d)
{
    float s = 1.0 - t;
    return vec2(t * t * t * d,
                s * s * s * e + 3.0 * s * s * t * (e - a) + 3.0 * s * t * t * (e - a - b) + t * t * t * (e - a - b - c));
}

vec2 squircleCornerSlope(float t, float e, float a, float b, float c, float d)
{
    float s = 1.0 - t;
    return vec2(3.0 * t * t * d,
                -3.0 * s * s * a - 6.0 * s * t * b - 3.0 * t * t * c);
}

// Signed distance to a rounded box with continuous corners: positive outside, negative
// inside; `outward` is the direction out of the shape at the nearest point of its edge.
float squircleSDF(vec2 p, vec2 halfSize, float r, float smoothK, out vec2 outward)
{
    float room = min(halfSize.x, halfSize.y);
    float radius = clamp(r, 0.0, room);
    vec2 side = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    vec2 q = halfSize - abs(p);
    float smoothing = radius > 0.0 ? clamp(room / radius - 1.0, 0.0, clamp(smoothK, 0.0, 0.73)) : 0.0;
    float e = (1.0 + smoothing) * radius;
    if (q.x >= e || q.y >= e || radius <= 0.0) {
        if (q.x < 0.0 && q.y < 0.0) {
            vec2 corner = normalize(-q);
            outward = corner * side;
            return length(q);
        }
        if (q.x < q.y) {
            outward = vec2(side.x, 0.0);
            return -q.x;
        }
        outward = vec2(0.0, side.y);
        return -q.y;
    }

    // The corner is the same either side of its diagonal: work on the half by the side
    // the point is nearer, with u in from that side and v in from the other.
    bool swapped = q.x > q.y;
    vec2 w = swapped ? q.yx : q;
    float arc = 1.570796327 * (1.0 - smoothing);
    float chord = sin(arc * 0.5) * radius * 1.414213562;
    float beta = 0.785398163 * smoothing;
    float c = radius * tan((1.570796327 - arc) * 0.25) * cos(beta);
    float d = c * tan(beta);
    float b = (e - chord - c - d) / 3.0;
    float a = 2.0 * b;

    // The nearest point of the curve: the best of five, then Newton's method.
    float t = 0.0;
    float best = 1e20;
    for (int i = 0; i <= 4; ++i) {
        float ti = float(i) * 0.25;
        vec2 o = squircleCornerCurve(ti, e, a, b, c, d) - w;
        float dd = dot(o, o);
        if (dd < best) {
            best = dd;
            t = ti;
        }
    }
    for (int i = 0; i < 4; ++i) {
        vec2 o = squircleCornerCurve(t, e, a, b, c, d) - w;
        vec2 slope = squircleCornerSlope(t, e, a, b, c, d);
        float s = 1.0 - t;
        vec2 bend = vec2(6.0 * t * d, 6.0 * s * a - 6.0 * (s - t) * b - 6.0 * t * c);
        float f = dot(o, slope);
        float df = dot(slope, slope) + dot(o, bend);
        t = clamp(t - f / max(df, 1e-6), 0.0, 1.0);
    }
    vec2 onCurve = squircleCornerCurve(t, e, a, b, c, d);
    vec2 tangent = squircleCornerSlope(t, e, a, b, c, d);
    tangent = dot(tangent, tangent) > 1e-12 ? normalize(tangent) : vec2(0.0, -1.0);
    // Out of the shape is to the left of the curve as it runs from the side.
    vec2 normal = vec2(tangent.y, -tangent.x);
    float gap = length(w - onCurve);
    if (dot(w - onCurve, normal) < 0.0) {
        gap = -gap;
    }

    // The arc, round the centre (radius, radius), where the point lies in its half of it.
    vec2 m = w - vec2(radius);
    float angle = atan(m.y, m.x);
    if (angle < 0.0) {
        angle += 6.283185307;
    }
    float arcDistance = length(m) - radius;
    const float kCornerAngle = 3.926990817; // 5*pi/4, the corner diagonal
    if (arc > 1e-4 && angle >= kCornerAngle - arc * 0.5 && angle <= kCornerAngle + 1e-5 && abs(arcDistance) < abs(gap)) {
        gap = arcDistance;
        normal = length(m) > 1e-6 ? m / length(m) : vec2(-0.7071068);
    }

    // Back from the corner's terms: u and v grow inward, against the side's direction.
    vec2 local = swapped ? normal.yx : normal;
    outward = -local * side;
    return gap;
}

// Cutefish's superellipse glass lens (cutefish-compositor glass_fragment_shader.glsl).
float lensHeight(float sd, float band)
{
    float t = clamp(-sd / max(band, 1.0), 0.0, 1.0);
    float n = max(lensProfile, 1.01);
    return pow(max(1.0 - pow(1.0 - t, n), 0.0), 1.0 / n) * max(lensDepth, 0.0);
}

vec3 lensNormal(float sd, vec2 outward, float band)
{
    float slope = lensHeight(sd + 1.0, band) - lensHeight(sd, band);
    float limit = max(lensDepth, 0.0) / max(band * 0.7, 1.0);
    return normalize(vec3(-outward * clamp(slope, -limit, limit), 1.0));
}

vec2 lensOffset(float sd, vec2 outward, float band, float displacement, float minHalf)
{
    vec3 ray = refract(vec3(0.0, 0.0, -1.0), lensNormal(sd, outward, band), 1.0 / max(lensIor, 1.001));
    if (length(ray) < 0.0001) {
        return vec2(0.0);
    }
    return ray.xy / max(-ray.z, 0.45) * min(displacement, minHalf * 0.9);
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
// (plus the centre sample) in the glass surface's own pixel space.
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
        float rr = sqrt(fi / float(N)) * radiusPx;
        float a = fi * 2.39996323;
        vec2 off = vec2(cos(a), sin(a)) * rr * invSize;
        vec3 s = texture(backdropTex, clamp(cuv + off, vec2(0.002), vec2(0.998))).rgb;
        float w = 1.0 - 0.55 * (rr / radiusPx);
        sum += s * w;
        wsum += w;
    }
    return sum / wsum;
}

// Qt passes ShaderEffect colour uniforms premultiplied. Un-premultiply them so fills,
// sheens and rims are composited as authored, then premultiply once at the very end.
vec4 straightColor(vec4 c)
{
    return c.a > 0.0001 ? vec4(c.rgb / c.a, c.a) : vec4(0.0);
}

void main()
{
    vec2 pos = qt_TexCoord0 * size;
    vec2 halfSize = size * 0.5;
    vec2 p = pos - halfSize;

    vec2 outward;
    float d = squircleSDF(p, halfSize, radius, smoothing, outward);

    vec4 tint = straightColor(tintColor);
    vec4 solid = straightColor(solidFallback);
    vec4 hairline = straightColor(hairlineColor);
    vec4 sheen = straightColor(sheenColor);
    vec4 rimBright = straightColor(rimBrightColor);
    vec4 rimDim = straightColor(rimDimColor);
    vec4 innerBright = straightColor(innerBrightColor);
    vec4 innerDim = straightColor(innerDimColor);
    vec4 innerShadowCol = straightColor(innerShadowColor);
    vec4 innerGlowCol = straightColor(innerGlowColor);

    // Anti-aliased coverage: one device pixel. fwidth(d) spikes at the continuous
    // corner's diagonal crease and would spread thin lines out of every corner.
    float aa = 1.0 / max(pixelRatio, 0.5);
    float coverage = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
    if (coverage <= 0.001) {
        discard;
    }

    float inward = max(-d, 0.0);

    // Accessibility fallback: solid crisp surface + 1px hairline
    if (reducedTransp > 0.5) {
        float edgeMask = 1.0 - smoothstep(0.0, 1.25, inward);
        vec3 col = mix(solid.rgb, hairline.rgb, edgeMask * hairline.a);
        float solidAlpha = solid.a * coverage * qt_Opacity;
        fragColor = vec4(col * solidAlpha, solidAlpha);
        return;
    }

    float minHalf = min(halfSize.x, halfSize.y);
    float band = clamp(bevelHeight > 0.0 ? bevelHeight : radius, 1.0, minHalf);
    vec2 dispPx = lensOffset(d, outward, band, max(refraction, 0.0), minHalf);

    vec3 glassRgb = tint.rgb;
    float glassAlpha = tint.a;

    if (hasBackdrop > 0.5) {
        vec2 invSize = 1.0 / max(size, vec2(1.0));
        float blurPx = clamp(blurRadius, 0.0, 96.0);
        float split = clamp(lensChroma, 0.0, 1.0);
        vec3 refracted;
        if (length(dispPx) > 0.001) {
            vec2 uvG = qt_TexCoord0 + dispPx * invSize;
            if (split > 0.001) {
                vec2 uvR = qt_TexCoord0 + dispPx * (1.0 + split) * invSize;
                vec2 uvB = qt_TexCoord0 + dispPx * (1.0 - split) * invSize;
                refracted = vec3(
                    blurredBackdrop(uvR, blurPx).r,
                    blurredBackdrop(uvG, blurPx).g,
                    blurredBackdrop(uvB, blurPx).b
                );
            } else {
                refracted = blurredBackdrop(uvG, blurPx);
            }
        } else {
            refracted = blurredBackdrop(qt_TexCoord0, blurPx);
        }

        refracted = adjustVibrancy(refracted, saturation, contrast);

        if (lensAmbient > 0.0) {
            float occluded = 1.0 - smoothstep(0.0, max(lensAmbientRadius, 0.001), inward);
            refracted *= 1.0 - occluded * clamp(lensAmbient, 0.0, 1.0);
        }

        float frostAmt = clamp(frost, 0.0, 1.0);
        vec3 hazeColor = mix(vec3(1.0), vec3(0.78, 0.83, 0.94), darkMode);
        float hazeStrength = frostAmt * mix(0.24, 0.17, darkMode);
        refracted = mix(refracted, hazeColor, hazeStrength);

        float grainNoise = hash12(floor(pos * max(pixelRatio, 0.5))) - 0.5;
        refracted += grainNoise * grain * 2.0;

        glassRgb = mix(refracted, tint.rgb, tint.a);
        glassAlpha = 1.0;
    }

    if (useAuthoredRim > 0.5) {
        // Overlay mode: the fill's top sheen.
        if (sheen.a > 0.001 && sheenReach > 0.0) {
            float t = clamp(pos.y / max(size.y * sheenReach, 1.0), 0.0, 1.0);
            float sa = sheen.a * (1.0 - t);
            glassRgb = mix(glassRgb, sheen.rgb, sa);
            glassAlpha = sa + glassAlpha * (1.0 - sa);
        }

        // Direction of the rim relative to the light: cos^2 from the top left and bottom
        // right (or the top left alone).
        float t;
        if (rimOneSided > 0.5) {
            float c = max(0.0, dot(outward, vec2(-0.70710678, -0.70710678)));
            t = c * c;
        } else {
            float c = (outward.x + outward.y) * 0.70710678;
            t = c * c;
        }
        float bandAA = max(aa, 0.75);

        if (rimWidth > 0.0) {
            float m = 1.0 - smoothstep(rimWidth - bandAA * 0.5, rimWidth + bandAA * 0.5, inward);
            vec4 col = mix(rimDimColor, rimBrightColor, t);
            float a = col.a * m;
            glassRgb = mix(glassRgb, col.rgb, a);
            glassAlpha = a + glassAlpha * (1.0 - a);
        }
        if (innerWidth > 0.0) {
            float innerStart = rimWidth;
            float innerEnd = rimWidth + innerWidth;
            float m = smoothstep(innerStart - bandAA * 0.5, innerStart + bandAA * 0.5, inward)
                    * (1.0 - smoothstep(innerEnd - bandAA * 0.5, innerEnd + bandAA * 0.5, inward));
            vec4 col = mix(innerDimColor, innerBrightColor, t);
            float a = col.a * m;
            glassRgb = mix(glassRgb, col.rgb, a);
            glassAlpha = a + glassAlpha * (1.0 - a);
        }

        if (innerShadowCol.a > 0.001 && innerShadowDepth > 0.0) {
            float dd = inward - rimWidth;
            if (dd > 0.0 && dd < innerShadowDepth) {
                float deep = sin(3.14159265 * dd / innerShadowDepth);
                float up = max(-outward.y, 0.0);
                float a = innerShadowCol.a * deep * up * up;
                glassRgb = mix(glassRgb, innerShadowCol.rgb, a);
            }
        }
        if (innerGlowCol.a > 0.001 && innerGlowDepth > 0.0) {
            float dd = inward - rimWidth;
            if (dd > 0.0 && dd < innerGlowDepth) {
                float near = exp(-2.0 * dd / innerGlowDepth);
                float round = clamp(0.9 - 0.9 * outward.y, 0.0, 1.0);
                float a = innerGlowCol.a * near * round;
                glassRgb = mix(glassRgb, innerGlowCol.rgb, a);
            }
        }
        if (hairline.a > 0.001) {
            float hm = 1.0 - smoothstep(0.0, 1.0, inward);
            glassRgb = mix(glassRgb, hairline.rgb, hm * hairline.a);
        }
    } else {
        // Live mode: Cutefish's normal-driven specular, sheen and rim.
        if (specularStrength > 0.0 || lensSheen > 0.0) {
            vec3 normal = lensNormal(d, outward, band);
            vec3 L = normalize(vec3(lensLight, 0.38));
            vec3 reflected = reflect(-L, normal);
            float specular = pow(max(reflected.z, 0.0), max(lensShininess, 1.0)) * max(specularStrength, 0.0);
            float sheenLight = pow(max(dot(normal, L), 0.0), 1.65) * max(lensSheen, 0.0);
            vec3 lit = vec3(specular + sheenLight);
            glassRgb = glassRgb + lit - glassRgb * lit;
            float peak = max(glassRgb.r, max(glassRgb.g, glassRgb.b));
            if (peak > 1.0) {
                glassRgb /= peak;
            }
        }
        if (lensRim > 0.0) {
            float intensity = clamp(lensRim, 0.0, 1.0);
            float px = max(pixelRatio, 1.0);
            bool reflects = lensRimReflects > 0.5;
            float facing = outward.y * outward.y;
            float lit = reflects ? facing * facing
                                 : abs(outward.y) * mix(1.0, 0.35, 0.5 + 0.5 * outward.y);
            float litWidth = max(0.75 * px, 1.0);
            float shadeWidth = max(0.5 * px, 1.0);
            float litStart = reflects ? shadeWidth * (1.0 - lit) : shadeWidth;
            float rimLine = clamp(min(inward + 0.5, litStart + litWidth) - max(inward - 0.5, litStart), 0.0, 1.0);
            float glow = exp(-max(inward - litStart - litWidth, 0.0) / (1.7 * px))
                       * clamp(inward + 0.5 - litStart, 0.0, 1.0);
            float luma = dot(glassRgb, vec3(0.2126, 0.7152, 0.0722));
            float headroom = 1.0 - smoothstep(0.88, 1.0, luma);
            glassRgb += intensity * lit * headroom * (reflects ? 0.11 : 0.075) * glow;
            if (reflects) {
                float mirrorWidth = max(1.25 * px, 1.5);
                float mirror = clamp(min(inward + 0.5, litStart + mirrorWidth) - max(inward - 0.5, litStart), 0.0, 1.0);
                float reflected = intensity * lit * mirror;
                if (reflected > 0.0 && hasBackdrop > 0.5) {
                    vec2 high = vec2(0.998);
                    float across = min(2.0 * length(outward * halfSize) + 4.0 * px, 160.0 * px);
                    vec3 far = texture(backdropTex, clamp(qt_TexCoord0 - outward * across / size, vec2(0.002), high)).rgb;
                    far = max(mix(vec3(dot(far, vec3(0.2126, 0.7152, 0.0722))), far, 2.2), 0.0);
                    glassRgb = mix(glassRgb, min(glassRgb + far, vec3(1.0)), reflected);
                    float under = dot(texture(backdropTex, clamp(qt_TexCoord0, vec2(0.002), high)).rgb, vec3(0.2126, 0.7152, 0.0722));
                    glassRgb = mix(glassRgb, min(glassRgb + 0.32 * (1.0 - under), vec3(1.0)), intensity * lit * rimLine);
                }
            } else {
                glassRgb = 1.0 - (1.0 - glassRgb) * (1.0 - intensity * lit * 0.43 * rimLine);
            }
            float shade = (0.3 + 0.7 * outward.x * outward.x) * (1.0 - smoothstep(shadeWidth - 0.5, shadeWidth + 0.5, inward));
            glassRgb = mix(glassRgb, glassRgb * (1.0 - 0.1 * intensity) - 0.05 * intensity, shade);
            glassRgb = clamp(glassRgb, 0.0, 1.0);
        }
        float topFacing = max(dot(outward, vec2(0.0, -1.0)), 0.0);
        float shadowBand = (1.0 - smoothstep(0.0, max(band * 0.85, 4.0), max(inward - rimWidth, 0.0))) * topFacing;
        glassRgb *= 1.0 - innerShadow * shadowBand;
        float hairlineMask = 1.0 - smoothstep(0.0, 1.0, inward);
        glassRgb = mix(glassRgb, hairline.rgb, hairlineMask * hairline.a * 0.65);
    }

    // Premultiplied alpha output for Qt Quick ShaderEffect
    float outAlpha = glassAlpha * coverage * qt_Opacity;
    fragColor = vec4(glassRgb * outAlpha, outAlpha);
}
