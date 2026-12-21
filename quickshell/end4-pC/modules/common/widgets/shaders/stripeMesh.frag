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

    // Gentle deep-current zoom swell from bass; flow direction tilts smoothly with song brightness/pitch
    float zoom = 1.0 - 0.10 * bass;
    vec2 uv = ((qt_TexCoord0 * size + screenPos * 0.55) / vec2(215.0, 175.0)) * zoom;
    float tilt = (audioCentroid - 0.45) * 1.25;
    vec2 driftDir = vec2(cos(tilt), sin(tilt));
    float t = time * 1.05;

    // Layer 1 (Mids: vocals / piano / guitar): smooth, sustained primary fluid body
    float midWarp = 1.15 + 1.15 * mid + 0.35 * bass;
    vec2 q = vec2(
        snoise(vec3(uv * 0.92 + vec2(t * 0.17, -t * 0.11) + driftDir * (0.18 * mid), t * 0.30)),
        snoise(vec3(uv * 0.92 + vec2(5.2, 1.3) + vec2(-t * 0.13, t * 0.15) - driftDir * (0.14 * bass), t * 0.28))
    );

    // Layer 2 (Presence: melodic leads / synths / strings): curling harmonic currents
    float leadWarp = 1.35 + 1.35 * presence + 0.45 * mid;
    vec2 r = vec2(
        snoise(vec3(uv * 1.18 + midWarp * q + vec2(1.7, 9.2) + driftDir * (0.28 * presence), t * 0.42)),
        snoise(vec3(uv * 1.18 + midWarp * q + vec2(8.3, 2.8) + vec2(-driftDir.y, driftDir.x) * (0.24 * presence), t * 0.39))
    );

    // Layer 3 (Combined musical contour + delicate treble micro-shimmer along wave crests)
    float flow = snoise(vec3(uv * 1.06 + leadWarp * r, t * 0.38));
    float micro = snoise(vec3(uv * 2.45 + r * 1.9, t * 0.65)) * (0.16 * treble + 0.06 * presence);
    flow += micro;

    // Musical timbre colors: warmth/depth on bass+mids, iridescent pitch shifts as centroid & leads climb
    float satBoost = 1.38 + 0.30 * mid + 0.22 * presence;
    vec3 cA = saturate(color1.rgb, satBoost);
    vec3 cB = saturate(color2.rgb, satBoost);
    vec3 cC = saturate(color3.rgb, satBoost);
    float pitchShift = (audioCentroid - 0.42) * 1.35 + 0.35 * sin(t * 0.55);
    vec3 cD = saturate(hueShift(cA, 0.85 + pitchShift), 1.42);
    vec3 cE = saturate(hueShift(cB, -0.85 + pitchShift * 0.8), 1.42);
    vec3 cF = saturate(mix(cA, cC, 0.5 + 0.5 * sin(flow * 2.3 + presence * 1.8)), 1.50);

    float w1 = smoothstep(-0.45, 0.55, q.x + 0.16 * (mid - bass));
    float w2 = smoothstep(-0.40, 0.55, r.y);
    float w3 = smoothstep(-0.35, 0.60, flow);
    float w4 = smoothstep(-0.30, 0.65, r.x - q.y * 0.6);

    vec3 col = mix(cA, cB, w1);
    col = mix(col, cC, w2 * (0.62 + 0.30 * presence));
    col = mix(col, cD, w3 * (0.55 + 0.25 * mid));
    col = mix(col, cE, w4 * (0.50 + 0.28 * audioCentroid));
    col = mix(col, cF, smoothstep(0.15, 0.85, length(r) * 0.75) * (0.45 + 0.25 * presence));

    float crest = smoothstep(0.18, 0.88, flow * 0.55 + length(r) * 0.45);
    float shadow = smoothstep(-0.65, 0.15, q.y * 0.6 + flow * 0.4);
    col *= 0.58 + 0.42 * shadow + 0.12 * bass;
    // Melodic glow along wave crests + crystalline treble sheen instead of flat beat flashes
    col += mix(cB, cF, 0.55) * pow(crest, 1.8) * (0.28 + 0.42 * mid + 0.45 * presence);
    col += mix(cC, vec3(1.0), 0.22) * pow(crest, 2.8) * (0.48 * treble);

    float alpha = clamp((0.52 + 0.16 * crest + 0.10 * mid + 0.08 * presence) * fade, 0.0, 0.88) * cover;
    fragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha) * qt_Opacity;
}
