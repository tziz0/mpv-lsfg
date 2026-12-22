// ============================================================================
//  SCENE GRADE -- tone and local contrast that follow the scene.
//
//  V = luminance^(1/2.2). Two self-guided filters split V into texture (d1, up to
//  ~6 px), depth (d2, ~6-25 px) and base. The tone curve acts on V itself and only
//  the boosts are added on top; each boost is withdrawn near real edges ((1-a)^2),
//  cored at codec-noise level and soft-limited, and the depth boost also where the
//  surroundings are flat, so outlines get no rim, moat or glow.
//  A tiny pass measures the picture area (bars excluded) and a 256x1 pass turns that
//  into a tone curve: dark scenes open up, flat scenes lose their haze,
//  bright scenes stay bright. Skin and strong colours are spared part of that push, and
//  thin seams between two spared colours are spared with them.
//  No temporal state: cuts, seeks and pauses are exact.
//
//  All passes MUST live in this one file (libplacebo scopes !SAVE textures to a
//  single hook dispatch). NOTHING BUT A ! DIRECTIVE MAY FOLLOW A !PARAM BLOCK.
// ============================================================================

//!PARAM LOOK
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 2.0
1.0

//!PARAM TEXTURE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 4.0
1.5

//!PARAM DEPTH
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 6.0
4.0

//!PARAM ADAPT
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 2.0
0.5

//!PARAM DEHAZE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.8

//!PARAM TOE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.95

//!PARAM SHOULDER
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.65

//!PARAM VIBRANCE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 2.0
1.25

//!PARAM CEIL_CHROMA
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.45

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!SAVE LQ
//!WIDTH HOOKED.w 4 /
//!HEIGHT HOOKED.h 4 /
//!COMPONENTS 2
//!DESC scene 1: lightness and skin, quarter size
vec3 lin_to_oklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    float l_ = pow(max(l, 0.0), 1.0 / 3.0);
    float m_ = pow(max(m, 0.0), 1.0 / 3.0);
    float s_ = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    );
}
// clamped like the pixel itself: video whiter than nominal white would otherwise drag the filters above 1 and grey the whites
vec3 tap(vec2 o) { return pow(clamp(HOOKED_tex(HOOKED_pos + o * HOOKED_pt).rgb, 0.0, 1.0), vec3(2.2)); }
float lum(vec3 c) { return pow(dot(c, vec3(0.2126, 0.7152, 0.0722)), 1.0 / 2.2); }
vec4 hook() {
    vec3 a = tap(vec2(-1.0)), b = tap(vec2(1.0, -1.0)), c = tap(vec2(-1.0, 1.0)), d = tap(vec2(1.0)), lab = lin_to_oklab(0.25 * (a + b + c + d));
    float C = length(lab.yz), hue = (C > 1e-5) ? atan(lab.z, lab.y) : 0.0;              // same gate as `flush` in the last pass
    float skin = smoothstep(-0.10, 0.20, hue) * (1.0 - smoothstep(1.10, 1.85, hue)) * smoothstep(0.020, 0.060, C) * (1.0 - smoothstep(0.130, 0.230, C))
               * smoothstep(0.16, 0.36, lab.x) * (1.0 - smoothstep(0.84, 0.97, lab.x));
    return vec4(0.25 * (lum(a) + lum(b) + lum(c) + lum(d)), skin, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND LQ
//!SAVE LE
//!WIDTH LQ.w 2 /
//!HEIGHT LQ.h 2 /
//!COMPONENTS 2
//!DESC scene 2: lightness and skin, eighth size
vec4 hook() { return LQ_tex(LQ_pos); }

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!BIND LQ
//!SAVE SK0
//!WIDTH LQ.w 2 /
//!HEIGHT LQ.h 2 /
//!COMPONENTS 4
//!DESC scene 2b: colour of the skin and colourfulness, eighth size
vec3 lin_to_oklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    float l_ = pow(max(l, 0.0), 1.0 / 3.0);
    float m_ = pow(max(m, 0.0), 1.0 / 3.0);
    float s_ = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    );
}
vec3 tap(vec2 o) { return pow(clamp(HOOKED_tex(HOOKED_pos + o * HOOKED_pt).rgb, 0.0, 1.0), vec3(2.2)); }
vec4 hook() {
    vec3 lab = lin_to_oklab(0.25 * (tap(vec2(-2.0)) + tap(vec2(2.0, -2.0)) + tap(vec2(-2.0, 2.0)) + tap(vec2(2.0))));
    float s = LQ_tex(LQ_pos).g;
    return vec4((lab.yz / max(lab.x, 0.05) + 0.5) * s, s, length(lab.yz));
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND SK0
//!SAVE SK1
//!WIDTH SK0.w
//!HEIGHT SK0.h
//!COMPONENTS 4
//!DESC scene 2c: skin colour around here, horizontal
vec4 hook() {
    vec4 s = vec4(0.0); float W = 0.0;
    for (int i = -5; i <= 5; i++) { float w = exp(-float(i * i) / 12.5); s += w * SK0_tex(SK0_pos + vec2(1.0, 0.0) * 2.0 * float(i) * SK0_pt); W += w; }
    return s / W;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND SK1
//!SAVE SKB
//!WIDTH SK1.w
//!HEIGHT SK1.h
//!COMPONENTS 4
//!DESC scene 2d: skin colour around here, vertical
vec4 hook() {
    vec4 s = vec4(0.0); float W = 0.0;
    for (int i = -5; i <= 5; i++) { float w = exp(-float(i * i) / 12.5); s += w * SK1_tex(SK1_pos + vec2(0.0, 1.0) * 2.0 * float(i) * SK1_pt); W += w; }
    return s / W;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND LQ
//!SAVE MH1
//!WIDTH LQ.w
//!HEIGHT LQ.h
//!COMPONENTS 2
//!DESC scene 3: texture mean and spread, horizontal
const float O[3] = float[](-1.19, 0.0, 1.19);
const float G[3] = float[](0.2987, 0.4026, 0.2987);
vec4 hook() {  // spread is formed at full precision and stored as a deviation: V*V in a 16-bit texture cannot hold one-code noise
    float v[3], m = 0.0, q = 0.0;
    for (int i = 0; i < 3; i++) { v[i] = LQ_tex(LQ_pos + vec2(O[i], 0.0) * LQ_pt).r; m += G[i] * v[i]; }
    for (int i = 0; i < 3; i++) q += G[i] * (v[i] - m) * (v[i] - m);
    return vec4(m, sqrt(q), 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND MH1
//!SAVE CO1
//!WIDTH MH1.w
//!HEIGHT MH1.h
//!COMPONENTS 2
//!DESC scene 4: texture filter coefficients
const float O[3] = float[](-1.19, 0.0, 1.19);
const float G[3] = float[](0.2987, 0.4026, 0.2987);
vec4 hook() {
    vec2 v[3]; float m = 0.0, q = 0.0;
    for (int i = 0; i < 3; i++) { v[i] = MH1_tex(MH1_pos + vec2(0.0, O[i]) * MH1_pt).rg; m += G[i] * v[i].x; }
    for (int i = 0; i < 3; i++) q += G[i] * (v[i].y * v[i].y + (v[i].x - m) * (v[i].x - m));
    float a = q / (q + 0.0026 * clamp(2.2 * m, 0.30, 1.0));
    return vec4(a, m * (1.0 - a), 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CO1
//!SAVE CH1
//!WIDTH CO1.w
//!HEIGHT CO1.h
//!COMPONENTS 2
//!DESC scene 5: texture coefficients, horizontal smooth
const float O[3] = float[](-1.19, 0.0, 1.19);
const float G[3] = float[](0.2987, 0.4026, 0.2987);
vec4 hook() {
    vec4 s = vec4(0.0);
    for (int i = 0; i < 3; i++) s += G[i] * CO1_tex(CO1_pos + vec2(O[i], 0.0) * CO1_pt);
    return s;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CH1
//!SAVE GF1
//!WIDTH CH1.w
//!HEIGHT CH1.h
//!COMPONENTS 2
//!DESC scene 6: texture coefficients, vertical smooth
const float O[3] = float[](-1.19, 0.0, 1.19);
const float G[3] = float[](0.2987, 0.4026, 0.2987);
vec4 hook() {
    vec4 s = vec4(0.0);
    for (int i = 0; i < 3; i++) s += G[i] * CH1_tex(CH1_pos + vec2(0.0, O[i]) * CH1_pt);
    return s;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND LE
//!SAVE MH2
//!WIDTH LE.w
//!HEIGHT LE.h
//!COMPONENTS 2
//!DESC scene 7: depth mean and spread, horizontal
const float O[7] = float[](-5.20, -3.30, -1.41, 0.0, 1.41, 3.30, 5.20);
const float G[7] = float[](0.0100, 0.0943, 0.2964, 0.1986, 0.2964, 0.0943, 0.0100);
vec4 hook() {  // spread is formed at full precision and stored as a deviation: V*V in a 16-bit texture cannot hold one-code noise
    float v[7], m = 0.0, q = 0.0;
    for (int i = 0; i < 7; i++) { v[i] = LE_tex(LE_pos + vec2(O[i], 0.0) * LE_pt).r; m += G[i] * v[i]; }
    for (int i = 0; i < 7; i++) q += G[i] * (v[i] - m) * (v[i] - m);
    return vec4(m, sqrt(q), 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND MH2
//!BIND LE
//!BIND CO1
//!SAVE CO2
//!WIDTH MH2.w
//!HEIGHT MH2.h
//!COMPONENTS 4
//!DESC scene 8: depth filter coefficients, local activity
const float O[7] = float[](-5.20, -3.30, -1.41, 0.0, 1.41, 3.30, 5.20);
const float G[7] = float[](0.0100, 0.0943, 0.2964, 0.1986, 0.2964, 0.0943, 0.0100);
float grain(vec2 o) {                                                                   // how strong the fine texture is for its own brightness, from the texture filter's coefficients
    vec2 c = CO1_texOff(o).rg; float k = max(1.0 - c.x, 1e-3), m = c.y / k, q = c.x / k * 0.0026 * clamp(2.2 * m, 0.30, 1.0);
    return q / (q + 0.013 * max(m * m, 0.0016)) * (1.0 - smoothstep(0.008, 0.02, q));     // lettering is not gravel: its contrast is far beyond any surface
}
vec4 hook() {
    vec2 v[7]; float m = 0.0, q = 0.0;
    for (int i = 0; i < 7; i++) { v[i] = MH2_tex(MH2_pos + vec2(0.0, O[i]) * MH2_pt).rg; m += G[i] * v[i].x; }
    for (int i = 0; i < 7; i++) q += G[i] * (v[i].y * v[i].y + (v[i].x - m) * (v[i].x - m));
    float a = q / (q + 0.0062 * clamp(2.2 * m, 0.30, 1.0));
    float l = LE_tex(LE_pos).r, gx = LE_texOff(vec2(1.0, 0.0)).r - l, gy = LE_texOff(vec2(0.0, 1.0)).r - l, g = gx * gx + gy * gy;
    return vec4(a, m * (1.0 - a), g / (g + 1.6e-5), 0.25 * (grain(vec2(-1.0)) + grain(vec2(1.0, -1.0)) + grain(vec2(-1.0, 1.0)) + grain(vec2(1.0))));                           // smoothed below into the share of the neighbourhood that is not flat: one outline is a thin line in it, texture and modelling fill it
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CO2
//!SAVE CH2
//!WIDTH CO2.w
//!HEIGHT CO2.h
//!COMPONENTS 4
//!DESC scene 9: depth coefficients, horizontal smooth
const float O[7] = float[](-5.20, -3.30, -1.41, 0.0, 1.41, 3.30, 5.20);
const float G[7] = float[](0.0100, 0.0943, 0.2964, 0.1986, 0.2964, 0.0943, 0.0100);
vec4 hook() {
    vec4 s = vec4(0.0);
    for (int i = 0; i < 7; i++) s += G[i] * CO2_tex(CO2_pos + vec2(O[i], 0.0) * CO2_pt);
    return s;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CH2
//!SAVE GF2
//!WIDTH CH2.w
//!HEIGHT CH2.h
//!COMPONENTS 4
//!DESC scene 10: depth coefficients, vertical smooth
const float O[7] = float[](-5.20, -3.30, -1.41, 0.0, 1.41, 3.30, 5.20);
const float G[7] = float[](0.0100, 0.0943, 0.2964, 0.1986, 0.2964, 0.0943, 0.0100);
vec4 hook() {
    vec4 s = vec4(0.0);
    for (int i = 0; i < 7; i++) s += G[i] * CH2_tex(CH2_pos + vec2(0.0, O[i]) * CH2_pt);
    return s;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!BIND LE
//!BIND CO2
//!SAVE CB0
//!WIDTH LE.w
//!HEIGHT LE.h
//!COMPONENTS 4
//!DESC scene 10b: colour and activity around here
vec3 lin_to_oklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    float l_ = pow(max(l, 0.0), 1.0 / 3.0);
    float m_ = pow(max(m, 0.0), 1.0 / 3.0);
    float s_ = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    );
}
vec3 tap(vec2 o) { return pow(clamp(HOOKED_tex(HOOKED_pos + o * HOOKED_pt).rgb, 0.0, 1.0), vec3(2.2)); }
vec4 hook() {
    vec3 lab = lin_to_oklab(0.25 * (tap(vec2(-2.0)) + tap(vec2(2.0, -2.0)) + tap(vec2(-2.0, 2.0)) + tap(vec2(2.0))));
    return vec4(lab.yz + 0.5, CO2_tex(CO2_pos).zw);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CB0
//!SAVE CB1
//!WIDTH CB0.w
//!HEIGHT CB0.h
//!COMPONENTS 4
//!DESC scene 10c: the same, horizontal smooth
vec4 hook() {
    vec4 s = vec4(0.0); float W = 0.0;
    for (int i = -5; i <= 5; i++) { float w = exp(-float(i * i) / 12.5); s += w * CB0_tex(CB0_pos + vec2(1.0, 0.0) * 2.0 * float(i) * CB0_pt); W += w; }
    return s / W;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CB1
//!SAVE CB
//!WIDTH CB1.w
//!HEIGHT CB1.h
//!COMPONENTS 4
//!DESC scene 10d: the same, vertical smooth
vec4 hook() {
    vec4 s = vec4(0.0); float W = 0.0;
    for (int i = -5; i <= 5; i++) { float w = exp(-float(i * i) / 12.5); s += w * CB1_tex(CB1_pos + vec2(0.0, 1.0) * 2.0 * float(i) * CB1_pt); W += w; }
    return s / W;
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND LE
//!SAVE CELLS
//!WIDTH LE.w 8 /
//!HEIGHT LE.h 8 /
//!COMPONENTS 4
//!DESC scene 11: 64 px cells: lightness, skin, spread of the lightness
vec4 hook() {
    vec3 a = vec3(0.0); float mn = 1.0;
    for (int y = 0; y < 4; y++) for (int x = 0; x < 4; x++) { vec2 v = LE_tex(LE_pos + (vec2(x, y) * 2.0 - 3.0) * LE_pt).rg; a += vec3(v, v.x * v.x); mn = min(mn, v.x); }
    a /= 16.0;
    return vec4(a.xy, sqrt(max(a.z - a.x * a.x, 0.0)), mn);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND CELLS
//!SAVE STATS
//!WIDTH 2
//!HEIGHT 1
//!COMPONENTS 4
//!DESC scene 12: picture statistics
vec4 hook() {
    ivec2 n = min(ivec2(CELLS_size), ivec2(64));
    float h[34], r[64], c[64];
    for (int i = 0; i < 34; i++) h[i] = 0.0;
    for (int i = 0; i < 64; i++) { r[i] = 0.0; c[i] = 0.0; }
    for (int y = 0; y < n.y; y++) for (int x = 0; x < n.x; x++) {
        float v = CELLS_tex((vec2(x, y) + 0.5) / CELLS_size).r;
        r[y] = max(r[y], v); c[x] = max(c[x], v);
    }
    // black bars fade out of the vote from the border inwards; from a quarter of the picture on everything votes. No on/off decision, so a nearly black edge cannot make the curve jump.
    for (int i = 0; i < n.y; i++) r[i] = smoothstep(0.010, 0.045, r[i]);
    for (int i = 0; i < n.x; i++) c[i] = smoothstep(0.010, 0.045, c[i]);
    float a = 0.0;
    for (int i = 0; i < n.y / 4; i++) { a = max(a, r[i]); r[i] = a; }   a = 0.0;
    for (int i = 0; i < n.y / 4; i++) { a = max(a, r[n.y - 1 - i]); r[n.y - 1 - i] = a; }   a = 0.0;
    for (int i = 0; i < n.x / 4; i++) { a = max(a, c[i]); c[i] = a; }   a = 0.0;
    for (int i = 0; i < n.x / 4; i++) { a = max(a, c[n.x - 1 - i]); c[n.x - 1 - i] = a; }
    for (int i = n.y / 4; i < n.y - n.y / 4; i++) r[i] = 1.0;
    for (int i = n.x / 4; i < n.x - n.x / 4; i++) c[i] = 1.0;
    float W = 0.0, sp = 0.0, fl = 0.0;
    for (int y = 0; y < n.y; y++) for (int x = 0; x < n.x; x++) {
        vec4 v = CELLS_tex((vec2(x, y) + 0.5) / CELLS_size);
        float q = clamp(v.x, 0.0, 1.0) * 32.0, f = fract(q), w = r[y] * c[x];
        h[int(q)] += w * (1.0 - f); h[min(int(q) + 1, 33)] += w * f; W += w; sp += w * v.z; fl += w * exp(-80.0 * v.w);
    }
    if (CELLS_pos.x > 0.5) return vec4(-log(max(fl, 1e-30) / max(W, 1e-5)) / 80.0, 0.0, 0.0, 1.0);   // soft minimum: where black sits in this picture. A black coat is not haze
    // means of the middle 90 %, the darkest 10 % and the brightest 8 %: a caption or a lamp moves them a little, never in a jump
    float acc = 0.0; vec3 S = vec3(0.0), Z = vec3(0.0);
    for (int i = 0; i < 34; i++) {
        float a0 = acc, a1 = acc + h[i];
        vec3 w = max(vec3(min(a1, 0.95 * W) - max(a0, 0.05 * W), min(a1, 0.10 * W) - a0, a1 - max(a0, 0.92 * W)), 0.0);
        S += w * float(i) / 32.0; Z += w; acc = a1;
    }
    return vec4(S / max(Z, 1e-5), sp / max(W, 1e-5));
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND STATS
//!SAVE CURVE
//!WIDTH 256
//!HEIGHT 1
//!COMPONENTS 4
//!DESC scene 13: tone curve, its slope, how busy the picture is
float bk, ex, rl, pv, slo, shi, hold;
float curve(float x) {
    if (bk > 1e-4) x -= (x > 2.0 * bk ? bk : x - x * x / (4.0 * bk)) * (1.0 - smoothstep(0.0, 0.5, x));   // haze off the bottom, smooth toe, nothing clips
    x *= 1.0 + ex * (1.0 - x) * (1.0 - rl * x) * x / (x + 0.12);                                          // exposure that fades out towards white, and towards black: an opened-up night keeps its black floor
    float a = mix(slo, shi * (1.0 - 0.55 * smoothstep(0.68, 0.98, x)), smoothstep(pv - 0.14, pv + 0.14, x));
    a *= mix(x / (x + hold), 1.0, smoothstep(pv - 0.14, pv + 0.14, x));                    // the pull downwards lets go near black: hair, irises and dark cloth get deeper without closing up
    return clamp(x + a * x * (1.0 - x) * (x - pv) * 4.0, 0.0, 1.0);
}
vec4 hook() {
    vec4 s = STATS_tex(vec2(0.25, 0.5)); float fl = STATS_tex(vec2(0.75, 0.5)).x;
    float on = min(LOOK, 1.0) * smoothstep(0.012, 0.050, s.x);                          // fades and nearly black frames are left alone
    float busy = 0.60 * smoothstep(0.075, 0.125, s.w);                                   // a picture already full of hard light and dark needs less of everything, and its dark areas are not haze
    float well = smoothstep(0.22, 0.34, s.x);                                            // a picture that is exposed properly already has its light and its contrast: what opens up a dim one bleaches and crushes it
    bk = DEHAZE * (1.0 - 0.5 * well) * on * clamp(fl - 0.045, 0.0, 0.050) * smoothstep(0.10, 0.22, s.x);
    float m = clamp(s.x - bk, 0.01, 0.95);
    float night = 1.0 - smoothstep(0.17, 0.26, s.x);
    float lift = (1.35 + smoothstep(0.035, 0.07, m)) * m * exp(-m / 0.135) * (1.0 - 0.75 * smoothstep(0.50, 0.80, s.z)) * (1.0 - 0.45 * night * smoothstep(0.28, 0.55, s.z))  // strongest for means of 0.08-0.2, less when the scene already has lights: a night with lamps in it stays a night
               + 0.022 * smoothstep(0.10, 0.30, m) * (1.0 - smoothstep(0.45, 0.62, m));
    float airy = 0.20 * mix(0.25, 1.0, smoothstep(0.62, 0.84, s.z)) * smoothstep(0.26, 0.40, m) * (1.0 - smoothstep(0.70, 0.86, m));    // a bright scene stays airy; white pages and snow are left where they are
    float t = m + ADAPT * on * (1.0 - 0.3 * well) * (lift + airy + 0.06 * smoothstep(0.20, 0.32, m) * (1.0 - smoothstep(0.50, 0.66, m)) * (1.0 - 0.8 * smoothstep(0.62, 0.84, s.z)));
    rl = smoothstep(0.42, 0.75, s.z);                                                     // no bright lights in the scene: faces at 0.5-0.7 keep their modelling
    ex = clamp((t / m - 1.0) * (m + 0.12) / (m * (1.0 - m) * (1.0 - rl * m)), -0.30, 0.90);
    hold = 0.05 + 0.20 * (1.0 - smoothstep(0.06, 0.16, s.y));
    pv = clamp(t, 0.30, 0.42);
    slo = TOE * LOOK * mix(0.60, 1.0, smoothstep(0.12, 0.38, t)) * (1.0 - 0.5 * smoothstep(0.68, 0.85, m));
    shi = SHOULDER * LOOK * (1.0 - 0.45 * smoothstep(0.62, 0.88, s.z))                        // a scene that already reaches white needs its highlight steps, not more push
        * (1.0 - 0.35 * night);                                                           // and in a dark one the lit faces and fabrics already stand out: pushed further they look bleached
    slo *= (1.0 - busy) * (1.0 - 0.2 * well); shi *= (1.0 - 0.5 * busy) * (1.0 - 0.4 * well);
    float x = (floor(STATS_pos.x * 256.0) + 0.5) / 256.0;
    float lo = max(x - 0.02, 0.0), hi = min(x + 0.02, 1.0);
    return vec4(curve(x), (curve(hi) - curve(lo)) / (hi - lo), max(busy, 0.5 * night), night);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!BIND LQ
//!BIND GF2
//!BIND STATS
//!SAVE HD0
//!WIDTH LQ.w
//!HEIGHT LQ.h
//!COMPONENTS 1
//!DESC scene 14: colours spared from the brightening, quarter size
const float SKIN_HOLD = 0.50;
vec3 lin_to_oklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    float l_ = pow(max(l, 0.0), 1.0 / 3.0);
    float m_ = pow(max(m, 0.0), 1.0 / 3.0);
    float s_ = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    );
}
// what kind of colour this is: skin, skin reaching into make-up and tungsten light, leaves, glow. Kept identical in both passes that use it
vec4 gates(vec3 lab, float smooth_a) {
    float C = length(lab.yz), hue = (C > 1e-5) ? atan(lab.z, lab.y) : 0.0;
    float hue_lo = mix(-0.90, -0.10, smoothstep(0.035, 0.075, C));                        // reaches past red, and into pale pink: lips, ear rims, eyelids and shine on skin are skin too
    float warm = smoothstep(hue_lo, hue_lo + 0.30, hue) * (1.0 - smoothstep(1.10, 1.85, hue))
               * smoothstep(0.006, 0.046, C) * (1.0 - smoothstep(0.84, 0.97, lab.x));   // every edge of this gate is wide: compression noise must not flip a beige wall between skin and not skin
    float leaf = smoothstep(1.72, 1.96, hue) * (1.0 - smoothstep(2.45, 2.75, hue)) * smoothstep(0.03, 0.08, C);
    float glow = smoothstep(0.85, 1.20, hue) * (1.0 - smoothstep(1.62, 1.95, hue)) * (1.0 - smoothstep(0.02, 0.10, smooth_a));   // smooth gold is light, not paint: a sunset or a lit curtain must fade without a step
    return vec4(warm * smoothstep(0.16, 0.36, lab.x) * (1.0 - smoothstep(0.105, 0.180, C)), warm * smoothstep(0.06, 0.3, lab.x) * (1.0 - smoothstep(0.130, 0.230, C)), leaf, glow);
}
// how much of the scene's brightening this colour is spared. Kept identical in both passes that use it
float spared(vec3 lab, vec4 g, float well) {
    float C = length(lab.yz), hue = (C > 1e-5) ? atan(lab.z, lab.y) : 0.0;
    float cold = smoothstep(-2.45, -1.95, hue) * (1.0 - smoothstep(-1.00, -0.40, hue)) * step(hue, 0.0);       // blue to violet looks loud sooner than the rest
    float face = SKIN_HOLD * (1.0 - 0.40 * well) * mix(1.6, 0.3, smoothstep(0.50, 0.74, lab.x)) * g.x * smoothstep(0.020, 0.120, C / max(lab.x, 0.05));   // a face is not relit with the room: its shaded side least, its lit side most, so it keeps its modelling. A lamp-lit wall has the hue but not the saturation, and must brighten with the rest of the wall
    float paint = max(0.28 * g.z, 0.75 * mix(0.30, 1.0, well) * smoothstep(0.065 - 0.035 * cold, 0.130 - 0.050 * cold, C) * (1.0 - g.y) * (1.0 - g.w));   // a blue dress, a shirt or a pitch relit with the room glows like a cut-out
    return 1.0 - (1.0 - face) * (1.0 - paint);
}
vec3 tap(vec2 o) { return pow(clamp(HOOKED_tex(HOOKED_pos + o * HOOKED_pt).rgb, 0.0, 1.0), vec3(2.2)); }
vec4 hook() {
    vec3 lab = lin_to_oklab(0.25 * (tap(vec2(-1.0)) + tap(vec2(1.0, -1.0)) + tap(vec2(-1.0, 1.0)) + tap(vec2(1.0))));
    return vec4(spared(lab, gates(lab, GF2_tex(LQ_pos).r), smoothstep(0.22, 0.34, STATS_tex(vec2(0.25, 0.5)).x)), 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HD0
//!SAVE HD1
//!WIDTH HD0.w
//!HEIGHT HD0.h
//!COMPONENTS 1
//!DESC scene 15: the same, grown by one cell
vec4 hook() {
    float m = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) m = max(m, HD0_texOff(vec2(x, y)).r);
    return vec4(m, 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HD1
//!SAVE HD2
//!WIDTH HD1.w
//!HEIGHT HD1.h
//!COMPONENTS 1
//!DESC scene 16: and shrunk back: thin gaps stay filled, so the grey seam between a blue dress and a warm floor is not lit on its own
vec4 hook() {
    float m = 1.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) m = min(m, HD1_texOff(vec2(x, y)).r);
    return vec4(m, 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!BIND GF1
//!BIND GF2
//!BIND CURVE
//!BIND STATS
//!BIND CELLS
//!BIND SKB
//!BIND HD2
//!BIND LE
//!BIND CB
//!DESC scene 17: grade, vibrance, panel headroom
const vec3 LUMA_W = vec3(0.2126, 0.7152, 0.0722);
const float SKIN_HOLD = 0.50;

// Same matrix as panel_gamut.glsl. Here it only limits how far vibrance may push.
const vec3 PM_R = vec3( 1.331835, -0.410612,  0.078776);
const vec3 PM_G = vec3(-0.092655,  1.219223, -0.126568);
const vec3 PM_B = vec3(-0.003263, -0.015490,  1.018752);

vec3 lin_to_oklab(vec3 c) {
    float l = 0.4122214708 * c.r + 0.5363325363 * c.g + 0.0514459929 * c.b;
    float m = 0.2119034982 * c.r + 0.6806995451 * c.g + 0.1073969566 * c.b;
    float s = 0.0883024619 * c.r + 0.2817188376 * c.g + 0.6299787005 * c.b;
    float l_ = pow(max(l, 0.0), 1.0 / 3.0);
    float m_ = pow(max(m, 0.0), 1.0 / 3.0);
    float s_ = pow(max(s, 0.0), 1.0 / 3.0);
    return vec3(
        0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
        1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
        0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_
    );
}

vec3 oklab_to_lin(vec3 lab) {
    float l_ = lab.x + 0.3963377774 * lab.y + 0.2158037573 * lab.z;
    float m_ = lab.x - 0.1055613458 * lab.y - 0.0638541728 * lab.z;
    float s_ = lab.x - 0.0894841775 * lab.y - 1.2914855480 * lab.z;
    float l = l_ * l_ * l_;
    float m = m_ * m_ * m_;
    float s = s_ * s_ * s_;
    return vec3(
         4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    );
}

// what kind of colour this is: skin, skin reaching into make-up and tungsten light, leaves, glow. Kept identical in both passes that use it
vec4 gates(vec3 lab, float smooth_a) {
    float C = length(lab.yz), hue = (C > 1e-5) ? atan(lab.z, lab.y) : 0.0;
    float hue_lo = mix(-0.90, -0.10, smoothstep(0.035, 0.075, C));                        // reaches past red, and into pale pink: lips, ear rims, eyelids and shine on skin are skin too
    float warm = smoothstep(hue_lo, hue_lo + 0.30, hue) * (1.0 - smoothstep(1.10, 1.85, hue))
               * smoothstep(0.006, 0.046, C) * (1.0 - smoothstep(0.84, 0.97, lab.x));   // every edge of this gate is wide: compression noise must not flip a beige wall between skin and not skin
    float leaf = smoothstep(1.72, 1.96, hue) * (1.0 - smoothstep(2.45, 2.75, hue)) * smoothstep(0.03, 0.08, C);
    float glow = smoothstep(0.85, 1.20, hue) * (1.0 - smoothstep(1.62, 1.95, hue)) * (1.0 - smoothstep(0.02, 0.10, smooth_a));   // smooth gold is light, not paint: a sunset or a lit curtain must fade without a step
    return vec4(warm * smoothstep(0.16, 0.36, lab.x) * (1.0 - smoothstep(0.105, 0.180, C)), warm * smoothstep(0.06, 0.3, lab.x) * (1.0 - smoothstep(0.130, 0.230, C)), leaf, glow);
}
// how much of the scene's brightening this colour is spared. Kept identical in both passes that use it
float spared(vec3 lab, vec4 g, float well) {
    float C = length(lab.yz), hue = (C > 1e-5) ? atan(lab.z, lab.y) : 0.0;
    float cold = smoothstep(-2.45, -1.95, hue) * (1.0 - smoothstep(-1.00, -0.40, hue)) * step(hue, 0.0);       // blue to violet looks loud sooner than the rest
    float face = SKIN_HOLD * (1.0 - 0.40 * well) * mix(1.6, 0.3, smoothstep(0.50, 0.74, lab.x)) * g.x * smoothstep(0.020, 0.120, C / max(lab.x, 0.05));   // a face is not relit with the room: its shaded side least, its lit side most, so it keeps its modelling. A lamp-lit wall has the hue but not the saturation, and must brighten with the rest of the wall
    float paint = max(0.28 * g.z, 0.75 * mix(0.30, 1.0, well) * smoothstep(0.065 - 0.035 * cold, 0.130 - 0.050 * cold, C) * (1.0 - g.y) * (1.0 - g.w));   // a blue dress, a shirt or a pitch relit with the room glows like a cut-out
    return 1.0 - (1.0 - face) * (1.0 - paint);
}

float cube_headroom(vec3 col, float y_anchor, float slack_frac) {
    vec3 d = col - vec3(y_anchor);
    float k = 3.0;
    float mx_c = max(col.r, max(col.g, col.b));
    float hi_room = max(0.985 - y_anchor, 0.0);
    float lo_room = max(y_anchor * 0.96 + slack_frac * mx_c, 0.0);
    if (d.r >  1e-5) k = min(k, hi_room /  d.r);
    if (d.r < -1e-5) k = min(k, lo_room / -d.r);
    if (d.g >  1e-5) k = min(k, hi_room /  d.g);
    if (d.g < -1e-5) k = min(k, lo_room / -d.g);
    if (d.b >  1e-5) k = min(k, hi_room /  d.b);
    if (d.b < -1e-5) k = min(k, lo_room / -d.b);
    return clamp(k, 1.0, 2.5);
}


float boost(float d, float k, float a, float core, float lim) {   // cored at codec-noise size, withdrawn where the filter sees an edge, soft-limited; dips get less than peaks, or sand and gravel turn to pits
    float e = 1.0 - a, b = d * k * e * e * d * d / (d * d + core * core);
    lim *= d < 0.0 ? 0.65 : 1.0;
    return b / sqrt(1.0 + b * b / (lim * lim));
}

vec4 hook() {
    vec4 src = HOOKED_tex(HOOKED_pos);
    vec3 c = clamp(src.rgb, 0.0, 1.0), lin = pow(c, vec3(2.2));
    float Y = dot(lin, LUMA_W), V = pow(Y, 1.0 / 2.2);
    vec3 P = vec3(dot(lin, PM_R), dot(lin, PM_G), dot(lin, PM_B));                           // what the panel will be asked for: its red and green run out well before the signal does
    float mx = max(max(c.r, max(c.g, c.b)), pow(max(P.r, max(P.g, P.b)), 1.0 / 2.2));

    // skin, once, on the untouched colour: drives both the detail and the colour steps
    vec3  lab  = lin_to_oklab(lin);
    float C0   = length(lab.yz), hue = (C0 > 1e-5) ? atan(lab.z, lab.y) : 0.0;
    vec2 f1 = GF1_tex(HOOKED_pos).rg; vec4 f2 = GF2_tex(HOOKED_pos), cb = CB_tex(HOOKED_pos);
    cb.xy -= 0.5;
    vec4 kind = gates(lab, f2.x);
    float skin = kind.x, flush = kind.y, leaf = kind.z, glow = kind.w;

    // 1. tone on the pixel, boosts on top
    float B1 = f1.x * V + f1.y, B2 = f2.x * V + f2.y;
    float E = mix(V, min(mx, 1.0), 0.85 * smoothstep(0.30, 0.55, mx));                               // a coloured highlight is as close to the ceiling as its brightest channel: it gets density, not a push to pastel
    vec4 cv = CURVE_tex(vec2((clamp(E, 0.0, 1.0) * 255.0 + 0.5) / 256.0, 0.5));
    float T = V * cv.x / max(E, 1e-3);
    float tint = smoothstep(0.12, 0.40, mx - V);                                          // how far the colour sits from grey
    float fine = V - B1; fine /= 1.0 + fine * fine / (0.03 * 0.03);                          // strokes of text and outlines are not fine texture: they keep the full contrast
    T -= (1.0 - (1.0 - 0.9 * leaf) * (1.0 - smoothstep(0.3, 0.6, f2.w))) * max(cv.y - mix(1.0, max(cv.x / max(E, 1e-3), 1.0), tint), 0.0) * fine;                // fine detail takes the contrast of the scene, except in grass, leaves and grit, which keep their own
    float grit = smoothstep(0.3, 0.6, f2.w);                                             // fine texture everywhere, not one outline: gravel, sand, grass, motion-blurred ground
    float M = LE_tex(HOOKED_pos).r, TM = CURVE_tex(vec2((clamp(M, 0.0, 1.0) * 255.0 + 0.5) / 256.0, 0.5)).x;
    float calm = (V - M) * 0.28; calm = calm < 0.0 ? calm / (1.0 - calm / 0.02) : calm;
    T = mix(T, max(TM + (V - M) - calm, 0.7 * V), grit);  // there the curve moves the surface, not each grain: already strong grit turns to needles otherwise
    float well = smoothstep(0.22, 0.34, STATS_tex(vec2(0.25, 0.5)).x);                     // as in the curve
    float own = spared(lab, kind, well);
    T -= (T > V ? max(own, HD2_tex(HOOKED_pos).r) : SKIN_HOLD * (1.0 - 0.40 * well) * skin * smoothstep(0.020, 0.120, C0 / max(lab.x, 0.05))) * (T - V);
    if (T < V) T += 0.60 * (1.0 - skin) * smoothstep(0.05, 0.40, CELLS_tex(HOOKED_pos).g) * (V - T);   // irises, brows and hair beside a face keep their detail
    if (T < V) T += 0.6 * smoothstep(0.05, 0.16, C0 / max(lab.x, 0.05)) * (1.0 - smoothstep(0.30, 0.50, V)) * (V - T);   // dark coloured cloth keeps its folds and its colour
    float white = 1.0 - 0.75 * smoothstep(0.86, 0.99, V);                                 // paper white stays paper white
    float b1 = boost(V - B1, TEXTURE * LOOK * white * (1.0 - 0.7 * cv.w) * (1.0 - 0.60 * skin) * (1.0 - 0.9 * leaf) * smoothstep(0.08, 0.38, B1) * (1.0 - grit), f1.x, 0.007, 0.060);
    float b2 = boost(B1 - B2, DEPTH * (1.0 - 0.7 * cv.z) * (1.0 - 0.4 * well) * LOOK * white * (1.0 - 0.35 * skin) * smoothstep(0.05, 0.18, B2), f2.x, 0.008, 0.085);
    b2 *= smoothstep(0.25, 0.65, f2.z) * (1.0 - 0.6 * grit);                                                // a flat sky, wall or caption plate gets no glow from the outline beside it
    if (b2 < 0.0) b2 *= mix(0.40, 1.0, smoothstep(0.10, 0.34, B1));
    b2 *= (b2 < 0.0) ? (1.0 - 0.5 * skin) * (1.0 - 0.45 * well) : 1.0;                                             // a face in front of a bright street is not pushed into shade
    float keep = clamp(0.95 - cv.y, 0.0, 0.6) * smoothstep(0.40, 0.60, V);                // where the curve flattens highlights, cloud and fabric steps are handed back
    float V2 = T + clamp(cv.y, 0.80, 1.25) * (b1 + b2) + keep * ((V - B1) * (1.0 - f1.x) + (B1 - B2) * (1.0 - f2.x));
    float lim = max(V, 0.94);                                                             // only pushes are rolled off: 1.0 in stays 1.0
    if (V2 > lim) V2 = lim + (1.0 - lim) * (1.0 - exp(-(V2 - lim) / max(1.0 - lim, 1e-4)));
    float gain = clamp(max(V2, 0.0) / max(V, 2e-3), 0.0, 2.5);
    float mxb = mx * mix(1.0, clamp(B1 / max(V, 1e-3), 1.0, 1.8), tint);                   // the weave of a red lampshade shares the ceiling of the lampshade, or it fills in
    float gmx = mxb * gain, sh = max(mxb, 0.94);
    if (gain > 1.0 && gmx > sh) gain *= (sh + max(1.0 - sh, 0.0) * (1.0 - exp(-(gmx - sh) / max(1.0 - sh, 1e-4)))) / gmx;   // sh can be past 1 for a colour this panel cannot reach: then it is simply not pushed

    // 2. colour: a gain on c is a uniform scale in OKLab, so lab carries over
    vec4 sb = SKB_tex(HOOKED_pos);
    vec2 off = lab.yz - (sb.xy / max(sb.z, 1e-3) - 0.5) * lab.x;                           // how far this bit of skin strays from the skin around it
    float shine = smoothstep(0.0, 0.03, V - B2) * smoothstep(0.0, 0.02, length(lab.yz - off) - C0);                     // light on skin is paler than the skin: painted over with skin colour, a forehead turns to flat orange
    lab.yz -= 0.40 * (1.0 - shine) * min(LOOK, 1.0) * skin * smoothstep(0.10, 0.40, sb.z) * exp(-dot(off, off) / (0.0025 * max(lab.x * lab.x, 1e-4))) * off;   // codec blotches are small strays and go; lips and make-up are large ones and stay as they are
    vec2 here0 = (sb.xy / max(sb.z, 1e-3) - 0.5) * lab.x;
    lab.yz += 0.09 * min(LOOK, 1.0) * flush * smoothstep(0.10, 0.40, sb.z) * (1.0 - smoothstep(0.090, 0.150, length(here0))) * (1.0 - 0.7 * shine) * here0;   // healthy colour comes from the surface as a whole: multiplying each pixel instead feeds the red codec blotches on it
    lin = max(oklab_to_lin(lab), 0.0);
    vec3 lin_v = lin * pow(gain, 2.2);
    lab *= pow(gain, 2.2 / 3.0);
    float L_ok = lab.x, C = length(lab.yz), y_lin = dot(lin_v, LUMA_W);
    vec3  P_lin = vec3(dot(lin_v, PM_R), dot(lin_v, PM_G), dot(lin_v, PM_B));
    float k_max = min(cube_headroom(lin_v, y_lin, 0.0), cube_headroom(P_lin, y_lin, 0.025));
    float Cg = mix(C, sb.w * pow(gain, 2.2 / 3.0), 0.85);                                // how colourful it is around here: a gate on the pixel alone turns small steps between codec blocks into large ones
    float vib_c_gate = smoothstep(0.004, 0.05, Cg) * (1.0 - smoothstep(0.14, 0.28, C));
    float lit = smoothstep(0.04, 0.14, V - B2);
    float pale = (1.0 - smoothstep(0.15 + 0.35 * lit, 0.65 + 0.35 * lit, C / max(Cg, 1e-3)));                // a white line on grass is white: the push is for what carries the colour, not for what it spills on
    float vib_l_gate = smoothstep(0.05, 0.17, L_ok) * (1.0 - smoothstep(0.86, 0.97, L_ok));
    float blue = smoothstep(-2.45, -1.95, hue) * (1.0 - smoothstep(-1.15, -0.65, hue)) * step(hue, 0.0);   // this panel and the eye both run out of blue first: skies and night windows stay believable
    float violet = smoothstep(-1.55, -1.15, hue) * (1.0 - smoothstep(-0.55, -0.15, hue)) * step(hue, 0.0);
    float earth = smoothstep(0.85, 1.10, hue) * (1.0 - smoothstep(1.40, 1.62, hue)) * (1.0 - smoothstep(0.12, 0.17, C));   // sand, wood and straw turn orange long before they look rich
    float rough = smoothstep(0.15, 0.45, cb.z);                                            // a smooth spot in sand or parquet is still sand; gold in a smooth sky is light
    earth *= mix(0.2, 1.0, rough);
    flush = mix(flush, mix(0.4, 0.78, rough), glow);                                                        // otherwise the gold beside the orange gets all the push and the orange none, and the sun wears a ring
    float faint = smoothstep(-0.80, -0.35, hue) * (1.0 - smoothstep(1.5, 1.95, hue)) * (1.0 - smoothstep(0.030, 0.080, C0));
    flush = max(flush, faint);                                                      // pale warm tints are treated like skin: left to the push they turn into yellow fringes on white, pink on grey water, and blotches on a face
    float rich = pow(max(gain, 1.0), 0.30 * LOOK * (1.0 - flush) * (1.0 - 0.45 * leaf) * (1.0 - 0.6 * earth) * (1.0 - 0.45 * blue) * smoothstep(0.020, 0.075, C));   // a colour that was lifted gets more colour with it, or it turns to pastel
    float mild = smoothstep(0.015, 0.056, Cg) * (1.0 - smoothstep(0.07, 0.15, C)) * (1.0 - flush) * (1.0 - max(0.8 * cv.w, cv.z)) * smoothstep(0.24, 0.44, L_ok) * (1.0 - smoothstep(0.66, 0.84, L_ok)) * (1.0 - 0.8 * violet);   // muted colours have the most room on this panel. Kept off skin, off whites and blacks (an apron or black hair would pick up the tint of the light), off violet glare, and out of dark scenes, where muted colour is mostly codec noise
    float vib = min((1.0 + (VIBRANCE * vib_c_gate * (1.0 - mix(0.8878, 0.93, smoothstep(0.06, 0.12, C)) * flush) + 0.30 * mild) * (1.0 - pale) * LOOK * vib_l_gate * (1.0 - 0.5 * blue) * (1.0 - violet) * (1.0 - 0.45 * leaf) * (1.0 - 0.6 * earth)) * rich, 1.0 + 0.95 * (k_max - 1.0));
    vib *= pow(max(gain, 1.0), -0.25 * flush);                                             // lifted faces get lighter, not redder
    vib *= 1.0 - (1.0 - smoothstep(0.08, 0.32, L_ok)) * mix(0.15, 0.3, blue);            // blacks are black, not navy
    lab.yz *= vib;
    float turn = 0.13 * min(LOOK, 1.0) * leaf * (1.0 - smoothstep(1.95, 2.20, hue)) * (1.0 - smoothstep(0.66, 0.80, L_ok)) * (1.0 - pale);   // lifted grass goes to lime: turn it back towards leaf green, but not a yellow line or a green that is green already
    lab.yz = mat2(cos(turn), sin(turn), -sin(turn), cos(turn)) * lab.yz;

    vec3 o = oklab_to_lin(lab);
    float mn_lin = min(o.r, min(o.g, o.b));
    if (mn_lin < 0.0) {
        float vl = max(dot(o, LUMA_W), 1e-5);
        o = vl + (o - vl) * (vl / max(vl - mn_lin, 1e-5));
    }
    vec3 g = pow(max(o, 0.0), vec3(1.0 / 2.2));

    // 3. partly chroma-preserving upper ceiling
    float pmx = max(g.r, max(g.g, g.b));
    if (pmx > 1.0) {
        float cl = min(dot(g, LUMA_W), 1.0);
        g = mix(cl + (g - cl) * ((1.0 - cl) / max(pmx - cl, 1e-5)), g / pmx, CEIL_CHROMA);
    }
    return vec4(clamp(g, 0.0, 1.0), src.a);
}
