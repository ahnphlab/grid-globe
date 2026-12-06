import AppKit
import CoreGraphics
import Foundation

// Renders a 1024x1024 macOS squircle Grid Globe icon using the real orthographic stepped grid mask
let outPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "/tmp/AppIcon1024.png"
let globeJSONPath = CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : ""
let isIOS = CommandLine.arguments.contains("--ios")

struct GlobeJSON: Decodable {
    let W: Int
    let H: Int
    let mask128: String
}

var gridW = 512, gridH = 256
var landMask: [UInt8] = []
if !globeJSONPath.isEmpty,
   let raw = try? Data(contentsOf: URL(fileURLWithPath: globeJSONPath)),
   let g = try? JSONDecoder().decode(GlobeJSON.self, from: raw),
   let packed = Data(base64Encoded: g.mask128) {
    gridW = g.W; gridH = g.H
    landMask = [UInt8](repeating: 0, count: gridW * gridH)
    packed.withUnsafeBytes { ptr in
        let b = ptr.bindMemory(to: UInt8.self)
        for k in 0..<(gridW * gridH) {
            landMask[k] = ((b[k >> 3] >> (7 - (k & 7))) & 1)
        }
    }
}

let S = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: S, pixelsHigh: S,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext
let cs = CGColorSpaceCreateDeviceRGB()

// 1. Container (macOS squircle vs full-bleed opaque iOS/iPadOS canvas)
ctx.saveGState()
if !isIOS {
    let pad: CGFloat = 92
    let box = CGRect(x: pad, y: pad, width: CGFloat(S) - pad * 2, height: CGFloat(S) - pad * 2)
    let squircle = CGPath(roundedRect: box, cornerWidth: 192, cornerHeight: 192, transform: nil)
    ctx.addPath(squircle)
    ctx.clip()
}

// Observatory night-sky backdrop
let bgGrad = CGGradient(
    colorsSpace: cs,
    colors: [
        CGColor(red: 0.032, green: 0.055, blue: 0.118, alpha: 1),
        CGColor(red: 0.068, green: 0.112, blue: 0.215, alpha: 1),
    ] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 0, y: CGFloat(S)), end: CGPoint(x: CGFloat(S), y: 0), options: [])

// Subtle stars in corners
let stars: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
    (185, 835, 3.2, 0.7), (250, 780, 2.2, 0.45), (820, 815, 3.0, 0.65),
    (775, 860, 2.0, 0.4), (195, 225, 2.6, 0.55), (835, 235, 3.4, 0.72),
    (765, 195, 2.0, 0.4), (275, 175, 2.3, 0.5),
]
for (sx, sy, sr, sa) in stars {
    ctx.setFillColor(CGColor(red: 0.92, green: 0.96, blue: 1.0, alpha: sa))
    ctx.fillEllipse(in: CGRect(x: sx - sr, y: sy - sr, width: sr * 2, height: sr * 2))
}

let cx = CGFloat(S) * 0.5, cy = CGFloat(S) * 0.5
let R: CGFloat = isIOS ? 368 : 318

// Physical-style Rayleigh outer corona glow
let glowGrad = CGGradient(
    colorsSpace: cs,
    colors: [
        CGColor(red: 0.36, green: 0.78, blue: 1.0, alpha: 0.80),
        CGColor(red: 0.30, green: 0.70, blue: 0.98, alpha: 0.28),
        CGColor(red: 0.18, green: 0.48, blue: 0.92, alpha: 0.0),
    ] as CFArray,
    locations: [0.68, 0.84, 1.0]
)!
ctx.drawRadialGradient(glowGrad, startCenter: CGPoint(x: cx - 18, y: cy + 16), startRadius: 0, endCenter: CGPoint(x: cx, y: cy), endRadius: R * 1.24, options: [])

// 2. Raytrace real orthographic stepped Grid Globe into a crisp pixel buffer
if !landMask.isEmpty {
    let lon0 = 24.0 * Double.pi / 180.0
    let lat0 = 20.0 * Double.pi / 180.0
    let cLat0 = cos(lat0), sLat0 = sin(lat0)
    let cLon0 = cos(lon0), sLon0 = sin(lon0)
    let sunX = -0.55, sunY = 0.38, sunZ = 0.74
    let sunLen = sqrt(sunX*sunX + sunY*sunY + sunZ*sunZ)
    let lx = sunX / sunLen, ly = sunY / sunLen, lz = sunZ / sunLen

    let globeSize = Int(R * 2) + 4
    let half = Double(globeSize) * 0.5
    var pixels = [UInt8](repeating: 0, count: globeSize * globeSize * 4)

    func isLand(gx: Int, gy: Int) -> Bool {
        let wy = max(0, min(gridH - 1, gy))
        let wx = ((gx % gridW) + gridW) % gridW
        return landMask[wy * gridW + wx] != 0
    }

    for py in 0..<globeSize {
        let ny = (half - Double(py) - 0.5) / Double(R)
        for px in 0..<globeSize {
            let nx = (Double(px) + 0.5 - half) / Double(R)
            let r2 = nx * nx + ny * ny
            if r2 > 1.0 { continue }
            let nz = sqrt(max(0.0, 1.0 - r2))

            // Inverse view rotation: R_y(+lon0) * R_x(-lat0)
            let y1 = ny * cLat0 + nz * sLat0
            let z1 = -ny * sLat0 + nz * cLat0
            let x2 = nx * cLon0 + z1 * sLon0
            let z2 = -nx * sLon0 + z1 * cLon0
            let y2 = y1

            let lat = asin(max(-1.0, min(1.0, y2))) * 180.0 / Double.pi
            let lon = atan2(x2, z2) * 180.0 / Double.pi

            let fx = (lon + 180.0) / 360.0 * Double(gridW)
            let fy = (90.0 - lat) / 180.0 * Double(gridH)
            let gx = Int(floor(fx))
            let gy = Int(floor(fy))
            let land = isLand(gx: gx, gy: gy)

            // Detect stepped coastline edge within sub-cell border
            let fracX = fx - floor(fx), fracY = fy - floor(fy)
            let edgeW = 0.22
            var isEdge = false
            if fracX < edgeW && isLand(gx: gx - 1, gy: gy) != land { isEdge = true }
            else if fracX > 1.0 - edgeW && isLand(gx: gx + 1, gy: gy) != land { isEdge = true }
            else if fracY < edgeW && isLand(gx: gx, gy: gy - 1) != land { isEdge = true }
            else if fracY > 1.0 - edgeW && isLand(gx: gx, gy: gy + 1) != land { isEdge = true }

            var r: Double, g: Double, b: Double
            if isEdge {
                r = 0.106; g = 0.165; b = 0.200
            } else if land {
                r = 0.965; g = 0.827; b = 0.176
            } else {
                r = 0.506; g = 0.847; b = 0.816
            }

            // Soft museum wrap lighting + ocean glaze + Rayleigh rim
            let ndotl = nx * lx + ny * ly + nz * lz
            let wrap = max(0.0, min(1.0, (ndotl + 0.42) / 1.42))
            let litR = 0.72 + 0.32 * wrap
            let litG = 0.75 + 0.28 * wrap
            let litB = 0.83 + 0.18 * wrap
            r *= litR; g *= litG; b *= litB

            let fresnel = pow(1.0 - nz, 3.2)
            r = r * (1.0 - fresnel * 0.45) + 0.44 * fresnel * 0.45
            g = g * (1.0 - fresnel * 0.45) + 0.78 * fresnel * 0.45
            b = b * (1.0 - fresnel * 0.45) + 1.00 * fresnel * 0.45

            // Anti-aliased silhouette edge
            let distEdge = (1.0 - sqrt(r2)) * Double(R)
            let alpha = max(0.0, min(1.0, distEdge * 0.9))

            let off = (py * globeSize + px) * 4
            pixels[off]     = UInt8(max(0, min(255, Int(r * alpha * 255.0))))
            pixels[off + 1] = UInt8(max(0, min(255, Int(g * alpha * 255.0))))
            pixels[off + 2] = UInt8(max(0, min(255, Int(b * alpha * 255.0))))
            pixels[off + 3] = UInt8(max(0, min(255, Int(alpha * 255.0))))
        }
    }

    if let prov = CGDataProvider(data: Data(pixels) as CFData),
       let globeCG = CGImage(width: globeSize, height: globeSize, bitsPerComponent: 8, bitsPerPixel: 32,
                             bytesPerRow: globeSize * 4, space: cs,
                             bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                             provider: prov, decode: nil, shouldInterpolate: true, intent: .defaultIntent) {
        ctx.draw(globeCG, in: CGRect(x: cx - half, y: cy - half, width: CGFloat(globeSize), height: CGFloat(globeSize)))
    }
}

// 3. Delicate swirling translucent clouds inside globe clip
let globeRect = CGRect(x: cx - R, y: cy - R, width: R * 2, height: R * 2)
ctx.saveGState()
ctx.addEllipse(in: globeRect)
ctx.clip()

func drawCloudWisp(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, rot: CGFloat, alpha: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: x, y: y)
    ctx.rotate(by: rot)
    let cg = CGGradient(
        colorsSpace: cs,
        colors: [
            CGColor(red: 1, green: 0.995, blue: 0.99, alpha: alpha),
            CGColor(red: 0.94, green: 0.97, blue: 1.0, alpha: 0.0),
        ] as CFArray,
        locations: [0.0, 1.0]
    )!
    ctx.scaleBy(x: w / 100.0, y: h / 100.0)
    ctx.drawRadialGradient(cg, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 100, options: [])
    ctx.restoreGState()
}
drawCloudWisp(x: 385, y: 695, w: 235, h: 46, rot: -0.24, alpha: 0.64)
drawCloudWisp(x: 635, y: 425, w: 260, h: 48, rot: 0.16, alpha: 0.56)
drawCloudWisp(x: 350, y: 310, w: 195, h: 38, rot: 0.28, alpha: 0.50)
drawCloudWisp(x: 565, y: 715, w: 165, h: 32, rot: -0.32, alpha: 0.45)

// Magenta capital accent dots on major visible hubs (Europe / Africa / Middle East)
let pins: [CGPoint] = [
    CGPoint(x: 428, y: 658), CGPoint(x: 495, y: 612), CGPoint(x: 565, y: 558),
    CGPoint(x: 468, y: 465), CGPoint(x: 525, y: 295)
]
for pt in pins {
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: pt.x - 13, y: pt.y - 13, width: 26, height: 26))
    ctx.setFillColor(CGColor(red: 0.761, green: 0.094, blue: 0.357, alpha: 1))
    ctx.fillEllipse(in: CGRect(x: pt.x - 8, y: pt.y - 8, width: 16, height: 16))
}
ctx.restoreGState()

ctx.setStrokeColor(CGColor(red: 0.55, green: 0.85, blue: 1.0, alpha: 0.42))
ctx.setLineWidth(3.5)
ctx.strokeEllipse(in: globeRect)

ctx.restoreGState()
NSGraphicsContext.restoreGraphicsState()

if isIOS, let srcCG = rep.cgImage,
   let opaqueCtx = CGContext(data: nil, width: S, height: S, bitsPerComponent: 8, bytesPerRow: S * 4, space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) {
    opaqueCtx.draw(srcCG, in: CGRect(x: 0, y: 0, width: S, height: S))
    if let opaqueCG = opaqueCtx.makeImage() {
        let opaqueRep = NSBitmapImageRep(cgImage: opaqueCG)
        let data = opaqueRep.representation(using: .png, properties: [:])!
        try data.write(to: URL(fileURLWithPath: outPath))
    } else {
        let data = rep.representation(using: .png, properties: [:])!
        try data.write(to: URL(fileURLWithPath: outPath))
    }
} else {
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: outPath))
}
print("Generated orthographic Grid Globe icon:", outPath)
