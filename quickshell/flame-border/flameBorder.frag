#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float cornerRadius;
    float flameReach;
    float pad;
    vec2 size;
    vec2 ySpan;
    vec4 colTop;
    vec4 colBottom;
};

float roundedDist(vec2 p, vec2 halfSize, float r) {
    float radius = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + radius;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - radius;
}

vec2 grad2(vec2 p) {
    float h = fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
    float a = h * 6.28318530718;
    return vec2(cos(a), sin(a));
}

float perlin(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    float n00 = dot(grad2(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
    float n10 = dot(grad2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
    float n01 = dot(grad2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
    float n11 = dot(grad2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));

    float nx0 = mix(n00, n10, u.x);
    float nx1 = mix(n01, n11, u.x);
    return mix(nx0, nx1, u.y) * 0.5 + 0.5;
}

float perlinFbm(vec2 p) {
    float v = 0.0;
    float amp = 0.52;
    mat2 rot = mat2(0.80, -0.60, 0.60, 0.80);
    for (int i = 0; i < 4; i++) {
        v += amp * perlin(p);
        p = rot * p * 2.12 + vec2(3.1, 7.7);
        amp *= 0.5;
    }
    return v;
}

vec2 inwardNormal(vec2 p, vec2 halfSize, float r) {
    float e = 1.0;
    float dx = roundedDist(p + vec2(e, 0.0), halfSize, r) - roundedDist(p - vec2(e, 0.0), halfSize, r);
    float dy = roundedDist(p + vec2(0.0, e), halfSize, r) - roundedDist(p - vec2(0.0, e), halfSize, r);
    vec2 g = vec2(dx, dy);
    return -g / max(length(g), 1e-4);
}

void main() {
    vec2 px = qt_TexCoord0 * size;
    vec2 center = size * 0.5;
    vec2 p = px - center;
    vec2 halfWin = max(center - vec2(pad), vec2(4.0));

    float d = roundedDist(p, halfWin, cornerRadius);
    float depth = -d;
    float reachPad = max(3.0, flameReach * (10.0 / 24.0));

    if (depth < -0.5 || depth > flameReach + reachPad) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 inDir = inwardNormal(p, halfWin, cornerRadius);
    float edgePos = (abs(inDir.y) > abs(inDir.x)) ? px.x : px.y;
    float uvScale = sqrt(clamp(24.0 / max(flameReach, 4.0), 1.0, 3.5));

    vec2 flowUv = vec2(edgePos * 0.065 * uvScale, depth * 0.058 * uvScale)
                + vec2(0.0, -time * 1.65)
                + vec2(px.y * 0.014 * uvScale, time * 0.38);

    vec2 warp = vec2(
        perlinFbm(flowUv * 1.25 + vec2(0.0, time * 0.65)) - 0.5,
        perlinFbm(flowUv * 1.25 + vec2(5.7, -time * 0.95)) - 0.5
    );

    float fireNoise = perlinFbm(flowUv * 1.6 + warp * 1.85);
    float wisp      = perlinFbm(flowUv * 3.3 + warp * 2.4 + vec2(time * 0.25, -time * 2.05));

    float tongue = clamp((fireNoise * 0.65 + wisp * 0.42 - 0.20) * 1.50, 0.0, 1.0);
    float localReach = flameReach * pow(tongue, 1.25);

    float outerClip = smoothstep(-0.4, 0.5, depth);
    float flameDensity = (1.0 - smoothstep(0.0, max(localReach, 1.0), depth)) * outerClip;
    flameDensity *= smoothstep(0.14, 0.56, fireNoise + 0.16 * wisp - depth / (flameReach * 1.9));

    float sparkStart = flameReach * (4.0 / 24.0);
    float sparkMid   = flameReach * (14.0 / 24.0);
    float sparkEnd   = flameReach * (31.0 / 24.0);
    float sparkMask = smoothstep(0.67, 0.79, wisp)
                    * smoothstep(sparkStart, sparkMid, depth)
                    * (1.0 - smoothstep(sparkMid, sparkEnd, depth));

    // Wallpaper-aligned vertical gradient with luminous rim and feathered tips
    float tGrad = smoothstep(0.08, 0.92, clamp(mix(ySpan.x, ySpan.y, qt_TexCoord0.y), 0.0, 1.0));
    vec3 baseRgb = mix(colTop.rgb, colBottom.rgb, tGrad);
    float flameBody = smoothstep(0.05, 0.20, flameDensity);
    float rim = exp(-max(depth, 0.0) * 0.45) * 0.28;
    vec3 rgb = mix(baseRgb, min(baseRgb * 1.25 + vec3(0.18), vec3(1.0)), rim * flameBody);
    float bodyAlpha = flameBody * mix(0.45, 0.90, clamp(flameDensity * 1.15, 0.0, 1.0));
    float alpha = clamp(max(bodyAlpha, sparkMask * 0.84), 0.0, 1.0) * qt_Opacity;
    fragColor = vec4(rgb * alpha, alpha);
}
