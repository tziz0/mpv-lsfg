//!HOOK LUMA
//!DESC luma_fit_pre H (Catmull-Rom downscale to output size)
//!BIND HOOKED
//!SAVE FITPREH
//!WIDTH OUTPUT.w
//!HEIGHT HOOKED.h
//!COMPONENTS 1
//!WHEN LUMA.w OUTPUT.w > LUMA.h OUTPUT.h > +

// Put this first. Sources larger than the screen are brought down to output size
// before any other shader runs, which is what makes 4K affordable. An axis that
// already fits is passed through unchanged.

float cr(float x) {
    x = abs(x);
    if (x < 1.0) return (1.5 * x - 2.5) * x * x + 1.0;
    if (x < 2.0) return ((-0.5 * x + 2.5) * x - 4.0) * x + 2.0;
    return 0.0;
}

vec4 hook() {
    float r = max(HOOKED_size.x / max(target_size.x, 1.0), 1.0);
    if (r <= 1.001 && abs(HOOKED_size.x - target_size.x) < 0.5)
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
//!DESC luma_fit_pre V (Catmull-Rom downscale to output size)
//!BIND FITPREH
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!OFFSET ALIGN
//!COMPONENTS 1
//!WHEN LUMA.w OUTPUT.w > LUMA.h OUTPUT.h > +

float cr(float x) {
    x = abs(x);
    if (x < 1.0) return (1.5 * x - 2.5) * x * x + 1.0;
    if (x < 2.0) return ((-0.5 * x + 2.5) * x - 4.0) * x + 2.0;
    return 0.0;
}

vec4 hook() {
    float r = max(FITPREH_size.y / max(target_size.y, 1.0), 1.0);
    if (r <= 1.001 && abs(FITPREH_size.y - target_size.y) < 0.5)
        return vec4(FITPREH_tex(FITPREH_pos).x, 0.0, 0.0, 1.0);
    float p = FITPREH_pos.y * FITPREH_size.y - 0.5;
    float b = floor(p);
    int   R = min(int(ceil(2.0 * r)), 12);
    float s = 0.0, ws = 0.0;
    for (int i = 1 - R; i <= R; i++) {
        float w = cr((b + float(i) - p) / r);
        s  += w * FITPREH_tex(vec2(FITPREH_pos.x, (b + float(i) + 0.5) * FITPREH_pt.y)).x;
        ws += w;
    }
    return vec4(clamp(s / max(ws, 1e-6), 0.0, 1.0), 0.0, 0.0, 1.0);
}
