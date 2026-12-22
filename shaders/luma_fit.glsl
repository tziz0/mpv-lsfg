//!HOOK LUMA
//!DESC luma_fit H (Catmull-Rom fit to output size)
//!BIND HOOKED
//!SAVE FITH
//!WIDTH OUTPUT.w
//!HEIGHT HOOKED.h
//!COMPONENTS 1
//!WHEN LUMA.w OUTPUT.w = ! LUMA.h OUTPUT.h = ! +

// Put this after the upscalers. A fixed 2x upscaler overshoots (720p becomes
// 1440p on a 1080p screen); this brings luma to output size straight away, so
// sharpening and chroma shaders after it never run on more pixels than needed.
// Skipped when luma already has the output size.

float cr(float x) {
    x = abs(x);
    if (x < 1.0) return (1.5 * x - 2.5) * x * x + 1.0;
    if (x < 2.0) return ((-0.5 * x + 2.5) * x - 4.0) * x + 2.0;
    return 0.0;
}

vec4 hook() {
    float r = max(HOOKED_size.x / max(target_size.x, 1.0), 1.0);
    if (abs(HOOKED_size.x - target_size.x) < 0.5)
        return vec4(HOOKED_tex(HOOKED_pos).x, 0.0, 0.0, 1.0);
    float p = HOOKED_pos.x * HOOKED_size.x - 0.5;
    float b = floor(p);
    int   R = min(int(ceil(2.0 * r)), 12);
    float s = 0.0, ws = 0.0;
    for (int i = 1 - R; i <= R; i++) {
        float w = cr((b + float(i) - p) / r);
        s  += w * HOOKED_tex(vec2((b + float(i) + 0.5) * HOOKED_pt.x, HOOKED_pos.y)).x;
        ws += w;
    }
    return vec4(clamp(s / max(ws, 1e-6), 0.0, 1.0), 0.0, 0.0, 1.0);
}

//!HOOK LUMA
//!DESC luma_fit V (Catmull-Rom fit to output size)
//!BIND FITH
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!OFFSET ALIGN
//!COMPONENTS 1
//!WHEN LUMA.w OUTPUT.w = ! LUMA.h OUTPUT.h = ! +

float cr(float x) {
    x = abs(x);
    if (x < 1.0) return (1.5 * x - 2.5) * x * x + 1.0;
    if (x < 2.0) return ((-0.5 * x + 2.5) * x - 4.0) * x + 2.0;
    return 0.0;
}

vec4 hook() {
    float r = max(FITH_size.y / max(target_size.y, 1.0), 1.0);
    if (abs(FITH_size.y - target_size.y) < 0.5)
        return vec4(FITH_tex(FITH_pos).x, 0.0, 0.0, 1.0);
    float p = FITH_pos.y * FITH_size.y - 0.5;
    float b = floor(p);
    int   R = min(int(ceil(2.0 * r)), 12);
    float s = 0.0, ws = 0.0;
    for (int i = 1 - R; i <= R; i++) {
        float w = cr((b + float(i) - p) / r);
        s  += w * FITH_tex(vec2(FITH_pos.x, (b + float(i) + 0.5) * FITH_pt.y)).x;
        ws += w;
    }
    return vec4(clamp(s / max(ws, 1e-6), 0.0, 1.0), 0.0, 0.0, 1.0);
}
