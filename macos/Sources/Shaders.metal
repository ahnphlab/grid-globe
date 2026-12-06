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
    float4 cosmicZoom;     // x = cosmicScale (0..8), y = genesisLinked (0|1), z = spaceDarkness (0..1), w = earthFade (0..1)
};

struct CosmicObjectUniforms {
    float4x4 mvp;
    float4x4 model;
    float4 colorA;         // rgb = primary tint, w = alpha
    float4 colorB;         // rgb = secondary tint, w = mode/type selector
    float4 extra;          // x = animTime, y = genesisFactor, z = subParam1, w = subParam2
};

struct CosmicPointVertex {
    float3 position [[attribute(0)]];
    float3 color    [[attribute(1)]];
    float  size     [[attribute(2)]];
    float  kind     [[attribute(3)]];
};

struct CosmicLineVertex {
    float3 position [[attribute(0)]];
    float4 color    [[attribute(1)]];
};

struct CosmicDiskVertex {
    float3 position [[attribute(0)]];
    float2 uv       [[attribute(1)]];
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
    float cosScale = u.cosmicZoom.x;
    float spaceDark = u.cosmicZoom.z;
    // Pre-Earth cosmic era, Red Giant merger, or zooming out past Earth into space evokes deep observatory sky
    float moodDark = (mood == 1 || mood == 8) ? mix(isDark, 1.0, 0.88) : isDark;
    float skyDark = max(moodDark, spaceDark);
    float r = length(p);

    // Light mode museum porcelain gallery backdrop
    float3 lightCenter = float3(0.992, 0.995, 0.998);
    float3 lightEdge   = float3(0.925, 0.942, 0.962);
    float3 lightSky = mix(lightCenter, lightEdge, smoothstep(0.15, 1.65, r));
    lightSky = mix(lightSky, float3(0.94, 0.985, 0.992), exp(-r * r * 2.2) * 0.35);

    // Dark mode observatory night sky + deep extragalactic obsidian transition
    float extragalactic = smoothstep(4.2, 6.2, cosScale);
    float3 darkCenter = mix(float3(0.043, 0.064, 0.112), float3(0.016, 0.020, 0.038), extragalactic);
    float3 darkEdge   = mix(float3(0.018, 0.025, 0.048), float3(0.007, 0.009, 0.018), extragalactic);
    float3 darkSky = mix(darkCenter, darkEdge, smoothstep(0.10, 1.55, r));
    float sunWash = exp(-length(p - float2(-0.85, 0.55)) * 1.45) * (1.0 - smoothstep(0.4, 1.5, cosScale));
    darkSky += float3(0.035, 0.045, 0.085) * sunWash;

    float2 starUV = in.uv * float2(u.params2.y, 1.0);
    float s1 = starLayer(starUV, 36.0, u.params2.w, 0.955);
    float s2 = starLayer(starUV + 0.37, 78.0, u.params2.w * 0.7, 0.972) * 0.62;
    float s3 = starLayer(starUV + 0.71, 140.0, u.params2.w * 0.4, 0.978) * 0.38 * spaceDark;
    float3 starTint = mix(float3(0.80, 0.90, 1.0), float3(1.0, 0.95, 0.84), hash21(floor(starUV * 36.0) + 9.1));
    float starMask = (mood == 1 || spaceDark > 0.2) ? 1.0 : smoothstep(0.30, 0.78, r);
    // Background field stars gently dim once outside the Milky Way so extragalactic galaxies & CMB shine cleanly
    float starDim = mix(1.0, 0.32, extragalactic);
    darkSky += starTint * (s1 + s2 + s3) * 0.95 * starMask * starDim;

    // Subtle Milky Way faint backdrop haze while inside Tier 1..3
    if (cosScale > 0.4 && cosScale < 4.4) {
        float mwVis = smoothstep(0.4, 1.2, cosScale) * (1.0 - smoothstep(3.4, 4.4, cosScale));
        float band = exp(-pow(p.y * 2.6 - p.x * 0.85, 2.0));
        float dust = fbm2(float3(p * 2.8, 0.5)) * 0.5 + 0.5;
        darkSky += float3(0.055, 0.070, 0.115) * band * dust * mwVis;
    }

    // Special Cosmic Nebula & Supernova for Pre-Earth timeline view (only when NOT in 3D cosmic zoom)
    if (mood == 1 && cosScale < 0.25) {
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
    float strength = u.params2.x * u.cosmicZoom.w;
    if (strength <= 0.001 || mood == 1) discard_fragment();

    float sc = max(0.05, length(u.model[0].xyz));
    const float R0 = 1.000 * sc;
    const float R1 = 1.072 * sc;
    const float HR = 0.0165 * sc;
    const float HM = 0.0062 * sc;
    float3 betaR = float3(0.98, 2.28, 5.60) / sc;
    if (mood == 2 || mood == 8) {
        betaR = float3(4.80, 1.65, 0.65) / sc; // Hadean / Red Giant warm crimson-amber atmosphere
    } else if (mood == 3) {
        betaR = float3(2.80, 2.35, 1.45) / sc; // Archean golden-methane atmosphere
    } else if (mood == 7) {
        betaR = float3(2.10, 2.50, 3.80) / sc; // Future hazy warm sky
    }
    const float3 betaM = float3(0.68) / sc;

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
        float darkAmt = max(u.params.w, u.cosmicZoom.z);
        alphaBase = clamp(lum * 1.35, 0.0, 1.0) * radialFade * mix(0.58, 1.0, darkAmt);
    }

    float darkAmt = max(u.params.w, u.cosmicZoom.z);
    float3 lightHaloCol = mix(col, (mood == 2 || mood == 8) ? float3(0.95, 0.46, 0.22) : float3(0.32, 0.72, 0.98), 0.30);
    float3 finalCol = mix(lightHaloCol, col * 1.18, darkAmt);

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


// ============================================================================
// 8. Cosmic Point Sprites (30,000+ Milky Way Stars, Gaia Stars, Galaxies, Dust)
// ============================================================================

struct CosmicPointOut {
    float4 position  [[position]];
    float  pointSize [[point_size]];
    float3 color;
    float  alpha;
    float  kind;
};

vertex CosmicPointOut cosmicPointVert(CosmicPointVertex v [[stage_in]],
                                      constant Uniforms& u [[buffer(1)]],
                                      constant CosmicObjectUniforms& obj [[buffer(2)]]) {
    CosmicPointOut out;
    float4 clip = obj.mvp * float4(v.position, 1.0);
    out.position = clip;

    float depth = max(0.35, clip.w);
    float pixelRatio = u.cameraPos.w;
    float scaleBoost = max(0.45, obj.extra.z);
    float sz = (v.size * scaleBoost * pixelRatio * 5.2) / depth;
    out.pointSize = clamp(sz, 1.15 * pixelRatio, 88.0 * pixelRatio);

    out.color = v.color * obj.colorA.rgb;
    float nearFade = smoothstep(0.15, 0.9, clip.w);
    out.alpha = obj.colorA.w * nearFade;
    out.kind = v.kind;
    return out;
}

fragment float4 cosmicPointFrag(CosmicPointOut in [[stage_in]], float2 pc [[point_coord]]) {
    if (in.alpha <= 0.002) discard_fragment();
    float2 q = pc - float2(0.5);
    float r = length(q) * 2.0; // 0 at center, 1 at edge
    if (r > 1.0) discard_fragment();

    int k = int(round(in.kind));
    float intensity = 0.0;
    float3 col = in.color;

    if (k == 0) {
        // Crisp spectral star: white-hot pinprick + luminous halo
        float core = exp(-r * r * 22.0);
        float halo = exp(-r * r * 4.2) * 0.65;
        intensity = core + halo;
        col = mix(in.color, float3(1.0, 0.99, 0.97), clamp(core * 0.85, 0.0, 1.0));
    } else if (k == 1) {
        // Soft volumetric nebula / distant galaxy / cluster halo
        float soft = pow(max(0.0, 1.0 - r), 2.35);
        float core = exp(-r * r * 9.0) * 0.72;
        intensity = soft * 0.78 + core;
        col = mix(in.color, float3(1.0, 0.97, 0.92), core * 0.55);
    } else if (k == 2) {
        // Asteroid / Kuiper / rocky debris grain
        float grain = smoothstep(0.75, 0.15, r);
        intensity = grain * 0.82;
    } else {
        // Prominent beacon star / Sgr A* / Sirius with delicate 4-point diffraction spikes
        float core = exp(-r * r * 28.0);
        float halo = exp(-r * r * 4.8) * 0.75;
        float spX = exp(-abs(q.y) * 34.0) * exp(-abs(q.x) * 4.5);
        float spY = exp(-abs(q.x) * 34.0) * exp(-abs(q.y) * 4.5);
        float spikes = (spX + spY) * 0.52 * (1.0 - r);
        intensity = core + halo + spikes;
        col = mix(in.color, float3(1.0, 0.995, 0.98), clamp(core * 0.92 + spikes * 0.4, 0.0, 1.0));
    }

    float a = clamp(intensity * in.alpha, 0.0, 1.0);
    if (a < 0.003) discard_fragment();
    return float4(col * clamp(intensity, 0.0, 1.8), a);
}

// ============================================================================
// 9. Cosmic Lines (Kepler Orbits, Distance Rings, Laniakea Flowlines, Cosmic Web)
// ============================================================================

struct CosmicLineOut {
    float4 position [[position]];
    float4 color;
};

vertex CosmicLineOut cosmicLineVert(CosmicLineVertex v [[stage_in]],
                                    constant Uniforms& u [[buffer(1)]],
                                    constant CosmicObjectUniforms& obj [[buffer(2)]]) {
    CosmicLineOut out;
    out.position = obj.mvp * float4(v.position, 1.0);
    out.color = float4(v.color.rgb * obj.colorA.rgb, v.color.a * obj.colorA.w);
    return out;
}

fragment float4 cosmicLineFrag(CosmicLineOut in [[stage_in]]) {
    if (in.color.a <= 0.002) discard_fragment();
    return in.color;
}

// ============================================================================
// 10. Cosmic Disks (ALMA HL Tauri, Theia Ring, Saturn Rings, Milky Way, Big Bang)
// ============================================================================

struct CosmicDiskOut {
    float4 position [[position]];
    float2 uv;          // -1..+1 planar disk coords
    float3 worldPos;
};

vertex CosmicDiskOut cosmicDiskVert(CosmicDiskVertex v [[stage_in]],
                                    constant Uniforms& u [[buffer(1)]],
                                    constant CosmicObjectUniforms& obj [[buffer(2)]]) {
    CosmicDiskOut out;
    float4 wp = obj.model * float4(v.position, 1.0);
    out.position = obj.mvp * float4(v.position, 1.0);
    out.uv = v.uv;
    out.worldPos = wp.xyz;
    return out;
}

fragment float4 cosmicDiskFrag(CosmicDiskOut in [[stage_in]],
                               constant Uniforms& u [[buffer(0)]],
                               constant CosmicObjectUniforms& obj [[buffer(1)]]) {
    float alphaMaster = obj.colorA.w;
    if (alphaMaster <= 0.002) discard_fragment();

    float2 p = in.uv; // [-1, 1]
    float r = length(p);
    if (r > 1.0) discard_fragment();

    float ang = atan2(p.y, p.x);
    float t = obj.extra.x;
    int diskType = int(round(obj.colorB.w));

    if (diskType == 0) {
        // ALMA HL Tauri Protoplanetary Disk (-4.57 Ga)
        // Warm glowing dust rings carved by 5 concentric protoplanet gaps
        float innerCut = smoothstep(0.06, 0.14, r);
        float outerCut = 1.0 - smoothstep(0.68, 0.99, r);

        // Differential Keplerian shear spiral texture
        float kepAng = ang + t * (0.28 / max(0.18, pow(r, 1.1)));
        float3 sp = float3(cos(kepAng) * r * 3.6, sin(kepAng) * r * 3.6, t * 0.04);
        float dustNoise = fbm4(sp) * 0.5 + 0.5;
        float fineSpiral = sin(r * 42.0 - kepAng * 2.0 + dustNoise * 3.0) * 0.5 + 0.5;

        // 5 iconic ALMA HL Tauri planet-carved dark gaps
        float g1 = 1.0 - 0.82 * exp(-pow((r - 0.24) / 0.022, 2.0));
        float g2 = 1.0 - 0.78 * exp(-pow((r - 0.37) / 0.026, 2.0));
        float g3 = 1.0 - 0.85 * exp(-pow((r - 0.52) / 0.028, 2.0));
        float g4 = 1.0 - 0.72 * exp(-pow((r - 0.66) / 0.025, 2.0));
        float g5 = 1.0 - 0.65 * exp(-pow((r - 0.79) / 0.024, 2.0));
        float gaps = g1 * g2 * g3 * g4 * g5;

        // Thermal temperature gradient: white-hot inner -> warm gold-terracotta -> icy frost-line teal
        float3 cHot   = float3(1.00, 0.96, 0.84);
        float3 cWarm  = float3(0.98, 0.56, 0.20);
        float3 cMid   = float3(0.92, 0.72, 0.28);
        float3 cOuter = float3(0.38, 0.62, 0.74);
        float3 col = mix(cHot, cWarm, smoothstep(0.08, 0.28, r));
        col = mix(col, cMid, smoothstep(0.28, 0.58, r));
        col = mix(col, cOuter, smoothstep(0.58, 0.94, r));

        float protostarGlow = exp(-r * r * 38.0) * 1.65;
        float ringBright = (0.48 + 0.52 * dustNoise) * (0.78 + 0.22 * fineSpiral) * gaps * innerCut * outerCut;
        col = col * ringBright * 1.35 + cHot * protostarGlow;
        float a = clamp((ringBright * 0.92 + protostarGlow) * alphaMaster, 0.0, 0.96);
        return float4(col, a);
    }
    else if (diskType == 1) {
        // Theia Giant Impact Roche Debris Disk around Hadean Proto-Earth (-4.51 Ga)
        float innerCut = smoothstep(0.26, 0.35, r);
        float outerCut = 1.0 - smoothstep(0.68, 0.98, r);
        float rotAng = ang + t * (0.55 / max(0.28, r));
        float clump = fbm4(float3(cos(rotAng) * r * 5.0, sin(rotAng) * r * 5.0, t * 0.08)) * 0.5 + 0.5;
        float streaky = sin(r * 36.0 + rotAng * 3.0 + clump * 4.0) * 0.5 + 0.5;
        float dens = innerCut * outerCut * (0.45 + 0.55 * clump) * (0.65 + 0.35 * streaky);

        // Coalescing glowing molten silicate debris
        float3 cMagma = float3(1.00, 0.44, 0.12);
        float3 cGold  = float3(1.00, 0.82, 0.42);
        float3 cAsh   = float3(0.68, 0.48, 0.40);
        float3 col = mix(cMagma, cGold, smoothstep(0.45, 0.82, clump));
        col = mix(col, cAsh, smoothstep(0.60, 0.95, r));
        float a = clamp(dens * 0.88 * alphaMaster, 0.0, 0.90);
        return float4(col * (0.85 + 0.65 * clump), a);
    }
    else if (diskType == 2) {
        // Saturn's Rings with realistic C-ring, B-ring, Cassini Division, A-ring & Encke Gap
        if (r < 0.46 || r > 0.99) discard_fragment();
        float cRing = smoothstep(0.46, 0.52, r) * (1.0 - smoothstep(0.55, 0.59, r)) * 0.35;
        float bRing = smoothstep(0.56, 0.60, r) * (1.0 - smoothstep(0.71, 0.735, r)) * 0.95;
        // Razor-sharp Cassini Division around r = 0.73..0.775
        float aRing = smoothstep(0.775, 0.795, r) * (1.0 - smoothstep(0.95, 0.985, r)) * 0.72;
        float encke = 1.0 - 0.75 * exp(-pow((r - 0.915) / 0.008, 2.0));
        float microBands = 0.84 + 0.16 * sin(r * 190.0) * cos(r * 73.0);

        float dens = (cRing + bRing + aRing * encke) * microBands;
        float3 col = mix(float3(0.74, 0.68, 0.58), float3(0.96, 0.90, 0.74), smoothstep(0.54, 0.70, r));
        col = mix(col, float3(0.84, 0.80, 0.70), smoothstep(0.76, 0.95, r));
        return float4(col, clamp(dens * alphaMaster, 0.0, 0.92));
    }
    else if (diskType == 3) {
        // Milky Way Volumetric Barred Spiral Nebula & Golden Sgr A* Galactic Bulge
        float outerCut = 1.0 - smoothstep(0.68, 0.99, r);

        // Central stellar bar rotated by ~28 deg
        float barAng = 0.48;
        float cb = cos(barAng), sb = sin(barAng);
        float2 bp = float2(p.x * cb + p.y * sb, -p.x * sb + p.y * cb);
        float bar = exp(-pow(bp.x / 0.25, 2.0) - pow(bp.y / 0.088, 2.0));
        float bulge = exp(-r * r * 26.0);
        float sgrCore = exp(-r * r * 220.0);

        // 4 logarithmic spiral arms closely aligned with the 30,000 discrete GPU stars
        float logR = log(max(0.06, r / 0.14));
        float armPhase = 2.0 * (ang - 3.9 * logR);
        float majorArms = pow(0.5 + 0.5 * cos(armPhase), 2.0);
        float minorArms = pow(0.5 + 0.5 * cos(armPhase + 3.14159 + 0.55), 2.6) * 0.62;
        float diffuseDisk = exp(-r * r * 2.4) * 0.28;
        float armMask = ((majorArms + minorArms) * smoothstep(0.08, 0.24, r) + diffuseDisk) * outerCut;

        float neb = fbm4(float3(p * 4.2, 1.3)) * 0.5 + 0.5;
        float h2 = smoothstep(0.68, 0.90, fbm2(float3(p * 9.5, 2.7)) * 0.5 + 0.5) * armMask;

        float3 cCore  = float3(1.00, 0.93, 0.74);
        float3 cBar   = float3(0.98, 0.80, 0.48);
        float3 cArm   = float3(0.48, 0.74, 1.00);
        float3 cRose  = float3(0.95, 0.46, 0.68);

        float3 col = cArm * armMask * (0.45 + 0.65 * neb) * 0.68;
        col += cRose * h2 * 0.26;
        col += cBar * (bar * 0.68 + bulge * 0.92);
        col += cCore * sgrCore * 1.65;

        float a = clamp((armMask * 0.56 * (0.45 + 0.55 * neb) + bar * 0.55 + bulge * 0.85 + sgrCore) * alphaMaster, 0.0, 0.90);
        return float4(col, a);
    }
    else {
        // diskType == 4: Big Bang & Cosmic Inflation Singularity Pulse (s = 7.5..8.0)
        // Sculpted pinpoint core + golden-violet plasma tendrils + concentric inflation ripples (never flat-white clipped)
        float core = exp(-r * r * 72.0);
        float innerGlow = exp(-r * r * 14.0);
        float halo = exp(-r * r * 3.6);
        float quantum = fbm4(float3(p * 6.5, t * 0.35)) * 0.5 + 0.5;
        float rays = pow(0.5 + 0.5 * sin(ang * 12.0 + quantum * 4.5 - t * 0.6), 3.0) * halo * (1.0 - core);
        float ring1 = exp(-pow((r - fract(t * 0.20)) / 0.045, 2.0)) * (1.0 - r);
        float ring2 = exp(-pow((r - fract(t * 0.20 + 0.5)) / 0.055, 2.0)) * (1.0 - r);

        float3 cWhite  = float3(1.00, 0.97, 0.90);
        float3 cGold   = float3(1.00, 0.70, 0.26);
        float3 cCyan   = float3(0.32, 0.84, 1.00);
        float3 cViolet = float3(0.62, 0.32, 0.98);

        float3 col = mix(cViolet, cCyan, smoothstep(0.25, 0.78, quantum)) * halo * 0.52;
        col += cGold * (innerGlow * 0.78 + rays * 0.42);
        col += cCyan * (ring1 + ring2 * 0.65) * 0.55;
        col += cWhite * core * 1.35;
        float a = clamp((core * 0.95 + innerGlow * 0.65 + halo * 0.45 + (ring1 + ring2) * 0.38) * alphaMaster, 0.0, 0.92);
        return float4(col, a);
    }
}

// ============================================================================
// 11. Procedural 3D Cosmic Spheres (Sun, Cratered Moon, 8 Planets, Planck CMB)
// ============================================================================

struct CosmicBodyOut {
    float4 position [[position]];
    float3 worldPos;
    float3 localPos;
    float3 worldNormal;
};

vertex CosmicBodyOut cosmicBodyVert(SphereVertex v [[stage_in]],
                                    constant Uniforms& u [[buffer(1)]],
                                    constant CosmicObjectUniforms& obj [[buffer(2)]]) {
    CosmicBodyOut out;
    float4 wp = obj.model * float4(v.position, 1.0);
    out.position = obj.mvp * float4(v.position, 1.0);
    out.worldPos = wp.xyz;
    out.localPos = normalize(v.position);
    out.worldNormal = normalize((obj.model * float4(v.position, 0.0)).xyz);
    return out;
}

/// Authentic Planck 2018 CMB Diverging Color Map (deep blue -> cyan -> ivory -> orange -> crimson)
inline float3 planckCMBColor(float v) {
    // v in [-1, 1]
    float t = clamp(v * 0.5 + 0.5, 0.0, 1.0);
    float3 c0 = float3(0.04, 0.14, 0.44); // Coldest -300 uK
    float3 c1 = float3(0.16, 0.58, 0.82); // Cold
    float3 c2 = float3(0.95, 0.93, 0.78); // Mean 2.7255 K
    float3 c3 = float3(0.94, 0.52, 0.16); // Warm
    float3 c4 = float3(0.64, 0.10, 0.12); // Hottest +300 uK
    if (t < 0.25) return mix(c0, c1, t / 0.25);
    if (t < 0.50) return mix(c1, c2, (t - 0.25) / 0.25);
    if (t < 0.75) return mix(c2, c3, (t - 0.50) / 0.25);
    return mix(c3, c4, (t - 0.75) / 0.25);
}

fragment float4 cosmicBodyFrag(CosmicBodyOut in [[stage_in]],
                               constant Uniforms& u [[buffer(0)]],
                               constant CosmicObjectUniforms& obj [[buffer(1)]]) {
    float alphaMaster = obj.colorA.w;
    if (alphaMaster <= 0.002) discard_fragment();

    float3 lp = normalize(in.localPos);
    float3 N = normalize(in.worldNormal);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float3 L = normalize(u.sunDir.xyz);
    float ndotv = abs(dot(N, V));
    float ndotl = dot(N, L);
    float t = obj.extra.x;
    int bodyType = int(round(obj.colorB.w));

    if (bodyType == 0) {
        // THE SUN (Photosphere convection granulation + coronal limb glow)
        float gran1 = fbm4(lp * 7.5 + float3(t * 0.05, -t * 0.03, t * 0.04));
        float gran2 = fbm2(lp * 18.0 - float3(t * 0.08, 0.0, 0.0));
        float spots = smoothstep(0.55, 0.78, snoise3(lp * 3.8 + float3(0.0, t * 0.01, 0.0)));
        float limb = pow(clamp(ndotv, 0.0, 1.0), 0.55);

        float3 cCore = float3(1.00, 0.98, 0.88);
        float3 cMid  = float3(1.00, 0.76, 0.28);
        float3 cEdge = float3(0.94, 0.36, 0.08);
        float3 col = mix(cEdge, cMid, limb);
        col = mix(col, cCore, clamp((gran1 * 0.5 + 0.5) * limb + gran2 * 0.16, 0.0, 1.0));
        col = mix(col, float3(0.52, 0.20, 0.05), spots * 0.35);
        return float4(col * 1.25, alphaMaster);
    }
    else if (bodyType == 1) {
        // THE MOON (Maria + Highlands + Multi-scale Craters; molten volcanic glow in Genesis mode)
        float genesis = obj.extra.y;
        float maria = smoothstep(-0.12, 0.32, fbm4(lp * 2.2 + float3(1.4, -0.7, 2.1)));
        float detail = fbm4(lp * 11.0);
        // Procedural impact craters
        float c1 = abs(snoise3(lp * 6.5));
        float c2 = abs(snoise3(lp * 15.0 + float3(4.2, -1.9, 3.1)));
        float rim = smoothstep(0.18, 0.04, c1) * 0.18 + smoothstep(0.14, 0.03, c2) * 0.12;

        float3 cHigh  = float3(0.82, 0.81, 0.79);
        float3 cMaria = float3(0.42, 0.43, 0.46);
        float3 albedo = mix(cMaria, cHigh, maria) + detail * 0.09 + rim;

        float shade = smoothstep(-0.22, 0.95, ndotl);
        float3 col = albedo * mix(float3(0.16, 0.18, 0.24), float3(1.05, 1.03, 0.98), shade);

        // In Hadean genesis mode, newly formed Moon glows with cooling magma cracks
        if (genesis > 0.05) {
            float ridge = 1.0 - abs(snoise3(lp * 7.2 + float3(0.0, t * 0.02, 0.0)));
            float lava = smoothstep(0.74, 0.95, ridge);
            float3 magma = mix(float3(0.95, 0.26, 0.05), float3(1.0, 0.80, 0.30), lava) * lava * 1.35;
            col = mix(col, col * 0.45 + magma, genesis * 0.85);
        }
        return float4(col, alphaMaster);
    }
    else if (bodyType == 2) {
        // SOLAR SYSTEM PLANETS (lit from Sun at origin -> L_planet = normalize(-worldPos) in Solar System frame)
        int pIdx = int(round(obj.extra.z));
        float3 baseCol = obj.colorA.rgb;
        float3 Lsun = normalize(obj.colorB.rgb); // pass sun-to-planet light dir in colorB.rgb!
        float pndotl = dot(N, Lsun);
        float wrap = smoothstep(-0.32, 0.95, pndotl);

        float3 albedo = baseCol;
        float3 limbGlow = float3(0.0);

        if (pIdx == 2) {
            // Earth — Pale Blue Dot with oceans, golden land, swirling clouds & sapphire Fresnel limb
            float cont = fbm4(lp * 3.1 + float3(0.7, 0.2, -1.1));
            float land = smoothstep(0.08, 0.14, cont);
            float cld = smoothstep(0.12, 0.42, fbm2(lp * 5.2 + float3(t * 0.04, 0.0, 0.0)));
            albedo = mix(float3(0.14, 0.56, 0.86), float3(0.86, 0.78, 0.32), land);
            albedo = mix(albedo, float3(0.98, 0.99, 1.0), cld * 0.62);
            limbGlow = float3(0.36, 0.82, 1.0) * pow(1.0 - ndotv, 2.6) * 0.85;
        } else if (pIdx == 4) {
            // Jupiter — rich zonal cloud belts + turbulent storms + Great Red Spot
            float y = lp.y + fbm2(lp * 4.5) * 0.08;
            float bands = sin(y * 22.0) * 0.5 + 0.5;
            albedo = mix(float3(0.78, 0.56, 0.38), float3(0.96, 0.90, 0.76), bands);
            float grs = exp(-pow((lp.y + 0.34) / 0.11, 2.0) - pow((lp.x - 0.55) / 0.20, 2.0)) * step(0.0, lp.z);
            albedo = mix(albedo, float3(0.86, 0.32, 0.20), grs * 0.82);
        } else if (pIdx == 5) {
            // Saturn — silky pale golden bands
            float bands = sin(lp.y * 18.0 + snoise3(lp * 3.0) * 0.4) * 0.5 + 0.5;
            albedo = mix(float3(0.84, 0.74, 0.52), float3(0.97, 0.92, 0.74), bands);
        } else if (pIdx == 3) {
            // Mars — rusty basalt + white polar ice cap
            float d = fbm4(lp * 4.0) * 0.5 + 0.5;
            albedo = mix(float3(0.62, 0.26, 0.16), float3(0.94, 0.54, 0.32), d);
            float pole = smoothstep(0.82, 0.92, abs(lp.y));
            albedo = mix(albedo, float3(0.96, 0.95, 0.94), pole * 0.85);
        } else {
            float d = fbm2(lp * 4.2) * 0.16;
            albedo = clamp(baseCol + d, 0.0, 1.0);
        }

        float3 col = albedo * mix(float3(0.24, 0.27, 0.35), float3(1.12, 1.10, 1.05), wrap) + limbGlow;
        return float4(col, alphaMaster);
    }
    else {
        // bodyType == 3: OBSERVABLE UNIVERSE EDGE — Spherical Planck 2018 CMB Anisotropy Shell (93 Gly, z ≈ 1089)
        // Multi-band spherical harmonic acoustic peaks (primary l~200 mottled granulation + finer fluctuations)
        float nLarge = snoise3(lp * 3.2);
        float nPeak1 = snoise3(lp * 9.5 + float3(2.1, -1.7, 3.4));
        float nPeak2 = snoise3(lp * 21.0 + float3(-4.5, 3.2, 1.8));
        float nFine  = snoise3(lp * 44.0);
        float deltaT = nLarge * 0.34 + nPeak1 * 0.44 + nPeak2 * 0.24 + nFine * 0.10;

        float3 cmbCol = planckCMBColor(deltaT * 1.45);
        // Subtle glowing horizon rim so the 93 Gly sphere reads as a luminous celestial boundary
        float fresnel = pow(1.0 - ndotv, 2.2);
        float3 horizonRim = float3(0.45, 0.84, 1.0) * fresnel * 0.72;

        // Translucent center lets you gaze through the CMB shell into the Cosmic Web nested inside; richer at limb
        float shellAlpha = mix(0.32, 0.90, fresnel) * alphaMaster;
        // As we approach Big Bang origin (extra.z = bigBangBlend 0..1), the CMB shell illuminates intensely
        float bbBoost = obj.extra.z;
        cmbCol = mix(cmbCol, float3(1.0, 0.88, 0.62), bbBoost * 0.35);
        return float4(cmbCol * (0.95 + 0.35 * fresnel) + horizonRim, clamp(shellAlpha + bbBoost * 0.12 * alphaMaster, 0.0, 0.94));
    }
}
