import Foundation
import Compression

struct DriftFramesFile: Codable {
    let W: Int
    let H: Int
    let max: Int
    let frames: [[String]]
}

func buildTerrainRGBA(rawMask: [UInt8], W: Int, H: Int) -> [UInt8] {
    let count = W * H
    var landF = [Float](repeating: 0, count: count)
    var shelfF = [Float](repeating: 0, count: count)
    for k in 0..<count {
        let v = rawMask[k]
        if v >= 200 {
            landF[k] = 1.0
            shelfF[k] = 1.0
        } else if v >= 64 {
            shelfF[k] = 1.0
        }
    }

    func smoothField(_ src: [Float]) -> [Float] {
        var a = src
        var b = [Float](repeating: 0, count: count)
        for _ in 0..<2 {
            for y in 0..<H {
                let row = y * W
                for x in 0..<W {
                    let xl = (x + W - 1) % W
                    let xr = (x + 1) % W
                    b[row + x] = (a[row + xl] + a[row + x] * 2.0 + a[row + xr]) * 0.25
                }
            }
            for y in 0..<H {
                let yu = max(0, y - 1) * W
                let ym = y * W
                let yd = min(H - 1, y + 1) * W
                for x in 0..<W {
                    a[ym + x] = (b[yu + x] + b[ym + x] * 2.0 + b[yd + x]) * 0.25
                }
            }
        }
        return a
    }

    let sLand = smoothField(landF)
    let sShelf = smoothField(shelfF)

    let INF: Float = 9999.0
    var dIn = [Float](repeating: INF, count: count)
    var dOut = [Float](repeating: INF, count: count)
    for k in 0..<count {
        if sLand[k] >= 0.48 { dOut[k] = 0 } else { dIn[k] = 0 }
    }
    func chamfer(_ d: inout [Float]) {
        let d1: Float = 1.0, d2: Float = 1.4142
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
    chamfer(&dIn)
    chamfer(&dOut)

    var rgba = [UInt8](repeating: 0, count: count * 4)
    for k in 0..<count {
        let o = k * 4
        let landV = sLand[k]
        let shelfV = sShelf[k]
        let sdfNorm: Float
        if landV >= 0.48 {
            let inland = 1.0 - exp(-dIn[k] / 6.5)
            sdfNorm = 0.50 + inland * 0.50
        } else {
            let depth = 1.0 - exp(-dOut[k] / 6.0)
            sdfNorm = max(0.02, 0.50 - depth * 0.48)
        }
        rgba[o + 0] = rawMask[k]
        rgba[o + 1] = UInt8(max(0, min(255, Int((landV * 255.0).rounded()))))
        rgba[o + 2] = UInt8(max(0, min(255, Int((shelfV * 255.0).rounded()))))
        rgba[o + 3] = UInt8(max(0, min(255, Int((sdfNorm * 255.0).rounded()))))
    }
    return rgba
}

func appendLE(_ data: inout Data, _ value: UInt32) {
    var v = value.littleEndian
    withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
}

guard CommandLine.arguments.count >= 3 else {
    fputs("Usage: make_drift_terrain.swift <frames.json> <output drift_terrain.bin>\n", stderr)
    exit(1)
}

let inURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outURL = URL(fileURLWithPath: CommandLine.arguments[2])

let t0 = CFAbsoluteTimeGetCurrent()
let jsonData = try Data(contentsOf: inURL)
let file = try JSONDecoder().decode(DriftFramesFile.self, from: jsonData)
let W = file.W, H = file.H, count = W * H
let numFrames = file.frames.count

var compBlobs = [Data](repeating: Data(), count: numFrames)
let dstCap = count * 4 + 4096

// Bake all 321 frames in parallel across Apple Silicon cores!
DispatchQueue.concurrentPerform(iterations: numFrames) { i in
    var rawMask = [UInt8](repeating: 0, count: count)
    if let crustData = Data(base64Encoded: file.frames[i][0]),
       let landData = Data(base64Encoded: file.frames[i][1]) {
        crustData.withUnsafeBytes { cp in
            landData.withUnsafeBytes { lp in
                let cb = cp.bindMemory(to: UInt8.self)
                let lb = lp.bindMemory(to: UInt8.self)
                for k in 0..<count {
                    let s = 7 - (k & 7)
                    let idx = k >> 3
                    if ((lb[idx] >> s) & 1) != 0 {
                        rawMask[k] = 254
                    } else if ((cb[idx] >> s) & 1) != 0 {
                        rawMask[k] = 127
                    }
                }
            }
        }
    }
    let rgba = buildTerrainRGBA(rawMask: rawMask, W: W, H: H)
    // Planar channel layout [R..., G..., B..., A...] boosts LZFSE compression ~3x with 0.01ms unpack!
    var planar = [UInt8](repeating: 0, count: count * 4)
    for k in 0..<count {
        let o = k * 4
        planar[k] = rgba[o]
        planar[count + k] = rgba[o + 1]
        planar[count * 2 + k] = rgba[o + 2]
        planar[count * 3 + k] = rgba[o + 3]
    }
    var dst = [UInt8](repeating: 0, count: dstCap)
    let written = planar.withUnsafeBytes { srcPtr -> Int in
        dst.withUnsafeMutableBytes { dstPtr in
            compression_encode_buffer(
                dstPtr.bindMemory(to: UInt8.self).baseAddress!,
                dstCap,
                srcPtr.bindMemory(to: UInt8.self).baseAddress!,
                planar.count,
                nil,
                COMPRESSION_LZFSE
            )
        }
    }
    compBlobs[i] = Data(bytes: dst, count: written)
}

let headerSize = 20 + numFrames * 8
var out = Data(capacity: headerSize + compBlobs.reduce(0) { $0 + $1.count })
out.append(contentsOf: [0x47, 0x44, 0x54, 0x52]) // "GDTR"
appendLE(&out, UInt32(W))
appendLE(&out, UInt32(H))
appendLE(&out, UInt32(file.max))
appendLE(&out, UInt32(3)) // 3 = Planar RGBA + COMPRESSION_LZFSE

var curOffset = UInt32(headerSize)
for blob in compBlobs {
    appendLE(&out, curOffset)
    appendLE(&out, UInt32(blob.count))
    curOffset += UInt32(blob.count)
}
for blob in compBlobs {
    out.append(blob)
}
try out.write(to: outURL)
let elapsed = CFAbsoluteTimeGetCurrent() - t0
print(String(format: "Baked %d Planar-LZFSE drift terrain frames (%dx%d) -> %.2f MB in %.2fs", numFrames, W, H, Double(out.count) / 1048576.0, elapsed))
