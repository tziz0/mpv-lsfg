//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!WIDTH LUMA.w
//!HEIGHT LUMA.h
//!OFFSET ALIGN
//!WHEN CHROMA.w LUMA.w = CHROMA.h LUMA.h = *
//!DESC chroma_resite (align chroma that luma was downscaled to meet)

vec4 hook() {
    return vec4(HOOKED_tex(HOOKED_pos).xy, 0.0, 1.0);
}
