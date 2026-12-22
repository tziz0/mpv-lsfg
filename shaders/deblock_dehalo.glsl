//!PARAM FULL_RANGE
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.0
//!HOOK LUMA
//!BIND HOOKED
//!DESC deblock and dehalo

/*
 * Two repairs in one pass, because they share their samples and never act on the
 * same pixel (deblocking only on faint steps, dehaloing only next to strong ones).
 *   - Deblock: smooths the faint block seams compression leaves in flat areas.
 *   - Dehalo: removes ringing beside edges, looking only across the edge, so
 *     hair lines and small highlights survive.
 * Run it before debanding. FULL_RANGE is 1.0 for full-range (pc) video.
 */

#define DEBLOCK_STR 0.88
#define SEAM_MIN    0.0030
#define SEAM_FULL   0.0150
#define SEAM_MAX    0.028
#define FLAT_MAX    0.0085

#define DEHALO_STR  0.88
#define EDGE_THRESH 0.085

#define FGATE(x) (1.0 - smoothstep(FLAT_MAX, FLAT_MAX * 2.0, (x)))
#define SGATE(x) (smoothstep(SEAM_MIN, SEAM_FULL, (x)) * (1.0 - smoothstep(SEAM_MAX * 1.15, SEAM_MAX * 2.6, (x))))

vec4 hook() {
#ifdef HOOKED_gather
    vec2 base = floor(HOOKED_pos * HOOKED_size) * HOOKED_pt;
    vec4 g00 = HOOKED_gather(base, 0);                                   // w:(-1,-1) z:(0,-1) x:(-1,0) y:(0,0)
    vec4 g10 = HOOKED_gather(base + vec2( 1.0,  0.0) * HOOKED_pt, 0);    // z:(1,-1) y:(1,0)
    vec4 g01 = HOOKED_gather(base + vec2( 0.0,  1.0) * HOOKED_pt, 0);    // x:(-1,1) y:(0,1)
    vec4 g11 = HOOKED_gather(base + vec2( 1.0,  1.0) * HOOKED_pt, 0);    // y:(1,1)

    float tl = g00.w, u  = g00.z, tr = g10.z;
    float l  = g00.x, c  = g00.y, r  = g10.y;
    float bl = g01.x, d  = g01.y, br = g11.y;
#else
    float tl = HOOKED_texOff(vec2(-1, -1)).r;
    float u  = HOOKED_texOff(vec2( 0, -1)).r;
    float tr = HOOKED_texOff(vec2( 1, -1)).r;
    float l  = HOOKED_texOff(vec2(-1,  0)).r;
    float c  = HOOKED_texOff(vec2( 0,  0)).r;
    float r  = HOOKED_texOff(vec2( 1,  0)).r;
    float bl = HOOKED_texOff(vec2(-1,  1)).r;
    float d  = HOOKED_texOff(vec2( 0,  1)).r;
    float br = HOOKED_texOff(vec2( 1,  1)).r;
#endif
    float L2 = HOOKED_texOff(vec2(-2,  0)).r;
    float R2 = HOOKED_texOff(vec2( 2,  0)).r;
    float U2 = HOOKED_texOff(vec2( 0, -2)).r;
    float D2 = HOOKED_texOff(vec2( 0,  2)).r;

    float src_height = 1.0 / HOOKED_pt.y;
    float quality    = smoothstep(360.0, 1080.0, src_height);

    // ---- Stage 1: 2D corner-safe DCT seam suppressor ----
    float db_strength = DEBLOCK_STR * mix(1.12, 0.85, quality);

    float dL21 = abs(L2 - l);
    float dL1c = abs(l  - c);
    float dcR1 = abs(c  - r);
    float dR12 = abs(r  - R2);
    float dU21 = abs(U2 - u);
    float dU1c = abs(u  - c);
    float dcD1 = abs(c  - d);
    float dD12 = abs(d  - D2);

    float seam_cR = SGATE(dcR1) * FGATE(dL21) * FGATE(dL1c) * FGATE(dR12);
    float seam_Lc = SGATE(dL1c) * FGATE(dL21) * FGATE(dcR1) * FGATE(dR12);
    float seam_cD = SGATE(dcD1) * FGATE(dU21) * FGATE(dU1c) * FGATE(dD12);
    float seam_Uc = SGATE(dU1c) * FGATE(dU21) * FGATE(dcD1) * FGATE(dD12);

    float v_corr = 0.5 * ((r - c) * seam_cR + (l - c) * seam_Lc);
    float h_corr = 0.5 * ((d - c) * seam_cD + (u - c) * seam_Uc);

    float overlap    = max(v_corr * h_corr, 0.0) / max(v_corr * v_corr + h_corr * h_corr, 1e-10);
    float correction = clamp((v_corr + h_corr) / (1.0 + overlap), -SEAM_MAX, SEAM_MAX);

    float luma_guard = smoothstep(mix(0.052, 0.004, FULL_RANGE), mix(0.072, 0.024, FULL_RANGE), c)
                     * (1.0 - smoothstep(mix(0.915, 0.970, FULL_RANGE), mix(0.955, 0.996, FULL_RANGE), c));
    float c_db = clamp(c + correction * db_strength * luma_guard, 0.0, 1.0);

    // ---- Stage 2: 4-axis gradient-perpendicular 1D edge deringer ----
    float edge_thresh = EDGE_THRESH * mix(0.85, 1.0, quality);
    float dh_strength = DEHALO_STR  * mix(0.90, 1.0, quality);
    float dark_boost  = 1.0 + 0.15 * (1.0 - smoothstep(0.10, 0.30, c_db));

    float best_score  = 0.0;
    float best_target = c_db;
    float best_damp   = 0.0;

    #define TEST_AXIS(A, B, TA, TB) do { \
        float n_mn     = min((A), (B)); \
        float n_mx     = max((A), (B)); \
        float step_mag = abs((A) - (B)); \
        float over_hi  = max(c_db - n_mx, 0.0); \
        float over_lo  = max(n_mn - c_db, 0.0); \
        float over     = max(over_hi, over_lo); \
        float edge_ok  = smoothstep(edge_thresh, edge_thresh * 2.2, step_mag); \
        float ratio_ok = 1.0 - smoothstep(0.55, 1.15, over / max(step_mag, 1e-5)); \
        float t_min    = min(abs(c_db - (TA)), abs(c_db - (TB))); \
        float t_avg    = 0.5 * (abs(c_db - (TA)) + abs(c_db - (TB))); \
        float is_1d    = 1.0 - smoothstep(0.30, 0.65, mix(t_min, t_avg, 0.35) / max(over, 1e-5)); \
        float over_act = max(smoothstep(0.003, 0.018, over_hi), smoothstep(0.004, 0.022, over_lo) * 0.95); \
        float halo_w   = over_act * edge_ok * ratio_ok * is_1d; \
        float score    = halo_w * step_mag; \
        if (score > best_score) { \
            best_score  = score; \
            best_target = clamp(c_db, n_mn, n_mx); \
            best_damp   = min(dh_strength * halo_w * dark_boost, 1.0); \
        } \
    } while (false)

    TEST_AXIS(l,  r,  u,  d);
    TEST_AXIS(u,  d,  l,  r);
    TEST_AXIS(tl, br, tr, bl);
    TEST_AXIS(tr, bl, tl, br);

    float out_val = mix(c_db, best_target, best_damp);
    return vec4(clamp(out_val, 0.0, 1.0), 0.0, 0.0, 1.0);
}
