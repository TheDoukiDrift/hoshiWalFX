// SPDX-License-Identifier: GPL-3.0-only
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
    float glow;
    vec4 cropOld;
    vec4 cropNew;
    vec4 ember;
    vec4 params;
};
layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D fieldTex;
layout(binding = 4) uniform sampler2D lineTex;

float ease(float x) { x = clamp(x, 0.0, 1.0); return x * x * (3.0 - 2.0 * x); }
vec2 oldUv(vec2 uv) { return cropOld.xy + clamp(uv, 0.0, 1.0) * cropOld.zw; }
vec2 newUv(vec2 uv) { return cropNew.xy + clamp(uv, 0.0, 1.0) * cropNew.zw; }
vec4 oldAt(vec2 uv) { return texture(oldTex, oldUv(uv)); }
vec4 newAt(vec2 uv) { return texture(newTex, newUv(uv)); }
float orderAt(vec2 uv) {
    vec2 bytes = floor(texture(lineTex, uv).gb * 255.0 + 0.5);
    return dot(bytes, vec2(256.0, 1.0)) / 65535.0;
}
float bayer(vec2 p) {
    vec2 a = mod(p, 2.0);
    vec2 b = mod(floor(p / 2.0), 2.0);
    return (4.0 * (2.0 * a.x + 3.0 * a.y - 4.0 * a.x * a.y)
            + 2.0 * b.x + 3.0 * b.y - 4.0 * b.x * b.y + 0.5) / 16.0;
}
void main() {
    vec2 uv = qt_TexCoord0;
    if (t <= 0.0 || t >= 1.0) {
        fragColor = (t <= 0.0 ? oldAt(uv) : newAt(uv)) * qt_Opacity;
        return;
    }

    int mode = int(params.x + 0.5);
    float p = ease(t);
    vec4 color;
    if (mode == 2) {
        float edge = 1.0 - p;
        bool incoming = uv.x >= edge;
        vec2 shift = incoming ? vec2(-edge, 0.0) : vec2(p * 0.65, 0.0);
        color = incoming ? newAt(uv + shift) : oldAt(uv + shift);
        color.rgb += color.a * ember.rgb * glow * 0.5 * exp(-abs(uv.x - edge) * sw / 2.0) * sin(3.14159 * t);
    } else if (mode == 3) {
        float threshold = bayer(floor(uv * vec2(sw, sh) / 3.0));
        color = mix(oldAt(uv), newAt(uv), step(threshold, t));
        color.rgb += color.a * ember.rgb * glow * 0.4 * (1.0 - step(0.03, abs(threshold - t))) * sin(3.14159 * t);
    } else if (mode == 4) {
        float m = 1.0 - smoothstep(p - 0.004, p + 0.004, uv.y);
        color = mix(oldAt(uv), newAt(uv), m);
        float distance = abs(uv.y - p) * sh;
        color.rgb += color.a * glow * sin(3.14159 * t) * (vec3(0.8) * exp(-distance / 3.0) + ember.rgb * 0.4 * exp(-distance / 10.0));
    } else if (mode >= 6) {
        vec4 field = texture(fieldTex, newUv(uv));
        float distance = (field.b * 2.0 - 1.0) * 16.0 * sw / max(fw * cropNew.z, 1.0);
        float inside = 1.0 - smoothstep(-1.5, 1.5, distance);
        float order = orderAt(newUv(uv));
        float background = smoothstep(order - 0.06, order + 0.06, ease(t / 0.55));
        float subject = ease((t - 0.45) / 0.45);
        if (mode == 7) {
            float phase = texture(lineTex, newUv(uv)).r;
            float head = ease((t - 0.05) / 0.55);
            float traced = smoothstep(phase - 0.05, phase + 0.05, head);
            subject = max(ease((t - 0.25) / 0.6) * (1.0 - field.g), traced * ease((t - 0.2) / 0.65));
        }
        if (mode == 8) {
            vec2 oldSubject = vec2(0.5) + (uv - vec2(0.5)) / (1.0 + 0.06 * p) - vec2(8.0 * p / sw, 0.0);
            vec2 oldBackground = vec2(0.5) + (uv - vec2(0.5)) / (1.0 + 0.02 * p);
            vec4 subjects = mix(oldAt(oldSubject), newAt(uv), p);
            vec4 backgrounds = mix(oldAt(oldBackground), newAt(uv), p);
            color = mix(backgrounds, subjects, inside);
        } else {
            color = mix(oldAt(uv), newAt(uv), mix(background, subject, inside));
        }
    } else {
        vec4 old = oldAt(uv);
        float n = orderAt(uv);
        float k = mode == 5 ? 0.7 * dot(old.rgb, vec3(0.299, 0.587, 0.114)) + 0.3 * n : n;
        float width = mode == 5 ? 0.1 : 0.06;
        float m = smoothstep(k - width, k + width, t);
        color = mix(old, newAt(uv), m);
        if (mode == 1)
            color.rgb += color.a * ember.rgb * glow * 0.35 * exp(-abs(n - t) / 0.02) * sin(3.14159 * t);
    }
    fragColor = color * qt_Opacity;
}
