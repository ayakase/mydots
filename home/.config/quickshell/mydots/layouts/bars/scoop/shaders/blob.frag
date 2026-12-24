#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float resW;
    float resH;
    float barH;
    float barRadius;
    float smoothing;
    float panelRadius;
    float borderW;
    vec4 fillColor;
    vec4 borderColor;
    float p0On;
    float p0cx;
    float p0cy;
    float p0hw;
    float p0hh;
    float p0im00;
    float p0im01;
    float p0im10;
    float p0im11;
    float p0minEig;
    float p1On;
    float p1cx;
    float p1cy;
    float p1hw;
    float p1hh;
    float p1im00;
    float p1im01;
    float p1im10;
    float p1im11;
    float p1minEig;
};

float sdRoundedBox4(vec2 p, vec2 center, vec2 halfSize, vec4 r) {
    // r = (topRight, bottomRight, bottomLeft, topLeft)
    p -= center;
    r.xy = (p.x > 0.0) ? r.xy : r.wz;
    r.x = (p.y > 0.0) ? r.y : r.x;
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

float smin(float a, float b, float k) {
    // Caelestia circular smooth-min: adds the concave fillet where both
    // distance fields are within k of the surface.
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

float panelSd(vec2 pixel, float on, float cx, float cy, float hw, float hh,
              float im00, float im01, float im10, float im11, float minEig) {
    if (on < 0.5 || hw <= 0.0 || hh <= 0.0)
        return 1e6;
    vec2 center = vec2(cx, cy);
    mat2 invDeform = mat2(im00, im01, im10, im11);
    vec2 tp = center + invDeform * (pixel - center);

    // Caelestia cornerFill: corners touching the bar are squared off so the
    // circular smooth-min forms a true concave fillet against the bar; the
    // bottom corners stay rounded once the blob has grown away from the bar.
    float bottomDist = max((cy + hh) - barH, 0.0);
    float bottomFactor = smoothstep(0.0, smoothing, bottomDist);
    float maxR = min(hw, hh);
    float rt = min(2.0, maxR);
    float rb = min(max(2.0, panelRadius * bottomFactor), maxR);

    float d = sdRoundedBox4(tp, center, vec2(hw, hh), vec4(rt, rb, rb, rt));
    return d * max(minEig, 0.01);
}

void main() {
    vec2 pixel = qt_TexCoord0 * vec2(resW, resH);

    float d = sdRoundedBox4(
        pixel,
        vec2(resW * 0.5, barH * 0.5),
        vec2(resW * 0.5, barH * 0.5),
        vec4(0.0, barRadius, barRadius, 0.0)
    );

    d = smin(d, panelSd(pixel, p0On, p0cx, p0cy, p0hw, p0hh,
        p0im00, p0im01, p0im10, p0im11, p0minEig), smoothing);
    d = smin(d, panelSd(pixel, p1On, p1cx, p1cy, p1hw, p1hh,
        p1im00, p1im01, p1im10, p1im11, p1minEig), smoothing);

    float fw = max(fwidth(d), 0.0001);
    float shape = 1.0 - smoothstep(-fw, fw, d);

    vec3 rgb = fillColor.rgb;
    if (borderW > 0.0) {
        float ring = smoothstep(-borderW - fw, -borderW + fw, d)
                   * (1.0 - smoothstep(-fw, fw, d));
        rgb = mix(rgb, borderColor.rgb, ring * borderColor.a);
    }

    float alpha = fillColor.a * shape;
    fragColor = vec4(rgb * alpha, alpha) * qt_Opacity;
}
