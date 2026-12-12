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
    float lw;
    float lh;
    float glow;
    float mapVersion;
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
    vec2 size = vec2(lw, lh);
    vec2 pixel = (clamp(floor(uv * size), vec2(0.0), size - 1.0) + 0.5) / size;
    vec2 bytes = floor(texture(lineTex, pixel).gb * 255.0 + 0.5);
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
        vec2 blur = vec2(0.004 * sin(3.14159 * t), 0.0);
        if (incoming)
            color = newAt(uv + shift) * 0.5 + (newAt(uv + shift - blur) + newAt(uv + shift + blur)) * 0.25;
        else
            color = oldAt(uv + shift) * 0.5 + (oldAt(uv + shift - blur) + oldAt(uv + shift + blur)) * 0.25;
        color.rgb += color.a * ember.rgb * glow * 0.5 * exp(-abs(uv.x - edge) * sw / 2.0) * sin(3.14159 * t);
    } else if (mode == 3) {
        float threshold = bayer(floor(uv * vec2(sw, sh) / 3.0));
        color = mix(oldAt(uv), newAt(uv), step(threshold, t));
        color.rgb += color.a * ember.rgb * glow * 0.4 * (1.0 - step(0.03, abs(threshold - t))) * sin(3.14159 * t);
    } else if (mode == 4) {
        float front = mix(-0.004, 1.004, p);
        float m = 1.0 - smoothstep(front - 0.004, front + 0.004, uv.y);
        float row = floor(uv.y * sh);
        float jitter = sin(row * 12.9898 + params.y + t * 18.0) * 0.5 * sin(3.14159 * t) / sw;
        vec2 oldPos = uv + vec2(jitter, 0.0);
        vec4 old = oldAt(oldPos);
        float smear = 0.18 * exp(-abs(uv.y - front) * sh / 20.0) * sin(3.14159 * t);
        old = mix(old, oldAt(oldPos - vec2(0.0, 0.006)), smear);
        color = mix(old, newAt(uv), m);
        float distance = abs(uv.y - front) * sh;
        color.rgb += color.a * glow * sin(3.14159 * t) * (vec3(0.8) * exp(-distance / 3.0) + ember.rgb * 0.4 * exp(-distance / 10.0));
    } else if (mode >= 6) {
        vec4 field = texture(fieldTex, newUv(uv));
        float distance = (field.b * 2.0 - 1.0) * 16.0 * sw / max(fw * cropNew.z, 1.0);
        float inside = 1.0 - smoothstep(-1.5, 1.5, distance);
        float order = orderAt(newUv(uv));
        float backgroundProgress = mix(-0.06, 1.06, ease(t / 0.55));
        float background = smoothstep(order - 0.06, order + 0.06, backgroundProgress);
        float subject = ease((t - 0.45) / 0.45);
        float traceGlow = 0.0;
        if (mode == 7) {
            vec2 size = vec2(lw, lh);
            vec2 pos = (clamp(floor(newUv(uv) * size), vec2(0.0), size - 1.0) + 0.5) / size;
            float low = texture(lineTex, pos).r;
            float high = texture(fieldTex, pos).r;
            float packed = floor(high * 255.0 + 0.5) * 256.0 + floor(low * 255.0 + 0.5);
            float phase = mapVersion >= 2.0 ? max(0.0, (packed - 1.0) / 65534.0) : low;
            float head = ease((t - 0.05) / 0.55);
            float valid = mapVersion >= 2.0 ? step(0.5, packed) : step(0.001, low);
            float traced = smoothstep(phase - 0.05, phase + 0.05, head) * valid;
            subject = max(ease((t - 0.25) / 0.6) * (1.0 - field.g), traced * ease((t - 0.2) / 0.65));
            subject = max(subject, ease((t - 0.75) / 0.2));
            traceGlow = valid * (1.0 - smoothstep(0.0, 0.06, abs(phase - head))) * inside;
        }
        if (mode == 8) {
            vec2 oldSubject = vec2(0.5) + (uv - vec2(0.5)) / (1.0 + 0.06 * p) - vec2(8.0 * p / sw, 0.0);
            vec2 oldBackground = vec2(0.5) + (uv - vec2(0.5)) / (1.0 + 0.02 * p);
            vec4 subjects = mix(oldAt(oldSubject), newAt(uv), p);
            vec4 backgrounds = mix(oldAt(oldBackground), newAt(uv), p);
            color = mix(backgrounds, subjects, inside);
        } else if (mode == 6) {
            vec4 old = oldAt(uv);
            vec4 next = newAt(uv);
            float zoom = 1.0 + 0.02 * (1.0 - subject);
            vec4 newSubject = newAt(vec2(0.5) + (uv - vec2(0.5)) / zoom);
            float dark = ease((t - 0.35) / 0.1) * (1.0 - ease((t - 0.45) / 0.1));
            vec4 oldSubject = vec4(old.rgb * (1.0 - 0.1 * dark), old.a);
            color = mix(mix(old, next, background), mix(oldSubject, newSubject, subject), inside);
        } else {
            color = mix(oldAt(uv), newAt(uv), mix(background, subject, inside));
            color.rgb += color.a * ember.rgb * glow * traceGlow * sin(3.14159 * t) * 0.35;
        }
    } else {
        vec4 old = oldAt(uv);
        float n = orderAt(uv);
        float k = mode == 5 ? 0.7 * dot(old.rgb, vec3(0.299, 0.587, 0.114)) + 0.3 * n : n;
        float width = mode == 5 ? 0.1 : 0.06;
        float m = smoothstep(k - width, k + width, mix(-width, 1.0 + width, t));
        color = mix(old, newAt(uv), m);
        if (mode == 1)
            color.rgb += color.a * ember.rgb * glow * 0.35 * exp(-abs(n - t) / 0.02) * sin(3.14159 * t);
    }
    fragColor = color * qt_Opacity;
}
