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
    float mapVersion;
    vec4 cropOld;
    vec4 cropNew;
    vec4 ink;
    vec4 ember;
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

    float subjectZoom = 1.0 + 0.012 * (1.0 - ease((t - 0.95) / 0.05));
    float backgroundZoom = subjectZoom;
    vec4 field = texture(fieldTex, newUv(uv, subjectZoom));
    float signedMap = field.b * 2.0 - 1.0;
    float distancePx = signedMap * 16.0 * sw * subjectZoom / (fw * cropNew.z);
    float pixel = max(fwidth(distancePx), 0.75 * sw / (fw * cropNew.z));
    float inside = 1.0 - smoothstep(-pixel, pixel, distancePx);

    float back = ease(t / 0.08);
    vec4 stage = old;
    stage.rgb = mix(old.rgb, vec3(dot(old.rgb, vec3(0.299, 0.587, 0.114))), 0.25 * back)
              * (1.0 - 0.2 * back);
    float luminance = dot(old.rgb, vec3(0.299, 0.587, 0.114));
    vec4 matte = vec4(mix(vec3(luminance), ink.rgb, 0.12) * 0.35, old.a);
    vec2 grid = vec2(sw, sh) / 4.0;
    vec2 cell = (floor(uv * grid) + 0.5) / grid;
    float innerP = ease((t - 0.28) / 0.34) * 1.16 - 0.04;
    float outerP = ease((t - 0.55) / 0.40) * 1.02 - 0.01;
    float fill = 1.0 - smoothstep(innerP - 0.02, innerP + 0.02, field.g + 0.05 * (1.0 - uv.y));
    vec4 subjectBase = mix(stage, matte, ease((t - 0.08) / 0.12));
    vec4 subject = mix(subjectBase, texture(newTex, newUv(uv, subjectZoom)), fill);
    vec4 background = surface(newUv(cell, backgroundZoom)) <= outerP
        ? texture(newTex, newUv(uv, backgroundZoom)) : stage;
    vec4 color = mix(background, subject, inside);

    float draw = ease((t - 0.14) / 0.20);
    vec2 phaseUv = newUv(uv, subjectZoom);
    vec2 phasePixel = (floor(phaseUv * vec2(lw, lh)) + 0.5) / vec2(lw, lh);
    float low = texture(lineTex, phasePixel).r;
    float high = texture(fieldTex, phasePixel).r;
    float packed = floor(high * 255.0 + 0.5) * 256.0 + floor(low * 255.0 + 0.5);
    float contour = mapVersion >= 2.0 ? max(0.0, (packed - 1.0) / 65534.0) : low;
    float fade = 1.0 - ease((t - 0.55) / 0.17);
    if ((mapVersion >= 2.0 ? packed > 0.0 : low > 0.0) && contour <= draw && fade > 0.0) {
        float head = abs(contour - draw);
        float taper = 1.0 - 0.6 * smoothstep(draw - 0.05, draw, contour);
        float width = max(1.2, sh * 0.00075) * taper;
        float grain = 0.82 + 0.18 * fract(sin(dot(floor(uv * vec2(sw, sh) / 1.5), vec2(12.9898, 78.233))) * 43758.5453);
        float coverage = (1.0 - smoothstep(width * 0.5 - pixel, width * 0.5 + pixel, abs(distancePx))) * grain;
        float pen = exp(-head / 0.015);
        coverage = clamp(coverage * (1.0 + 1.6 * pen), 0.0, 1.0);
        float offsetStroke = 1.0 - smoothstep(width * 0.5 - pixel, width * 0.5 + pixel, abs(distancePx + 1.5));
        color.rgb = mix(color.rgb, ember.rgb * color.a, offsetStroke * 0.22 * (1.0 - ease(t / 0.35)));
        color.rgb = mix(color.rgb, ink.rgb * color.a, coverage * 0.85 * fade);
    }
    fragColor = color * qt_Opacity;
}
