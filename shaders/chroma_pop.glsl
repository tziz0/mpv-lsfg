//!PARAM CP_SCALE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 3.0
1.0
//!PARAM CP_NEUTRAL
//!TYPE float
//!MINIMUM 0.49
//!MAXIMUM 0.51
0.501961
//!PARAM FULL_RANGE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.0
//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!DESC chroma pop (smooth, sharpen along luma edges, keep greys grey)
//!WHEN CHROMA.w LUMA.w = CHROMA.h LUMA.h = *

/*
 * Needs full-size chroma, so it runs after a chroma upscaler.
 *   1. Joint-bilateral smoothing, guided by luma.
 *   2. Sharpens chroma where luma has an edge, by the same factor in both
 *      channels so hues do not shift, and never beyond the local minimum and
 *      maximum.
 *   3. Pulls chroma towards neutral next to black and white, so letterbox bars
 *      and highlights carry no tint.
 * CP_NEUTRAL is 0.501961 for 8-bit video and 0.500008 for 10-bit.
 * FULL_RANGE is 1.0 for full-range (pc) video.
 */

#define SHARPEN_GAIN     (0.85 * CP_SCALE)
#define SHARPEN_CLAMP    0.08
#define SAT_FLOOR        0.018
#define SAT_FULL         0.055

#define SKIN_DIR_U      -0.04
#define SKIN_DIR_V       0.085
#define SKIN_RADIUS      0.092
#define SKIN_FALLOFF     0.055

#define NEUTRAL_STRENGTH 0.85
#define CHROMA_NEUTRAL   vec2(CP_NEUTRAL)

#define JB_DIST          1.35
#define JB_INT           105.0

vec4 hook() {
    float lv[9];
    vec2  cv[9];

#if defined(HOOKED_gather) && defined(LUMA_gather)
    vec2 cbase = floor(HOOKED_pos * HOOKED_size) * HOOKED_pt;
    vec2 lbase = floor(LUMA_pos   * LUMA_size)   * LUMA_pt;

    vec4 lg00 = LUMA_gather(lbase, 0);
    vec4 lg10 = LUMA_gather(lbase + vec2(1.0, 0.0) * LUMA_pt, 0);
    vec4 lg01 = LUMA_gather(lbase + vec2(0.0, 1.0) * LUMA_pt, 0);
    vec4 lg11 = LUMA_gather(lbase + vec2(1.0, 1.0) * LUMA_pt, 0);

    lv[0] = lg00.w; lv[1] = lg00.z; lv[2] = lg10.z;
    lv[3] = lg00.x; lv[4] = lg00.y; lv[5] = lg10.y;
    lv[6] = lg01.x; lv[7] = lg01.y; lv[8] = lg11.y;

    vec4 ug00 = HOOKED_gather(cbase, 0);
    vec4 ug10 = HOOKED_gather(cbase + vec2(1.0, 0.0) * HOOKED_pt, 0);
    vec4 ug01 = HOOKED_gather(cbase + vec2(0.0, 1.0) * HOOKED_pt, 0);
    vec4 ug11 = HOOKED_gather(cbase + vec2(1.0, 1.0) * HOOKED_pt, 0);

    vec4 vg00 = HOOKED_gather(cbase, 1);
    vec4 vg10 = HOOKED_gather(cbase + vec2(1.0, 0.0) * HOOKED_pt, 1);
    vec4 vg01 = HOOKED_gather(cbase + vec2(0.0, 1.0) * HOOKED_pt, 1);
    vec4 vg11 = HOOKED_gather(cbase + vec2(1.0, 1.0) * HOOKED_pt, 1);

    cv[0] = vec2(ug00.w, vg00.w); cv[1] = vec2(ug00.z, vg00.z); cv[2] = vec2(ug10.z, vg10.z);
    cv[3] = vec2(ug00.x, vg00.x); cv[4] = vec2(ug00.y, vg00.y); cv[5] = vec2(ug10.y, vg10.y);
    cv[6] = vec2(ug01.x, vg01.x); cv[7] = vec2(ug01.y, vg01.y); cv[8] = vec2(ug11.y, vg11.y);
#else
    int k = 0;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            lv[k] = LUMA_texOff(vec2(dx, dy)).x;
            cv[k] = HOOKED_texOff(vec2(dx, dy)).xy;
            k++;
        }
    }
#endif

    float l_center = lv[4];
    vec2  c_raw    = cv[4];

    const float d2s[9] = float[](2.0, 1.0, 2.0, 1.0, 0.0, 1.0, 2.0, 1.0, 2.0);
    float l_sum = 0.0;
    vec2  c_sum = vec2(0.0);
    vec2  c_min = c_raw;
    vec2  c_max = c_raw;
    vec2  jb_ct = vec2(0.0);
    float jb_wt = 0.0;

    for (int i = 0; i < 9; i++) {
        float l = lv[i];
        vec2  c = cv[i];
        l_sum += l;
        c_sum += c;
        c_min = min(c_min, c);
        c_max = max(c_max, c);

        float dl = l_center - l;
        float w  = max(exp(-JB_DIST * d2s[i] - JB_INT * dl * dl), 1e-12);
        jb_wt += w;
        jb_ct += w * c;
    }

    vec2  c_center = clamp(jb_ct / jb_wt, 0.0, 1.0);
    float l_mean   = l_sum * (1.0 / 9.0);
    vec2  c_mean   = c_sum * (1.0 / 9.0);

    vec2  c_dev    = c_center - CHROMA_NEUTRAL;
    float c_mag    = length(c_dev);
    vec2  mean_dev = c_mean - CHROMA_NEUTRAL;
    float mean_mag = length(mean_dev);

    float sat_gate = smoothstep(SAT_FLOOR, SAT_FULL, c_mag);

    vec2  skin_center = vec2(SKIN_DIR_U, SKIN_DIR_V);
    float skin_dist   = length(c_dev - skin_center);
    float skin_gate   = 1.0 - smoothstep(SKIN_RADIUS, SKIN_RADIUS + SKIN_FALLOFF, skin_dist);

    // (1) Isotropic hue-faithful luma-driven chroma edge sharpening + exact scalar [c_min, c_max] clamp
    float l_hp     = l_center - l_mean;
    vec2  c_hp     = c_center - c_mean;
    float edge_mag = clamp(abs(l_hp) * SHARPEN_GAIN * 8.0, 0.0, 1.0);
    float hp_scale = min(1.0, SHARPEN_CLAMP / max(length(c_hp) * edge_mag, 1e-6));
    vec2  sharpen  = c_hp * (edge_mag * hp_scale * sat_gate * (1.0 - 0.65 * skin_gate));

    vec2  room_hi = max(c_max - c_center, vec2(0.0));
    vec2  room_lo = max(c_center - c_min, vec2(0.0));
    float t_env   = 1.0;
    if (sharpen.x >  1e-5) t_env = min(t_env, room_hi.x /  sharpen.x);
    if (sharpen.x < -1e-5) t_env = min(t_env, room_lo.x / -sharpen.x);
    if (sharpen.y >  1e-5) t_env = min(t_env, room_hi.y /  sharpen.y);
    if (sharpen.y < -1e-5) t_env = min(t_env, room_lo.y / -sharpen.y);

    vec2 result = c_center + sharpen * t_env;

    // (2) FULL_RANGE-aware neutral lock near luma extremes (after envelope clamp)
    float dark_pull   = 1.0 - smoothstep(mix(0.065, 0.004, FULL_RANGE), mix(0.105, 0.030, FULL_RANGE), l_center);
    float bright_pull = smoothstep(mix(0.895, 0.960, FULL_RANGE), mix(0.935, 0.996, FULL_RANGE), l_center);
    float neutral     = max(dark_pull, bright_pull) * NEUTRAL_STRENGTH;
    result = mix(result, CHROMA_NEUTRAL, neutral);

    // (3) Sparkle suppression on high-mag direction outliers
    vec2  r_dev = result - CHROMA_NEUTRAL;
    float r_mag = length(r_dev);
    if (r_mag > 0.10 && mean_mag > 1e-5) {
        float cosang   = dot(r_dev, mean_dev) / (r_mag * mean_mag);
        float disagree = 1.0 - smoothstep(0.55, 0.90, cosang);
        float pull     = 0.25 * disagree * smoothstep(0.10, 0.18, r_mag);
        vec2  toward   = (mean_dev / mean_mag) * r_mag;
        result = mix(result, CHROMA_NEUTRAL + toward, pull);
    }

    return vec4(clamp(result, 0.0, 1.0), 0.0, 1.0);
}
