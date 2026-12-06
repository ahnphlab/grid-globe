#include <metal_stdlib>
using namespace metal;

struct Uniforms {
    float4x4 mvp;
    float4x4 model;
    float4x4 invModel;
    float4x4 viewProj;
    float4 cameraPos;      // xyz = world camera pos, w = pixelRatio
    float4 sunDir;         // xyz = normalized world sun dir, w = cloudTime
    float4 params;         // x = frameFrac f, y = crustWeight cw, z = cloudCoverage, w = isDark
    float4 params2;        // x = atmoStrength, y = aspect, z = tanHalfFov, w = animTime
    float4 viewport;       // x = widthPx, y = heightPx, z = dotSizePx, w = flagHeightPx
    float4 cosmic;         // x = moodId (0..8), y = moodIntensity (0..1), z = cosmicTimeGa, w = centerOffsetNDC
};

struct SphereVertex {
    float3 position [[attribute(0)]];
    float2 uv       [[attribute(1)]];
};

struct LineVertex {
    float3 position [[attribute(0)]];
};

struct DotVertex {
    float3 position [[attribute(0)]];
    float  scale    [[attribute(1)]];
};

struct FlagInstance {
    float3 position;
    float  scale;
    float2 uvOrigin;
    float2 uvSize;
};

// ============================================================================
// 3D Simplex Noise & Geophysical Curl-Flow Planetary Cloud Field
// ============================================================================

inline float4 permute4(float4 x) { return fmod(((x * 34.0) + 1.0) * x, 289.0); }
inline float4 taylorInvSqrt4(float4 r) { return 1.79284291400159 - 0.85373472095314 * r; }

float snoise3(float3 v) {
    const float2 C = float2(1.0 / 6.0, 1.0 / 3.0);
    const float4 D = float4(0.0, 0.5, 1.0, 2.0);

    float3 i  = floor(v + dot(v, C.yyy));
    float3 x0 = v - i + dot(i, C.xxx);

    float3 g = step(x0.yzx, x0.xyz);
    float3 l = 1.0 - g;
    float3 i1 = min(g.xyz, l.zxy);
    float3 i2 = max(g.xyz, l.zxy);

    float3 x1 = x0 - i1 + C.xxx;
    float3 x2 = x0 - i2 + C.yyy;
    float3 x3 = x0 - D.yyy;

    i = fmod(i, 289.0);
    float4 p = permute4(permute4(permute4(
        i.z + float4(0.0, i1.z, i2.z, 1.0))
        + i.y + float4(0.0, i1.y, i2.y, 1.0))
        + i.x + float4(0.0, i1.x, i2.x, 1.0));

    float n_ = 1.0 / 7.0;
    float3 ns = n_ * D.wyz - D.xzx;

    float4 j = p - 49.0 * floor(p * ns.z * ns.z);
    float4 x_ = floor(j * ns.z);
    float4 y_ = floor(j - 7.0 * x_);

    float4 x = x_ * ns.x + ns.yyyy;
    float4 y = y_ * ns.x + ns.yyyy;
    float4 h = 1.0 - abs(x) - abs(y);

    float4 b0 = float4(x.xy, y.xy);
    float4 b1 = float4(x.zw, y.zw);

    float4 s0 = floor(b0) * 2.0 + 1.0;
    float4 s1 = floor(b1) * 2.0 + 1.0;
    float4 sh = -step(h, float4(0.0));

    float4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
    float4 a1 = b1.xzyw + s1.xzyw * sh.zzww;

    float3 p0 = float3(a0.xy, h.x);
    float3 p1 = float3(a0.zw, h.y);
    float3 p2 = float3(a1.xy, h.z);
    float3 p3 = float3(a1.zw, h.w);

    float4 norm = taylorInvSqrt4(float4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
    p0 *= norm.x; p1 *= norm.y; p2 *= norm.z; p3 *= norm.w;

    float4 m = max(0.6 - float4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
    m = m * m;
    return 42.0 * dot(m * m, float4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}

float fbm4(float3 p) {
    float v = 0.0;
    float a = 0.5;
    const float3x3 rot = float3x3(
        float3( 0.80,  0.60,  0.00),
        float3(-0.60,  0.80,  0.00),
        float3( 0.00,  0.00,  1.00)
    );
    for (int i = 0; i < 4; ++i) {
        v += a * snoise3(p);
        p = rot * (p * 2.07 + float3(13.7, -9.2, 5.4));
        a *= 0.5;
    }
    return v;
}

float fbm2(float3 p) {
    return 0.65 * snoise3(p) + 0.35 * snoise3(p * 2.13 + float3(7.1, -3.4, 5.2));
}

inline float3 rotateY(float3 p, float ang) {
    float c = cos(ang), s = sin(ang);
    return float3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
}

float3 sphericalCoriolisCurl(float3 p, float t) {
    float e = 0.055;
    float3 q = p * 1.45 + float3(0.0, t * 0.0025, -t * 0.002);
    float gx = snoise3(q + float3(e, 0.0, 0.0)) - snoise3(q - float3(e, 0.0, 0.0));
    float gy = snoise3(q + float3(0.0, e, 0.0)) - snoise3(q - float3(0.0, e, 0.0));
    float gz = snoise3(q + float3(0.0, 0.0, e)) - snoise3(q - float3(0.0, 0.0, e));
    float3 grad = float3(gx, gy, gz) / (2.0 * e);
    float coriolis = clamp(p.y * 2.4, -1.0, 1.0);
    return cross(p, grad) * (0.40 + 0.60 * coriolis);
}

float cloudDensityAtPhase(float3 p, float phaseOffset, float slowTime, bool detailed) {
    float lat = asin(clamp(p.y, -1.0, 1.0));
    float zonalSpeed = -0.26 * cos(lat * 3.0) + 0.08;
    float3 adv = rotateY(p, phaseOffset * zonalSpeed + slowTime * 0.014);
    float3 curl = sphericalCoriolisCurl(adv, slowTime);
    float3 warped = normalize(adv + curl * 0.30);

    float absLat = abs(lat);
    float itcz = exp(-pow(absLat / 0.22, 2.0)) * 0.11;
    float subtropicClear = exp(-pow((absLat - 0.44) / 0.19, 2.0)) * 0.12;
    float stormTrack = exp(-pow((absLat - 0.82) / 0.30, 2.0)) * 0.13;
    float latBias = itcz + stormTrack - subtropicClear;

    if (!detailed) {
        float m = fbm2(warped * 2.25 + float3(0.0, 0.0, slowTime * 0.004));
        return m * 0.5 + 0.5 + latBias;
    }
    float macro = fbm4(warped * 2.25 + float3(0.0, 0.0, slowTime * 0.004));
    float3 wispPos = normalize(warped + curl * 0.14) * 5.2;
    float wisps = fbm2(wispPos + float3(slowTime * 0.009, 0.0, 0.0));
    return (macro * 0.78 + wisps * 0.22) * 0.5 + 0.5 + latBias;
}

float samplePlanetaryClouds(float3 p, float cloudTime, float coverage, bool detailed) {
    if (coverage <= 0.001) return 0.0;
    float period = 56.0;
    float ph0 = fract(cloudTime / period);
    float ph1 = fract(cloudTime / period + 0.5);
    float blend = abs(2.0 * ph0 - 1.0);

    float d0 = cloudDensityAtPhase(p, ph0 - 0.5, cloudTime, detailed);
    float d1 = cloudDensityAtPhase(p, ph1 - 0.5, cloudTime, detailed);
    float raw = mix(d0, d1, blend);

    float thresh = mix(0.67, 0.44, clamp(coverage, 0.0, 1.0));
    float d = smoothstep(thresh, thresh + 0.19, raw);
    return pow(d, 0.85);
}

// ============================================================================
// 1. Sky, Observatory Starfield & Deep Cosmic Nebula / Red Giant Backdrop
// ============================================================================

struct SkyOut {
    float4 position [[position]];
    float2 uv;
};

vertex SkyOut skyVert(uint vid [[vertex_id]]) {
    float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
    SkyOut out;
    out.position = float4(pos[vid], 0.9999, 1.0);
    out.uv = pos[vid] * 0.5 + 0.5;
    return out;
}

float hash21(float2 p) {
    p = fract(p * float2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float starLayer(float2 uv, float scale, float time, float threshold) {
    float2 gv = fract(uv * scale) - 0.5;
    float2 id = floor(uv * scale);
    float h = hash21(id);
    if (h < threshold) return 0.0;
    float2 offs = float2(hash21(id + 17.3), hash21(id + 53.1)) - 0.5;
    float d = length(gv - offs * 0.65);
    float size = mix(0.035, 0.085, fract(h * 91.7));
    float core = smoothstep(size, 0.0, d);
    float twinkle = 0.78 + 0.22 * sin(time * (1.2 + fract(h * 19.3) * 2.1) + h * 62.8);
    return core * core * twinkle;
}

fragment float4 skyFrag(SkyOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 p = in.uv * 2.0 - 1.0;
    // Align sky glow center with the optically centered globe!
    p.x -= u.cosmic.w;
    p.x *= u.params2.y;

    int mood = int(round(u.cosmic.x));
    float isDark = u.params.w;
    // Pre-Earth cosmic era & Red Giant merger automatically evoke deep cosmic sky
    float skyDark = (mood == 1 || mood == 8) ? mix(isDark, 1.0, 0.88) : isDark;
    float r = length(p);

    // Light mode museum porcelain gallery backdrop
    float3 lightCenter = float3(0.992, 0.995, 0.998);
    float3 lightEdge   = float3(0.925, 0.942, 0.962);
    float3 lightSky = mix(lightCenter, lightEdge, smoothstep(0.15, 1.65, r));
    lightSky = mix(lightSky, float3(0.94, 0.985, 0.992), exp(-r * r * 2.2) * 0.35);

    // Dark mode observatory night sky + stars
    float3 darkCenter = float3(0.043, 0.064, 0.112);
    float3 darkEdge   = float3(0.018, 0.025, 0.048);
    float3 darkSky = mix(darkCenter, darkEdge, smoothstep(0.10, 1.55, r));
    float sunWash = exp(-length(p - float2(-0.85, 0.55)) * 1.45);
    darkSky += float3(0.035, 0.045, 0.085) * sunWash;

    float2 starUV = in.uv * float2(u.params2.y, 1.0);
    float s1 = starLayer(starUV, 36.0, u.params2.w, 0.955);
    float s2 = starLayer(starUV + 0.37, 78.0, u.params2.w * 0.7, 0.972) * 0.62;
    float3 starTint = mix(float3(0.80, 0.90, 1.0), float3(1.0, 0.95, 0.84), hash21(floor(starUV * 36.0) + 9.1));
    float starMask = (mood == 1) ? 1.0 : smoothstep(0.30, 0.78, r);
    darkSky += starTint * (s1 + s2) * 0.95 * starMask;

    // Special Cosmic Nebula & Supernova for Pre-Earth (-13.8 .. -4.56 Ga)
    if (mood == 1) {
        float t = u.params2.w * 0.06;
        float neb1 = fbm4(float3(p * 1.65, t));
        float neb2 = fbm2(float3(p * 3.4 - float2(t, -t), t * 0.7));
        float coreGlow = exp(-r * r * 3.8);
        float disk = exp(-pow(p.y * 3.2 + p.x * 0.9, 2.0)) * exp(-r * 1.3);
        float3 cGold = float3(1.00, 0.78, 0.36);
        float3 cTeal = float3(0.32, 0.82, 0.88);
        float3 cViolet = float3(0.45, 0.22, 0.68);
        float3 nebCol = mix(cViolet, cTeal, smoothstep(-0.3, 0.4, neb1)) * max(0.0, neb1 * 0.5 + 0.45);
        nebCol += cGold * (coreGlow * 0.85 + disk * 0.35 + max(0.0, neb2) * 0.25 * exp(-r * 1.4));
        darkSky += nebCol * 0.58;
    }
    // Special Red Giant Sun & Milky Way–Andromeda Merger (+2.2 .. +5.0 Ga)
    else if (mood == 8) {
        float t = u.params2.w * 0.04;
        float rgDist = length(p - float2(-0.72, 0.38));
        float rgGlow = exp(-rgDist * 1.65);
        float rgCore = exp(-rgDist * 5.2);
        // Andromeda–Milky Way tidal luminous spiral ribbon
        float band = exp(-pow((p.y - 0.15) * 3.4 - p.x * 1.15, 2.0)) * exp(-r * 0.75);
        float dust = fbm2(float3(p * 3.2, t)) * 0.5 + 0.5;
        darkSky += float3(0.88, 0.24, 0.12) * rgGlow * 0.58 + float3(1.0, 0.74, 0.42) * rgCore * 0.75;
        darkSky += float3(0.68, 0.76, 0.98) * band * dust * 0.42;
    }

    float3 col = mix(lightSky, darkSky, skyDark);
    return float4(col, 1.0);
}

// ============================================================================
// 2. Globe Surface Shader (Verified Stepped Grid + Conceptual Deep-Time Moods)
// ============================================================================

struct GlobeOut {
    float4 position [[position]];
    float3 worldPos;
    float3 localPos;
    float3 worldNormal;
    float2 uv;
};

vertex GlobeOut globeVert(SphereVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    GlobeOut out;
    float4 wp = u.model * float4(v.position, 1.0);
    out.position = u.viewProj * wp;
    out.worldPos = wp.xyz;
    out.localPos = v.position;
    out.worldNormal = normalize((u.model * float4(v.position, 0.0)).xyz);
    out.uv = v.uv;
    return out;
}

inline float3 mapColor(float k, float cw) {
    const float3 cSea   = float3(0.5059, 0.8471, 0.8157); // #81d8d0 Tiffany blue
    const float3 cCrust = float3(0.9843, 0.9255, 0.6980); // #fbecb2 Continental crust
    const float3 cLand  = float3(0.9647, 0.8275, 0.1765); // #f6d32d Warm ochre yellow
    return (k > 0.75) ? cLand : ((k > 0.25) ? mix(cSea, cCrust, cw) : cSea);
}

fragment float4 globeFrag(GlobeOut in [[stage_in]],
                          constant Uniforms& u [[buffer(0)]],
                          texture2d<float> texA [[texture(0)]],
                          texture2d<float> texB [[texture(1)]]) {
    int mood = int(round(u.cosmic.x));
    if (mood == 1) discard_fragment(); // Pre-Earth cosmic era -> nebula sky takes center stage!

    float3 N = normalize(in.worldNormal);
    float3 L = normalize(u.sunDir.xyz);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndotl = dot(N, L);
    float ndotv = max(dot(N, V), 0.0);
    float3 localP = normalize(in.localPos);

    float3 albedo;
    float isSea = 0.0;
    float3 emissive = float3(0.0);

    if (mood == 0) {
        // Verified PALEOMAP / Present-day stepped grid (100% untouched!)
        constexpr sampler nearestSamp(address::repeat, filter::nearest);
        float ka = texA.sample(nearestSamp, in.uv).r;
        float kb = texB.sample(nearestSamp, in.uv).r;
        float f = u.params.x;
        float cw = u.params.y;
        albedo = mix(mapColor(ka, cw), mapColor(kb, cw), f);
        isSea = mix(ka <= 0.25 ? 1.0 : 0.0, kb <= 0.25 ? 1.0 : 0.0, f);
    } else if (mood == 2) {
        // Hadean Proto-Earth: dark basaltic crust + glowing molten magma fissures
        float n = fbm4(localP * 3.8 + float3(0.0, u.params2.w * 0.012, 0.0));
        float ridge = 1.0 - abs(snoise3(localP * 6.2 + float3(n * 0.8)));
        float lava = smoothstep(0.76, 0.96, ridge);
        albedo = mix(float3(0.16, 0.12, 0.13), float3(0.32, 0.20, 0.16), smoothstep(-0.3, 0.5, n));
        emissive = mix(float3(0.95, 0.28, 0.04), float3(1.0, 0.82, 0.28), lava) * lava * 1.45;
    } else if (mood == 3) {
        // Archean Ocean World: mineral jade-emerald iron-rich ocean + proto-craton islands
        float cont = fbm4(localP * 2.6 + float3(3.1, 1.2, -2.4));
        float land = smoothstep(0.32, 0.36, cont);
        albedo = mix(float3(0.24, 0.52, 0.46), float3(0.62, 0.56, 0.38), land);
        isSea = 1.0 - land;
    } else if (mood == 4) {
        // Great Oxidation Event & BIF: iron-oxide banded seas transitioning toward blue ocean + growing continents
        float cont = fbm4(localP * 2.4 + float3(-1.4, 2.8, 0.7));
        float land = smoothstep(0.18, 0.22, cont);
        float bif = smoothstep(-0.2, 0.4, snoise3(localP * 7.0));
        float3 seaCol = mix(float3(0.30, 0.62, 0.66), float3(0.68, 0.34, 0.24), bif * 0.45);
        albedo = mix(seaCol, float3(0.84, 0.72, 0.42), land);
        isSea = 1.0 - land;
    } else if (mood == 5) {
        // Snowball Earth (1st & 2nd global glaciations): crystalline glacier white + fractured ice-blue rifts
        float ice = fbm4(localP * 3.5);
        float cracks = 1.0 - abs(snoise3(localP * 8.5));
        float rift = smoothstep(0.86, 0.97, cracks);
        albedo = mix(float3(0.84, 0.93, 0.98), float3(0.98, 0.99, 1.0), smoothstep(-0.3, 0.4, ice));
        albedo = mix(albedo, float3(0.56, 0.80, 0.94), rift * 0.65);
        isSea = 0.65; // icy crystalline specular sheen
    } else if (mood == 6) {
        // Proterozoic / Rodinia / Ediacaran / Pre-320 Ma Paleozoic Earth
        float cont = fbm4(localP * 2.1 + float3(0.5, -1.1, 2.2));
        float land = smoothstep(0.12, 0.16, cont);
        albedo = mix(float3(0.42, 0.78, 0.80), float3(0.90, 0.78, 0.34), land);
        isSea = 1.0 - land;
    } else if (mood == 7) {
        // Deep Future (+0.25 .. +2.0 Ga): Final supercontinent & arid warming ocean
        float cont = fbm4(localP * 1.9 + float3(2.2, 0.4, -1.8));
        float land = smoothstep(-0.04, 0.02, cont);
        albedo = mix(float3(0.36, 0.66, 0.68), float3(0.88, 0.68, 0.32), land);
        isSea = 1.0 - land;
    } else {
        // Red Giant Sun phase (+2.2 .. +5.0 Ga): scorched crimson-bronze future planet
        float cont = fbm4(localP * 3.2);
        albedo = mix(float3(0.34, 0.16, 0.12), float3(0.76, 0.42, 0.20), smoothstep(-0.35, 0.45, cont));
        float heat = smoothstep(0.15, 0.95, ndotl);
        emissive = float3(0.52, 0.14, 0.04) * heat * 0.45;
    }

    // Museum-exhibit soft wrap shading
    float wrap = smoothstep(-0.42, 1.0, ndotl);
    float3 lit = mix(float3(0.70, 0.74, 0.82), float3(1.04, 1.03, 1.00), wrap);
    if (mood == 8) {
        lit = mix(float3(0.38, 0.24, 0.28), float3(1.25, 0.76, 0.56), wrap);
    }
    float term = exp(-pow((ndotl + 0.04) / 0.24, 2.0));
    lit += float3(0.055, 0.025, 0.005) * term * u.params2.x;

    float3 col = albedo * lit + emissive;

    // Glazed enamel subtle sheen on sea / ice
    float3 H = normalize(L + V);
    float spec = pow(max(dot(N, H), 0.0), 40.0) * smoothstep(-0.05, 0.35, ndotl);
    col += float3(1.0, 0.99, 0.96) * spec * 0.11 * isSea;

    // Projected soft cloud shadow on globe surface
    float cloudCov = u.params.z;
    if (cloudCov > 0.001 && ndotl > -0.15 && mood != 2 && mood != 8) {
        float3 localSun = normalize((u.invModel * float4(L, 0.0)).xyz);
        float3 sunTang = localSun - localP * dot(localSun, localP);
        float3 shadowP = normalize(localP + sunTang * 0.020);
        float sh = samplePlanetaryClouds(shadowP, u.sunDir.w, cloudCov, false);
        float sunFade = smoothstep(-0.15, 0.25, ndotl);
        col = mix(col, col * float3(0.84, 0.89, 0.95), sh * 0.20 * sunFade);
    }

    // Subtle atmospheric limb perspective
    float fresnel = pow(1.0 - ndotv, 3.4);
    float3 limbDay = (mood == 2 || mood == 8) ? float3(1.0, 0.48, 0.22)
                   : (mood == 3 ? float3(0.86, 0.74, 0.46) : float3(0.46, 0.76, 0.98));
    float3 limbDusk = float3(0.95, 0.56, 0.34);
    float3 limbCol = mix(limbDusk, limbDay, smoothstep(-0.20, 0.35, ndotl));
    float limbVis = smoothstep(-0.35, 0.20, ndotl) * 0.42 + 0.08;
    col = mix(col, limbCol, fresnel * limbVis * u.params2.x);

    return float4(col, 1.0);
}

// ============================================================================
// 3. Floating Volumetric-Lit Planetary Clouds Shader (r = 1.016)
// ============================================================================

struct CloudOut {
    float4 position [[position]];
    float3 worldPos;
    float3 localPos;
    float3 worldNormal;
};

vertex CloudOut cloudVert(SphereVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    CloudOut out;
    float3 p = v.position * 1.016;
    float4 wp = u.model * float4(p, 1.0);
    out.position = u.viewProj * wp;
    out.worldPos = wp.xyz;
    out.localPos = normalize(v.position);
    out.worldNormal = normalize((u.model * float4(v.position, 0.0)).xyz);
    return out;
}

inline float hgPhase(float cosTheta, float g) {
    float g2 = g * g;
    return (1.0 - g2) / (4.0 * 3.14159265 * pow(max(1.0 + g2 - 2.0 * g * cosTheta, 0.001), 1.5));
}

fragment float4 cloudFrag(CloudOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    int mood = int(round(u.cosmic.x));
    if (mood == 1 || mood == 8) discard_fragment();

    float cov = u.params.z;
    if (mood == 2) cov *= 0.55; // hazy primordial steam clouds
    if (mood == 5) cov *= 0.45; // thin cold polar clouds over Snowball Earth
    if (cov <= 0.001) discard_fragment();

    float3 localP = normalize(in.localPos);
    float density = samplePlanetaryClouds(localP, u.sunDir.w, cov, true);
    if (density <= 0.004) discard_fragment();

    float3 N = normalize(in.worldNormal);
    float3 L = normalize(u.sunDir.xyz);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndotl = dot(N, L);
    float ndotv = max(dot(N, V), 0.0);

    float3 localSun = normalize((u.invModel * float4(L, 0.0)).xyz);
    float dSun = samplePlanetaryClouds(normalize(localP + localSun * 0.026), u.sunDir.w, cov, false);
    float sunLit = exp(-dSun * 1.15);
    float ridge = clamp((density - dSun) * 1.6 + 0.5, 0.0, 1.0);

    float cosTheta = dot(-V, L);
    float silver = hgPhase(cosTheta, 0.68) * 0.28;

    float dayMask = smoothstep(-0.22, 0.30, ndotl);
    float duskMask = exp(-pow((ndotl + 0.02) / 0.24, 2.0));
    float3 cTop    = (mood == 2) ? float3(1.0, 0.86, 0.72) : float3(1.00, 0.999, 0.994);
    float3 cShadow = (mood == 2) ? float3(0.58, 0.44, 0.42) : float3(0.84, 0.90, 0.97);
    float3 cDusk   = float3(1.00, 0.84, 0.68);
    float3 cNight  = float3(0.62, 0.72, 0.86);

    float3 dayCol = mix(cShadow, cTop, clamp(sunLit * 0.65 + ridge * 0.45, 0.0, 1.0));
    float3 cloudCol = mix(cNight, dayCol, dayMask);
    cloudCol = mix(cloudCol, cDusk, duskMask * 0.38 * u.params2.x);
    cloudCol = min(float3(1.0), cloudCol + float3(1.0, 0.97, 0.92) * silver * smoothstep(-0.1, 0.5, ndotl));

    float limbFade = smoothstep(0.02, 0.22, ndotv);
    float alpha = clamp(density * mix(0.76, 0.88, cov) * limbFade, 0.0, 0.88);
    return float4(cloudCol, alpha);
}

// ============================================================================
// 4. Physical Rayleigh + Mie Atmospheric Scattering Shell (r = 1.072)
// ============================================================================

struct AtmoOut {
    float4 position [[position]];
    float3 worldPos;
};

vertex AtmoOut atmoVert(SphereVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    AtmoOut out;
    float3 p = v.position * 1.072;
    float4 wp = u.model * float4(p, 1.0);
    out.position = u.viewProj * wp;
    out.worldPos = wp.xyz;
    return out;
}

inline float2 raySphere(float3 ro, float3 rd, float rad) {
    float b = dot(ro, rd);
    float c = dot(ro, ro) - rad * rad;
    float d = b * b - c;
    if (d < 0.0) return float2(1e9, -1e9);
    float s = sqrt(d);
    return float2(-b - s, -b + s);
}

fragment float4 atmoFrag(AtmoOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    int mood = int(round(u.cosmic.x));
    float strength = u.params2.x;
    if (strength <= 0.001 || mood == 1) discard_fragment();

    const float R0 = 1.000;
    const float R1 = 1.072;
    const float HR = 0.0165;
    const float HM = 0.0062;
    float3 betaR = float3(0.98, 2.28, 5.60);
    if (mood == 2 || mood == 8) {
        betaR = float3(4.80, 1.65, 0.65); // Hadean / Red Giant warm crimson-amber atmosphere
    } else if (mood == 3) {
        betaR = float3(2.80, 2.35, 1.45); // Archean golden-methane atmosphere
    } else if (mood == 7) {
        betaR = float3(2.10, 2.50, 3.80); // Future hazy warm sky
    }
    const float3 betaM = float3(0.68);

    float3 ro = u.cameraPos.xyz;
    float3 rd = normalize(in.worldPos - ro);
    float3 L  = normalize(u.sunDir.xyz);

    float2 hitAtmo = raySphere(ro, rd, R1);
    if (hitAtmo.x > hitAtmo.y || hitAtmo.y < 0.0) discard_fragment();

    float2 hitPlanet = raySphere(ro, rd, R0);
    bool hitsGround = (hitPlanet.x > 0.0 && hitPlanet.x < hitAtmo.y);

    float tStart = max(0.0, hitAtmo.x);
    float tEnd   = hitsGround ? hitPlanet.x : hitAtmo.y;
    if (tEnd <= tStart) discard_fragment();

    const int STEPS = 12;
    const int SUN_STEPS = 5;
    float ds = (tEnd - tStart) / float(STEPS);

    float3 sumR = float3(0.0);
    float3 sumM = float3(0.0);
    float optR = 0.0, optM = 0.0;

    for (int i = 0; i < STEPS; ++i) {
        float t = tStart + (float(i) + 0.5) * ds;
        float3 pos = ro + rd * t;
        float h = max(0.0, length(pos) - R0);

        float dR = exp(-h / HR) * ds;
        float dM = exp(-h / HM) * ds;
        optR += dR;
        optM += dM;

        float2 shHit = raySphere(pos, L, R0 * 0.992);
        float umbra = (shHit.x > 0.0 && shHit.x < shHit.y) ? 0.08 : 1.0;

        float2 sunHit = raySphere(pos, L, R1);
        float sds = max(0.0, sunHit.y) / float(SUN_STEPS);
        float sOptR = 0.0, sOptM = 0.0;
        for (int j = 0; j < SUN_STEPS; ++j) {
            float3 sp = pos + L * ((float(j) + 0.5) * sds);
            float sh = max(0.0, length(sp) - R0);
            sOptR += exp(-sh / HR) * sds;
            sOptM += exp(-sh / HM) * sds;
        }
        float3 tau = betaR * (optR + sOptR) + betaM * 1.15 * (optM + sOptM);
        float3 atten = exp(-tau) * umbra;
        sumR += atten * dR;
        sumM += atten * dM;
    }

    float mu = dot(rd, L);
    float phaseR = 3.0 / (16.0 * 3.14159265) * (1.0 + mu * mu);
    float phaseM = hgPhase(mu, 0.76);

    float3 scatter = (sumR * betaR * phaseR + sumM * betaM * phaseM) * 18.0;
    float3 col = 1.0 - exp(-scatter);

    float lum = max(col.r, max(col.g, col.b));
    float alphaBase;
    if (hitsGround) {
        float3 surfPos = ro + rd * hitPlanet.x;
        float ndotv = max(dot(normalize(surfPos), -rd), 0.0);
        alphaBase = pow(1.0 - ndotv, 2.8) * clamp(lum * 1.35, 0.0, 0.42);
    } else {
        float tClosest = max(0.0, -dot(ro, rd));
        float rClosest = length(ro + rd * tClosest);
        float radialFade = pow(clamp((R1 - rClosest) / (R1 - R0), 0.0, 1.0), 1.85);
        alphaBase = clamp(lum * 1.35, 0.0, 1.0) * radialFade * mix(0.58, 1.0, u.params.w);
    }

    float3 lightHaloCol = mix(col, (mood == 2 || mood == 8) ? float3(0.95, 0.46, 0.22) : float3(0.32, 0.72, 0.98), 0.30);
    float3 finalCol = mix(lightHaloCol, col * 1.18, u.params.w);

    return float4(finalCol, clamp(alphaBase * strength, 0.0, 0.94));
}

// ============================================================================
// 5. Crisp Vector Lines (Coastlines, Graticule, Borders, Drift Tracks)
// ============================================================================

struct LineOut {
    float4 position [[position]];
};

vertex LineOut lineVert(LineVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    LineOut out;
    out.position = u.mvp * float4(v.position, 1.0);
    return out;
}

fragment float4 lineFrag(constant float4& color [[buffer(1)]]) {
    return color;
}

// ============================================================================
// 6. GPU Horizon-Culled SDF Capital Dots (Zero Depth Clipping!)
// ============================================================================

struct DotOut {
    float4 position  [[position]];
    float  pointSize [[point_size]];
    float  vis;
};

vertex DotOut dotVert(DotVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    DotOut out;
    float4 wp = u.model * float4(v.position, 1.0);
    float3 n = normalize((u.model * float4(normalize(v.position), 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float facing = dot(n, toCam);
    out.vis = smoothstep(0.02, 0.10, facing);
    out.position = u.viewProj * wp;
    out.pointSize = (out.vis > 0.01) ? (u.viewport.z * v.scale) : 0.0;
    return out;
}

fragment float4 dotFrag(DotOut in [[stage_in]], float2 pc [[point_coord]]) {
    if (in.vis < 0.01) discard_fragment();
    float r = length(pc - float2(0.5));
    if (r > 0.48) discard_fragment();
    float core = 1.0 - smoothstep(0.25, 0.31, r);
    float edge = 1.0 - smoothstep(0.41, 0.48, r);
    float3 col = mix(float3(1.0), float3(0.761, 0.094, 0.357), core);
    return float4(col, edge * in.vis);
}

// ============================================================================
// 7. 3D Planted Flag Billboards (Enamel Pole + Sprite Sheet Flag)
// ============================================================================

struct FlagOut {
    float4 position [[position]];
    float2 localUV;
    float2 uvOrigin;
    float2 uvSize;
    float  vis;
};

vertex FlagOut flagVert(uint vid [[vertex_id]],
                        uint iid [[instance_id]],
                        constant Uniforms& u [[buffer(1)]],
                        constant FlagInstance* instances [[buffer(2)]]) {
    FlagInstance inst = instances[iid];
    float4 wp = u.model * float4(inst.position, 1.0);
    float3 n = normalize((u.model * float4(normalize(inst.position), 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float vis = smoothstep(0.06, 0.14, dot(n, toCam));

    float4 clip = u.viewProj * wp;
    float2 corners[6] = {
        float2(0.0, 0.0), float2(1.0, 0.0), float2(1.0, 1.0),
        float2(0.0, 0.0), float2(1.0, 1.0), float2(0.0, 1.0)
    };
    float2 c = corners[vid];
    float2 anchor = float2(6.0 / 64.0, 4.0 / 72.0);
    float fhPx = u.viewport.w * inst.scale;
    float fwPx = fhPx * (64.0 / 72.0);

    float2 offsetPx = (c - anchor) * float2(fwPx, fhPx);
    float2 offsetNDC = offsetPx * 2.0 / u.viewport.xy;

    FlagOut out;
    out.position = clip;
    out.position.xy += offsetNDC * clip.w;
    out.localUV = float2(c.x, 1.0 - c.y);
    out.uvOrigin = inst.uvOrigin;
    out.uvSize = inst.uvSize;
    out.vis = vis;
    return out;
}

fragment float4 flagFrag(FlagOut in [[stage_in]], texture2d<float> flagAtlas [[texture(0)]]) {
    if (in.vis < 0.01) discard_fragment();
    float2 p = in.localUV * float2(64.0, 72.0);

    bool inPole = (p.x >= 4.0 && p.x <= 8.0 && p.y >= 6.0 && p.y <= 70.0) || (length(p - float2(6.0, 68.0)) <= 4.0);
    bool inFrame = (p.x >= 8.0 && p.x <= 60.0 && p.y >= 5.0 && p.y <= 45.0);
    bool inFlag = (p.x >= 10.0 && p.x <= 58.0 && p.y >= 7.0 && p.y <= 43.0);

    if (inFlag) {
        constexpr sampler linearSamp(address::clamp_to_edge, filter::linear);
        float2 fuv = float2((p.x - 10.0) / 48.0, (p.y - 7.0) / 36.0);
        float4 tex = flagAtlas.sample(linearSamp, in.uvOrigin + fuv * in.uvSize);
        return float4(tex.rgb, tex.a * in.vis);
    }
    if (inFrame || inPole) {
        return float4(0.106, 0.165, 0.200, in.vis);
    }
    discard_fragment();
}
