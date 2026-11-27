#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 glowColor;
    vec2 boxSize;
    vec2 pointerPos;
    float glowRadius;
    float cornerRadius;
    float maxOpacity;
    float intensity;
};

void main() {
    vec2 uvPos = qt_TexCoord0 * boxSize;
    vec2 halfSize = max(vec2(1.0), boxSize * 0.5 - vec2(0.5));
    float r = clamp(cornerRadius, 0.0, min(halfSize.x, halfSize.y));
    vec2 d = abs(uvPos - boxSize * 0.5) - (halfSize - vec2(r));
    float sdf = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
    float mask = 1.0 - smoothstep(-0.75, 0.75, sdf);

    float dist = length(uvPos - pointerPos);
    float t = clamp(dist / max(glowRadius, 1.0), 0.0, 1.0);
    float falloff = pow(1.0 - t, 2.2);

    float a = glowColor.a * maxOpacity * intensity * falloff * mask * qt_Opacity;
    fragColor = vec4(glowColor.rgb * a, a);
}
