#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;      // total shadow item size (panel + 2*padding)
    vec2 panelSize;     // inner glass panel size
    float radius;       // squircle corner radius
    float smoothing;    // squircle smoothing
    float blurRadius;   // soft ambient shadow spread
    float offsetY;      // vertical offset of ambient shadow
    float contactBlur;  // tight contact shadow spread
    float contactY;     // vertical offset of contact shadow
    vec4 ambientColor;  // ambient shadow RGBA
    vec4 contactColor;  // contact shadow RGBA
};

float squircleDist(vec2 p, vec2 halfSize, float r, float smoothK)
{
    float minHalf = min(halfSize.x, halfSize.y);
    float rc = clamp(r, 0.0, minHalf);
    float n = mix(2.0, 5.0, clamp(smoothK, 0.0, 1.0));
    vec2 inner = max(halfSize - vec2(rc), vec2(0.0));
    vec2 q = abs(p) - inner;
    if (q.x > 0.0 && q.y > 0.0 && rc > 0.001) {
        vec2 u = q / rc;
        float lp = pow(pow(u.x, n) + pow(u.y, n), 1.0 / n);
        return (lp - 1.0) * rc;
    }
    return max(q.x, q.y) - rc;
}

void main()
{
    vec2 pos = qt_TexCoord0 * itemSize;
    vec2 center = itemSize * 0.5;
    vec2 halfPanel = panelSize * 0.5;

    // Cut out the exact interior of the glass panel so shadow never muddies translucent glass
    float dSelf = squircleDist(pos - center, halfPanel, radius, smoothing);
    float outsideMask = smoothstep(-0.5, 0.75, dSelf);
    if (outsideMask <= 0.001) {
        discard;
    }

    // Soft ambient shadow (analytical Gaussian-like falloff over squircle SDF)
    float dAmb = squircleDist(pos - center - vec2(0.0, offsetY), halfPanel, radius, smoothing);
    float ambSigma = max(blurRadius * 0.5, 1.0);
    float ambFalloff = exp(-max(dAmb, 0.0) * max(dAmb, 0.0) / (2.0 * ambSigma * ambSigma));
    if (dAmb < 0.0) {
        ambFalloff = 1.0;
    }

    // Tight contact shadow directly under the glass edge
    float dCon = squircleDist(pos - center - vec2(0.0, contactY), halfPanel, radius, smoothing);
    float conSigma = max(contactBlur * 0.5, 0.75);
    float conFalloff = exp(-max(dCon, 0.0) * max(dCon, 0.0) / (2.0 * conSigma * conSigma));
    if (dCon < 0.0) {
        conFalloff = 1.0;
    }

    float aAmb = ambientColor.a * ambFalloff;
    float aCon = contactColor.a * conFalloff;

    // Composite contact over ambient
    vec3 rgb = contactColor.rgb * aCon + ambientColor.rgb * aAmb * (1.0 - aCon);
    float alpha = (aCon + aAmb * (1.0 - aCon)) * outsideMask * qt_Opacity;

    fragColor = vec4(rgb * outsideMask * qt_Opacity, alpha);
}
