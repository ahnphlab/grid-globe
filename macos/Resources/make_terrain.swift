#!/usr/bin/env swift
import Foundation

// Generates a 1024x512 RGBA8 bit-exact zlib-compressed terrain atlas (present_terrain.bin)
// from maps/world-rect-map.svg (2048x1024 real present-day world coastline quadtree)
// + real-world global orogenic mountain belts, bathymetry, and climate aridity zones.
//
// Channel layout (uint8, 0..255):
//   R = smooth anti-aliased present-day land mask (0.5 = natural curved shoreline)
//   G = elevation & bathymetry (0..127 ocean depth, 128 = sea level, 128..255 elevation up to ~8,850 m)
//   B = continental shelf / coastal bathymetry falloff (255 on land, tapering smoothly offshore)
//   A = aridity / desert biome index (0 = lush/humid, 255 = hyper-arid desert)

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: make_terrain.swift <world-rect-map.svg> <out-present_terrain.bin>\n", stderr)
    exit(1)
}

let svgPath = CommandLine.arguments[1]
let outPath = CommandLine.arguments[2]
let svg = try String(contentsOfFile: svgPath, encoding: .utf8)

// 1. Parse 2048x1024 quadtree rectangles from maps/world-rect-map.svg
let srcW = 2048, srcH = 1024
var raw2k = [UInt8](repeating: 0, count: srcW * srcH)

let bytes = Array(svg.utf8)
let nBytes = bytes.count
var idx = 0

@inline(__always)
func parseInt(_ arr: [UInt8], _ i: inout Int) -> Int {
    var sign = 1
    if i < arr.count && arr[i] == 45 { sign = -1; i += 1 } // '-'
    var v = 0
    while i < arr.count {
        let c = arr[i]
        if c >= 48 && c <= 57 {
            v = v * 10 + Int(c - 48)
            i += 1
        } else {
            break
        }
    }
    return v * sign
}

// Find path d="..."
if let dRange = svg.range(of: "d=\"") {
    idx = svg.utf8.distance(from: svg.startIndex, to: dRange.upperBound)
    while idx < nBytes {
        let ch = bytes[idx]
        if ch == 34 { break } // '"'
        if ch == 77 { // 'M'
            idx += 1
            let x = parseInt(bytes, &idx)
            while idx < nBytes && bytes[idx] == 32 { idx += 1 }
            let y = parseInt(bytes, &idx)
            var w = 1, h = 1
            if idx < nBytes && bytes[idx] == 104 { // 'h'
                idx += 1
                w = parseInt(bytes, &idx)
            }
            if idx < nBytes && bytes[idx] == 118 { // 'v'
                idx += 1
                h = parseInt(bytes, &idx)
            }
            let x0 = max(0, x), x1 = min(srcW, x + w)
            let y0 = max(0, y), y1 = min(srcH, y + h)
            for yy in y0..<y1 {
                let row = yy * srcW
                for xx in x0..<x1 {
                    raw2k[row + xx] = 1
                }
            }
        } else {
            idx += 1
        }
    }
}

// 2. Downsample 2x2 antialiased into 1024x512 + smooth curved coastline filter
let W = 1024, H = 512
var landBase = [Float](repeating: 0, count: W * H)
for y in 0..<H {
    let r0 = (y * 2) * srcW
    let r1 = (y * 2 + 1) * srcW
    for x in 0..<W {
        let c = x * 2
        let sum = Int(raw2k[r0 + c]) + Int(raw2k[r0 + c + 1]) + Int(raw2k[r1 + c]) + Int(raw2k[r1 + c + 1])
        landBase[y * W + x] = Float(sum) * 0.25
    }
}

func blurSeparable(_ src: [Float], W: Int, H: Int, radius: Int, passes: Int) -> [Float] {
    var a = src
    var b = [Float](repeating: 0, count: W * H)
    let inv = 1.0 / Float(2 * radius + 1)
    for _ in 0..<passes {
        // Horizontal (wrapping longitude)
        for y in 0..<H {
            let row = y * W
            var sum: Float = 0
            for dx in -radius...radius {
                sum += a[row + ((dx + W) % W)]
            }
            for x in 0..<W {
                b[row + x] = sum * inv
                let rem = (x - radius + W) % W
                let add = (x + radius + 1) % W
                sum += a[row + add] - a[row + rem]
            }
        }
        // Vertical (clamped poles)
        for x in 0..<W {
            var sum: Float = 0
            for dy in -radius...radius {
                let yy = max(0, min(H - 1, dy))
                sum += b[yy * W + x]
            }
            for y in 0..<H {
                a[y * W + x] = sum * inv
                let rem = max(0, min(H - 1, y - radius))
                let add = max(0, min(H - 1, y + radius + 1))
                sum += b[add * W + x] - b[rem * W + x]
            }
        }
    }
    return a
}

// Gentle 1-pixel smoothing eliminates any 0.35-deg stair-steps while preserving crisp islands & peninsulas!
let smoothLand = blurSeparable(landBase, W: W, H: H, radius: 1, passes: 2)

// 3. Fast 2-pass Chamfer Distance Transforms (inland distance & offshore sea distance)
let INF: Float = 1e6
var distInland = [Float](repeating: INF, count: W * H)
var distSea = [Float](repeating: INF, count: W * H)
for i in 0..<(W * H) {
    if smoothLand[i] >= 0.5 {
        distSea[i] = 0
    } else {
        distInland[i] = 0
    }
}

func chamferDT(_ d: inout [Float], W: Int, H: Int) {
    let d1: Float = 1.0, d2: Float = 1.4142135
    // Forward pass (twice horizontally to handle longitude wrap cleanly)
    for _ in 0..<2 {
        for y in 0..<H {
            let row = y * W
            let up = max(0, y - 1) * W
            for x in 0..<W {
                let xl = (x + W - 1) % W
                let xr = (x + 1) % W
                var v = d[row + x]
                v = min(v, d[row + xl] + d1)
                if y > 0 {
                    v = min(v, d[up + x] + d1)
                    v = min(v, d[up + xl] + d2)
                    v = min(v, d[up + xr] + d2)
                }
                d[row + x] = v
            }
        }
        // Backward pass
        for y in stride(from: H - 1, through: 0, by: -1) {
            let row = y * W
            let dn = min(H - 1, y + 1) * W
            for x in stride(from: W - 1, through: 0, by: -1) {
                let xl = (x + W - 1) % W
                let xr = (x + 1) % W
                var v = d[row + x]
                v = min(v, d[row + xr] + d1)
                if y < H - 1 {
                    v = min(v, d[dn + x] + d1)
                    v = min(v, d[dn + xl] + d2)
                    v = min(v, d[dn + xr] + d2)
                }
                d[row + x] = v
            }
        }
    }
}

chamferDT(&distInland, W: W, H: H)
chamferDT(&distSea, W: W, H: H)

// 4. Deterministic 3D Value/FBM Ridged Noise for natural tectonic spurs & river valleys
@inline(__always)
func hash3(_ x: Int, _ y: Int, _ z: Int) -> Float {
    var n = x &* 374761393 &+ y &* 668265263 &+ z &* 2147483647
    n = (n ^ (n >> 13)) &* 1274126177
    return Float((n ^ (n >> 16)) & 0xFFFF) / 65535.0
}

func vnoise3(_ x: Float, _ y: Float, _ z: Float) -> Float {
    let xi = Int(floor(x)), yi = Int(floor(y)), zi = Int(floor(z))
    let xf = x - Float(xi), yf = y - Float(yi), zf = z - Float(zi)
    let u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf), w = zf * zf * (3 - 2 * zf)
    let c000 = hash3(xi, yi, zi),     c100 = hash3(xi+1, yi, zi)
    let c010 = hash3(xi, yi+1, zi),   c110 = hash3(xi+1, yi+1, zi)
    let c001 = hash3(xi, yi, zi+1),   c101 = hash3(xi+1, yi, zi+1)
    let c011 = hash3(xi, yi+1, zi+1), c111 = hash3(xi+1, yi+1, zi+1)
    let x00 = c000 + (c100 - c000) * u, x10 = c010 + (c110 - c010) * u
    let x01 = c001 + (c101 - c001) * u, x11 = c011 + (c111 - c011) * u
    let y0 = x00 + (x10 - x00) * v,     y1 = x01 + (x11 - x01) * v
    return y0 + (y1 - y0) * w
}

func ridgedFbm(_ sx: Float, _ sy: Float, _ sz: Float) -> Float {
    var sum: Float = 0, amp: Float = 0.55, freq: Float = 1.0
    for _ in 0..<4 {
        let n = vnoise3(sx * freq + 17.3, sy * freq - 9.1, sz * freq + 5.7) * 2.0 - 1.0
        let r = 1.0 - abs(n)
        sum += r * r * amp
        freq *= 2.08
        amp *= 0.48
    }
    return sum
}

// 5. Real-World Geophysical Orogeny, Plateau, Trench & Biome Atlas
struct RidgeSeg {
    let lon0: Float; let lat0: Float
    let lon1: Float; let lat1: Float
    let widthDeg: Float
    let peak: Float
}

struct GeoBlob {
    let lon: Float; let lat: Float
    let rx: Float; let ry: Float
    let strength: Float
}

@inline(__always)
func lonDiff(_ a: Float, _ b: Float) -> Float {
    var d = a - b
    if d > 180 { d -= 360 }
    if d < -180 { d += 360 }
    return d
}

@inline(__always)
func distToSegmentDeg(_ lon: Float, _ lat: Float, _ s: RidgeSeg) -> Float {
    let cosLat = max(0.22, cos(lat * Float.pi / 180.0))
    let dx = lonDiff(s.lon1, s.lon0) * cosLat
    let dy = s.lat1 - s.lat0
    let px = lonDiff(lon, s.lon0) * cosLat
    let py = lat - s.lat0
    let len2 = dx * dx + dy * dy
    let t = len2 > 1e-4 ? max(0, min(1, (px * dx + py * dy) / len2)) : 0
    let cx = px - dx * t
    let cy = py - dy * t
    return sqrt(cx * cx + cy * cy)
}

// Authentic major mountain cordilleras & chains worldwide
let mountainRidges: [RidgeSeg] = [
    // Himalayas, Karakoram, Pamir, Kunlun, Hengduan
    RidgeSeg(lon0: 71, lat0: 36, lon1: 79, lat1: 31, widthDeg: 4.5, peak: 0.96),
    RidgeSeg(lon0: 79, lat0: 31, lon1: 88, lat1: 27.8, widthDeg: 4.2, peak: 1.00),
    RidgeSeg(lon0: 88, lat0: 27.8, lon1: 97, lat1: 29.0, widthDeg: 4.4, peak: 0.94),
    RidgeSeg(lon0: 97, lat0: 29.0, lon1: 102, lat1: 24.5, widthDeg: 3.8, peak: 0.68),
    RidgeSeg(lon0: 74, lat0: 38.5, lon1: 86, lat1: 36.5, widthDeg: 4.0, peak: 0.86),
    RidgeSeg(lon0: 86, lat0: 36.5, lon1: 101, lat1: 35.5, widthDeg: 4.2, peak: 0.80),
    // Tian Shan & Altai
    RidgeSeg(lon0: 70, lat0: 41.0, lon1: 88, lat1: 43.2, widthDeg: 3.6, peak: 0.72),
    RidgeSeg(lon0: 84, lat0: 49.5, lon1: 99, lat1: 46.0, widthDeg: 4.2, peak: 0.58),
    // Hindu Kush, Zagros, Elburz, Caucasus, Anatolian Taurus
    RidgeSeg(lon0: 66, lat0: 34.5, lon1: 73, lat1: 36.5, widthDeg: 3.6, peak: 0.72),
    RidgeSeg(lon0: 44, lat0: 37.5, lon1: 56, lat1: 27.5, widthDeg: 3.6, peak: 0.56),
    RidgeSeg(lon0: 47, lat0: 37.5, lon1: 58, lat1: 36.5, widthDeg: 2.6, peak: 0.52),
    RidgeSeg(lon0: 39, lat0: 43.8, lon1: 49, lat1: 40.8, widthDeg: 2.4, peak: 0.64),
    RidgeSeg(lon0: 28, lat0: 38.0, lon1: 43, lat1: 39.5, widthDeg: 3.4, peak: 0.46),
    // European Alps, Pyrenees, Carpathians, Apennines, Scandinavian Mountains
    RidgeSeg(lon0: 6, lat0: 45.2, lon1: 15.5, lat1: 47.0, widthDeg: 2.4, peak: 0.64),
    RidgeSeg(lon0: -2.0, lat0: 43.0, lon1: 3.0, lat1: 42.5, widthDeg: 1.8, peak: 0.44),
    RidgeSeg(lon0: 19.0, lat0: 49.2, lon1: 26.0, lat1: 45.5, widthDeg: 2.5, peak: 0.36),
    RidgeSeg(lon0: 6.5, lat0: 60.5, lon1: 18.5, lat1: 68.5, widthDeg: 2.8, peak: 0.40),
    // Urals & Eastern Siberian Ranges & Kamchatka
    RidgeSeg(lon0: 59, lat0: 52, lon1: 63, lat1: 67, widthDeg: 2.6, peak: 0.34),
    RidgeSeg(lon0: 126, lat0: 60, lon1: 146, lat1: 68, widthDeg: 4.2, peak: 0.48),
    RidgeSeg(lon0: 156, lat0: 51, lon1: 162, lat1: 60, widthDeg: 2.4, peak: 0.52),
    // Korean Baekdudaegan, Japanese Alps, Taiwan, SE Asia & New Guinea & New Zealand
    RidgeSeg(lon0: 128.0, lat0: 42.0, lon1: 129.0, lat1: 35.5, widthDeg: 1.6, peak: 0.42),
    RidgeSeg(lon0: 136.5, lat0: 35.2, lon1: 140.5, lat1: 38.5, widthDeg: 1.8, peak: 0.52),
    RidgeSeg(lon0: 120.8, lat0: 22.5, lon1: 121.6, lat1: 25.0, widthDeg: 1.2, peak: 0.54),
    RidgeSeg(lon0: 135.5, lat0: -3.5, lon1: 148.0, lat1: -9.0, widthDeg: 2.4, peak: 0.62),
    RidgeSeg(lon0: 167.5, lat0: -45.5, lon1: 173.0, lat1: -41.5, widthDeg: 1.6, peak: 0.54),
    // Andes Cordillera (continuous western South America spine)
    RidgeSeg(lon0: -75.5, lat0: 7.0, lon1: -78.5, lat1: -1.5, widthDeg: 2.6, peak: 0.72),
    RidgeSeg(lon0: -78.5, lat0: -1.5, lon1: -70.5, lat1: -16.0, widthDeg: 3.4, peak: 0.84),
    RidgeSeg(lon0: -70.5, lat0: -16.0, lon1: -67.8, lat1: -23.0, widthDeg: 3.8, peak: 0.88),
    RidgeSeg(lon0: -68.5, lat0: -23.0, lon1: -71.5, lat1: -37.0, widthDeg: 2.8, peak: 0.84),
    RidgeSeg(lon0: -71.5, lat0: -37.0, lon1: -72.0, lat1: -53.5, widthDeg: 2.4, peak: 0.62),
    // North American Rockies, Sierra Nevada, Alaska Range, Sierra Madre, Appalachians
    RidgeSeg(lon0: -152.0, lat0: 62.5, lon1: -138.0, lat1: 60.5, widthDeg: 3.0, peak: 0.72),
    RidgeSeg(lon0: -135.0, lat0: 59.0, lon1: -116.0, lat1: 49.0, widthDeg: 4.0, peak: 0.64),
    RidgeSeg(lon0: -115.0, lat0: 49.0, lon1: -105.5, lat1: 36.5, widthDeg: 4.8, peak: 0.68),
    RidgeSeg(lon0: -122.0, lat0: 46.5, lon1: -118.0, lat1: 35.5, widthDeg: 2.6, peak: 0.58),
    RidgeSeg(lon0: -108.0, lat0: 30.0, lon1: -98.0, lat1: 18.5, widthDeg: 3.4, peak: 0.56),
    RidgeSeg(lon0: -84.0, lat0: 35.0, lon1: -71.0, lat1: 44.5, widthDeg: 2.8, peak: 0.34),
    // Africa: Atlas, Ethiopian Highlands, East African Rift, Drakensberg
    RidgeSeg(lon0: -8.5, lat0: 31.0, lon1: 7.5, lat1: 36.0, widthDeg: 2.4, peak: 0.52),
    RidgeSeg(lon0: 36.5, lat0: 14.5, lon1: 39.5, lat1: 6.0, widthDeg: 3.8, peak: 0.62),
    RidgeSeg(lon0: 35.0, lat0: 4.5, lon1: 34.0, lat1: -12.0, widthDeg: 3.2, peak: 0.52),
    RidgeSeg(lon0: 27.5, lat0: -31.5, lon1: 30.8, lat1: -24.5, widthDeg: 2.5, peak: 0.44),
    // Australia Great Dividing Range & Transantarctic Mountains
    RidgeSeg(lon0: 147.0, lat0: -37.0, lon1: 151.5, lat1: -23.0, widthDeg: 2.5, peak: 0.30),
    RidgeSeg(lon0: 162.0, lat0: -73.0, lon1: -65.0, lat1: -83.0, widthDeg: 4.5, peak: 0.62)
]

// High Plateaus & Continental Ice Domes
let plateaus: [GeoBlob] = [
    GeoBlob(lon: 88, lat: 33.5, rx: 11.5, ry: 4.8, strength: 0.74),  // Tibetan Plateau
    GeoBlob(lon: 54, lat: 32.5, rx: 7.5,  ry: 4.0, strength: 0.34),  // Iranian Plateau
    GeoBlob(lon: 105, lat: 46.0, rx: 12.0, ry: 4.5, strength: 0.28), // Mongolian Plateau
    GeoBlob(lon: -110, lat: 39.5, rx: 6.5, ry: 5.5, strength: 0.36), // Colorado Plateau / Great Basin
    GeoBlob(lon: -68.5, lat: -18.5, rx: 3.5, ry: 4.5, strength: 0.52), // Andean Altiplano
    GeoBlob(lon: -42.0, lat: 72.5, rx: 14.0, ry: 9.0, strength: 0.56), // Greenland Ice Sheet
    GeoBlob(lon: 72.0, lat: -80.5, rx: 65.0, ry: 9.5, strength: 0.64), // East Antarctic Ice Dome
    GeoBlob(lon: -95.0, lat: -81.0, rx: 40.0, ry: 7.0, strength: 0.46), // West Antarctic Ice Sheet
    GeoBlob(lon: 24.0, lat: -22.0, rx: 9.0, ry: 8.0, strength: 0.24),  // Southern African Plateau
    GeoBlob(lon: -46.0, lat: -16.0, rx: 8.5, ry: 6.5, strength: 0.22)  // Brazilian Highlands
]

// Mid-Ocean Ridges (elevated submarine ridges)
let oceanRidges: [RidgeSeg] = [
    RidgeSeg(lon0: -28, lat0: 62, lon1: -32, lat1: 35, widthDeg: 6.5, peak: 0.24), // N Mid-Atlantic Ridge
    RidgeSeg(lon0: -32, lat0: 35, lon1: -44, lat1: 12, widthDeg: 6.5, peak: 0.24),
    RidgeSeg(lon0: -44, lat0: 12, lon1: -14, lat1: -6, widthDeg: 6.5, peak: 0.22),
    RidgeSeg(lon0: -14, lat0: -6, lon1: -13, lat1: -50, widthDeg: 7.0, peak: 0.24), // S Mid-Atlantic Ridge
    RidgeSeg(lon0: -105, lat0: 18, lon1: -114, lat1: -36, widthDeg: 8.0, peak: 0.22), // East Pacific Rise
    RidgeSeg(lon0: 66, lat0: 8, lon1: 72, lat1: -25, widthDeg: 7.0, peak: 0.22) // Central Indian Ridge
]

// Deep Ocean Trenches
let oceanTrenches: [RidgeSeg] = [
    RidgeSeg(lon0: 142, lat0: 11, lon1: 147, lat1: 23, widthDeg: 2.8, peak: 0.34), // Mariana Trench
    RidgeSeg(lon0: 143, lat0: 34, lon1: 156, lat1: 48, widthDeg: 2.8, peak: 0.30), // Japan-Kuril Trench
    RidgeSeg(lon0: -81, lat0: -4, lon1: -72, lat1: -36, widthDeg: 2.6, peak: 0.30), // Peru-Chile Trench
    RidgeSeg(lon0: -172, lat0: -16, lon1: -177, lat1: -35, widthDeg: 2.6, peak: 0.30), // Tonga-Kermadec
    RidgeSeg(lon0: 96, lat0: 2, lon1: 120, lat1: -11, widthDeg: 2.6, peak: 0.26) // Java Trench
]

// Real-World Shallow Continental Shelves (< 130 m depth -> exposed as land bridges during Ice Age!)
let shallowShelves: [GeoBlob] = [
    GeoBlob(lon: 122.8, lat: 34.8,  rx: 5.8,  ry: 5.6, strength: 0.96), // Yellow Sea / Bohai / West Korea Shelf (~44 m avg!)
    GeoBlob(lon: 128.0, lat: 33.0,  rx: 3.6,  ry: 2.8, strength: 0.84), // Korea Strait / East China Sea Shelf
    GeoBlob(lon: 3.0,   lat: 54.0,  rx: 6.2,  ry: 3.8, strength: 0.94), // Doggerland / North Sea Shelf
    GeoBlob(lon: -3.2,  lat: 50.2,  rx: 4.2,  ry: 2.2, strength: 0.88), // English Channel / Celtic Sea
    GeoBlob(lon: -170.0,lat: 62.2,  rx: 14.0, ry: 5.5, strength: 0.96), // Beringia Land Bridge (Alaska side)
    GeoBlob(lon: 175.0, lat: 63.0,  rx: 10.0, ry: 5.0, strength: 0.92), // Beringia Land Bridge (Siberia side)
    GeoBlob(lon: 106.5, lat: 2.5,   rx: 10.5, ry: 9.2, strength: 0.96), // Sundaland (Gulf of Thailand, South China Sea, Java Sea)
    GeoBlob(lon: 135.5, lat: -11.5, rx: 10.5, ry: 5.2, strength: 0.94), // Sahul Shelf (Arafura Sea / Torres Strait)
    GeoBlob(lon: 146.5, lat: -39.5, rx: 3.2,  ry: 2.2, strength: 0.90), // Bass Strait (Australia-Tasmania)
    GeoBlob(lon: 51.5,  lat: 26.8,  rx: 4.5,  ry: 2.8, strength: 0.95), // Persian Gulf
    GeoBlob(lon: 13.8,  lat: 44.2,  rx: 2.4,  ry: 2.2, strength: 0.88), // Northern Adriatic Sea
    GeoBlob(lon: -63.0, lat: -46.0, rx: 5.5,  ry: 7.5, strength: 0.86), // Patagonian Shelf / Falklands
    GeoBlob(lon: -79.5, lat: 25.0,  rx: 5.0,  ry: 4.2, strength: 0.85), // Florida / Bahamas Platform
    GeoBlob(lon: -89.5, lat: 22.0,  rx: 4.5,  ry: 3.0, strength: 0.85), // Campeche / Yucatan Bank
    GeoBlob(lon: -52.0, lat: 46.5,  rx: 6.5,  ry: 4.0, strength: 0.84), // Grand Banks of Newfoundland
    GeoBlob(lon: 135.0, lat: 74.0,  rx: 32.0, ry: 4.5, strength: 0.90), // Laptev & East Siberian Arctic Shelf
    GeoBlob(lon: 68.0,  lat: 72.5,  rx: 16.0, ry: 4.5, strength: 0.82)  // Kara & Barents Shelf
]

// Real-World Low-Lying Alluvial Plains & Coastal Deltas (< 66 m -> progressively inundated during Global Warming!)
let lowlandDeltas: [GeoBlob] = [
    GeoBlob(lon: 126.6, lat: 36.6,  rx: 1.4,  ry: 1.9, strength: 0.82), // West Korea / Incheon / Han River / Honam Lowlands
    GeoBlob(lon: 118.2, lat: 34.8,  rx: 4.2,  ry: 5.0, strength: 0.92), // North China Plain & Yangtze Delta (Shanghai, Tianjin)
    GeoBlob(lon: 113.4, lat: 22.8,  rx: 1.8,  ry: 1.4, strength: 0.85), // Pearl River Delta (Guangzhou / Shenzhen / HK)
    GeoBlob(lon: 140.0, lat: 35.8,  rx: 1.1,  ry: 0.9, strength: 0.82), // Tokyo Bay / Kanto Plain
    GeoBlob(lon: 89.8,  lat: 23.4,  rx: 3.2,  ry: 2.5, strength: 0.96), // Ganges-Brahmaputra Delta (Bangladesh / Dhaka / Kolkata)
    GeoBlob(lon: 100.5, lat: 14.2,  rx: 1.8,  ry: 2.0, strength: 0.92), // Chao Phraya Delta (Bangkok)
    GeoBlob(lon: 105.6, lat: 10.2,  rx: 2.2,  ry: 1.8, strength: 0.94), // Mekong Delta (Ho Chi Minh)
    GeoBlob(lon: 107.0, lat: -5.8,  rx: 3.6,  ry: 1.5, strength: 0.86), // North Java (Jakarta) & East Sumatra
    GeoBlob(lon: 6.2,   lat: 53.0,  rx: 5.5,  ry: 2.4, strength: 0.92), // Netherlands (Amsterdam), Denmark, North German Plain
    GeoBlob(lon: 0.3,   lat: 52.0,  rx: 1.8,  ry: 1.3, strength: 0.82), // East England / London Thames & Fens
    GeoBlob(lon: 11.8,  lat: 45.1,  rx: 1.8,  ry: 0.9, strength: 0.88), // Po Valley & Venice Lagoon
    GeoBlob(lon: 31.1,  lat: 30.9,  rx: 1.8,  ry: 1.2, strength: 0.92), // Nile Delta (Cairo / Alexandria)
    GeoBlob(lon: 46.8,  lat: 31.2,  rx: 2.6,  ry: 2.0, strength: 0.86), // Lower Mesopotamia (Tigris-Euphrates)
    GeoBlob(lon: -81.5, lat: 27.8,  rx: 2.4,  ry: 3.4, strength: 0.96), // Florida Peninsula (Miami)
    GeoBlob(lon: -90.8, lat: 30.8,  rx: 4.2,  ry: 2.6, strength: 0.90), // Mississippi Delta & Gulf Coastal Plain
    GeoBlob(lon: -75.8, lat: 37.8,  rx: 3.2,  ry: 3.6, strength: 0.84), // US Atlantic Coastal Plain (NY / DC / Delmarva)
    GeoBlob(lon: -55.0, lat: -1.5,  rx: 8.0,  ry: 3.2, strength: 0.86), // Lower Amazon Basin
    GeoBlob(lon: -59.0, lat: -34.2, rx: 3.6,  ry: 3.0, strength: 0.84), // Río de la Plata / Pampas (Buenos Aires)
    GeoBlob(lon: 49.5,  lat: 46.5,  rx: 5.5,  ry: 3.2, strength: 0.86), // Caspian Depression
    GeoBlob(lon: 72.0,  lat: 62.5,  rx: 12.0, ry: 6.5, strength: 0.80)  // West Siberian Lowland
]

// Real-World Arid Desert Zones (A channel)
let deserts: [GeoBlob] = [
    GeoBlob(lon: 11.0,  lat: 23.0,  rx: 25.0, ry: 8.5, strength: 1.00), // Sahara
    GeoBlob(lon: 45.5,  lat: 23.5,  rx: 12.0, ry: 8.5, strength: 0.98), // Arabian Desert
    GeoBlob(lon: 62.0,  lat: 31.0,  rx: 11.0, ry: 6.0, strength: 0.82), // Iranian / Thar / Karakum
    GeoBlob(lon: 95.0,  lat: 41.5,  rx: 18.0, ry: 5.5, strength: 0.85), // Taklamakan & Gobi
    GeoBlob(lon: 132.0, lat: -25.0, rx: 15.0, ry: 7.5, strength: 0.92), // Australian Outback
    GeoBlob(lon: -112.0, lat: 32.5, rx: 9.0,  ry: 6.5, strength: 0.78), // Sonoran / Mojave / Chihuahua
    GeoBlob(lon: -70.0, lat: -22.5, rx: 3.5,  ry: 8.0, strength: 0.88), // Atacama
    GeoBlob(lon: 18.0,  lat: -24.5, rx: 6.5,  ry: 6.5, strength: 0.80), // Namib & Kalahari
    GeoBlob(lon: -68.5, lat: -44.0, rx: 5.5,  ry: 7.0, strength: 0.62)  // Patagonian Steppe
]

var rgba = [UInt8](repeating: 0, count: W * H * 4)

for y in 0..<H {
    let lat = 90.0 - (Float(y) + 0.5) / Float(H) * 180.0
    let latRad = lat * Float.pi / 180.0
    let cl = cos(latRad), sl = sin(latRad)

    for x in 0..<W {
        let lon = (Float(x) + 0.5) / Float(W) * 360.0 - 180.0
        let lonRad = lon * Float.pi / 180.0
        let idx = y * W + x

        let sx = cl * sin(lonRad), sy = sl, sz = cl * cos(lonRad)
        let landMask = smoothLand[idx]
        let rNoise = ridgedFbm(sx * 9.5, sy * 9.5, sz * 9.5)
        let fineNoise = ridgedFbm(sx * 24.0 + 3.1, sy * 24.0 - 2.2, sz * 24.0 + 4.7)

        // Shelf channel (B): 1.0 on land, smooth coastal shelf falloff into shallow ocean (~14 px ~ 5 deg)
        let shelf: Float = (landMask >= 0.5) ? 1.0 : exp(-pow(distSea[idx] / 7.2, 1.35))

        // Elevation & Bathymetry channel (G): 0.50 = sea level (128)
        let elevNorm: Float
        if landMask >= 0.48 {
            // Smooth coastal rise so shorelines never step abruptly
            let coastRamp = min(1.0, distInland[idx] / 4.2)
            let basePlain = (0.04 + 0.14 * min(1.0, distInland[idx] / 38.0) + rNoise * 0.11 + fineNoise * 0.04) * coastRamp

            // Mountain ridges contribution
            var ridgeH: Float = 0
            for s in mountainRidges {
                let d = distToSegmentDeg(lon, lat, s)
                if d < s.widthDeg * 3.0 {
                    let g = exp(-pow(d / s.widthDeg, 2.0)) * s.peak
                    ridgeH = max(ridgeH, g)
                }
            }

            // Plateaus & Ice Domes contribution
            var platH: Float = 0
            for b in plateaus {
                let dx = lonDiff(lon, b.lon) / b.rx
                let dy = (lat - b.lat) / b.ry
                let d2 = dx * dx + dy * dy
                if d2 < 6.0 {
                    let g = exp(-d2 * 1.15) * b.strength
                    platH = max(platH, g)
                }
            }

            // Crisp alpine ridges modulate the mountain spines
            let shapedMountain = ridgeH * (0.58 + 0.48 * rNoise + 0.18 * fineNoise)
            let shapedPlateau  = platH * (0.86 + 0.18 * rNoise)
            var h = max(basePlain, max(shapedMountain, shapedPlateau)) * min(1.0, 0.35 + coastRamp * 0.65)

            // Apply authentic low-lying alluvial plains & deltas (< 66 m) so sea-level rise floods true vulnerable basins!
            var deltaFlatten: Float = 0
            for d in lowlandDeltas {
                let dx = lonDiff(lon, d.lon) / d.rx
                let dy = (lat - d.lat) / d.ry
                let d2 = dx * dx + dy * dy
                if d2 < 4.5 {
                    deltaFlatten = max(deltaFlatten, exp(-d2 * 1.15) * d.strength)
                }
            }
            if deltaFlatten > 0.01 && shapedMountain < 0.25 {
                let lowH = (0.012 + 0.042 * min(1.0, distInland[idx] / 14.0) + fineNoise * 0.018) * min(1.0, distInland[idx] / 2.2)
                h = h * (1.0 - deltaFlatten * 0.86) + lowH * (deltaFlatten * 0.86)
            }
            elevNorm = 0.50 + min(0.50, h * 0.50)
        } else {
            // Ocean bathymetry: shallow shelf near coast -> abyssal basin (~0.18) -> mid-ocean ridges / trenches
            var basinDepth = 0.50 - 0.34 * (1.0 - exp(-distSea[idx] / 11.5))

            // Authentic shallow continental shelves (< 130 m) that emerge as Ice-Age land bridges (Yellow Sea, Doggerland, Beringia, Sundaland, Sahul!)
            var shelfPlatform: Float = 0
            for sh in shallowShelves {
                let dx = lonDiff(lon, sh.lon) / sh.rx
                let dy = (lat - sh.lat) / sh.ry
                let d2 = dx * dx + dy * dy
                if d2 < 4.5 {
                    shelfPlatform = max(shelfPlatform, exp(-d2 * 1.05) * sh.strength)
                }
            }
            if shelfPlatform > 0.01 {
                let shallowTarget = 0.445 + 0.044 * exp(-distSea[idx] / 10.0) + (rNoise - 0.5) * 0.018
                basinDepth = max(basinDepth, basinDepth * (1.0 - shelfPlatform) + shallowTarget * shelfPlatform)
            }

            var ridgeBoost: Float = 0
            for s in oceanRidges {
                let d = distToSegmentDeg(lon, lat, s)
                if d < s.widthDeg * 2.5 {
                    ridgeBoost = max(ridgeBoost, exp(-pow(d / s.widthDeg, 2.0)) * s.peak * (0.7 + 0.3 * rNoise))
                }
            }
            var trenchDrop: Float = 0
            for s in oceanTrenches {
                let d = distToSegmentDeg(lon, lat, s)
                if d < s.widthDeg * 2.5 {
                    trenchDrop = max(trenchDrop, exp(-pow(d / s.widthDeg, 2.0)) * s.peak)
                }
            }
            let b = basinDepth + ridgeBoost * 0.55 - trenchDrop * 0.45 + (rNoise - 0.5) * 0.04
            elevNorm = max(0.01, min(0.494, b))
        }

        // Aridity / Desert Biome channel (A)
        var arid: Float = 0
        for d in deserts {
            let dx = lonDiff(lon, d.lon) / d.rx
            let dy = (lat - d.lat) / d.ry
            let d2 = dx * dx + dy * dy
            if d2 < 5.0 {
                arid = max(arid, exp(-d2 * 1.2) * d.strength)
            }
        }
        arid = max(0, min(1, arid * (0.82 + 0.32 * rNoise)))

        let o = idx * 4
        rgba[o + 0] = UInt8(max(0, min(255, Int((landMask * 255.0).rounded()))))
        rgba[o + 1] = UInt8(max(0, min(255, Int((elevNorm * 255.0).rounded()))))
        rgba[o + 2] = UInt8(max(0, min(255, Int((shelf * 255.0).rounded()))))
        rgba[o + 3] = UInt8(max(0, min(255, Int((arid * 255.0).rounded()))))
    }
}

let rawData = Data(rgba)
let compressed = try (rawData as NSData).compressed(using: .zlib) as Data
try compressed.write(to: URL(fileURLWithPath: outPath))
print("Generated \(outPath): \(W)x\(H) RGBA8 (\(compressed.count / 1024) KB zlib)")
