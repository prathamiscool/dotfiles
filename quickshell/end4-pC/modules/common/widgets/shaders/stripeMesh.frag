#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;
    float fade;
    float audioEnergy;
    float audioBeat;
    float audioCentroid;
    float effectStyle;
    float rainbowMix;
    vec4 audioBands;
    vec4 radii;
    vec2 size;
    vec2 screenPos;
    vec4 baseColor;
    vec4 color1;
    vec4 color2;
    vec4 color3;
};

vec4 permute(vec4 x) {
    return mod(((x * 34.0) + 1.0) * x, 289.0);
}

vec4 taylorInvSqrt(vec4 r) {
    return 1.79284291400159 - 0.85373472095314 * r;
}

float snoise(vec3 v) {
    const vec2 C = vec2(1.0 / 6.0, 1.0 / 3.0);
    const vec4 D = vec4(0.0, 0.5, 1.0, 2.0);

    vec3 i  = floor(v + dot(v, C.yyy));
    vec3 x0 = v - i + dot(i, C.xxx);

    vec3 g = step(x0.yzx, x0.xyz);
    vec3 l = 1.0 - g;
    vec3 i1 = min(g.xyz, l.zxy);
    vec3 i2 = max(g.xyz, l.zxy);

    vec3 x1 = x0 - i1 + C.xxx;
    vec3 x2 = x0 - i2 + C.yyy;
    vec3 x3 = x0 - D.yyy;

    i = mod(i, 289.0);
    vec4 p = permute(permute(permute(
                i.z + vec4(0.0, i1.z, i2.z, 1.0))
              + i.y + vec4(0.0, i1.y, i2.y, 1.0))
              + i.x + vec4(0.0, i1.x, i2.x, 1.0));

    float n_ = 1.0 / 7.0;
    vec3 ns = n_ * D.wyz - D.xzx;

    vec4 j = p - 49.0 * floor(p * ns.z * ns.z);
    vec4 x_ = floor(j * ns.z);
    vec4 y_ = floor(j - 7.0 * x_);

    vec4 x = x_ * ns.x + ns.yyyy;
    vec4 y = y_ * ns.x + ns.yyyy;
    vec4 h = 1.0 - abs(x) - abs(y);

    vec4 b0 = vec4(x.xy, y.xy);
    vec4 b1 = vec4(x.zw, y.zw);

    vec4 s0 = floor(b0) * 2.0 + 1.0;
    vec4 s1 = floor(b1) * 2.0 + 1.0;
    vec4 sh = -step(h, vec4(0.0));

    vec4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
    vec4 a1 = b1.xzyw + s1.xzyw * sh.zzww;

    vec3 p0 = vec3(a0.xy, h.x);
    vec3 p1 = vec3(a0.zw, h.y);
    vec3 p2 = vec3(a1.xy, h.z);
    vec3 p3 = vec3(a1.zw, h.w);

    vec4 norm = taylorInvSqrt(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
    p0 *= norm.x;
    p1 *= norm.y;
    p2 *= norm.z;
    p3 *= norm.w;

    vec4 m = max(0.6 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
    m = m * m;
    return 42.0 * dot(m * m, vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

float roundedDist(vec2 p, vec2 halfSize, vec4 r4) {
    float r = p.x > 0.0 ? (p.y > 0.0 ? r4.z : r4.y) : (p.y > 0.0 ? r4.w : r4.x);
    r = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

vec3 saturate(vec3 c, float amount) {
    float grey = dot(c, vec3(0.299, 0.587, 0.114));
    return clamp(mix(vec3(grey), c, vec3(amount)), 0.0, 1.0);
}

vec3 hueShift(vec3 col, float angle) {
    const vec3 k = vec3(0.57735);
    float cosA = cos(angle);
    return col * cosA + cross(k, col) * sin(angle) + k * dot(k, col) * (1.0 - cosA);
}

vec3 rainbowPalette(float phase) {
    return 0.55 + 0.45 * cos(6.28318 * (phase + vec3(0.0, 0.33, 0.67)));
}

void main() {
    vec2 p = qt_TexCoord0 * size - size * 0.5;
    float cover = 1.0;
    if (max(max(radii.x, radii.y), max(radii.z, radii.w)) > 0.0) {
        float d = roundedDist(p, size * 0.5, radii);
        cover = clamp(0.5 - d, 0.0, 1.0);
        if (cover <= 0.0) {
            fragColor = vec4(0.0);
            return;
        }
    }

    float bass = audioBands.x;
    float mid = audioBands.y;
    float presence = audioBands.z;
    float treble = audioBands.w;

    float zoom = 1.0 - 0.10 * bass;
    vec2 worldPx = qt_TexCoord0 * size + screenPos;
    vec2 uv = (worldPx / vec2(235.0, 190.0)) * zoom;
    float tilt = (audioCentroid - 0.45) * 1.25;
    vec2 driftDir = vec2(cos(tilt), sin(tilt));
    float t = time * 1.05;
    int style = int(floor(effectStyle + 0.5));

    // Base instrument-driven domain warp shared across effects
    float midWarp = 1.15 + 1.15 * mid + 0.35 * bass;
    vec2 q = vec2(
        snoise(vec3(uv * 0.92 + vec2(t * 0.17, -t * 0.11) + driftDir * (0.18 * mid), t * 0.30)),
        snoise(vec3(uv * 0.92 + vec2(5.2, 1.3) + vec2(-t * 0.13, t * 0.15) - driftDir * (0.14 * bass), t * 0.28))
    );
    float leadWarp = 1.35 + 1.35 * presence + 0.45 * mid;
    vec2 r = vec2(
        snoise(vec3(uv * 1.18 + midWarp * q + vec2(1.7, 9.2) + driftDir * (0.28 * presence), t * 0.42)),
        snoise(vec3(uv * 1.18 + midWarp * q + vec2(8.3, 2.8) + vec2(-driftDir.y, driftDir.x) * (0.24 * presence), t * 0.39))
    );
    float flow = snoise(vec3(uv * 1.06 + leadWarp * r, t * 0.38));

    // Style-specific spatial distortion & energy shaping
    float crest = 0.0;
    float pattern = flow;
    if (style == 1) {
        // 1: Aurora Nebula — billowing layered ribbons & star-dust filaments
        float neb1 = snoise(vec3(uv * 0.65 + q * 0.85 + vec2(t * 0.10, 0.0), t * 0.22));
        float neb2 = snoise(vec3(uv * 1.95 + r * 1.45, t * 0.52));
        float ribbon = exp(-pow(abs(neb1 * 1.5 + neb2 * 0.6) * 2.2, 2.0));
        pattern = neb1 * 0.6 + neb2 * 0.4;
        crest = clamp(ribbon * 0.95 + smoothstep(0.3, 0.9, neb2) * 0.45, 0.0, 1.0);
    } else if (style == 2) {
        // 2: Prism Facets — crystalline diamond symmetries & refractive folds
        vec2 k = abs(fract(uv * 0.85 + q * (0.45 + 0.35 * mid)) - 0.5);
        float angle = atan(k.y, k.x) * 3.0 + t * 0.6 + presence * 2.2;
        float facet = abs(sin(angle) * cos(length(k) * 7.5 - t * 1.1 + flow * 2.4));
        pattern = facet * 1.4 - 0.7;
        crest = smoothstep(0.45, 0.98, facet + 0.25 * r.x);
    } else if (style == 3) {
        // 3: Synth Ripples — concentric melodic contour waves
        float d1 = length(uv - vec2(2.8, 2.2) - q * 0.9);
        float d2 = length(uv - vec2(5.2, 3.6) + r * 0.8);
        float wave = sin(d1 * 5.2 - t * 2.4 + mid * 2.0) * 0.55 + cos(d2 * 6.4 - t * 1.9 + presence * 2.4) * 0.45;
        pattern = wave * 0.75 + flow * 0.35;
        crest = smoothstep(0.35, 0.95, abs(wave) + 0.2 * treble);
    } else if (style == 4) {
        // 4: Lava Flow — deep viscous plasma cells & bright molten veins
        float cell = abs(snoise(vec3(uv * 1.25 + q * 1.35, t * 0.34)));
        float vein = 1.0 - smoothstep(0.0, 0.34 + 0.14 * mid, cell);
        pattern = snoise(vec3(uv * 0.85 + r * 1.1, t * 0.26));
        crest = clamp(vein * 1.15 + smoothstep(0.25, 0.85, flow) * 0.25, 0.0, 1.0);
    } else {
        // 0: Liquid Silk (Stripe default)
        float micro = snoise(vec3(uv * 2.45 + r * 1.9, t * 0.65)) * (0.16 * treble + 0.06 * presence);
        pattern = flow + micro;
        crest = smoothstep(0.18, 0.88, pattern * 0.55 + length(r) * 0.45);
    }

    // Palette mixing (+ optional Rainbow full-spectrum blend)
    float satBoost = 1.42 + 0.28 * mid + 0.22 * presence;
    vec3 cA = saturate(color1.rgb, satBoost);
    vec3 cB = saturate(color2.rgb, satBoost);
    vec3 cC = saturate(color3.rgb, satBoost);
    float pitchShift = (audioCentroid - 0.42) * 1.35 + 0.35 * sin(t * 0.55);
    vec3 cD = saturate(hueShift(cA, 0.85 + pitchShift), 1.42);
    vec3 cE = saturate(hueShift(cB, -0.85 + pitchShift * 0.8), 1.42);
    vec3 cF = saturate(mix(cA, cC, 0.5 + 0.5 * sin(pattern * 2.3 + presence * 1.8)), 1.50);

    float w1 = smoothstep(-0.45, 0.55, q.x + 0.16 * (mid - bass));
    float w2 = smoothstep(-0.40, 0.55, r.y);
    float w3 = smoothstep(-0.35, 0.60, pattern);
    float w4 = smoothstep(-0.30, 0.65, r.x - q.y * 0.6);

    vec3 col = mix(cA, cB, w1);
    col = mix(col, cC, w2 * (0.62 + 0.30 * presence));
    col = mix(col, cD, w3 * (0.55 + 0.25 * mid));
    col = mix(col, cE, w4 * (0.50 + 0.28 * audioCentroid));
    col = mix(col, cF, smoothstep(0.15, 0.85, length(r) * 0.75) * (0.45 + 0.25 * presence));

    if (rainbowMix > 0.01) {
        vec3 rb1 = rainbowPalette(pattern * 0.42 + q.x * 0.28 + t * 0.07);
        vec3 rb2 = rainbowPalette(r.y * 0.38 + crest * 0.35 - t * 0.05);
        col = mix(col, mix(rb1, rb2, 0.45), rainbowMix * 0.92);
    }

    float shadow = smoothstep(-0.65, 0.15, q.y * 0.6 + pattern * 0.4);
    col *= 0.56 + 0.44 * shadow + 0.12 * bass;
    col += mix(cB, cF, 0.55) * pow(crest, 1.75) * (0.28 + 0.42 * mid + 0.45 * presence);
    col += mix(cC, vec3(1.0), 0.25) * pow(crest, 2.7) * (0.46 * treble + 0.18 * rainbowMix);

    float alpha = clamp((0.54 + 0.18 * crest + 0.10 * mid + 0.08 * presence) * fade, 0.0, 0.92) * cover;
    fragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha) * qt_Opacity;
}
