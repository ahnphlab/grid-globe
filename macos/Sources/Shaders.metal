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
    float4 cosmic;         // x = moodA (0..8), y = moodB (0..8), z = cosmicTimeGa, w = centerOffsetNDC
    float4 cosmicZoom;     // x = cosmicScale (0..8), y = genesisLinked (0|1), z = spaceDarkness (0..1), w = atmoFade (0..1)
    float4 terrainParams;  // x = wStepped (0..1), y = wCurved (0..1), z = wRelief (0..1), w = presentBlend (0..1)
    float4 phaseBlend;     // x = moodBlend (0..1), y = snowWeight (0..1), z = verifiedWeight (0..1), w = reliefAmp
    float4 climateParams;  // x = seaLevelNorm (-1..-0.01 IceAge .. 0 .. +1 Warming), y = warmingIntensity, z = iceAgeIntensity, w = active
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

inline float moodWeight(int target, constant Uniforms& u) {
    int mA = int(round(u.cosmic.x));
    int mB = int(round(u.cosmic.y));
    float mb = u.phaseBlend.x;
    float wA = (mA == target) ? (1.0 - mb) : 0.0;
    float wB = (mB == target) ? mb : 0.0;
    return clamp(wA + wB, 0.0, 1.0);
}

inline bool isContinentalMood(int mood) {
    return (mood == 0 || mood == 3 || mood == 4 || mood == 6 || mood == 7);
}

fragment float4 skyFrag(SkyOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 p = in.uv * 2.0 - 1.0;
    // Align sky glow center with the optically centered globe!
    p.x -= u.cosmic.w;
    p.x *= u.params2.y;

    float w1 = moodWeight(1, u); // Pre-Earth cosmic era weight (0..1)
    float w8 = moodWeight(8, u); // Red Giant & Milkomeda merger weight (0..1)
    float isDark = u.params.w;
    float cosScale = u.cosmicZoom.x;
    float spaceDark = u.cosmicZoom.z;
    // Smoothly darken into deep observatory sky for Pre-Earth nebula, Red Giant merger, or 3D cosmic zoom
    float cosmicBackdrop = clamp(w1 + w8, 0.0, 1.0);
    float moodDark = mix(isDark, max(isDark, 0.88), cosmicBackdrop);
    float skyDark = max(moodDark, spaceDark);
    float r = length(p);

    // Fast path for Light Mode gallery backdrop: skip all deep-space starfield & nebula hashes on 5M Retina pixels!
    float3 lightSky = float3(0.0);
    if (skyDark < 0.999) {
        half3 lightCenter = half3(0.992h, 0.995h, 0.998h);
        half3 lightEdge   = half3(0.925h, 0.942h, 0.962h);
        half3 ls = mix(lightCenter, lightEdge, half(smoothstep(0.15, 1.65, r)));
        ls = mix(ls, half3(0.94h, 0.985h, 0.992h), half(exp(-r * r * 2.2) * 0.35));
        lightSky = float3(ls);
        if (skyDark <= 0.001) {
            return float4(lightSky, 1.0);
        }
    }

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
    float starOpen = clamp(w1 + w8 + smoothstep(0.05, 0.35, spaceDark), 0.0, 1.0);
    float starMask = mix(smoothstep(0.30, 0.78, r), 1.0, starOpen);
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

    // Special Cosmic Nebula & Supernova for Pre-Earth timeline view (smoothly faded by w1 & cosmic scale!)
    float nebVis = w1 * (1.0 - smoothstep(0.08, 0.32, cosScale));
    if (nebVis > 0.002) {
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
        darkSky += nebCol * 0.58 * nebVis;
    }
    // Special Red Giant Sun & Milky Way–Andromeda Merger (+1.60 .. +5.0 Ga, smoothly surging into Earth's End!)
    if (w8 > 0.002) {
        float t = u.params2.w * 0.04;
        float endSurge = smoothstep(2.7, 5.0, u.cosmic.z);
        float2 rgPos = mix(float2(-0.74, 0.40), float2(-0.56, 0.28), endSurge);
        float rgDist = length(p - rgPos);
        float rgGlow = exp(-rgDist * mix(1.65, 0.92, endSurge));
        float rgCore = exp(-rgDist * mix(5.2, 2.25, endSurge));
        float rgDisk = smoothstep(mix(0.14, 0.40, endSurge), mix(0.08, 0.26, endSurge), rgDist) * endSurge;
        // Andromeda–Milky Way tidal luminous spiral ribbon
        float band = exp(-pow((p.y - 0.15) * 3.4 - p.x * 1.15, 2.0)) * exp(-r * 0.75);
        float dust = fbm2(float3(p * 3.2, t)) * 0.5 + 0.5;
        darkSky += (float3(0.92, 0.22, 0.08) * rgGlow * mix(0.58, 1.05, endSurge)
                  + float3(1.00, 0.68, 0.30) * rgCore * mix(0.75, 1.15, endSurge)
                  + float3(1.00, 0.44, 0.14) * rgDisk * 0.85) * w8;
        darkSky += float3(0.68, 0.76, 0.98) * band * dust * 0.42 * w8;
    }

    float3 col = mix(lightSky, darkSky, skyDark);
    return float4(col, 1.0);
}

// ============================================================================
// 2. Globe Surface Shader (3 Styles: Stepped Grid / Curved Outline / 3D Relief + Contours)
// ============================================================================

struct GlobeOut {
    float4 position [[position]];
    float3 worldPos;
    float3 localPos;
    float3 worldNormal;
    float2 uv;
};

struct TerrainSample {
    float land;      // 0..1 smooth land mask (0.5 = shoreline)
    float shelf;     // 0..1 continental shelf presence
    float elev;      // 0..1 elevation above sea level (0 on sea, 1 ~ 8,850 m)
    float bathy;     // 0..1 ocean depth below sea level (0 at coast, 1 abyssal trench)
    float aridity;   // 0..1 desert biome index
};

inline float3 unitDirFromUV(float2 uv) {
    float lon = (uv.x - 0.5) * 6.2831853;
    float lat = (0.5 - uv.y) * 3.14159265;
    float cl = cos(lat);
    return float3(cl * sin(lon), sin(lat), cl * cos(lon));
}

inline float2 uvFromUnitDir(float3 p) {
    float3 d = normalize(p);
    float lon = atan2(d.x, d.z);
    float lat = asin(clamp(d.y, -1.0, 1.0));
    return float2(lon * 0.15915494 + 0.5, 0.5 - lat * 0.31830989);
}

inline float ridgedNoise3(float3 p) {
    float n1 = 1.0 - abs(snoise3(p));
    float n2 = 1.0 - abs(snoise3(p * 2.15 + float3(5.3, -3.7, 2.9)));
    float n3 = 1.0 - abs(snoise3(p * 4.55 + float3(-2.1, 7.4, -4.3)));
    return n1 * n1 * 0.56 + n2 * n2 * 0.30 + n3 * n3 * 0.14;
}

/// Evaluates deep-time procedural continent value for moods 3, 4, 6, 7 (returns signed height where > 0 is land)
inline float deepTimeContinentValue(int mood, float3 p) {
    if (mood == 3) return fbm4(p * 2.6 + float3(3.1, 1.2, -2.4)) - 0.34;
    if (mood == 4) return fbm4(p * 2.4 + float3(-1.4, 2.8, 0.7)) - 0.20;
    if (mood == 6) return fbm4(p * 2.1 + float3(0.5, -1.1, 2.2)) - 0.14;
    if (mood == 7) return fbm4(p * 1.9 + float3(2.2, 0.4, -1.8)) + 0.01;
    return -1.0;
}

/// Unified terrain sampler usable in both vertex (level 0) and fragment stages
TerrainSample sampleTerrainAt(float2 uv,
                              float3 localP,
                              int mood,
                              constant Uniforms& u,
                              texture2d<float> texA,
                              texture2d<float> texB,
                              texture2d<float> presentTex,
                              bool detailed) {
    TerrainSample out;
    out.land = 0.0;
    out.shelf = 0.0;
    out.elev = 0.0;
    out.bathy = 0.5;
    out.aridity = 0.0;

    if (mood == 0) {
        constexpr sampler linSamp(s_address::repeat, t_address::clamp_to_edge, filter::linear);
        float pb = u.terrainParams.w;
        float f = u.params.x;

        float dLand = 0.0, dShelf = 0.0, dElev = 0.0, dBathy = 0.45;
        if (pb < 0.998) {
            // Drift 256x128 RGBA smooth channels (G=smoothLand, B=smoothShelf, A=signedDist)
            float4 dA = texA.sample(linSamp, uv, level(0));
            float4 dB = texB.sample(linSamp, uv, level(0));
            dLand = mix(dA.g, dB.g, f);
            dShelf = mix(dA.b, dB.b, f);
            float dSdf = mix(dA.a, dB.a, f);

            // Add subtle organic coastal bays/peninsulas along ancient 256x128 shorelines (zero perturbation at Present)
            if (detailed && pb < 0.99) {
                float coastBand = smoothstep(0.14, 0.50, dLand) * smoothstep(0.86, 0.50, dLand);
                float microCoast = (snoise3(localP * 22.0) * 0.070 + snoise3(localP * 48.0) * 0.032) * coastBand * (1.0 - pb);
                dLand = clamp(dLand + microCoast, 0.0, 1.0);
            }

            // Paleotopography for ancient continents (Central Pangaean Mountains, ancient cordilleras & valleys)
            if (dSdf >= 0.50) {
                float inland = clamp((dSdf - 0.50) * 2.0, 0.0, 1.0);
                if (detailed) {
                    float orogeny = ridgedNoise3(localP * 5.6 + float3(1.7, -0.9, 2.3));
                    float belt = smoothstep(0.32, 0.85, ridgedNoise3(localP * 2.6 - float3(0.8, 1.4, -2.1)));
                    dElev = clamp(inland * (0.22 + 0.44 * orogeny + 0.48 * belt * orogeny), 0.0, 0.96);
                } else {
                    float orogeny = 0.5 + 0.5 * snoise3(localP * 5.6 + float3(1.7, -0.9, 2.3));
                    dElev = clamp(inland * (0.26 + 0.56 * orogeny), 0.0, 0.96);
                }
                dBathy = 0.0;
            } else {
                dBathy = clamp((0.50 - dSdf) * 2.0, 0.0, 1.0);
            }
        }

        float pLand = 0.0, pShelf = 0.0, pElev = 0.0, pBathy = 0.45, pArid = 0.0;
        if (pb > 0.002) {
            // Present 1024x512 RGBA high-res terrain atlas (R=smoothLand, G=elev/bathy, B=shelf, A=aridity)
            float4 pt = presentTex.sample(linSamp, uv, level(0));
            pLand = pt.r;
            pShelf = pt.b;
            pElev = max(0.0, (pt.g - 0.50) * 2.0);
            pBathy = max(0.0, (0.50 - pt.g) * 2.0);
            pArid = pt.a;

            if (detailed && pElev > 0.05) {
                float alpineDetail = ridgedNoise3(localP * 18.0 + float3(3.2, -1.5, 4.1));
                pElev = clamp(pElev + (alpineDetail - 0.42) * 0.14 * smoothstep(0.08, 0.42, pElev), 0.0, 1.0);
            }

            // Future Climate Scenario real-time sea-level shift (+1..+66 m flooding / -45..-130 m shelf exposure) & biome shift
            float climActive = u.climateParams.w;
            float sl = u.climateParams.x;
            float warmI = u.climateParams.y;
            float iceI = u.climateParams.z;
            if (climActive > 0.001) {
                if (sl > 0.001) {
                    float floodH = sl * 0.088 * pb;
                    float dryMask = smoothstep(floodH - 0.012, floodH + 0.012, pElev);
                    float prevLand = pLand;
                    pLand = pLand * dryMask;
                    float newlyFlooded = clamp(prevLand - pLand, 0.0, 1.0);
                    pShelf = max(pShelf, newlyFlooded * 0.96);
                    pElev = max(0.0, (pElev - floodH) / max(0.25, 1.0 - floodH));
                    pBathy = max(pBathy, newlyFlooded * 0.12);
                } else if (sl < -0.001) {
                    float exposeH = (-sl) * 0.195 * pb;
                    float emerged = smoothstep(exposeH + 0.020, exposeH - 0.016, pBathy) * (1.0 - pt.r);
                    pLand = clamp(max(pLand, emerged), 0.0, 1.0);
                    float shelfElev = clamp((exposeH - pBathy) * 0.52, 0.0, 0.10);
                    pElev = max(pElev, shelfElev * emerged);
                    pBathy = max(0.0, (pBathy - exposeH) / max(0.25, 1.0 - exposeH));
                    pShelf = clamp(pShelf + (-sl) * 0.35, 0.0, 1.0);
                }
                if (detailed && (warmI > 0.001 || iceI > 0.001)) {
                    float latAbsC = abs(asin(clamp(localP.y, -1.0, 1.0))) * 57.29578;
                    if (warmI > 0.001) {
                        float polarCap = smoothstep(64.0, 74.0, latAbsC);
                        pElev *= (1.0 - polarCap * warmI * 0.42);
                        float subtropBelt = exp(-pow((latAbsC - 32.0) / 14.0, 2.0));
                        pArid = clamp(pArid + warmI * subtropBelt * 0.36, 0.0, 1.0);
                    }
                    if (iceI > 0.001) {
                        float steppeBelt = exp(-pow((latAbsC - 38.0) / 16.0, 2.0));
                        pArid = clamp(pArid + iceI * steppeBelt * 0.24, 0.0, 1.0);
                    }
                }
            }
        }

        out.land = mix(dLand, pLand, pb);
        out.shelf = mix(dShelf, pShelf, pb);
        out.elev = mix(dElev, pElev, pb);
        out.bathy = mix(dBathy, pBathy, pb);
        if (detailed) {
            if (pb >= 0.998) {
                out.aridity = pArid;
            } else {
                float latAbs = abs(asin(clamp(localP.y, -1.0, 1.0))) * 57.29578;
                float ancientArid = exp(-pow((latAbs - 26.0) / 12.0, 2.0)) * smoothstep(0.15, 0.65, out.elev + 0.25) * 0.65;
                out.aridity = mix(ancientArid, pArid, pb);
            }
        }
    } else if (mood == 3 || mood == 4 || mood == 6 || mood == 7) {
        float val = deepTimeContinentValue(mood, localP);
        // In Deep Future (+0.75 .. +1.95 Ga), rising solar luminosity boils oceans away exposing salt basins!
        float evap = (mood == 7) ? smoothstep(0.75, 1.95, u.cosmic.z) : 0.0;
        val += evap * 0.42;
        out.land = smoothstep(-0.08, 0.08, val);
        out.shelf = smoothstep(-0.22, -0.02, val);
        if (val > 0.0) {
            float ridge = detailed ? ridgedNoise3(localP * 7.2 + float3(mood * 2.1, -1.3, 0.7)) : 0.55;
            out.elev = clamp(val * 1.65 * (0.48 + 0.72 * ridge), 0.0, 0.96);
            out.bathy = 0.0;
        } else {
            out.bathy = clamp(-val * 1.9, 0.0, 1.0);
        }
        out.aridity = (mood == 7) ? mix(0.68, 1.00, evap) : 0.18;
    }
    return out;
}

/// Evaluates smoothly blended terrain between moodA and moodB across phase transition windows
TerrainSample sampleBlendedTerrain(float2 uv,
                                   float3 localP,
                                   constant Uniforms& u,
                                   texture2d<float> texA,
                                   texture2d<float> texB,
                                   texture2d<float> presentTex,
                                   bool detailed) {
    int mA = int(round(u.cosmic.x));
    int mB = int(round(u.cosmic.y));
    float mb = u.phaseBlend.x;
    bool cA = isContinentalMood(mA);
    bool cB = isContinentalMood(mB);

    if (mb <= 0.001 || mA == mB) {
        return sampleTerrainAt(uv, localP, mA, u, texA, texB, presentTex, detailed);
    }
    if (cA && cB) {
        TerrainSample tsA = sampleTerrainAt(uv, localP, mA, u, texA, texB, presentTex, detailed);
        TerrainSample tsB = sampleTerrainAt(uv, localP, mB, u, texA, texB, presentTex, detailed);
        TerrainSample out;
        out.land    = mix(tsA.land,    tsB.land,    mb);
        out.shelf   = mix(tsA.shelf,   tsB.shelf,   mb);
        out.elev    = mix(tsA.elev,    tsB.elev,    mb);
        out.bathy   = mix(tsA.bathy,   tsB.bathy,   mb);
        out.aridity = mix(tsA.aridity, tsB.aridity, mb);
        return out;
    } else if (!cA && cB) {
        TerrainSample tsB = sampleTerrainAt(uv, localP, mB, u, texA, texB, presentTex, detailed);
        tsB.elev *= mb;
        return tsB;
    } else if (cA && !cB) {
        TerrainSample tsA = sampleTerrainAt(uv, localP, mA, u, texA, texB, presentTex, detailed);
        tsA.elev *= (1.0 - mb);
        return tsA;
    }
    return sampleTerrainAt(uv, localP, mA, u, texA, texB, presentTex, detailed);
}

inline float lonDiffDeg(float a, float b) {
    float d = a - b;
    if (d > 180.0) d -= 360.0;
    if (d < -180.0) d += 360.0;
    return d;
}

/// Authentic asymmetric Peltier ICE-6G_C / LGM continental ice sheets (0..1) driven by iceAge (0..1).
/// Covers Canada / Toronto / NYC (Laurentide), Scandinavia / Oslo / N. Europe (Fennoscandian), Greenland, Antarctica & Alpine peaks,
/// while keeping East Asia (Seoul, Tokyo, Shanghai) ice-free cold steppe alongside the dried Yellow Sea!
inline float futureGlacialIceSheet(float3 localP, float elev, float iceAge) {
    if (iceAge <= 0.002) return 0.0;
    float lat = asin(clamp(localP.y, -1.0, 1.0)) * 57.29578;
    float lon = atan2(localP.x, localP.z) * 57.29578;
    float n = snoise3(localP * 6.5) * 0.13 + snoise3(localP * 14.0) * 0.05;

    float grow = smoothstep(0.04, 1.0, iceAge);
    float spread = mix(0.46, 1.0, grow);

    float dome = 0.0;
    // 1. Laurentide + Cordilleran Ice Sheets (Hudson Bay -> Great Lakes / Toronto / NYC ~40.7N)
    {
        float dx = lonDiffDeg(lon, -82.0) / (28.0 * spread);
        float dy = (lat - mix(62.0, 56.0, grow)) / (17.8 * spread);
        dome = max(dome, exp(-(dx * dx + dy * dy) * 1.12));
        float dxC = lonDiffDeg(lon, -124.0) / (15.0 * spread);
        float dyC = (lat - 58.0) / (10.5 * spread);
        dome = max(dome, exp(-(dxC * dxC + dyC * dyC) * 1.25));
    }
    // 2. Fennoscandian & British-Irish Ice Sheets (Scandinavia / Oslo -> N. Germany / N. Britain ~52N)
    {
        float dx = lonDiffDeg(lon, 19.0) / (21.5 * spread);
        float dy = (lat - mix(64.5, 61.2, grow)) / (10.8 * spread);
        dome = max(dome, exp(-(dx * dx + dy * dy) * 1.22));
        float dxB = lonDiffDeg(lon, -3.5) / (6.8 * spread);
        float dyB = (lat - 55.8) / (4.5 * spread);
        dome = max(dome, exp(-(dxB * dxB + dyB * dyB) * 1.35) * smoothstep(0.28, 0.90, iceAge));
    }
    // 3. Greenland / Iceland & ragged organic Arctic Sea Ice Pack
    {
        float dxG = lonDiffDeg(lon, -40.0) / 22.0;
        float dyG = (lat - 72.0) / 14.0;
        dome = max(dome, exp(-(dxG * dxG + dyG * dyG) * 1.1));
        dome = max(dome, smoothstep(mix(78.0, 71.5, grow), mix(84.0, 78.5, grow), lat + n * 18.0));
    }
    // 4. Expanded Antarctic Ice Sheet & Patagonian Ice Sheet
    {
        dome = max(dome, smoothstep(mix(-69.0, -59.5, grow), mix(-73.0, -64.5, grow), lat));
        float dxP = lonDiffDeg(lon, -71.5) / (4.5 * spread);
        float dyP = (lat - (-47.0)) / (8.5 * spread);
        dome = max(dome, exp(-(dxP * dxP + dyP * dyP) * 1.3) * smoothstep(0.25, 0.85, iceAge));
    }
    // 5. Lowered Alpine / Himalayan / Rockies mountain snowlines
    float alpine = smoothstep(mix(0.68, 0.34, grow), mix(0.84, 0.50, grow), elev) * smoothstep(18.0, 32.0, abs(lat));
    dome = max(dome, alpine * 0.85);

    return smoothstep(0.32, 0.56, dome + n) * smoothstep(0.0, 0.18, iceAge);
}

/// Evaluates scalar vertex displacement height [0..1] in Relief mode (smoothly morphs across phases, sea level & 3D ice domes!)
inline float sampleVertexElevation(float2 uv,
                                   float3 localP,
                                   constant Uniforms& u,
                                   texture2d<float> texA,
                                   texture2d<float> texB,
                                   texture2d<float> presentTex) {
    if (u.phaseBlend.w <= 0.0001) return 0.0;
    int mA = int(round(u.cosmic.x));
    int mB = int(round(u.cosmic.y));
    if (!isContinentalMood(mA) && !isContinentalMood(mB)) return 0.0;
    TerrainSample ts = sampleBlendedTerrain(uv, localP, u, texA, texB, presentTex, false);
    float landMask = smoothstep(0.42, 0.56, ts.land);
    float snowDamp = 1.0 - u.phaseBlend.y * 0.72;
    float h = ts.elev * landMask * snowDamp;
    if (u.climateParams.z > 0.002 && u.terrainParams.w > 0.1) {
        float iceDome = futureGlacialIceSheet(localP, ts.elev, u.climateParams.z);
        h = max(h, iceDome * 0.52 * u.climateParams.z);
    }
    return h;
}

vertex GlobeOut globeVert(SphereVertex v [[stage_in]],
                          constant Uniforms& u [[buffer(1)]],
                          texture2d<float> texA [[texture(0)]],
                          texture2d<float> texB [[texture(1)]],
                          texture2d<float> presentTex [[texture(2)]]) {
    GlobeOut out;
    float3 unitP = normalize(v.position);
    float h = sampleVertexElevation(v.uv, unitP, u, texA, texB, presentTex);
    float3 displaced = v.position * (1.0 + h * u.phaseBlend.w);

    float4 wp = u.model * float4(displaced, 1.0);
    out.position = u.viewProj * wp;
    out.worldPos = wp.xyz;
    out.localPos = unitP;
    out.worldNormal = normalize((u.model * float4(unitP, 0.0)).xyz);
    out.uv = v.uv;
    return out;
}

inline float3 mapColor(float k, float cw) {
    const float3 cSea   = float3(0.5059, 0.8471, 0.8157); // #81d8d0 Tiffany blue
    const float3 cCrust = float3(0.9843, 0.9255, 0.6980); // #fbecb2 Continental crust
    const float3 cLand  = float3(0.9647, 0.8275, 0.1765); // #f6d32d Warm ochre yellow
    return (k > 0.75) ? cLand : ((k > 0.25) ? mix(cSea, cCrust, cw) : cSea);
}

/// Physical hypsometric elevation + climate biome color ramp for Realistic Relief mode
inline float3 reliefLandColor(float elev, float aridity, float latAbsDeg, int mood, float warmMelt) {
    if (mood == 3) {
        // Archean volcanic cratons & proto-highlands
        float3 low = float3(0.48, 0.46, 0.34);
        float3 mid = float3(0.56, 0.44, 0.30);
        float3 high = float3(0.70, 0.62, 0.52);
        return mix(mix(low, mid, smoothstep(0.12, 0.55, elev)), high, smoothstep(0.58, 0.92, elev));
    }
    if (mood == 4) {
        // GOE / Paleoproterozoic oxidized iron-ochre continents
        float3 low = float3(0.68, 0.58, 0.36);
        float3 mid = float3(0.74, 0.46, 0.28);
        float3 high = float3(0.84, 0.76, 0.66);
        return mix(mix(low, mid, smoothstep(0.15, 0.55, elev)), high, smoothstep(0.62, 0.92, elev));
    }
    if (mood == 7) {
        // Deep Future supercontinent: arid sunlit ochre-sienna highlands
        float3 low = float3(0.68, 0.64, 0.38);
        float3 mid = float3(0.84, 0.64, 0.34);
        float3 high = float3(0.72, 0.46, 0.30);
        return mix(mix(low, mid, smoothstep(0.10, 0.45, elev)), high, smoothstep(0.55, 0.90, elev));
    }

    // Verified Earth / Proterozoic physical hypsometric + biome color ramp (Swiss Imhof / Physical Atlas)
    float3 cLowForest = float3(0.28, 0.53, 0.29); // Lush lowland forest
    float3 cMeadow    = float3(0.48, 0.64, 0.35); // Plains & temperate valleys
    float3 cUpland    = float3(0.72, 0.68, 0.42); // Hills & tablelands
    float3 cMountain  = float3(0.66, 0.48, 0.33); // Alpine mountain slopes
    float3 cPeakRock  = float3(0.52, 0.44, 0.39); // High bare rock
    float3 cSnow      = float3(0.95, 0.97, 0.99); // Snow-capped summits & ice caps
    float3 cDesert    = float3(0.86, 0.75, 0.52); // Sahara / Arabia / Gobi / Outback sand
    float3 cTundra    = float3(0.58, 0.62, 0.52); // Subarctic tundra / boreal

    float3 col = mix(cLowForest, cMeadow, smoothstep(0.02, 0.16, elev));
    col = mix(col, cUpland, smoothstep(0.16, 0.36, elev));
    col = mix(col, cMountain, smoothstep(0.36, 0.62, elev));
    col = mix(col, cPeakRock, smoothstep(0.62, 0.78, elev));

    // Blend arid desert biomes in lowlands & plateaus
    float desertMask = aridity * (1.0 - smoothstep(0.45, 0.74, elev));
    col = mix(col, cDesert, desertMask * 0.85);

    // High-latitude boreal tundra & Greenland / Antarctica glacial ice sheets (melt smoothly under warmMelt!)
    float tundraMask = smoothstep(54.0, 68.0, latAbsDeg) * (1.0 - smoothstep(0.45, 0.72, elev));
    col = mix(col, mix(cTundra, cLowForest * 1.05, warmMelt * 0.75), tundraMask * 0.55);

    float polarIce = (smoothstep(66.5, 76.0, latAbsDeg) * smoothstep(0.10, 0.34, elev)
                   + smoothstep(73.5, 81.0, latAbsDeg) * 0.85) * (1.0 - warmMelt * 0.96);
    float alpineSnow = smoothstep(mix(0.70, 0.88, warmMelt), mix(0.88, 0.98, warmMelt), elev);
    col = mix(col, cSnow, clamp(max(polarIce, alpineSnow), 0.0, 1.0));
    return col;
}

inline float3 reliefOceanColor(float bathy, float shelf, int mood) {
    if (mood == 3) {
        return mix(float3(0.10, 0.30, 0.28), float3(0.28, 0.58, 0.50), clamp(shelf * 0.8 + (1.0 - bathy) * 0.4, 0.0, 1.0));
    }
    if (mood == 4) {
        return mix(float3(0.12, 0.28, 0.36), float3(0.42, 0.54, 0.56), clamp(shelf * 0.75 + (1.0 - bathy) * 0.35, 0.0, 1.0));
    }
    float3 cTrench = float3(0.035, 0.125, 0.245); // Abyssal trench deep navy
    float3 cAbyss  = float3(0.075, 0.235, 0.420); // Pelagic deep ocean
    float3 cSlope  = float3(0.145, 0.415, 0.595); // Continental slope
    float3 cShelf  = float3(0.325, 0.695, 0.755); // Sunlit turquoise shelf
    float3 col = mix(cSlope, cAbyss, smoothstep(0.20, 0.62, bathy));
    col = mix(col, cTrench, smoothstep(0.62, 0.96, bathy));
    col = mix(col, cShelf, smoothstep(0.15, 0.88, shelf) * 0.82);
    return col;
}

inline void steppedPalette(int mood, float3 p, thread float3& seaCol, thread float3& landCol) {
    if (mood == 3) {
        seaCol  = float3(0.24, 0.52, 0.46);
        landCol = float3(0.68, 0.60, 0.36);
    } else if (mood == 4) {
        float bif = smoothstep(-0.2, 0.4, snoise3(p * 7.0));
        seaCol  = mix(float3(0.30, 0.62, 0.66), float3(0.68, 0.34, 0.24), bif * 0.45);
        landCol = float3(0.86, 0.74, 0.38);
    } else if (mood == 6) {
        seaCol  = float3(0.44, 0.80, 0.80);
        landCol = float3(0.94, 0.80, 0.24);
    } else if (mood == 7) {
        seaCol  = float3(0.36, 0.68, 0.70);
        landCol = float3(0.92, 0.70, 0.28);
    } else {
        // Verified PALEOMAP Tiffany sea & ochre gold land
        seaCol  = float3(0.5059, 0.8471, 0.8157);
        landCol = float3(0.9647, 0.8275, 0.1765);
    }
}

inline void curvedPalette(int mood, float3 localP, float aridity, float latAbsDeg, float warmMelt,
                          thread float3& seaDeep, thread float3& seaShelf, thread float3& landCol) {
    if (mood == 3) {
        seaDeep  = float3(0.16, 0.42, 0.38);
        seaShelf = float3(0.32, 0.60, 0.52);
        landCol  = float3(0.68, 0.61, 0.42);
    } else if (mood == 4) {
        float bif = smoothstep(-0.2, 0.4, snoise3(localP * 7.0));
        seaDeep  = mix(float3(0.22, 0.52, 0.58), float3(0.62, 0.34, 0.26), bif * 0.42);
        seaShelf = float3(0.46, 0.70, 0.72);
        landCol  = float3(0.84, 0.73, 0.46);
    } else if (mood == 7) {
        seaDeep  = float3(0.20, 0.52, 0.60);
        seaShelf = float3(0.42, 0.74, 0.76);
        landCol  = mix(float3(0.86, 0.74, 0.42), float3(0.88, 0.62, 0.34), aridity * 0.7);
    } else {
        seaDeep  = float3(0.24, 0.62, 0.74);
        seaShelf = float3(0.52, 0.85, 0.84);
        float3 temperate = float3(0.74, 0.82, 0.56);
        float3 warmPlain = float3(0.91, 0.83, 0.52);
        float3 polarIce  = float3(0.92, 0.96, 0.98);
        landCol = mix(temperate, warmPlain, clamp(0.38 + aridity * 0.58, 0.0, 1.0));
        landCol = mix(landCol, polarIce, smoothstep(67.0, 77.5, latAbsDeg) * (1.0 - warmMelt * 0.96));
    }
}

inline float steppedCellSignedHeight(int mood, float2 cellUV, float3 cellP,
                                     constant Uniforms& u, texture2d<float> texA, texture2d<float> texB) {
    if (mood == 0) {
        constexpr sampler linSamp(s_address::repeat, t_address::clamp_to_edge, filter::linear);
        float dLand = mix(texA.sample(linSamp, cellUV, level(0)).g,
                          texB.sample(linSamp, cellUV, level(0)).g, u.params.x);
        return (dLand - 0.48) * 0.75;
    }
    return deepTimeContinentValue(mood, cellP);
}

inline float blendedSteppedHeight(float2 cellUV, float3 cellP,
                                  int mA, int mB, float mb, bool cA, bool cB,
                                  constant Uniforms& u, texture2d<float> texA, texture2d<float> texB) {
    if (cA && cB && mb > 0.001 && mA != mB) {
        return mix(steppedCellSignedHeight(mA, cellUV, cellP, u, texA, texB),
                   steppedCellSignedHeight(mB, cellUV, cellP, u, texA, texB), mb);
    }
    int activeM = cA ? mA : mB;
    return steppedCellSignedHeight(activeM, cellUV, cellP, u, texA, texB);
}

fragment float4 globeFrag(GlobeOut in [[stage_in]],
                          constant Uniforms& u [[buffer(0)]],
                          texture2d<float> texA [[texture(0)]],
                          texture2d<float> texB [[texture(1)]],
                          texture2d<float> presentTex [[texture(2)]]) {
    int mA = int(round(u.cosmic.x));
    int mB = int(round(u.cosmic.y));
    float mb = u.phaseBlend.x;
    float snowW = u.phaseBlend.y;
    float verW = u.phaseBlend.z;

    float w1 = moodWeight(1, u); // Pre-Earth cosmic era
    float w2 = moodWeight(2, u); // Hadean molten magma
    float w3 = moodWeight(3, u); // Archean green-methane
    float w8 = moodWeight(8, u); // Red Giant scorched Earth
    if (w1 >= 0.998) discard_fragment();

    float wStepped = u.terrainParams.x;
    float wCurved  = u.terrainParams.y;
    float wRelief  = u.terrainParams.z;
    bool cA = isContinentalMood(mA);
    bool cB = isContinentalMood(mB);
    float contWeight = (cA ? (1.0 - mb) : 0.0) + (cB ? mb : 0.0);

    float3 N = normalize(in.worldNormal);
    float3 L = normalize(u.sunDir.xyz);
    float3 V = normalize(u.cameraPos.xyz - in.worldPos);
    float ndotv = max(dot(N, V), 0.0);
    float3 localP = normalize(in.localPos);

    float3 Nshade = N;
    float3 albedo = float3(0.20, 0.25, 0.30);
    float isSea = 0.0;
    float3 emissive = float3(0.0);

    // ========================================================================
    // CONTINENTAL SURFACE EVALUATION (Smooth phase morphing + 3-style morphing!)
    // ========================================================================
    if (contWeight > 0.001) {
        float3 colAccum = float3(0.0);
        float seaAccum = 0.0;
        float3 nAccum = float3(0.0);
        float styleNorm = max(0.0001, wStepped + wCurved + wRelief);

        // --- STYLE 0: STEPPED GRID CONTINENTS (Rectilinear blocks smoothly morphing across eras & sea level!) ---
        if (wStepped > 0.001) {
            float3 sAlbedo;
            float sSea;
            if (mA == 0 && mB == 0 && u.climateParams.w <= 0.01) {
                // Verified PALEOMAP / Present-day stepped grid (100% crisp fast path!)
                constexpr sampler nearestSamp(s_address::repeat, t_address::clamp_to_edge, filter::nearest);
                float ka = texA.sample(nearestSamp, in.uv).r;
                float kb = texB.sample(nearestSamp, in.uv).r;
                float f = u.params.x;
                float cw = u.params.y;
                sAlbedo = mix(mapColor(ka, cw), mapColor(kb, cw), f);
                sSea = mix(ka <= 0.25 ? 1.0 : 0.0, kb <= 0.25 ? 1.0 : 0.0, f);
            } else if (mA == 0 && mB == 0 && u.climateParams.w > 0.01) {
                // Present Earth Future Climate Scenario in Stepped mode: dynamic rectilinear coastlines responding to sea-level shift!
                const float2 gDim = float2(128.0, 64.0);
                float2 gCoord = in.uv * gDim;
                float2 cell = floor(gCoord);
                float2 frac = fract(gCoord);
                float2 cellUV = (cell + 0.5) / gDim;
                float3 cellP = unitDirFromUV(cellUV);

                bool isLand = sampleTerrainAt(cellUV, cellP, 0, u, texA, texB, presentTex, false).land > 0.48;
                float2 uvL = float2(fract((cell.x - 1.0 + 0.5) / gDim.x), cellUV.y);
                float2 uvR = float2(fract((cell.x + 1.0 + 0.5) / gDim.x), cellUV.y);
                float2 uvU = float2(cellUV.x, clamp((cell.y - 1.0 + 0.5) / gDim.y, 0.005, 0.995));
                float2 uvD = float2(cellUV.x, clamp((cell.y + 1.0 + 0.5) / gDim.y, 0.005, 0.995));
                bool landL = sampleTerrainAt(uvL, unitDirFromUV(uvL), 0, u, texA, texB, presentTex, false).land > 0.48;
                bool landR = sampleTerrainAt(uvR, unitDirFromUV(uvR), 0, u, texA, texB, presentTex, false).land > 0.48;
                bool landU = sampleTerrainAt(uvU, unitDirFromUV(uvU), 0, u, texA, texB, presentTex, false).land > 0.48;
                bool landD = sampleTerrainAt(uvD, unitDirFromUV(uvD), 0, u, texA, texB, presentTex, false).land > 0.48;

                float bwX = max(0.065, fwidth(gCoord.x) * 1.1);
                float bwY = max(0.065, fwidth(gCoord.y) * 1.1);
                bool onCoast = ((isLand != landL) && frac.x < bwX)
                            || ((isLand != landR) && frac.x > 1.0 - bwX)
                            || ((isLand != landU) && frac.y < bwY)
                            || ((isLand != landD) && frac.y > 1.0 - bwY);

                constexpr sampler linSampC(s_address::repeat, t_address::clamp_to_edge, filter::linear);
                bool origLand = presentTex.sample(linSampC, cellUV, level(0)).r > 0.48;
                float3 seaCol = (origLand && !isLand) ? float3(0.24, 0.72, 0.88) : float3(0.5059, 0.8471, 0.8157);
                float3 landCol = (!origLand && isLand) ? float3(0.84, 0.78, 0.44) : float3(0.9647, 0.8275, 0.1765);
                float3 climStepped = onCoast ? float3(0.106, 0.165, 0.200) : (isLand ? landCol : seaCol);
                float climSea = (isLand || onCoast) ? 0.0 : 1.0;

                constexpr sampler nearestSamp(s_address::repeat, t_address::clamp_to_edge, filter::nearest);
                float ka = texA.sample(nearestSamp, in.uv).r;
                float3 baseStepped = mapColor(ka, u.params.y);
                float baseSea = (ka <= 0.25) ? 1.0 : 0.0;
                float cwActive = smoothstep(0.0, 0.4, u.climateParams.w);
                sAlbedo = mix(baseStepped, climStepped, cwActive);
                sSea = mix(baseSea, climSea, cwActive);
            } else {
                // Deep-time & cross-boundary rectilinear grid (128x64) that smoothly reshapes cell-by-cell into Pangaea / Future!
                const float2 gDim = float2(128.0, 64.0);
                float2 gCoord = in.uv * gDim;
                float2 cell = floor(gCoord);
                float2 frac = fract(gCoord);
                float2 cellUV = (cell + 0.5) / gDim;
                float3 cellP = unitDirFromUV(cellUV);

                bool isLand = blendedSteppedHeight(cellUV, cellP, mA, mB, mb, cA, cB, u, texA, texB) > 0.0;
                float2 uvL = float2(fract((cell.x - 1.0 + 0.5) / gDim.x), cellUV.y);
                float2 uvR = float2(fract((cell.x + 1.0 + 0.5) / gDim.x), cellUV.y);
                float2 uvU = float2(cellUV.x, clamp((cell.y - 1.0 + 0.5) / gDim.y, 0.005, 0.995));
                float2 uvD = float2(cellUV.x, clamp((cell.y + 1.0 + 0.5) / gDim.y, 0.005, 0.995));
                bool landL = blendedSteppedHeight(uvL, unitDirFromUV(uvL), mA, mB, mb, cA, cB, u, texA, texB) > 0.0;
                bool landR = blendedSteppedHeight(uvR, unitDirFromUV(uvR), mA, mB, mb, cA, cB, u, texA, texB) > 0.0;
                bool landU = blendedSteppedHeight(uvU, unitDirFromUV(uvU), mA, mB, mb, cA, cB, u, texA, texB) > 0.0;
                bool landD = blendedSteppedHeight(uvD, unitDirFromUV(uvD), mA, mB, mb, cA, cB, u, texA, texB) > 0.0;

                float bwX = max(0.065, fwidth(gCoord.x) * 1.1);
                float bwY = max(0.065, fwidth(gCoord.y) * 1.1);
                bool onCoast = ((isLand != landL) && frac.x < bwX)
                            || ((isLand != landR) && frac.x > 1.0 - bwX)
                            || ((isLand != landU) && frac.y < bwY)
                            || ((isLand != landD) && frac.y > 1.0 - bwY);

                float3 seaCol, landCol;
                if (cA && cB && mb > 0.001 && mA != mB) {
                    float3 sA, lA, sB, lB;
                    steppedPalette(mA, cellP, sA, lA);
                    steppedPalette(mB, cellP, sB, lB);
                    seaCol  = mix(sA, sB, mb);
                    landCol = mix(lA, lB, mb);
                } else {
                    steppedPalette(cA ? mA : mB, cellP, seaCol, landCol);
                }
                float vecCoastHandoff = smoothstep(0.76, 0.98, verW);
                float3 deepCol = isLand ? landCol : seaCol;
                if (onCoast) deepCol = mix(float3(0.106, 0.165, 0.200), deepCol, vecCoastHandoff);
                float deepSea = (isLand || (onCoast && vecCoastHandoff < 0.5)) ? 0.0 : 1.0;

                if (verW > 0.70) {
                    constexpr sampler nearestSamp(s_address::repeat, t_address::clamp_to_edge, filter::nearest);
                    float ka = texA.sample(nearestSamp, in.uv).r;
                    float kb = texB.sample(nearestSamp, in.uv).r;
                    float f = u.params.x;
                    float cw = u.params.y;
                    float3 verCol = mix(mapColor(ka, cw), mapColor(kb, cw), f);
                    float verSea = mix(ka <= 0.25 ? 1.0 : 0.0, kb <= 0.25 ? 1.0 : 0.0, f);
                    float fineBlend = smoothstep(0.72, 1.00, verW);
                    sAlbedo = mix(deepCol, verCol, fineBlend);
                    sSea = mix(deepSea, verSea, fineBlend);
                } else {
                    sAlbedo = deepCol;
                    sSea = deepSea;
                }
            }
            colAccum += sAlbedo * wStepped;
            seaAccum += sSea * wStepped;
            nAccum   += N * wStepped;
        }

        // --- SHARED BLENDED TERRAIN SAMPLE FOR CURVED & RELIEF STYLES ---
        TerrainSample ts;
        float latAbsDeg = 0.0;
        if (wCurved > 0.001 || wRelief > 0.001) {
            ts = sampleBlendedTerrain(in.uv, localP, u, texA, texB, presentTex, true);
            latAbsDeg = abs(asin(clamp(localP.y, -1.0, 1.0))) * 57.29578;
        }

        // --- STYLE 1: REALISTIC CURVED COASTLINE (Smooth natural outline, serene flat atlas) ---
        if (wCurved > 0.001) {
            float fw = max(0.008, fwidth(ts.land) * 1.15);
            float landMask = smoothstep(0.50 - fw, 0.50 + fw, ts.land);
            float shoreDist = abs(ts.land - 0.50) / max(0.004, fwidth(ts.land));
            float shoreLine = 1.0 - smoothstep(0.45, 1.45, shoreDist);

            float3 seaDeep, seaShelf, landCol;
            float warmM = u.climateParams.y;
            if (cA && cB && mb > 0.001 && mA != mB) {
                float3 sdA, ssA, lcA, sdB, ssB, lcB;
                curvedPalette(mA, localP, ts.aridity, latAbsDeg, warmM, sdA, ssA, lcA);
                curvedPalette(mB, localP, ts.aridity, latAbsDeg, warmM, sdB, ssB, lcB);
                seaDeep  = mix(sdA, sdB, mb);
                seaShelf = mix(ssA, ssB, mb);
                landCol  = mix(lcA, lcB, mb);
            } else {
                curvedPalette(cA ? mA : mB, localP, ts.aridity, latAbsDeg, warmM, seaDeep, seaShelf, landCol);
            }

            float3 oceanCol = mix(seaDeep, seaShelf, smoothstep(0.10, 0.90, ts.shelf));
            float3 cAlbedo = mix(oceanCol, landCol, landMask);
            cAlbedo = mix(cAlbedo, float3(0.095, 0.175, 0.225), shoreLine * 0.56);
            float cSea = (1.0 - landMask) * (1.0 - shoreLine);

            colAccum += cAlbedo * wCurved;
            seaAccum += cSea * wCurved;
            nAccum   += N * wCurved;
        }

        // --- STYLE 2: REALISTIC 3D RELIEF & TOPOGRAPHIC CONTOUR LINES (등고선 · 3D 높낮이) ---
        if (wRelief > 0.001) {
            float fwLand = max(0.006, fwidth(ts.land) * 1.1);
            float landMask = smoothstep(0.50 - fwLand, 0.50 + fwLand, ts.land);

            // Fast analytical tangent-space hillshade normal perturbation (lightweight neighbor taps -> ~4x faster GPU!)
            float du = 1.0 / 1024.0;
            float dv = 1.0 / 512.0;
            float2 uvE = float2(fract(in.uv.x + du), in.uv.y);
            float2 uvS = float2(in.uv.x, clamp(in.uv.y + dv, 0.002, 0.998));
            TerrainSample tsE = sampleBlendedTerrain(uvE, unitDirFromUV(uvE), u, texA, texB, presentTex, false);
            TerrainSample tsS = sampleBlendedTerrain(uvS, unitDirFromUV(uvS), u, texA, texB, presentTex, false);

            float hC = ts.elev * landMask - ts.bathy * (1.0 - landMask) * 0.16;
            float hE = tsE.elev * smoothstep(0.45, 0.55, tsE.land) - tsE.bathy * (1.0 - smoothstep(0.45, 0.55, tsE.land)) * 0.16;
            float hS = tsS.elev * smoothstep(0.45, 0.55, tsS.land) - tsS.bathy * (1.0 - smoothstep(0.45, 0.55, tsS.land)) * 0.16;

            float cosLat = max(0.28, cos(latAbsDeg * 0.01745329));
            float gx = (hE - hC) / (du * 6.2831853 * cosLat);
            float gy = (hS - hC) / (dv * 3.14159265);

            float3 tLocal = (abs(localP.y) < 0.995) ? normalize(float3(localP.z, 0.0, -localP.x)) : float3(1.0, 0.0, 0.0);
            float3 bLocal = cross(tLocal, localP);
            float3 T = normalize((u.model * float4(tLocal, 0.0)).xyz);
            float3 B = normalize((u.model * float4(bLocal, 0.0)).xyz);

            float slopeAmp = mix(0.055, 0.145, landMask);
            float3 rN = normalize(N - (T * gx + B * gy) * slopeAmp);

            float3 landCol, oceanCol;
            float warmM = u.climateParams.y;
            if (cA && cB && mb > 0.001 && mA != mB) {
                landCol  = mix(reliefLandColor(ts.elev, ts.aridity, latAbsDeg, mA, warmM),
                               reliefLandColor(ts.elev, ts.aridity, latAbsDeg, mB, warmM), mb);
                oceanCol = mix(reliefOceanColor(ts.bathy, ts.shelf, mA),
                               reliefOceanColor(ts.bathy, ts.shelf, mB), mb);
            } else {
                int activeM = cA ? mA : mB;
                landCol  = reliefLandColor(ts.elev, ts.aridity, latAbsDeg, activeM, warmM);
                oceanCol = reliefOceanColor(ts.bathy, ts.shelf, activeM);
            }
            float3 rAlbedo = mix(oceanCol, landCol, landMask);

            // Crisp Anti-Aliased Topographic Contour Lines (주곡선 + 계곡선 등고선 & 수심 등심선)
            float cStr = wRelief;
            float eMinor = ts.elev * 16.0;
            float fwMinor = max(0.0005, fwidth(eMinor));
            float dMinor = abs(fract(eMinor + 0.5) - 0.5) / fwMinor;
            float lodMinor = 1.0 - smoothstep(0.30, 0.68, fwMinor);
            float minorLine = (1.0 - smoothstep(0.45, 1.35, dMinor)) * lodMinor * smoothstep(0.05, 0.14, ts.elev) * landMask;

            float eMajor = ts.elev * 4.0;
            float fwMajor = max(0.0005, fwidth(eMajor));
            float dMajor = abs(fract(eMajor + 0.5) - 0.5) / fwMajor;
            float lodMajor = 1.0 - smoothstep(0.38, 0.78, fwMajor);
            float majorLine = (1.0 - smoothstep(0.55, 1.55, dMajor)) * lodMajor * smoothstep(0.18, 0.28, ts.elev) * landMask;

            float bStep = ts.bathy * 5.0;
            float fwBathy = max(0.0005, fwidth(bStep));
            float dBathy = abs(fract(bStep + 0.5) - 0.5) / fwBathy;
            float lodBathy = 1.0 - smoothstep(0.32, 0.72, fwBathy);
            float bathyLine = (1.0 - smoothstep(0.45, 1.40, dBathy)) * lodBathy * (1.0 - landMask) * smoothstep(0.05, 0.18, ts.bathy);

            float shoreDist = abs(ts.land - 0.50) / max(0.004, fwidth(ts.land));
            float shoreLine = 1.0 - smoothstep(0.45, 1.45, shoreDist);

            float3 contourInk = float3(0.15, 0.11, 0.08);
            float3 bathyInk   = float3(0.48, 0.78, 0.92);
            rAlbedo = mix(rAlbedo, contourInk, minorLine * 0.21 * cStr);
            rAlbedo = mix(rAlbedo, contourInk, majorLine * 0.38 * cStr);
            rAlbedo = mix(rAlbedo, bathyInk,   bathyLine * 0.18 * cStr);
            rAlbedo = mix(rAlbedo, float3(0.07, 0.16, 0.24), shoreLine * 0.54);

            colAccum += rAlbedo * wRelief;
            seaAccum += (1.0 - landMask) * wRelief;
            nAccum   += rN * wRelief;
        }

        albedo = colAccum / styleNorm;
        isSea  = seaAccum / styleNorm;
        Nshade = normalize(nAccum / styleNorm);

        // Future Climate Scenario visual clarity: highlight newly inundated coastal basins (Warming)
        // and newly emerged continental-shelf land bridges (Ice Age) + subtle old coastline ghost!
        if (u.climateParams.w > 0.01 && u.terrainParams.w > 0.1 && (wCurved > 0.01 || wRelief > 0.01)) {
            constexpr sampler linSampP(s_address::repeat, t_address::clamp_to_edge, filter::linear);
            float origLand = presentTex.sample(linSampP, in.uv, level(0)).r;
            float sl = u.climateParams.x;
            float curLand = smoothstep(0.46, 0.54, ts.land);
            if (sl > 0.005) {
                float flooded = clamp(smoothstep(0.46, 0.54, origLand) - curLand, 0.0, 1.0);
                // Crisp submerged turquoise-cyan highlight + delicate original present shoreline reference!
                float origShoreDist = abs(origLand - 0.50) / max(0.004, fwidth(origLand));
                float origShore = (1.0 - smoothstep(0.45, 1.35, origShoreDist)) * (1.0 - curLand);
                albedo = mix(albedo, float3(0.16, 0.64, 0.84), flooded * 0.42);
                albedo = mix(albedo, float3(0.95, 0.52, 0.36), origShore * 0.48 * smoothstep(0.05, 0.35, sl));
            } else if (sl < -0.005) {
                float emerged = clamp(curLand - smoothstep(0.46, 0.54, origLand), 0.0, 1.0);
                // Pale olive-ochre dry continental shelf steppe (Yellow Sea, Doggerland, Beringia, Sundaland, Sahul!)
                float3 steppeTint = float3(0.66, 0.68, 0.46);
                albedo = mix(albedo, steppeTint, emerged * 0.54);
            }
        }
    }

    // ========================================================================
    // NON-CONTINENTAL PLANETARY TRANSFORMS (Smoothly Cooling Hadean / Scorching Red Giant)
    // ========================================================================
    if (w2 > 0.001) {
        // Hadean Proto-Earth: dark basaltic crust + molten magma fissures that narrow & cool smoothly into Archean oceans!
        float n = fbm4(localP * 3.8 + float3(0.0, u.params2.w * 0.012, 0.0));
        float ridge = 1.0 - abs(snoise3(localP * 6.2 + float3(n * 0.8)));
        float coolEdge = mix(0.90, 0.76, w2);
        float lava = smoothstep(coolEdge, 0.97, ridge);
        float3 hadAlbedo = mix(float3(0.16, 0.12, 0.13), float3(0.32, 0.20, 0.16), smoothstep(-0.3, 0.5, n));
        float3 hadEmiss  = mix(float3(0.95, 0.28, 0.04), float3(1.0, 0.82, 0.28), lava) * lava * 1.45;
        if (contWeight <= 0.001) {
            albedo = hadAlbedo;
            emissive = hadEmiss;
            isSea = 0.0;
        } else {
            albedo   = mix(albedo, hadAlbedo, w2);
            emissive = mix(emissive, hadEmiss, w2);
            isSea   *= (1.0 - w2);
            Nshade   = normalize(mix(Nshade, N, w2));
        }
    }

    if (w8 > 0.001) {
        // Red Giant Sun phase (+1.60 .. +5.0 Ga): scorched crimson-bronze crust -> solar engulfment & molten magma remelt (+3.2..+5.0 Ga)!
        float engulf = smoothstep(3.15, 4.95, u.cosmic.z);
        float cont = fbm4(localP * 3.2);
        float3 scorchedAlbedo = mix(float3(0.32, 0.15, 0.11), float3(0.78, 0.42, 0.19), smoothstep(-0.35, 0.45, cont));
        float3 charAlbedo = mix(float3(0.14, 0.08, 0.08), float3(0.36, 0.15, 0.10), smoothstep(-0.3, 0.5, cont));
        float3 rgAlbedo = mix(scorchedAlbedo, charAlbedo, engulf * 0.80);

        float heat = smoothstep(-0.05, 0.95, dot(N, L));
        float3 rgEmiss = float3(0.58, 0.16, 0.04) * heat * mix(0.45, 0.95, engulf);
        if (engulf > 0.005) {
            float crack = 1.0 - abs(snoise3(localP * 5.8 + float3(cont * 0.75, u.params2.w * 0.015, 0.0)));
            float meltThresh = mix(0.92, 0.56, engulf * (0.65 + 0.35 * heat));
            float magma = smoothstep(meltThresh, 0.97, crack) * engulf;
            float3 lavaCol = mix(float3(0.96, 0.24, 0.03), float3(1.00, 0.86, 0.34), magma) * magma * 1.65;
            rgEmiss += lavaCol;
        }
        if (contWeight <= 0.001) {
            albedo = rgAlbedo;
            emissive = rgEmiss;
            isSea = 0.0;
        } else {
            albedo   = mix(albedo, rgAlbedo, w8);
            emissive = mix(emissive, rgEmiss, w8);
            isSea   *= (1.0 - w8);
            Nshade   = normalize(mix(Nshade, N, w8));
        }
    }

    // ========================================================================
    // PHYSICAL POLAR-TO-EQUATOR SNOWBALL EARTH GLACIATION (snowWeight 0..1)
    // ========================================================================
    float iceMask = 0.0;
    if (snowW > 0.001) {
        float iceNoise = snoise3(localP * 4.2) * 0.14 + snoise3(localP * 11.0) * 0.05;
        float latDist = abs(localP.y) + iceNoise;
        // Advances seamlessly from both poles (latDist ~ 1) down to equator (latDist ~ 0), and retreats in reverse!
        float iceThresh = mix(1.22, -0.25, snowW);
        iceMask = smoothstep(iceThresh - 0.16, iceThresh + 0.14, latDist) * smoothstep(0.0, 0.12, snowW);
        if (iceMask > 0.001) {
            float ice = fbm4(localP * 3.5);
            float cracks = 1.0 - abs(snoise3(localP * 8.5));
            float rift = smoothstep(0.86, 0.97, cracks);
            float3 iceAlbedo = mix(float3(0.84, 0.93, 0.98), float3(0.98, 0.99, 1.0), smoothstep(-0.3, 0.4, ice));
            iceAlbedo = mix(iceAlbedo, float3(0.56, 0.80, 0.94), rift * 0.65);
            albedo   = mix(albedo, iceAlbedo, iceMask);
            emissive *= (1.0 - iceMask);
            isSea    = mix(isSea, 0.65, iceMask);
            Nshade   = normalize(mix(Nshade, N, iceMask * 0.72));
        }
    }

    // ========================================================================
    // FUTURE ICE AGE ASYMMETRIC CONTINENTAL ICE SHEETS (Laurentide / Fennoscandian / Patagonian / Antarctica)
    // ========================================================================
    if (u.climateParams.z > 0.002 && u.terrainParams.w > 0.1) {
        float iceAgeI = u.climateParams.z;
        float elevHint = (u.climateParams.w > 0.01) ? max(0.0, (presentTex.sample(sampler(s_address::repeat, t_address::clamp_to_edge, filter::linear), in.uv, level(0)).g - 0.50) * 2.0) : 0.0;
        float gIce = futureGlacialIceSheet(localP, elevHint, iceAgeI);
        if (gIce > 0.002) {
            float flow = fbm4(localP * 4.5);
            float crevasse = 1.0 - abs(snoise3(localP * 11.5));
            float ridgeIce = smoothstep(0.84, 0.97, crevasse);
            float3 domeCol = mix(float3(0.84, 0.92, 0.98), float3(0.97, 0.99, 1.0), smoothstep(-0.3, 0.45, flow));
            domeCol = mix(domeCol, float3(0.62, 0.82, 0.95), ridgeIce * 0.42);
            albedo = mix(albedo, domeCol, gIce);
            isSea = mix(isSea, 0.52, gIce);
            Nshade = normalize(mix(Nshade, N, gIce * 0.65));
            iceMask = max(iceMask, gIce);
        }
    }

    // Museum-exhibit soft wrap shading (smoothly weighted by wRelief and Red Giant heat w8)
    float reliefFactor = wRelief * contWeight * (1.0 - iceMask * 0.65);
    float ndotlGeom = dot(N, L);
    float ndotl = dot(Nshade, L);
    float wrap = mix(smoothstep(-0.42, 1.0, ndotl), smoothstep(-0.34, 1.0, ndotl), reliefFactor);
    float3 shadowTint = mix(float3(0.70, 0.74, 0.82), float3(0.56, 0.63, 0.74), reliefFactor);
    float3 sunTint    = mix(float3(1.04, 1.03, 1.00), float3(1.12, 1.09, 1.04), reliefFactor);
    float3 lit = mix(shadowTint, sunTint, wrap);
    if (w8 > 0.001) {
        float3 rgLit = mix(float3(0.38, 0.24, 0.28), float3(1.25, 0.76, 0.56), wrap);
        lit = mix(lit, rgLit, w8);
    }
    float term = exp(-pow((ndotlGeom + 0.04) / 0.24, 2.0));
    lit += float3(0.055, 0.025, 0.005) * term * u.params2.x;

    float3 col = albedo * lit + emissive;

    // Glazed enamel / specular ocean sheen
    float3 H = normalize(L + V);
    float specPow = mix(40.0, 54.0, wRelief);
    float specAmt = mix(0.11, 0.18, wRelief);
    float spec = pow(max(dot(Nshade, H), 0.0), specPow) * smoothstep(-0.05, 0.35, ndotlGeom);
    col += float3(1.0, 0.99, 0.96) * spec * specAmt * isSea;

    // Projected soft cloud shadow on globe surface (smoothly muted over Hadean magma & Red Giant!)
    float cloudCov = u.params.z;
    float cloudShadowWeight = (1.0 - w2) * (1.0 - w8) * (1.0 - iceMask * 0.55);
    if (cloudCov > 0.001 && ndotlGeom > -0.15 && cloudShadowWeight > 0.01) {
        float3 localSun = normalize((u.invModel * float4(L, 0.0)).xyz);
        float3 sunTang = localSun - localP * dot(localSun, localP);
        float3 shadowP = normalize(localP + sunTang * 0.020);
        float sh = samplePlanetaryClouds(shadowP, u.sunDir.w, cloudCov, false);
        float sunFade = smoothstep(-0.15, 0.25, ndotlGeom);
        col = mix(col, col * float3(0.84, 0.89, 0.95), sh * 0.20 * sunFade * cloudShadowWeight);
    }

    // Smoothly blended atmospheric limb perspective
    float fresnel = pow(1.0 - ndotv, 3.4);
    float warmLimb = clamp(w2 + w8, 0.0, 1.0);
    float3 limbDay = float3(0.46, 0.76, 0.98);
    limbDay = mix(limbDay, float3(0.86, 0.74, 0.46), w3);
    limbDay = mix(limbDay, float3(1.00, 0.48, 0.22), warmLimb);
    float3 limbDusk = float3(0.95, 0.56, 0.34);
    float3 limbCol = mix(limbDusk, limbDay, smoothstep(-0.20, 0.35, ndotlGeom));
    float limbVis = smoothstep(-0.35, 0.20, ndotlGeom) * 0.42 + 0.08;
    col = mix(col, limbCol, fresnel * limbVis * u.params2.x);

    return float4(col, clamp(1.0 - w1, 0.0, 1.0));
}

// ============================================================================
// 3. Floating Volumetric-Lit Planetary Clouds Shader (r = 1.016 + relief clearance)
// ============================================================================

struct CloudOut {
    float4 position [[position]];
    float3 worldPos;
    float3 localPos;
    float3 worldNormal;
};

vertex CloudOut cloudVert(SphereVertex v [[stage_in]], constant Uniforms& u [[buffer(1)]]) {
    CloudOut out;
    float cloudR = 1.016 + u.phaseBlend.w * 0.92;
    float3 p = v.position * cloudR;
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
    float w1 = moodWeight(1, u);
    float w2 = moodWeight(2, u);
    float w8 = moodWeight(8, u);
    float snowW = u.phaseBlend.y;
    float cloudPresence = (1.0 - w1) * (1.0 - w8);
    if (cloudPresence <= 0.002) discard_fragment();

    float cov = u.params.z * mix(1.0, 0.55, w2) * mix(1.0, 0.45, snowW) * cloudPresence;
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
    half sunLit = half(exp(-dSun * 1.15));
    half ridge = half(clamp((density - dSun) * 1.6 + 0.5, 0.0, 1.0));

    float cosTheta = dot(-V, L);
    half silver = half(hgPhase(cosTheta, 0.68) * 0.28);

    half dayMask = half(smoothstep(-0.22, 0.30, ndotl));
    half duskMask = half(exp(-pow((ndotl + 0.02) / 0.24, 2.0)));
    half hw2 = half(w2);
    half3 cTop    = mix(half3(1.00h, 0.999h, 0.994h), half3(1.0h, 0.86h, 0.72h), hw2);
    half3 cShadow = mix(half3(0.84h, 0.90h, 0.97h),   half3(0.58h, 0.44h, 0.42h), hw2);
    half3 cDusk   = half3(1.00h, 0.84h, 0.68h);
    half3 cNight  = half3(0.62h, 0.72h, 0.86h);

    half3 dayCol = mix(cShadow, cTop, clamp(sunLit * 0.65h + ridge * 0.45h, 0.0h, 1.0h));
    half3 cloudCol = mix(cNight, dayCol, dayMask);
    cloudCol = mix(cloudCol, cDusk, duskMask * 0.38h * half(u.params2.x));
    cloudCol = min(half3(1.0h), cloudCol + half3(1.0h, 0.97h, 0.92h) * silver * half(smoothstep(-0.1, 0.5, ndotl)));

    half limbFade = half(smoothstep(0.02, 0.22, ndotv));
    half alpha = clamp(half(density * mix(0.76, 0.88, cov) * cloudPresence) * limbFade, 0.0h, 0.88h);
    return float4(float3(cloudCol), float(alpha));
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

inline float3 moodBetaRBase(int mood) {
    if (mood == 2 || mood == 8) return float3(4.80, 1.65, 0.65); // Hadean / Red Giant crimson-amber
    if (mood == 3) return float3(2.80, 2.35, 1.45);              // Archean golden-methane
    if (mood == 7) return float3(2.10, 2.50, 3.80);              // Future hazy warm sky
    return float3(0.98, 2.28, 5.60);                             // Oxygenated blue Rayleigh sky
}

inline float3 moodHaloTint(int mood) {
    if (mood == 2 || mood == 8) return float3(0.95, 0.46, 0.22);
    if (mood == 3) return float3(0.86, 0.74, 0.46);
    return float3(0.32, 0.72, 0.98);
}

fragment float4 atmoFrag(AtmoOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    int mA = int(round(u.cosmic.x));
    int mB = int(round(u.cosmic.y));
    float mb = u.phaseBlend.x;
    float w1 = moodWeight(1, u);
    float strength = u.params2.x * u.cosmicZoom.w * (1.0 - w1);
    if (strength <= 0.001) discard_fragment();

    float sc = max(0.05, length(u.model[0].xyz));
    const float R0 = 1.000 * sc;
    const float R1 = 1.072 * sc;
    const float HR = 0.0165 * sc;
    const float HM = 0.0062 * sc;
    float3 betaR = mix(moodBetaRBase(mA), moodBetaRBase(mB), mb) / sc;
    if (u.climateParams.w > 0.005) {
        betaR = mix(betaR, float3(2.05, 2.35, 4.10) / sc, u.climateParams.y * 0.45); // Global Warming warm amber haze
        betaR = mix(betaR, float3(0.76, 2.45, 6.20) / sc, u.climateParams.z * 0.38); // Glacial crisp blue-white sky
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
    float3 lightHaloCol = mix(col, mix(moodHaloTint(mA), moodHaloTint(mB), mb), 0.30);
    float3 finalCol = mix(lightHaloCol, col * 1.18, darkAmt);

    return float4(finalCol, clamp(alphaBase * strength, 0.0, 0.94));
}

// ============================================================================
// 5. Crisp Vector Lines (Coastlines, Graticule, Borders, Drift Tracks)
// ============================================================================

struct LineOut {
    float4 position [[position]];
};

vertex LineOut lineVert(LineVertex v [[stage_in]],
                        constant Uniforms& u [[buffer(1)]],
                        texture2d<float> texA [[texture(0)]],
                        texture2d<float> texB [[texture(1)]],
                        texture2d<float> presentTex [[texture(2)]]) {
    LineOut out;
    float3 pos = v.position;
    if (u.phaseBlend.w > 0.0001) {
        float3 unitP = normalize(pos);
        float h = sampleVertexElevation(uvFromUnitDir(unitP), unitP, u, texA, texB, presentTex);
        pos = pos * (1.0 + h * u.phaseBlend.w + 0.0018);
    }
    out.position = u.mvp * float4(pos, 1.0);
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

vertex DotOut dotVert(DotVertex v [[stage_in]],
                      constant Uniforms& u [[buffer(1)]],
                      texture2d<float> texA [[texture(0)]],
                      texture2d<float> texB [[texture(1)]],
                      texture2d<float> presentTex [[texture(2)]]) {
    DotOut out;
    float3 pos = v.position;
    if (u.phaseBlend.w > 0.0001) {
        float3 unitP = normalize(pos);
        float h = sampleVertexElevation(uvFromUnitDir(unitP), unitP, u, texA, texB, presentTex);
        pos = pos * (1.0 + h * u.phaseBlend.w + 0.0022);
    }
    float4 wp = u.model * float4(pos, 1.0);
    float3 n = normalize((u.model * float4(normalize(pos), 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float facing = dot(n, toCam);
    float capFade = u.phaseBlend.z * (1.0 - smoothstep(0.05, 0.16, u.cosmicZoom.x));
    out.vis = smoothstep(0.02, 0.10, facing) * capFade;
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
                        constant FlagInstance* instances [[buffer(2)]],
                        texture2d<float> texA [[texture(0)]],
                        texture2d<float> texB [[texture(1)]],
                        texture2d<float> presentTex [[texture(2)]]) {
    FlagInstance inst = instances[iid];
    float3 pos = inst.position;
    if (u.phaseBlend.w > 0.0001) {
        float3 unitP = normalize(pos);
        float h = sampleVertexElevation(uvFromUnitDir(unitP), unitP, u, texA, texB, presentTex);
        pos = pos * (1.0 + h * u.phaseBlend.w + 0.0022);
    }
    float4 wp = u.model * float4(pos, 1.0);
    float3 n = normalize((u.model * float4(normalize(pos), 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float capFade = u.phaseBlend.z * (1.0 - smoothstep(0.05, 0.16, u.cosmicZoom.x));
    float vis = smoothstep(0.06, 0.14, dot(n, toCam)) * capFade;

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

    // Smooth near-camera fade prevents giant overlapping point-sprite fill-rate spikes during fly-throughs!
    float nearFade = smoothstep(0.45, 1.55, clip.w);
    float alpha = obj.colorA.w * nearFade;
    out.alpha = alpha;
    out.color = v.color * obj.colorA.rgb;
    out.kind = v.kind;

    if (alpha < 0.004 || clip.w <= 0.1) {
        out.pointSize = 0.0;
        return out;
    }

    float depth = max(0.55, clip.w);
    float pixelRatio = u.cameraPos.w;
    float scaleBoost = max(0.45, obj.extra.z);
    int k = int(round(v.kind));
    float maxPt = (k == 1) ? 38.0 : ((k == 3) ? 26.0 : 14.0);
    float sz = (v.size * scaleBoost * pixelRatio * 5.0) / depth;
    out.pointSize = clamp(sz, 1.15 * pixelRatio, maxPt * pixelRatio);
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
    float4 clip = obj.mvp * float4(v.position, 1.0);
    out.position = clip;
    float nearFade = smoothstep(0.30, 1.25, clip.w);
    out.color = float4(v.color.rgb * obj.colorA.rgb, v.color.a * obj.colorA.w * nearFade);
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
            float genesis = obj.extra.y;
            if (genesis > 0.5) {
                // Hadean Proto-Earth (outer fade-out speck matching globeFrag mood == 2)
                float n = fbm4(lp * 3.8 + float3(0.0, t * 0.012, 0.0));
                float ridge = 1.0 - abs(snoise3(lp * 6.2 + float3(n * 0.8)));
                float lava = smoothstep(0.76, 0.96, ridge);
                albedo = mix(float3(0.16, 0.12, 0.13), float3(0.32, 0.20, 0.16), smoothstep(-0.3, 0.5, n));
                float3 emiss = mix(float3(0.95, 0.28, 0.04), float3(1.0, 0.82, 0.28), lava) * lava * 1.45;
                limbGlow = emiss + float3(1.0, 0.48, 0.22) * pow(1.0 - ndotv, 2.8) * 0.55;
            } else {
                // Earth — Pale Blue Dot with oceans, golden land, swirling clouds & sapphire Fresnel limb
                float cont = fbm4(lp * 3.1 + float3(0.7, 0.2, -1.1));
                float land = smoothstep(0.08, 0.14, cont);
                float cld = smoothstep(0.12, 0.42, fbm2(lp * 5.2 + float3(t * 0.04, 0.0, 0.0)));
                albedo = mix(float3(0.14, 0.56, 0.86), float3(0.86, 0.78, 0.32), land);
                albedo = mix(albedo, float3(0.98, 0.99, 1.0), cld * 0.62);
                limbGlow = float3(0.36, 0.82, 1.0) * pow(1.0 - ndotv, 2.6) * 0.85;
            }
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

// ============================================================================
// 11. 3D Geodesic Human Lineage Migration Ribbons & Haplogroup Node Beacons
// ============================================================================

struct LineageRibbonVertex {
    float3 position   [[attribute(0)]];
    float4 color      [[attribute(1)]];
    float4 uvProgress [[attribute(2)]]; // x=across(-1..1), y=along(0..1), z=ageKya, w=flags(0=glb,1=glbDash,2=fam,3=famDash)
};

struct LineageRibbonOut {
    float4 position   [[position]];
    float4 color;
    float4 uvProgress;
    float  vis;
};

vertex LineageRibbonOut lineageRibbonVert(LineageRibbonVertex v [[stage_in]],
                                          constant Uniforms& u [[buffer(1)]],
                                          constant float4& lineageParams [[buffer(2)]], // x=timeKya, y=animTime, z=masterAlpha, w=pixelScale
                                          texture2d<float> texA [[texture(0)]],
                                          texture2d<float> texB [[texture(1)]],
                                          texture2d<float> presentTex [[texture(2)]]) {
    LineageRibbonOut out;
    float3 pos = v.position;
    float3 unitP = normalize(pos);
    if (u.phaseBlend.w > 0.0001) {
        float h = sampleVertexElevation(uvFromUnitDir(unitP), unitP, u, texA, texB, presentTex);
        pos = pos * (1.0 + h * u.phaseBlend.w);
    }
    float4 wp = u.model * float4(pos, 1.0);
    float3 n = normalize((u.model * float4(unitP, 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float facing = dot(n, toCam);
    out.position = u.viewProj * wp;
    out.color = v.color;
    out.uvProgress = v.uvProgress;
    out.vis = smoothstep(-0.04, 0.12, facing) * lineageParams.z;
    return out;
}

fragment float4 lineageRibbonFrag(LineageRibbonOut in [[stage_in]],
                                  constant float4& lineageParams [[buffer(1)]]) {
    if (in.vis < 0.005) discard_fragment();

    float timeKya  = lineageParams.x;
    float animTime = lineageParams.y;
    float across   = abs(in.uvProgress.x);
    float along    = in.uvProgress.y;
    float vAge     = in.uvProgress.z;
    int   flags    = int(round(in.uvProgress.w));
    bool  isDashed = (flags == 1 || flags == 3);
    bool  isFamily = (flags == 2 || flags == 3);

    // Smooth temporal reveal: older (higher kya) appears first as time advances from 300 -> 0 kya
    float reveal = smoothstep(timeKya - 2.2, timeKya + 1.0, vAge);
    if (reveal < 0.005) discard_fragment();

    // Dashed pattern for uncertain / debated corridors (Sinai, O-F8 Korean arrival, Y1 southward)
    float dashMask = 1.0;
    if (isDashed) {
        float phase = fract(along * 11.0 - animTime * 0.22);
        dashMask = smoothstep(0.08, 0.16, phase) * (1.0 - smoothstep(0.64, 0.72, phase));
        if (dashMask < 0.02) discard_fragment();
    }

    // Crisp anti-aliased ribbon silhouette: dark contrast casing + vibrant core + luminous directional chevrons
    float outerEdge = 1.0 - smoothstep(0.76, 1.00, across);
    float innerBody = 1.0 - smoothstep(0.46, 0.70, across);
    float centerBeam = 1.0 - smoothstep(0.0, 0.26, across);

    // Sleek analytical forward-pointing chevrons (>>>) gliding along migration direction!
    float pulseFreq = isFamily ? 6.5 : 4.5;
    float pulseSpeed = isFamily ? 0.55 : 0.36;
    float chevronCoord = fract(along * pulseFreq - animTime * pulseSpeed + across * 0.34);
    float chevron = smoothstep(0.64, 0.90, chevronCoord) * (1.0 - smoothstep(0.90, 0.98, chevronCoord));

    // Active leading migration wavefront glow when scrubbing/playing in the past
    float frontDist = abs(vAge - timeKya);
    float frontier = (timeKya > 0.6) ? exp(-frontDist * frontDist * 0.32) : 0.0;

    float3 casingCol = float3(0.04, 0.07, 0.13);
    float3 baseCol = in.color.rgb;
    float3 col = mix(casingCol, baseCol, innerBody);
    col = mix(col, mix(baseCol, float3(1.0), 0.72), centerBeam * (isFamily ? 0.42 : 0.22));
    col += mix(baseCol, float3(1.0, 0.98, 0.90), 0.78) * chevron * innerBody * (isFamily ? 0.55 : 0.30);
    col = mix(col, float3(1.0, 0.95, 0.76), frontier * 0.85);

    float alpha = outerEdge * in.color.a * reveal * dashMask * in.vis;
    // Slight casing opacity boost so family routes stay vivid over white LGM ice sheets
    if (isFamily) alpha = clamp(alpha * 1.10, 0.0, 0.98);
    if (alpha < 0.006) discard_fragment();
    return float4(col, alpha);
}

struct LineageNodeVertex {
    float3 position [[attribute(0)]];
    float4 color    [[attribute(1)]];
    float4 meta     [[attribute(2)]]; // x=pointSizePt, y=ageKya, z=kind(0=glb,1=fam,2=star,3=archaic), w=selected
};

struct LineageNodeOut {
    float4 position  [[position]];
    float  pointSize [[point_size]];
    float4 color;
    float4 meta;
    float  vis;
};

vertex LineageNodeOut lineageNodeVert(LineageNodeVertex v [[stage_in]],
                                      constant Uniforms& u [[buffer(1)]],
                                      constant float4& lineageParams [[buffer(2)]],
                                      texture2d<float> texA [[texture(0)]],
                                      texture2d<float> texB [[texture(1)]],
                                      texture2d<float> presentTex [[texture(2)]]) {
    LineageNodeOut out;
    float3 pos = v.position;
    float3 unitP = normalize(pos);
    if (u.phaseBlend.w > 0.0001) {
        float h = sampleVertexElevation(uvFromUnitDir(unitP), unitP, u, texA, texB, presentTex);
        pos = pos * (1.0 + h * u.phaseBlend.w + 0.003);
    }
    float4 wp = u.model * float4(pos, 1.0);
    float3 n = normalize((u.model * float4(unitP, 0.0)).xyz);
    float3 toCam = normalize(u.cameraPos.xyz - wp.xyz);
    float facing = dot(n, toCam);

    float timeKya = lineageParams.x;
    float reveal = smoothstep(timeKya - 2.0, timeKya + 1.0, v.meta.y);
    float vis = smoothstep(0.04, 0.16, facing) * lineageParams.z * reveal;

    out.position = u.viewProj * wp;
    out.color = v.color;
    out.meta = v.meta;
    out.vis = vis;
    float pxScale = max(1.0, lineageParams.w);
    out.pointSize = (vis > 0.01) ? (v.meta.x * pxScale) : 0.0;
    return out;
}

fragment float4 lineageNodeFrag(LineageNodeOut in [[stage_in]],
                                constant float4& lineageParams [[buffer(1)]],
                                float2 pc [[point_coord]]) {
    if (in.vis < 0.01) discard_fragment();
    float2 p = pc * 2.0 - 1.0; // -1..+1
    float r = length(p);
    if (r > 1.0) discard_fragment();

    float animTime = lineageParams.y;
    int kind = int(round(in.meta.z));
    bool selected = (in.meta.w > 0.5);

    if (kind == 2) {
        // Crisp 5-Pointed Golden Convergence Star SDF (★ 오늘 · 서울)
        float2 sp = float2(p.x, -p.y); // +y up
        const float2 k1 = float2(0.809016994375, -0.587785252292);
        const float2 k2 = float2(-k1.x, k1.y);
        sp.x = abs(sp.x);
        sp -= 2.0 * max(dot(k1, sp), 0.0) * k1;
        sp -= 2.0 * max(dot(k2, sp), 0.0) * k2;
        sp.x = abs(sp.x);
        sp.y -= 0.74; // outer star tip radius
        float2 ba = 0.44 * float2(-k1.y, k1.x) - float2(0.0, 1.0);
        float h = clamp(dot(sp, ba) / dot(ba, ba), 0.0, 0.74);
        float starDist = length(sp - ba * h) * sign(sp.y * ba.x - sp.x * ba.y);

        float starFill   = 1.0 - smoothstep(-0.02, 0.04, starDist);
        float starBorder = 1.0 - smoothstep(0.04, 0.11, starDist);
        float halo = exp(-r * r * 3.4) * (0.58 + 0.18 * sin(animTime * 3.0));
        float3 col = mix(float3(0.07, 0.08, 0.14), float3(1.0, 0.84, 0.18), starFill);
        col = mix(col, float3(1.0, 0.99, 0.90), smoothstep(0.32, 0.0, r) * starFill);
        col += float3(1.0, 0.78, 0.15) * halo * 0.72;
        float alpha = clamp(max(starBorder, halo) * in.vis, 0.0, 1.0);
        if (alpha < 0.01) discard_fragment();
        return float4(col, alpha);
    }

    if (kind == 3) {
        // Archaic Hominin Admixture Diamond Beacon (Neanderthal / Denisovan)
        float md = abs(p.x) + abs(p.y);
        float outer = 1.0 - smoothstep(0.68, 0.84, md);
        float inner = 1.0 - smoothstep(0.46, 0.58, md);
        float core  = 1.0 - smoothstep(0.18, 0.28, md);
        float3 col = mix(float3(0.05, 0.07, 0.12), float3(1.0, 0.94, 0.84), outer);
        col = mix(col, in.color.rgb, inner);
        col = mix(col, float3(1.0), core * 0.8);
        float alpha = outer * in.color.a * in.vis;
        if (alpha < 0.01) discard_fragment();
        return float4(col, alpha);
    }

    // Standard & Family Circular Ring Beacons with Animated Selection Pulse
    float pulseR = fract(animTime * 0.55);
    float pulseRing = (selected || kind == 1)
        ? (1.0 - smoothstep(0.0, 0.12, abs(r - (0.48 + pulseR * 0.46)))) * (1.0 - pulseR) * (selected ? 0.85 : 0.35)
        : 0.0;

    float darkBorder = 1.0 - smoothstep(0.56, 0.68, r);
    float whiteRing  = 1.0 - smoothstep(0.44, 0.54, r);
    float colorCore  = 1.0 - smoothstep(0.30, 0.38, r);
    float glossDot   = 1.0 - smoothstep(0.0, 0.16, length(p - float2(-0.10, -0.10)));

    float3 col = mix(float3(0.04, 0.07, 0.12), float3(0.98, 0.99, 1.0), whiteRing);
    col = mix(col, in.color.rgb, colorCore);
    col = mix(col, float3(1.0), glossDot * 0.55 * colorCore);
    col += in.color.rgb * pulseRing;

    float alpha = clamp(max(darkBorder, pulseRing) * in.color.a * in.vis, 0.0, 1.0);
    if (alpha < 0.01) discard_fragment();
    return float4(col, alpha);
}
