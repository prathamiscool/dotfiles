vec4 _dh_permute(vec4 x) {
    return mod(((x * 34.0) + 1.0) * x, 289.0);
}

vec4 _dh_taylorInvSqrt(vec4 r) {
    return 1.79284291400159 - 0.85373472095314 * r;
}

float _dh_snoise(vec3 v) {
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
    vec4 p = _dh_permute(_dh_permute(_dh_permute(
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

    vec4 norm = _dh_taylorInvSqrt(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
    p0 *= norm.x;
    p1 *= norm.y;
    p2 *= norm.z;
    p3 *= norm.w;

    vec4 m = max(0.6 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
    m = m * m;
    return 42.0 * dot(m * m, vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

void SetupMaterial(inout Material mat)
{
    const vec3 c1 = vec3(__C1_R__, __C1_G__, __C1_B__);
    const vec3 c2 = vec3(__C2_R__, __C2_G__, __C2_B__);
    const vec3 c3 = vec3(__C3_R__, __C3_G__, __C3_B__);

    // Live audio telemetry encoded into Canvas pixel by ZScript (R=musicOn, G=energy, B=bass)
    vec4 aud = getTexel(vec2(0.5, 0.5));
    float musicOn = smoothstep(0.20, 0.80, aud.r);
    float energy = aud.g * musicOn;
    float bass = aud.b * musicOn;

    float t = timer * (0.18 + 0.75 * energy + 0.55 * bass);

    vec2 uv = vTexCoord.st;
    vec3 wp = pixelpos.xyz / 192.0;

    vec2 p = vec2(wp.x + wp.z * 0.65, wp.y * 0.85 + wp.z * 0.35);
    vec2 q = vec2(
        _dh_snoise(vec3(p * 1.10 + vec2(t * 0.16, -t * 0.11), t * 0.35)),
        _dh_snoise(vec3(p * 1.10 + vec2(5.2, 1.3) + vec2(-t * 0.14, t * 0.15), t * 0.32))
    );
    vec2 r = vec2(
        _dh_snoise(vec3(p * 1.25 + (1.45 + 1.15 * energy + 0.85 * bass) * q + vec2(1.7, 9.2), t * 0.45)),
        _dh_snoise(vec3(p * 1.25 + (1.45 + 1.15 * energy + 0.85 * bass) * q + vec2(8.3, 2.8), t * 0.42))
    );
    float flow = _dh_snoise(vec3(p * 1.15 + (1.7 + 0.9 * bass) * r, t * 0.38));

    vec3 col = mix(c1, c2, smoothstep(-0.45, 0.55, q.x));
    col = mix(col, c3, smoothstep(-0.35, 0.60, r.y) * 0.78);
    col = mix(col, mix(c1, c3, 0.5), smoothstep(-0.30, 0.65, flow) * 0.55);

    vec2 grid = abs(fract(uv * 2.0) - 0.5);
    float rib = smoothstep(0.46, 0.495, max(grid.x, grid.y));
    float crest = smoothstep(0.18, 0.85, flow * 0.55 + length(r) * 0.45);

    vec3 baseCol = col * (0.34 + 0.24 * (1.0 - rib) + 0.22 * energy) + vec3(0.03);
    vec3 glowCol = col * (0.18 + 0.55 * pow(crest, 1.7) + 0.75 * bass + 0.35 * rib * (0.5 + bass));

    mat.Base = vec4(clamp(baseCol, 0.0, 1.0), 1.0);
    mat.Bright = vec4(clamp(glowCol, 0.0, 1.0), 1.0);
}
