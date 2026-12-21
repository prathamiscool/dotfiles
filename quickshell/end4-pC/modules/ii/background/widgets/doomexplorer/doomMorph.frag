#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float morph;
    float time;
    float hoverGlow;
    vec2 size;
};

layout(binding = 1) uniform sampler2D sourceA;
layout(binding = 2) uniform sampler2D sourceB;

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float amp = 0.5;
    for (int i = 0; i < 4; ++i) {
        v += amp * noise(p);
        p = p * 2.03 + vec2(1.7, 9.2);
        amp *= 0.5;
    }
    return v;
}

float bayer4x4(vec2 px) {
    int x = int(mod(px.x, 4.0));
    int y = int(mod(px.y, 4.0));
    int idx = x + y * 4;
    if (idx == 0) return 0.0 / 16.0;
    if (idx == 1) return 8.0 / 16.0;
    if (idx == 2) return 2.0 / 16.0;
    if (idx == 3) return 10.0 / 16.0;
    if (idx == 4) return 12.0 / 16.0;
    if (idx == 5) return 4.0 / 16.0;
    if (idx == 6) return 14.0 / 16.0;
    if (idx == 7) return 6.0 / 16.0;
    if (idx == 8) return 3.0 / 16.0;
    if (idx == 9) return 11.0 / 16.0;
    if (idx == 10) return 1.0 / 16.0;
    if (idx == 11) return 9.0 / 16.0;
    if (idx == 12) return 15.0 / 16.0;
    if (idx == 13) return 7.0 / 16.0;
    if (idx == 14) return 13.0 / 16.0;
    return 5.0 / 16.0;
}

void main() {
    vec2 uv = qt_TexCoord0;
    vec2 px = uv * size;

    // Subtle organic warp + Doom melt streaks during morph transition
    float n = fbm(uv * 5.0 + vec2(time * 0.25, -time * 0.18));
    float melt = sin(uv.x * 38.0 + floor(uv.x * 64.0) * 0.7) * 0.04;
    float field = clamp(n * 0.76 + (1.0 - uv.y) * 0.18 + melt, 0.0, 1.0);

    float morphBell = sin(morph * 3.14159265);
    vec2 warpOffset = vec2(
        (n - 0.5) * 0.065 * morphBell,
        (fbm(uv * 7.0 - time * 0.4) - 0.5) * 0.065 * morphBell
    );

    float chroma = (0.002 + 0.009 * morphBell + 0.0025 * hoverGlow);
    vec2 uvA = clamp(uv + warpOffset * morph, 0.0, 1.0);
    vec2 uvB = clamp(uv - warpOffset * (1.0 - morph), 0.0, 1.0);

    vec4 colA = vec4(
        texture(sourceA, clamp(uvA + vec2(chroma, 0.0), 0.0, 1.0)).r,
        texture(sourceA, uvA).g,
        texture(sourceA, clamp(uvA - vec2(chroma, 0.0), 0.0, 1.0)).b,
        1.0
    );
    vec4 colB = vec4(
        texture(sourceB, clamp(uvB + vec2(chroma, 0.0), 0.0, 1.0)).r,
        texture(sourceB, uvB).g,
        texture(sourceB, clamp(uvB - vec2(chroma, 0.0), 0.0, 1.0)).b,
        1.0
    );

    float threshold = mix(-0.12, 1.12, morph);
    float blend = smoothstep(threshold - 0.10, threshold + 0.10, field);
    // Notice when morph == 0, blend should be 0 (sourceA); when morph == 1, blend == 1 (sourceB)
    float maskB = 1.0 - blend;
    if (morph <= 0.001) maskB = 0.0;
    if (morph >= 0.999) maskB = 1.0;

    vec3 col = mix(colA.rgb, colB.rgb, maskB);

    // Hot ember/hellfire glow right along the moving morph frontier
    float seam = exp(-abs(field - threshold) * 24.0) * morphBell;
    vec3 ember = mix(vec3(0.95, 0.22, 0.06), vec3(1.0, 0.72, 0.22), n);
    col += ember * seam * 0.85;

    // Ordered Bayer 4x4 GPU dither + subtle 90s palette crunch
    float d = (bayer4x4(floor(px / 2.0)) - 0.5) * 0.095;
    col = clamp(col + d, 0.0, 1.0);
    col = floor(col * 22.0 + 0.5) / 22.0;

    // Retro CRT scanlines + vignette
    float scan = 0.93 + 0.07 * sin(px.y * 2.4);
    col *= scan;

    vec2 centered = uv - 0.5;
    float vig = 1.0 - dot(centered, centered) * (0.65 - 0.22 * hoverGlow);
    col *= clamp(vig, 0.48, 1.08);

    // Subtle warm crimson edge aura on hover
    float edge = smoothstep(0.36, 0.52, max(abs(centered.x), abs(centered.y)));
    col += vec3(0.75, 0.14, 0.08) * edge * hoverGlow * 0.35;

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
