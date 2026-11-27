#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 effectColor;
    vec2 totalSize;
    vec2 boxSize;
    float cornerRadius;
    float blurPx;
    float offsetY;
    float spread;
};

float sdRoundedBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - (b - vec2(r));
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void main() {
    vec2 px = qt_TexCoord0 * totalSize;
    vec2 center = totalSize * 0.5;
    vec2 innerHalf = max(vec2(1.0), boxSize * 0.5);
    float rBase = clamp(cornerRadius, 0.0, min(innerHalf.x, innerHalf.y));

    float dCut = sdRoundedBox(px - center, innerHalf, rBase);
    float outsideMask = smoothstep(-0.75, 1.0, dCut);

    vec2 shiftedHalf = max(vec2(1.0), innerHalf + vec2(spread));
    float rShifted = clamp(cornerRadius + spread, 0.0, min(shiftedHalf.x, shiftedHalf.y));
    float dGlow = sdRoundedBox(px - (center + vec2(0.0, offsetY)), shiftedHalf, rShifted);

    float sigma = max(2.0, blurPx * 0.45);
    float dist = max(0.0, dGlow);
    float alpha = exp(-(dist * dist) / (2.0 * sigma * sigma));

    // Guarantee smooth falloff to exact 0.0 at every pixel of the quad perimeter
    // so ShaderEffect bounds can never appear as faint rectangular cuts.
    float edgeDist = min(min(px.x, totalSize.x - px.x), min(px.y, totalSize.y - px.y));
    float edgeFade = smoothstep(0.0, max(6.0, blurPx * 0.65), edgeDist);

    float outA = effectColor.a * alpha * edgeFade * outsideMask * qt_Opacity;
    fragColor = vec4(effectColor.rgb * outA, outA);
}
