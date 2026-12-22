// ============================================================================
//  PANEL GAMUT -- compensate for a laptop panel that covers only part of sRGB.
//
//  The matrix converts linear sRGB to the panel's own primaries and keeps white
//  white. THESE NUMBERS ARE FOR ONE PANEL (about 53% of sRGB). On any other screen
//  they make colours wrong: work out your own from the primaries in your EDID.
//  Skin gets only PANEL_SKIN of the push, and results are compressed into range
//  instead of clipped.
// ============================================================================

//!PARAM PANEL_STR
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
1.0

//!PARAM PANEL_SKIN
//!TYPE float
//!MINIMUM 0.0
//!MAXIMUM 1.0
0.20

//!HOOK OUTPUT
//!WHEN PANEL_STR 0 >
//!BIND HOOKED
//!DESC panel gamut compensation

#define PANEL_GAMMA 2.2
#define PANEL_SLACK 0.03

vec4 hook() {
    vec4 src = HOOKED_tex(HOOKED_pos);
    if (PANEL_STR <= 0.0)
        return src;
    vec3 g = clamp(src.rgb, 0.0, 1.0);
    vec3 L = pow(g, vec3(PANEL_GAMMA));
    vec3 P = vec3(dot(L, vec3( 1.331835, -0.410612,  0.078776)),
                  dot(L, vec3(-0.092655,  1.219223, -0.126568)),
                  dot(L, vec3(-0.003263, -0.015490,  1.018752)));
    float mx = max(g.r, max(g.g, g.b));
    float mn = min(g.r, min(g.g, g.b));
    float sat = (mx - mn) / max(mx, 1e-4);
    float h = (g.g - g.b) / max(g.r - mn, 1e-4);
    float skin = step(max(g.g, g.b), g.r)
               * smoothstep(-0.25, 0.05, h) * (1.0 - smoothstep(0.45, 0.70, h))
               * smoothstep(0.06, 0.14, sat) * (1.0 - smoothstep(0.58, 0.80, sat))
               * smoothstep(0.06, 0.16, mx);
    vec3 d = (P - L) * (PANEL_STR * mix(1.0, PANEL_SKIN, skin));
    float floorRoom = PANEL_SLACK * max(L.r, max(L.g, L.b));
    vec3 lim = mix(vec3(1e4), (L + floorRoom) / max(-d, vec3(1e-7)), step(d, vec3(-1e-7)));
    float f = clamp(min(lim.r, min(lim.g, lim.b)), 1e-4, 1e4);
    float inv_f  = 1.0 / f;
    float inv_f2 = inv_f * inv_f;
    float t = sqrt(inversesqrt(1.0 + inv_f2 * inv_f2));
    vec3 a = t * d;
    vec3 room = max(1.0 - L, vec3(1e-5));
    a = mix(a, room * tanh(clamp(a / room, vec3(-20.0), vec3(20.0))), step(vec3(0.0), a));
    return vec4(pow(clamp(L + a, 0.0, 1.0), vec3(1.0 / PANEL_GAMMA)), src.a);
}
