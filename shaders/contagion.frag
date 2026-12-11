// SPDX-License-Identifier: GPL-3.0-only
// Contagion adapted from diegoMalagrida/pocket-dots; see NOTICE.
#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float t;
    float fw;
    float fh;
    float lw;
    float lh;
    float glow;
    float seed;
    vec4 cropOld;
    vec4 cropNew;
    vec4 ember;
};

layout(binding = 1) uniform sampler2D oldTex;
layout(binding = 2) uniform sampler2D newTex;
layout(binding = 3) uniform sampler2D fieldTex;
layout(binding = 4) uniform sampler2D lineTex;

float escena(float x) { return x * x * (3.0 - 2.0 * x); }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed * 13.17) * 43758.5453); }

float decode16(vec2 bytes) {
    vec2 rounded = floor(bytes * 255.0 + 0.5);
    return dot(rounded, vec2(256.0, 1.0)) / 65535.0;
}

float surfaceAt(vec2 texel) {
    vec2 size = vec2(lw, lh);
    return decode16(texture(lineTex, (clamp(texel, vec2(0.0), size - 1.0) + 0.5) / size).gb);
}

float surface(vec2 uv) {
    // Interpolate decoded scalars rather than filtering the packed bytes.
    vec2 p = uv * vec2(lw, lh) - 0.5;
    vec2 i = floor(p), f = fract(p);
    return mix(mix(surfaceAt(i), surfaceAt(i + vec2(1.0, 0.0)), f.x),
               mix(surfaceAt(i + vec2(0.0, 1.0)), surfaceAt(i + vec2(1.0, 1.0)), f.x), f.y);
}

float arrivalAt(vec2 cell) {
    vec2 size = vec2(fw, fh);
    return decode16(texture(fieldTex, (clamp(cell, vec2(0.0), size - 1.0) + 0.5) / size).rg);
}

vec4 oldAt(vec2 uv) {
    return texture(oldTex, cropOld.xy + uv * cropOld.zw);
}

vec4 newAt(vec2 uv, float zoom) {
    return texture(newTex, cropNew.xy + (0.5 + (uv - 0.5) / zoom) * cropNew.zw);
}

void main() {
    vec2 uv = qt_TexCoord0;
    if (t <= 0.0) {
        fragColor = oldAt(uv) * qt_Opacity;
        return;
    }
    if (t >= 1.0) {
        fragColor = newAt(uv, 1.0) * qt_Opacity;
        return;
    }

    const float LIFE = 0.05;
    float eased = escena(t);
    float progress = eased * (1.0 + LIFE + 0.01) - 0.01;
    vec2 cell = floor(uv * vec2(fw, fh));
    float arrival = arrivalAt(cell);
    float flick = hash(cell);
    vec3 hot = mix(ember.rgb, vec3(1.0), 0.18);
    vec4 color;
    if (arrival > progress) {
        color = oldAt(uv);
        float ahead = arrival - progress;
        if (flick > 0.985 && ahead < 0.02)
            color.rgb = mix(color.rgb, hot * color.a, (1.0 - ahead / 0.02) * 0.8 * glow * step(0.0, progress));
    } else {
        color = newAt(uv, 1.0 + 0.025 * (1.0 - eased));
        bool edge = max(max(arrivalAt(cell + vec2(1.0, 0.0)), arrivalAt(cell - vec2(1.0, 0.0))),
                        max(arrivalAt(cell + vec2(0.0, 1.0)), arrivalAt(cell - vec2(0.0, 1.0)))) > progress;
        float life = clamp((progress - arrival) / LIFE, 0.0, 1.0);
        float burn = (1.0 - life) * (1.0 - life) * (edge ? 1.0 : 0.55);
        color.rgb = mix(color.rgb, hot * color.a, burn * (0.55 + 0.45 * flick) * 0.85 * glow);
    }
    color.rgb += color.a * ember.rgb * 0.22 * glow * sin(3.14159265 * t)
               * exp(-abs(surface(uv) - progress) / 0.006);
    fragColor = vec4(clamp(color.rgb, vec3(0.0), vec3(color.a)), color.a) * qt_Opacity;
}
