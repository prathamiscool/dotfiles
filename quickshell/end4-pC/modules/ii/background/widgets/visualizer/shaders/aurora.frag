#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float bass;
    float fade;
    vec2 resolution;
    float bandCount;
    float hasCover;
    vec4 color1;
    vec4 color2;
    vec4 color3;
    vec4 b0;
    vec4 b1;
    vec4 b2;
    vec4 b3;
    vec4 b4;
    vec4 b5;
    vec4 b6;
    vec4 b7;
    vec4 b8;
    vec4 b9;
    vec4 b10;
    vec4 b11;
    vec4 b12;
    vec4 p0;
    vec4 p1;
    vec4 p2;
    vec4 p3;
    vec4 p4;
    vec4 p5;
    vec4 p6;
    vec4 p7;
    vec4 p8;
    vec4 p9;
    vec4 p10;
    vec4 p11;
    vec4 p12;
};

float mirrored(float x) {
    return abs(x - 0.5) * 2.0;
}

int clampBand(int i) {
    return clamp(i, 0, max(int(bandCount) - 1, 0));
}

float bandAt(int i) {
    i = clampBand(i);
    int k = i / 4;
    int comp = i - (k * 4);
    vec4 v = vec4(0.0);
    if (k == 0) v = b0;
    else if (k == 1) v = b1;
    else if (k == 2) v = b2;
    else if (k == 3) v = b3;
    else if (k == 4) v = b4;
    else if (k == 5) v = b5;
    else if (k == 6) v = b6;
    else if (k == 7) v = b7;
    else if (k == 8) v = b8;
    else if (k == 9) v = b9;
    else if (k == 10) v = b10;
    else if (k == 11) v = b11;
    else v = b12;

    if (comp == 0) return v.x;
    if (comp == 1) return v.y;
    if (comp == 2) return v.z;
    return v.w;
}

float spectrum(float x) {
    float f = clamp(x, 0.0, 1.0) * max(bandCount - 1.0, 0.0);
    int i = int(floor(f));
    float t = f - float(i);
    float v0 = bandAt(i - 1);
    float v1 = bandAt(i);
    float v2 = bandAt(i + 1);
    float v3 = bandAt(i + 2);
    float v = v1 + 0.5 * t * (v2 - v0 + t * (2.0 * v0 - 5.0 * v1 + 4.0 * v2 - v3 + t * (3.0 * (v1 - v2) + v3 - v0)));
    return clamp(v, 0.0, 1.0);
}

float smoothSpectrum(float x) {
    return (spectrum(x - 0.06) + 2.0 * spectrum(x - 0.03) + 3.0 * spectrum(x) + 2.0 * spectrum(x + 0.03) + spectrum(x + 0.06)) / 9.0;
}

float hash(float n) {
    return fract(sin(n) * 43758.5453123);
}

float noise1D(float x) {
    float i = floor(x);
    float f = fract(x);
    return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

vec3 saturate(vec3 c, float amount) {
    float grey = dot(c, vec3(0.299, 0.587, 0.114));
    return clamp(mix(vec3(grey), c, vec3(amount)), vec3(0.0), vec3(1.0));
}

void main() {
    vec2 uv = qt_TexCoord0;
    float y = 1.0 - uv.y;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec3 light = vec3(0.0);
    float coverage = 0.0;

    for (int layer = 0; layer < 3; layer++) {
        float l = float(layer);
        float x = uv.x;
        float a = smoothSpectrum(mirrored(x) * 0.92 + 0.045 * l);

        // Multi-harmonic wild dancing aurora waves
        float w1 = sin(x * aspect * (1.4 + 0.7 * l) + time * (0.55 + 0.18 * l) + l * 2.1);
        float w2 = cos(x * aspect * (2.9 - 0.5 * l) - time * (0.75 + 0.22 * l) + l * 4.3);
        float w3 = sin(x * aspect * (4.6 + 0.9 * l) + time * (0.95 + 0.15 * l) + a * 3.0);
        float swell = 0.50 * w1 + 0.32 * w2 + 0.18 * w3;

        // Flush at bottom edge (0.015..0.065 base), taller dynamic peaks up the screen
        float h = max(0.01, (0.015 + 0.025 * l) + a * (0.64 - 0.06 * l) + (0.055 + 0.04 * a) * swell);
        h *= 1.0 + 0.18 * bass;

        float d = y - h;
        // Shimmering vertical curtains with secondary fast-drifting ray interference
        float r1 = noise1D(x * resolution.x / (14.0 + 5.0 * l) + time * (0.75 + 0.25 * l) + l * 17.0);
        float r2 = noise1D(x * resolution.x / (26.0 + 7.0 * l) - time * (0.55 + 0.20 * l) + l * 31.0);
        float rays = 0.25 + 0.75 * pow(0.6 * r1 + 0.4 * r2, 1.7);

        float height = 0.28 + 0.58 * a;
        float curtain = exp(-max(d, 0.0) / height) * rays * smoothstep(-0.04, 0.04, d);
        float ribbon = exp(-(d * d) / 0.0018) * 0.95;

        // Connected all the way down to the bottom edge with zero gap
        float below = d < 0.0 ? rays * (0.55 + 0.60 * a) * exp(d / 0.38) : 0.0;
        float edgeGlow = exp(-y / 0.08) * rays * (0.35 + 0.60 * a);

        float energy = (curtain * (0.42 + 1.05 * a) + ribbon * (0.35 + 1.1 * a) + below * (0.38 + 0.58 * a) + edgeGlow * 0.35) * (1.0 - 0.16 * l);

        vec3 c = mix(color1.rgb, color2.rgb, clamp(y / max(h + height * 0.4, 0.05), 0.0, 1.0));
        c = mix(c, color3.rgb, 0.30 * l);
        c = saturate(c, 1.65);

        light += c * energy;
        coverage += energy * 0.085;
    }

    float top = smoothstep(1.0, 0.72, y);
    float k = top * fade;
    light = vec3(1.0) - exp(-light * (1.05 + 0.50 * bass));
    fragColor = vec4(light * k, clamp(coverage * k, 0.0, 0.64)) * qt_Opacity;
}
