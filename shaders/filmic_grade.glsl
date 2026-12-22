// ============================================================================
//  FILMIC GRADE -- fixed look: local contrast, highlight lift, filmic curve,
//  a faint cool/warm split tone, and vibrance that stays inside the panel's gamut.
//
//  Local contrast compares each pixel with an edge-aware blur of its surroundings,
//  so outlines get no halo. Thin lines and text are left alone, whites stay white.
//
//  All passes must live in this one file (libplacebo scopes !SAVE textures to a
//  single hook dispatch). Only a ! directive may follow a !PARAM block.
// ============================================================================

//!PARAM LOOK
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 2.0
1.0

//!PARAM DIM_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.30

//!PARAM CLARITY_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.28

//!PARAM SPEC_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.30

//!PARAM S_LO
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.14

//!PARAM S_HI
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.13

//!PARAM MID_GAMMA
//!TYPE float
//!MINIMUM 0.70
//!MAXIMUM 1.20
0.912

//!PARAM BLACK_T
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 0.04
0.007

//!PARAM SPLIT_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 0.2
0.024

//!PARAM VIB_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.56

//!PARAM SKIN_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 0.5
0.04

//!PARAM CEIL_CHROMA
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.45

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!SAVE HALOSRC
//!WIDTH HOOKED.w 4 /
//!HEIGHT HOOKED.h 4 /
//!COMPONENTS 1
//!DESC tone 1/5: linear luma, 4x box downsample

const vec3 LW = vec3(0.2126, 0.7152, 0.0722);

vec4 hook() {
    vec2 p = HOOKED_pt;
    vec3 c0 = max(HOOKED_tex(HOOKED_pos + vec2(-1.0, -1.0) * p).rgb, 0.0);
    vec3 c1 = max(HOOKED_tex(HOOKED_pos + vec2( 1.0, -1.0) * p).rgb, 0.0);
    vec3 c2 = max(HOOKED_tex(HOOKED_pos + vec2(-1.0,  1.0) * p).rgb, 0.0);
    vec3 c3 = max(HOOKED_tex(HOOKED_pos + vec2( 1.0,  1.0) * p).rgb, 0.0);
    float l = 0.25 * (dot(pow(c0, vec3(2.2)), LW)
                    + dot(pow(c1, vec3(2.2)), LW)
                    + dot(pow(c2, vec3(2.2)), LW)
                    + dot(pow(c3, vec3(2.2)), LW));
    return vec4(l, 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HALOSRC
//!SAVE BASESRC
//!WIDTH HALOSRC.w 4 /
//!HEIGHT HALOSRC.h 4 /
//!COMPONENTS 1
//!DESC tone 2/5: base pyramid, 4x box downsample of linear luma

vec4 hook() {
    vec2 p = HALOSRC_pt;
    float acc = HALOSRC_tex(HALOSRC_pos + vec2(-1.0, -1.0) * p).r
              + HALOSRC_tex(HALOSRC_pos + vec2( 1.0, -1.0) * p).r
              + HALOSRC_tex(HALOSRC_pos + vec2(-1.0,  1.0) * p).r
              + HALOSRC_tex(HALOSRC_pos + vec2( 1.0,  1.0) * p).r;
    return vec4(acc * 0.25, 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND BASESRC
//!SAVE BASEH
//!WIDTH BASESRC.w
//!HEIGHT BASESRC.h
//!COMPONENTS 1
//!DESC tone 3/5: base pyramid, horizontal edge-aware bilateral gaussian

#define B_STRIDE 1.6
#define B_INV2S2_E ((-0.5 / (0.55 * 0.55)) * 1.44269504)

vec4 hook() {
    vec2 p = BASESRC_pt * vec2(B_STRIDE, 0.0);
    const float w0 = 0.20156, w1 = 0.17929, w2 = 0.12418,
                w3 = 0.06732, w4 = 0.02843;
    float c0 = max(BASESRC_tex(BASESRC_pos).r, 1e-4);
    float num = c0 * w0;
    float den = w0;
    const float ws[4] = float[](w1, w2, w3, w4);
    for (int i = 1; i <= 4; i++) {
        float fi = float(i);
        float tp = max(BASESRC_tex(BASESRC_pos + p * fi).r, 1e-4);
        float tm = max(BASESRC_tex(BASESRC_pos - p * fi).r, 1e-4);
        float dp = log2(tp / c0);
        float dm = log2(tm / c0);
        float wp = ws[i - 1] * exp2(dp * dp * B_INV2S2_E);
        float wm = ws[i - 1] * exp2(dm * dm * B_INV2S2_E);
        num += tp * wp + tm * wm;
        den += wp + wm;
    }
    return vec4(num / max(den, 1e-6), 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND BASEH
//!SAVE BASE
//!WIDTH BASEH.w
//!HEIGHT BASEH.h
//!COMPONENTS 1
//!DESC tone 4/5: base pyramid, vertical edge-aware bilateral gaussian (log2)

#define B_STRIDE 1.6
#define B_INV2S2_E ((-0.5 / (0.55 * 0.55)) * 1.44269504)

vec4 hook() {
    vec2 p = BASEH_pt * vec2(0.0, B_STRIDE);
    const float w0 = 0.20156, w1 = 0.17929, w2 = 0.12418,
                w3 = 0.06732, w4 = 0.02843;
    float c0 = max(BASEH_tex(BASEH_pos).r, 1e-4);
    float num = c0 * w0;
    float den = w0;
    const float ws[4] = float[](w1, w2, w3, w4);
    for (int i = 1; i <= 4; i++) {
        float fi = float(i);
        float tp = max(BASEH_tex(BASEH_pos + p * fi).r, 1e-4);
        float tm = max(BASEH_tex(BASEH_pos - p * fi).r, 1e-4);
        float dp = log2(tp / c0);
        float dm = log2(tm / c0);
        float wp = ws[i - 1] * exp2(dp * dp * B_INV2S2_E);
        float wm = ws[i - 1] * exp2(dm * dm * B_INV2S2_E);
        num += tp * wp + tm * wm;
        den += wp + wm;
    }
    return vec4(log2(max(num / max(den, 1e-6), 1e-4)), 0.0, 0.0, 1.0);
}

//!HOOK OUTPUT
//!WHEN LOOK 0 >
//!BIND HOOKED
//!BIND HALOSRC
//!BIND BASE
//!DESC tone 5/5: grade, split tone, vibrance, panel headroom

// ---- Linear local contrast & specular ----
#define DIM_CLAMP     0.58
#define DIM_FLOOR     0.085
#define CLARITY_CLAMP 0.26
#define SH_KNEE       0.86
#define JBU_SIGMA     0.35
#define JBU_K         ((-0.5 / (JBU_SIGMA * JBU_SIGMA)) * 1.44269504)

// ---- Display tone curve ----
#define S_PIVOT       0.34

// ---- Path to white ----
#define PTW_START     0.88
#define PTW_STR       0.25

// ---- Luminance-neutral split tone ----
// dot(SPLIT_TINT, LUMA_W) == 0.000000; dot(SPLIT_HI_TINT, LUMA_W) == 0.000000
#define SPLIT_END     0.38
#define SPLIT_TINT    vec3(-0.48, 0.04981, 0.92)
#define SPLIT_HI_TINT vec3( 0.60, -0.077405, -1.00)

// ---- OKLab vibrance ----
#define VIB_SKIN_DAMP 0.84

const vec3 LUMA_W = vec3(0.2126, 0.7152, 0.0722);

// Same matrix as panel_gamut.glsl. Here it only limits how far vibrance may push.
const vec3 PM_R = vec3( 1.331835, -0.410612,  0.078776);
const vec3 PM_G = vec3(-0.092655,  1.219223, -0.126568);
const vec3 PM_B = vec3(-0.003263, -0.015490,  1.018752);

float scurve(float x, float lo, float hi) {
    float hi_taper = 1.0 - 0.55 * smoothstep(0.68, 0.98, x);
    float amt = mix(lo, hi * hi_taper, smoothstep(S_PIVOT - 0.12, S_PIVOT + 0.12, x));
    return clamp(x + amt * x * (1.0 - x) * (x - S_PIVOT) * 4.0, 0.0, 1.0);
}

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

vec4 hook() {
    vec4 src = HOOKED_tex(HOOKED_pos);
    vec3 c = src.rgb;

    float K = LOOK;
    if (K <= 0.0) return src;

    // ================= LINEAR LIGHT =================
    vec3 lin    = pow(max(c, 0.0), vec3(2.2));
    float l_pix = dot(lin, LUMA_W);
    float mx0   = max(lin.r, max(lin.g, lin.b));

    // 1. Pixel-steered 5-tap log2 Joint-Bilateral Upsample of BASE (w_prior=0.002)
    float lloc     = max(HALOSRC_tex(HOOKED_pos).r, 1e-4);
    float log_lloc = log2(lloc);
    float log_lpix = log2(max(l_pix, 1e-4));

    vec2 bp   = BASE_pt;
    float lb0 = BASE_tex(HOOKED_pos).r;
    float lb1 = BASE_tex(HOOKED_pos + vec2( bp.x,  0.0)).r;
    float lb2 = BASE_tex(HOOKED_pos + vec2(-bp.x,  0.0)).r;
    float lb3 = BASE_tex(HOOKED_pos + vec2( 0.0,  bp.y)).r;
    float lb4 = BASE_tex(HOOKED_pos + vec2( 0.0, -bp.y)).r;

    float d0 = lb0 - log_lpix;
    float d1 = lb1 - log_lpix;
    float d2 = lb2 - log_lpix;
    float d3 = lb3 - log_lpix;
    float d4 = lb4 - log_lpix;
    float w0 = 1.00 * exp2(d0 * d0 * JBU_K);
    float w1 = 0.75 * exp2(d1 * d1 * JBU_K);
    float w2 = 0.75 * exp2(d2 * d2 * JBU_K);
    float w3 = 0.75 * exp2(d3 * d3 * JBU_K);
    float w4 = 0.75 * exp2(d4 * d4 * JBU_K);
    const float w_prior = 0.002;
    float log_base = (lb0*w0 + lb1*w1 + lb2*w2 + lb3*w3 + lb4*w4 + log_lpix*w_prior)
                   / (w0 + w1 + w2 + w3 + w4 + w_prior);

    // Leave thin lines, near-clipped primaries and full white alone.
    float agree        = 1.0 - smoothstep(0.25, 0.75, abs(log_lpix - log_lloc));
    float veto_dn      = 1.0 - smoothstep(0.05, 0.20, log_lpix - log_lloc);
    float veto_up      = 1.0 - smoothstep(0.12, 0.38, log_lloc - log_lpix);
    float mx_hi_guard  = 1.0 - smoothstep(0.76, 0.96, mx0);
    float mx_neg_white = 1.0 - smoothstep(0.80, 0.98, mx0);

    float dim_raw  = clamp((log_lloc - log_base) * (DIM_STR * K), -DIM_CLAMP, DIM_CLAMP);
    float dim_push = dim_raw * agree * ((dim_raw < 0.0)
        ? mix(0.18, 1.0, smoothstep(0.0, DIM_FLOOR, lloc)) * mx_neg_white * veto_dn
        : (1.0 - 0.65 * smoothstep(0.55, 0.85, lloc)) * mix(0.25, 1.0, mx_hi_guard) * veto_up);

    // 2. Zero-extra-pass edge-gated medium-scale Clarity (+ log2 stop-range guard)
    vec2 hp  = HALOSRC_pt * 1.5;
    float h1 = max(HALOSRC_tex(HOOKED_pos + vec2(-hp.x, -hp.y)).r, 1e-4);
    float h2 = max(HALOSRC_tex(HOOKED_pos + vec2( hp.x, -hp.y)).r, 1e-4);
    float h3 = max(HALOSRC_tex(HOOKED_pos + vec2(-hp.x,  hp.y)).r, 1e-4);
    float h4 = max(HALOSRC_tex(HOOKED_pos + vec2( hp.x,  hp.y)).r, 1e-4);
    float mid_avg = 0.25 * (h1 + h2 + h3 + h4);

    float lloc_g      = sqrt(max(lloc, 0.0));
    float h1_g = sqrt(h1), h2_g = sqrt(h2), h3_g = sqrt(h3), h4_g = sqrt(h4);
    float mid_min_g   = min(lloc_g, min(min(h1_g, h2_g), min(h3_g, h4_g)));
    float mid_max_g   = max(lloc_g, max(max(h1_g, h2_g), max(h3_g, h4_g)));
    float mid_min_l   = min(lloc, min(min(h1, h2), min(h3, h4)));
    float mid_max_l   = max(lloc, max(max(h1, h2), max(h3, h4)));
    float stop_rng    = log2(mid_max_l / max(mid_min_l, 1e-4));
    float clarity_edge = (1.0 - smoothstep(0.08, 0.18, mid_max_g - mid_min_g))
                       * (1.0 - smoothstep(0.32, 0.72, stop_rng));
    float clarity_luma = smoothstep(0.055, 0.16, lloc_g)
                       * (1.0 - 0.50 * smoothstep(0.75, 0.94, lloc_g));

    float cmx = max(c.r, max(c.g, c.b));
    float cmn = min(c.r, min(c.g, c.b));
    float csat = (cmx - cmn) / max(cmx, 1e-4);
    float chf  = (c.g - c.b) / max(c.r - c.b, 1e-4);
    float skin_pre = step(c.g, c.r) * step(c.b, c.g)
                   * (1.0 - smoothstep(0.45, 0.72, chf))
                   * smoothstep(0.06, 0.14, csat) * (1.0 - smoothstep(0.58, 0.80, csat))
                   * smoothstep(0.06, 0.16, cmx);
    float clarity_skin = 1.0 - 0.28 * skin_pre;

    float clar_raw     = clamp(log2(lloc / mid_avg) * (CLARITY_STR * K) * clarity_edge * clarity_luma * clarity_skin,
                               -CLARITY_CLAMP, CLARITY_CLAMP);
    float clarity_push = clar_raw * ((clar_raw < 0.0)
        ? (mx_neg_white * veto_dn)
        : (mix(0.25, 1.0, mx_hi_guard) * veto_up));

    // 3. Linear-light Specular Catchlight Lift with Local-Max & Text-Stroke Veto
    float spec_ratio  = l_pix / lloc;
    float h_max       = max(max(h1, h2), max(h3, h4));
    float spec_locmax = smoothstep(1.02, 1.10, l_pix / h_max);
    float text_veto   = smoothstep(0.10, 0.22, lloc)
                      * smoothstep(0.06, 0.16, h_max)
                      * (1.0 - smoothstep(3.0, 4.8, spec_ratio));
    float spec_gate   = smoothstep(1.06, 1.22, spec_ratio)
                      * smoothstep(0.24, 0.42, l_pix)
                      * (1.0 - smoothstep(0.78, 0.94, lloc))
                      * spec_locmax * text_veto;
    float spec_push   = SPEC_STR * K * spec_gate * clamp(log2(max(spec_ratio, 1.0)), 0.0, 0.85);

    lin *= exp2(dim_push + clarity_push + spec_push);

    // 4. Push-Only Hue-Preserving Highlight Shoulder (white=255 intact)
    float mx   = max(lin.r, max(lin.g, lin.b));
    float sh_s = max(mx0, SH_KNEE);
    if (mx > sh_s) {
        float head  = max(1.0 - sh_s, 1e-5);
        float sh_mx = sh_s + head * (1.0 - exp(-(mx - sh_s) / head));
        lin *= sh_mx / max(mx, 1e-5);
    }

    // ================= DISPLAY SPACE =================
    vec3 g = pow(clamp(lin, 0.0, 1.0), vec3(1.0 / 2.2));

    // 5. Black toe, midtone gamma lift, S-curve, then a shoulder on what was pushed up
    float l  = dot(g, LUMA_W);
    float bt = BLACK_T * K;
    float lt = (bt > 1e-6 && l < 2.0 * bt) ? l * l / (4.0 * bt) : max(l - bt, 0.0);
    lt = max(lt / max(1.0 - bt, 1e-5), 0.0);
    float ls   = scurve(pow(lt, mix(1.0, MID_GAMMA, K)), S_LO * K, S_HI * K);
    float gain = ls / max(l, 1e-4);
    float gmx  = max(g.r, max(g.g, g.b));
    float g_pushed = gmx * gain;
    float sh_g = max(gmx, 0.94);
    if (gain > 1.0 && g_pushed > sh_g) {
        float g_head   = max(1.0 - sh_g, 1e-5);
        float gmx_soft = sh_g + g_head * (1.0 - exp(-(g_pushed - sh_g) / g_head));
        gain = gmx_soft / max(gmx, 1e-4);
    }
    g = max(g * gain, 0.0);

    // 6. Path to white (gentler ceiling desaturation)
    float lp  = dot(g, LUMA_W);
    float ptw = smoothstep(PTW_START, 1.0, lp) * (PTW_STR * K);
    g = mix(g, vec3(lp), ptw);

    // 7. Channel-safe luminance-neutral shadow cool + subtle highlight warm split tone
    float sl     = dot(g, LUMA_W);
    float s_amt  = smoothstep(0.025, 0.095, sl) * (1.0 - smoothstep(0.14, SPLIT_END, sl)) * (SPLIT_STR * K) * sl;
    float s_safe = min(1.0, min(g.r / max(0.48 * s_amt, 1e-6), (1.0 - g.b) / max(0.92 * s_amt, 1e-6)));
    g += SPLIT_TINT * (s_amt * s_safe);

    float h_amt  = smoothstep(0.54, 0.70, sl) * (1.0 - smoothstep(0.80, 0.94, sl)) * (SPLIT_STR * 0.16 * K) * (1.0 - sl) * 2.5;
    float h_safe = min(1.0, min((1.0 - g.r) / max(0.60 * h_amt, 1e-6),
                            min(g.g / max(0.077405 * h_amt, 1e-6), g.b / max(h_amt, 1e-6))));
    g += SPLIT_HI_TINT * (h_amt * h_safe);

    // 8. Unified Perceptual OKLab Vibrance with True Panel+sRGB Headroom Guard
    vec3 lin_v = pow(max(g, 0.0), vec3(2.2));
    vec3 lab   = lin_to_oklab(lin_v);
    float L_ok = lab.x;
    float a_ok = lab.y;
    float b_ok = lab.z;
    float C    = sqrt(a_ok * a_ok + b_ok * b_ok);
    float hue  = (C > 1e-5) ? atan(b_ok, a_ok) : 0.0;

    float hue_lo   = mix(0.48, 0.24, smoothstep(0.51, 0.62, L_ok));
    float skin_hue = smoothstep(hue_lo, hue_lo + 0.14, hue) * (1.0 - smoothstep(1.25, 1.48, hue));
    float skin_c   = smoothstep(0.015, 0.028, C) * (1.0 - smoothstep(0.125, 0.160, C));
    float skin_l   = smoothstep(0.22, 0.35, L_ok) * (1.0 - smoothstep(0.88, 0.96, L_ok));
    float skin     = skin_hue * skin_c * skin_l;

    float y_lin = dot(lin_v, LUMA_W);
    vec3  P_lin = vec3(dot(lin_v, PM_R), dot(lin_v, PM_G), dot(lin_v, PM_B));
    float k_max = min(cube_headroom(lin_v, y_lin, 0.0), cube_headroom(P_lin, y_lin, 0.025));
    float vib_cap = 1.0 + 0.80 * (k_max - 1.0);

    float vib_c_gate = smoothstep(0.012, 0.032, C) * (1.0 - smoothstep(0.14, 0.28, C));
    float vib_l_gate = smoothstep(0.05, 0.16, L_ok) * (1.0 - smoothstep(0.86, 0.97, L_ok));
    float raw_scale  = 1.0 + VIB_STR * K * vib_c_gate * vib_l_gate * (1.0 - VIB_SKIN_DAMP * skin);
    float vib_scale  = min(raw_scale, vib_cap);

    float a_new = a_ok * vib_scale;
    float b_new = b_ok * vib_scale;

    float pale_w   = 1.0 - smoothstep(0.045, 0.095, C);
    float skin_amt = SKIN_STR * K * skin * pale_w;
    a_new += skin_amt * 0.045;
    b_new += skin_amt * 0.035;

    vec3 lin_out = oklab_to_lin(vec3(L_ok, a_new, b_new));

    float mn_lin = min(lin_out.r, min(lin_out.g, lin_out.b));
    if (mn_lin < 0.0) {
        float vl   = max(dot(lin_out, LUMA_W), 1e-5);
        float t_lo = vl / max(vl - mn_lin, 1e-5);
        lin_out = vl + (lin_out - vl) * t_lo;
    }
    g = pow(max(lin_out, 0.0), vec3(1.0 / 2.2));

    // 9. Partly chroma-preserving upper ceiling
    float pmx = max(g.r, max(g.g, g.b));
    if (pmx > 1.0) {
        float cl   = min(dot(g, LUMA_W), 1.0);
        vec3 g_lum = cl + (g - cl) * ((1.0 - cl) / max(pmx - cl, 1e-5));
        vec3 g_chr = g / pmx;
        g = mix(g_lum, g_chr, CEIL_CHROMA);
    }

    return vec4(clamp(g, 0.0, 1.0), src.a);
}
