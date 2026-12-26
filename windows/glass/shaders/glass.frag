// The same as glass_core.frag, for GLSL ES 1.00 (made from it; change that one).

// WaveOS's Liquid Wave: one glass shape, a box with WaveOS's continuous corners, drawn
// over what is behind it.
// What is behind has been blurred already (KWin's dual Kawase passes, read here at half
// size). This bends it at the edge, as a lens with a rounded bevel bends it, and lights the
// rim. The optics are those of whynotmake-it's liquid_glass_renderer
// (liquid_glass_final_render_core.glsl, Apache-2.0; see ../NOTICE), fitted there to
// one regular glass shape: a flat face with a quarter-circle bevel at most a quarter of the
// shorter side wide, the backdrop shifted inward across it; a glint 1.2 points wide along
// the walls that face the light, with a faint bleed four widths deep; a faint shadow under
// the lit wall. Everything is in device pixels.

uniform sampler2D texUnit;
uniform mat4 colorMatrix;
uniform float offset;
uniform vec2 halfpixel;
// The glass: its centre and half its size, and its corners' radius (that of the arc in the
// middle of each corner, as Squircle.h has it).
uniform vec4 box;
uniform float radius;
uniform float opacity;
// Device pixels to a point, and the size of the picture of what is behind.
uniform float scale;
uniform vec2 backgroundSize;
// How bright the glint is (the renderer's "highlight"), and 1 for dark glass.
uniform float highlight;
uniform float dark;

varying vec2 uv;
varying vec2 vertex;

// The renderer's fitted values (GlassRim and LiquidWaveSettings' defaults), in points.
const float kRefractionHeight = 20.0;
const float kRefractionAmount = 60.0;
const float kHighlightWidth = 1.2;
const float kGlintPeak = 0.252;
const float kGlintBleed = 0.21;
const float kGlintBleedReach = 4.0;
const float kBevelShadowStrength = 0.036;
const float kBevelShadowDepth = 16.0;
const float kBevelShadowOffset = 6.0;
// Light straight down, as the renderer has it: the top and bottom walls catch it.
const vec2 kLightDirection = vec2(0.0, 1.0);
const vec3 kLuma = vec3(0.2126, 0.7152, 0.0722);

// WaveOS's continuous corners (shared/design/src/Squircle.h has the measurement): each corner
// a curve, a circular arc of the radius and a curve again, reaching (1 + kSmoothing) times
// the radius along each side, the smoothing giving way where the sides are too short.
const float kSmoothing = 0.73;

// One of the corner's curves, from the side (t = 0) to the arc (t = 1), in the corner's own
// terms: in from the side it leaves by x, in from the other side by y.
vec2 cornerCurve(float t, float e, float a, float b, float c, float d)
{
    float s = 1.0 - t;
    return vec2(t * t * t * d,
                s * s * s * e + 3.0 * s * s * t * (e - a) + 3.0 * s * t * t * (e - a - b) + t * t * t * (e - a - b - c));
}

vec2 cornerCurveSlope(float t, float e, float a, float b, float c, float d)
{
    float s = 1.0 - t;
    return vec2(3.0 * t * t * d,
                -3.0 * s * s * a - 6.0 * s * t * b - 3.0 * t * t * c);
}

// How far p (from the box's centre) is outside a box of half size `extents` with continuous
// corners of `radius`, negative inside; and the direction out of the box at the nearest
// point of its edge.
float squircleDistance(vec2 p, vec2 extents, float radius, out vec2 outward)
{
    float room = min(extents.x, extents.y);
    float r = clamp(radius, 0.0, room);
    vec2 side = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    // In from each side, positive inside.
    vec2 q = extents - abs(p);
    float smoothing = r > 0.0 ? clamp(room / r - 1.0, 0.0, kSmoothing) : 0.0;
    float e = (1.0 + smoothing) * r;
    if (q.x >= e || q.y >= e || r <= 0.0) {
        if (q.x < 0.0 && q.y < 0.0) {
            outward = normalize(-q) * side;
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
    float arc = 1.5707963 * (1.0 - smoothing);
    float chord = sin(arc * 0.5) * r * 1.4142136;
    float beta = 0.7853982 * smoothing;
    float c = r * tan((1.5707963 - arc) * 0.25) * cos(beta);
    float d = c * tan(beta);
    float b = (e - chord - c - d) / 3.0;
    float a = 2.0 * b;

    // The nearest point of the curve: the best of five, then Newton's method.
    float t = 0.0;
    float best = 1e20;
    for (int i = 0; i <= 4; ++i) {
        float ti = float(i) * 0.25;
        vec2 o = cornerCurve(ti, e, a, b, c, d) - w;
        float dd = dot(o, o);
        if (dd < best) {
            best = dd;
            t = ti;
        }
    }
    for (int i = 0; i < 4; ++i) {
        vec2 o = cornerCurve(t, e, a, b, c, d) - w;
        vec2 slope = cornerCurveSlope(t, e, a, b, c, d);
        float s = 1.0 - t;
        vec2 bend = vec2(6.0 * t * d, 6.0 * s * a - 6.0 * (s - t) * b - 6.0 * t * c);
        float f = dot(o, slope);
        float df = dot(slope, slope) + dot(o, bend);
        t = clamp(t - f / max(df, 1e-6), 0.0, 1.0);
    }
    vec2 onCurve = cornerCurve(t, e, a, b, c, d);
    vec2 tangent = cornerCurveSlope(t, e, a, b, c, d);
    tangent = dot(tangent, tangent) > 1e-12 ? normalize(tangent) : vec2(0.0, -1.0);
    // Out of the shape is to the left of the curve as it runs from the side.
    vec2 normal = vec2(tangent.y, -tangent.x);
    float gap = length(w - onCurve);
    if (dot(w - onCurve, normal) < 0.0) {
        gap = -gap;
    }

    // The arc, round the centre (r, r), where the point lies in its half of it.
    vec2 m = w - vec2(r);
    float angle = atan(m.y, m.x);
    if (angle < 0.0) {
        angle += 6.2831853;
    }
    float arcDistance = length(m) - r;
    if (arc > 1e-4 && angle >= 3.9269908 - arc * 0.5 && angle <= 3.9269908 && abs(arcDistance) < abs(gap)) {
        gap = arcDistance;
        normal = length(m) > 1e-6 ? m / length(m) : vec2(-0.7071068);
    }

    // Back from the corner's terms: u and v grow inward, against the side's direction.
    vec2 local = swapped ? normal.yx : normal;
    outward = -local * side;
    return gap;
}

// The last upsampling of the blur, as KWin's own onscreen pass does it.
vec4 backdrop(vec2 at)
{
    vec4 sum = texture2D(texUnit, at + vec2(-halfpixel.x * 2.0, 0.0) * offset);
    sum += texture2D(texUnit, at + vec2(-halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture2D(texUnit, at + vec2(0.0, halfpixel.y * 2.0) * offset);
    sum += texture2D(texUnit, at + vec2(halfpixel.x, halfpixel.y) * offset) * 2.0;
    sum += texture2D(texUnit, at + vec2(halfpixel.x * 2.0, 0.0) * offset);
    sum += texture2D(texUnit, at + vec2(halfpixel.x, -halfpixel.y) * offset) * 2.0;
    sum += texture2D(texUnit, at + vec2(0.0, -halfpixel.y * 2.0) * offset);
    sum += texture2D(texUnit, at + vec2(-halfpixel.x, -halfpixel.y) * offset) * 2.0;
    return sum / 12.0;
}

void main(void)
{
    vec2 p = vertex - box.xy;
    vec2 extents = box.zw;
    // Distance to the edge, negative inside; and the direction out of the glass.
    vec2 outward;
    float outside = squircleDistance(p, extents, radius, outward);
    float inward = -outside;
    float coverage = clamp(0.5 + inward, 0.0, 1.0);
    if (coverage <= 0.0) {
        discard;
    }

    // The bevel: the backdrop is shifted inward by the height of a quarter circle.
    float halfMinor = min(extents.x, extents.y);
    float bevel = min(kRefractionHeight * scale, 0.5 * halfMinor);
    float amount = min(kRefractionAmount * scale, halfMinor);
    float across = 1.0 - clamp(max(inward, 0.0) / max(bevel, 0.001), 0.0, 1.0);
    float shift = bevel > 0.001 ? amount * (1.0 - sqrt(1.0 - across * across)) : 0.0;
    vec2 displacement = -outward * shift;
    // The picture's rows run bottom to top.
    vec2 at = uv + vec2(displacement.x, -displacement.y) / backgroundSize;
    at = clamp(at, halfpixel, vec2(1.0) - halfpixel);
    vec4 color = backdrop(at) * colorMatrix;

    // The glint: a line along the rim, strongest on the walls across the light.
    float glintWidth = kHighlightWidth * scale;
    float profile = clamp(1.0 - max(inward, 0.0) / glintWidth, 0.0, 1.0)
        + kGlintBleed * clamp(1.0 - max(inward, 0.0) / (glintWidth * kGlintBleedReach), 0.0, 1.0);
    float tangency = abs(dot(outward, vec2(-kLightDirection.y, kLightDirection.x)));
    float glint = clamp(highlight * kGlintPeak * (1.0 - tangency) * profile, 0.0, 1.0);
    // Toward a bright white on light glass, a softer one on dark.
    vec3 glintTarget = vec3(mix(1.0, 0.85, dark));
    color.rgb = mix(color.rgb, glintTarget * color.a, glint);

    // The shadow of the raised rim on the face, under the wall the light falls on.
    float facing = dot(outward, -kLightDirection);
    float shadowShift = kBevelShadowOffset * scale * max(facing, 0.0);
    float band = 1.0 - smoothstep(0.0, kBevelShadowDepth * scale, max(inward - shadowShift, 0.0));
    color.rgb *= 1.0 - kBevelShadowStrength * band * max(facing, 0.0);

    gl_FragColor = color * coverage * opacity;
}
