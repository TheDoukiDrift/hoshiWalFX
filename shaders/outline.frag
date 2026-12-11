// SPDX-License-Identifier: GPL-3.0-only
// Outline adapted from diegoMalagrida/pocket-dots; see NOTICE.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float sw;
    float sh;
    float fw;
    float lw;
    float lh;
    vec4 cropOld;
    vec4 cropNew;
    vec4 ink;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D fieldTex;
layout(binding = 4) uniform sampler2D lineTex;

float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
vec2 newUv(vec2 uv, float zoom) {
    return cropNew.xy + (0.5 + (uv - 0.5) / zoom) * cropNew.zw;
}

float surfaceAt(vec2 texel) {
    vec2 size = vec2(lw, lh);
    vec2 bytes = texture(lineTex, (clamp(texel, vec2(0.0), size - 1.0) + 0.5) / size).gb;
    return dot(floor(bytes * 255.0 + 0.5), vec2(256.0, 1.0)) / 65535.0;
}

float surface(vec2 uv) {
    vec2 p = uv * vec2(lw, lh) - 0.5;
    vec2 i = floor(p), f = fract(p);
    return mix(mix(surfaceAt(i), surfaceAt(i + vec2(1.0, 0.0)), f.x),
               mix(surfaceAt(i + vec2(0.0, 1.0)), surfaceAt(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec4 old = texture(oldTex, cropOld.xy + uv * cropOld.zw);
    if (t <= 0.0 || t >= 1.0) {
        fragColor = (t <= 0.0 ? old : texture(newTex, newUv(uv, 1.0))) * qt_Opacity;
        return;
    }

    float subjectZoom = 1.0 + 0.03 * (1.0 - ease(t));
    float backgroundZoom = 1.0 + 0.015 * (1.0 - ease(t));
    float signedMap = texture(fieldTex, newUv(uv, subjectZoom)).b * 2.0 - 1.0;
    float distancePx = signedMap * 16.0 * sw * subjectZoom / (fw * cropNew.z);
    float pixel = max(fwidth(distancePx), 1e-3);
    float inside = clamp(0.5 - distancePx / pixel, 0.0, 1.0);

    float back = ease(t / 0.18);
    vec4 stage = old;
    stage.rgb = mix(old.rgb, vec3(dot(old.rgb, vec3(0.299, 0.587, 0.114))), 0.25 * back)
              * (1.0 - 0.2 * back);
    vec2 grid = vec2(sw, sh) / 4.0;
    vec2 cell = (floor(uv * grid) + 0.5) / grid;
    float innerP = ease((t - 0.32) / 0.32) * 1.02 - 0.01;
    float outerP = ease((t - 0.45) / 0.50) * 1.02 - 0.01;
    vec4 subject = texture(fieldTex, newUv(cell, subjectZoom)).g <= innerP
        ? texture(newTex, newUv(uv, subjectZoom)) : stage;
    vec4 background = surface(newUv(cell, backgroundZoom)) <= outerP
        ? texture(newTex, newUv(uv, backgroundZoom)) : stage;
    vec4 color = mix(background, subject, inside);

    float draw = ease((t - 0.02) / 0.33);
    float contour = texture(lineTex, newUv(uv, subjectZoom)).r;
    float fade = 1.0 - ease((t - 0.45) / 0.25);
    if (contour > 0.0 && contour <= draw && fade > 0.0) {
        float coverage = clamp(0.5 - (abs(distancePx) - 0.75) / pixel, 0.0, 1.0);
        color.rgb = mix(color.rgb, ink.rgb * color.a, coverage * 0.75 * fade);
    }
    fragColor = color * qt_Opacity;
}
