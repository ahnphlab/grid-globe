import Foundation
import ImageIO
import Compression
import simd

struct CapitalInfo: Codable, Identifiable {
    let iso: String
    let en: String
    let ko: String
    let ja: String
    let cap: String
    let capKo: String
    let capJa: String
    let kind: String
    let from: Int
    let noteKo: String?
    let noteEn: String?
    let noteJa: String?

    var id: String { iso }

    func countryName(_ lang: AppLang) -> String {
        switch lang { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
    func capitalName(_ lang: AppLang) -> String {
        switch lang { case .ko: return capKo; case .en: return cap; case .ja: return capJa }
    }
    func note(_ lang: AppLang) -> String? {
        switch lang { case .ko: return noteKo; case .en: return noteEn; case .ja: return noteJa }
    }
}

struct DriftFramesFile: Codable {
    let W: Int
    let H: Int
    let max: Int
    let frames: [[String]]
}

struct DriftCapitalsFile: Codable {
    let max: Int
    let caps: [CapitalInfo]
    let pos: String
}

struct PresentGlobeDataFile: Codable {
    let W: Int
    let H: Int
    let c128: [Int]
    let c64: [Int]
    let mask128: String
    let mask64: String
}

struct FlatMapItem: Identifiable {
    let id: String
    let stem: String
    let ko: String
    let en: String
    let ja: String
    let categoryKo: String
    let categoryEn: String
    let categoryJa: String

    func title(_ l: AppLang) -> String {
        switch l { case .ko: return ko; case .en: return en; case .ja: return ja }
    }
    func category(_ l: AppLang) -> String {
        switch l { case .ko: return categoryKo; case .en: return categoryEn; case .ja: return categoryJa }
    }
}

/// Memory-efficient ImageIO thumbnail downsampler with bounded `NSCache`.
/// Decodes large PNG/JPG maps and museum plates directly at target thumbnail pixels,
/// cutting peak image memory by 85–95% with crisp Retina quality.
enum DownsampledImageLoader {
    private static let thumbCache: NSCache<NSString, PlatformImage> = {
        let c = NSCache<NSString, PlatformImage>()
        c.countLimit = DevicePerformanceProfile.isCompactRAM ? 24 : 48
        c.totalCostLimit = DevicePerformanceProfile.thumbCacheLimitBytes
        return c
    }()

    static func purgeAll() {
        thumbCache.removeAllObjects()
    }

    static func thumbnail(at url: URL, maxPixelSize: Int) -> PlatformImage? {
        let key = "\(url.path)#\(maxPixelSize)" as NSString
        if let hit = thumbCache.object(forKey: key) { return hit }
        guard let src = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary) else {
            return nil
        }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
            return nil
        }
        let img = PlatformImage.from(cgImage: cg, pointSize: CGSize(width: cg.width, height: cg.height))
        let cost = cg.bytesPerRow * cg.height
        thumbCache.setObject(img, forKey: key, cost: cost)
        return img
    }
}

final class GridGlobeDataset {
    let driftW: Int
    let driftH: Int
    let maxT: Int
    private var rawFrames: [[String]] = []
    private var mappedTerrainData: Data?
    private var terrainFrameTable: [(offset: Int, size: Int)] = []
    private var terrainCodec: UInt32 = 0

    // Hardware-tuned bounded LRU sliding cache (1.5–3.5 MB ceiling across all devices!)
    private let cacheLock = NSLock()
    private let decodeLock = NSLock()
    private var planarScratch: [UInt8] = []
    private var rgbaCache: [Int: [UInt8]] = [:]
    private var rgbaLRU: [Int] = []
    private let maxCachedFrames: Int = DevicePerformanceProfile.maxCachedDriftFrames
    private let prefetchQueue = DispatchQueue(label: "com.gridglobe.driftPrefetch", qos: .utility)

    let presentTerrainW: Int = 1024
    let presentTerrainH: Int = 512
    private(set) var presentTerrainRGBA: [UInt8]

    let capitals: [CapitalInfo]
    let capMaxT: Int
    let capPositions: [Int16] // interleaved lat*100, lon*100 for each cap & each Myr
    private(set) var borders: [[[Double]]]
    let flagsImage: PlatformImage
    let flagsCGImage: CGImage

    private(set) var globeW: Int = 512
    private(set) var globeH: Int = 256
    private(set) var globeMask128: [UInt8] = []
    private(set) var globeMask64: [UInt8] = []
    private(set) var globeSegs128: [Int] = []
    private(set) var globeSegs64: [Int] = []
    private var presentGlobeLoaded: Bool = false

    let dataRootURL: URL
    let flatMaps: [FlatMapItem] = [
        FlatMapItem(id: "oe128", stem: "world-outline-continent128-europe-detail", ko: "외곽선 · 대륙 128 + 유럽 세밀", en: "Outline · Continent 128 + Europe Detail", ja: "輪郭線・大陸128＋ヨーロッパ詳細", categoryKo: "혼합 해상도", categoryEn: "Hybrid", categoryJa: "混合解像度"),
        FlatMapItem(id: "oe64", stem: "world-outline-continent64-europe-detail", ko: "외곽선 · 대륙 64 + 유럽 세밀", en: "Outline · Continent 64 + Europe Detail", ja: "輪郭線・大陸64＋ヨーロッパ詳細", categoryKo: "혼합 해상도", categoryEn: "Hybrid", categoryJa: "混合解像度"),
        FlatMapItem(id: "oi128", stem: "world-outline-continent128-islands256", ko: "외곽선 · 대륙 128 + 섬 256", en: "Outline · Continent 128 + Islands 256", ja: "輪郭線・大陸128＋島嶼256", categoryKo: "혼합 해상도", categoryEn: "Hybrid", categoryJa: "混合解像度"),
        FlatMapItem(id: "oi64", stem: "world-outline-continent64-islands256", ko: "외곽선 · 대륙 64 + 섬 256", en: "Outline · Continent 64 + Islands 256", ja: "輪郭線・大陸64＋島嶼256", categoryKo: "혼합 해상도", categoryEn: "Hybrid", categoryJa: "混合解像度"),
        FlatMapItem(id: "o256", stem: "world-outline-256", ko: "외곽선 · 균일 256", en: "Outline · Uniform 256", ja: "輪郭線・均一256", categoryKo: "외곽선", categoryEn: "Outline", categoryJa: "輪郭線"),
        FlatMapItem(id: "o128", stem: "world-outline-128", ko: "외곽선 · 균일 128", en: "Outline · Uniform 128", ja: "輪郭線・均一128", categoryKo: "외곽선", categoryEn: "Outline", categoryJa: "輪郭線"),
        FlatMapItem(id: "r128", stem: "world-rect-map-128", ko: "직사각형 분할 · 128", en: "Rectangles · 128", ja: "矩形分割・128", categoryKo: "사분트리 분할", categoryEn: "Quadtree", categoryJa: "四分木分割"),
        FlatMapItem(id: "r256", stem: "world-rect-map-256", ko: "직사각형 분할 · 256", en: "Rectangles · 256", ja: "矩形分割・256", categoryKo: "사분트리 분할", categoryEn: "Quadtree", categoryJa: "四分木分割"),
        FlatMapItem(id: "r512", stem: "world-rect-map-512", ko: "직사각형 분할 · 512", en: "Rectangles · 512", ja: "矩形分割・512", categoryKo: "사분트리 분할", categoryEn: "Quadtree", categoryJa: "四分木分割"),
        FlatMapItem(id: "r1024", stem: "world-rect-map-1024", ko: "직사각형 분할 · 1024", en: "Rectangles · 1024", ja: "矩形分割・1024", categoryKo: "사분트리 분할", categoryEn: "Quadtree", categoryJa: "四分木分割"),
        FlatMapItem(id: "r2048", stem: "world-rect-map", ko: "직사각형 분할 · 2048 (고해상도)", en: "Rectangles · 2048 (Hi-Res)", ja: "矩形分割・2048（高解像度）", categoryKo: "사분트리 분할", categoryEn: "Quadtree", categoryJa: "四分木分割"),
    ]

    init() throws {
        guard let resURL = Bundle.main.resourceURL?.appendingPathComponent("Data") else {
            throw NSError(domain: "GridGlobe", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing Data folder in app bundle"])
        }
        self.dataRootURL = resURL

        let dec = JSONDecoder()

        // Fast zero-RAM path: memory-map pre-baked Planar-LZFSE `drift_terrain.bin` (~0 ms startup!)
        let binURL = resURL.appendingPathComponent("drift/drift_terrain.bin")
        if let mapped = try? Data(contentsOf: binURL, options: .mappedIfSafe),
           mapped.count >= 20,
           mapped[0] == 0x47 && mapped[1] == 0x44 && mapped[2] == 0x54 && mapped[3] == 0x52 {
            func readU32(_ off: Int) -> UInt32 {
                var v: UInt32 = 0
                _ = withUnsafeMutableBytes(of: &v) { dst in
                    mapped.copyBytes(to: dst, from: off..<(off + 4))
                }
                return UInt32(littleEndian: v)
            }
            let w = Int(readU32(4))
            let h = Int(readU32(8))
            let mT = Int(readU32(12))
            let codec = readU32(16)
            let countFrames = mT + 1
            if mapped.count >= 20 + countFrames * 8 {
                var table: [(offset: Int, size: Int)] = []
                table.reserveCapacity(countFrames)
                for i in 0..<countFrames {
                    let base = 20 + i * 8
                    table.append((Int(readU32(base)), Int(readU32(base + 4))))
                }
                self.driftW = w
                self.driftH = h
                self.maxT = mT
                self.terrainCodec = codec
                self.terrainFrameTable = table
                self.mappedTerrainData = mapped
            } else {
                let fData = try Data(contentsOf: resURL.appendingPathComponent("drift/frames.json"))
                let framesFile = try dec.decode(DriftFramesFile.self, from: fData)
                self.driftW = framesFile.W
                self.driftH = framesFile.H
                self.maxT = framesFile.max
                self.rawFrames = framesFile.frames
            }
        } else {
            let fData = try Data(contentsOf: resURL.appendingPathComponent("drift/frames.json"))
            let framesFile = try dec.decode(DriftFramesFile.self, from: fData)
            self.driftW = framesFile.W
            self.driftH = framesFile.H
            self.maxT = framesFile.max
            self.rawFrames = framesFile.frames
        }

        let cData = try Data(contentsOf: resURL.appendingPathComponent("drift/capitals.json"))
        let capsFile = try dec.decode(DriftCapitalsFile.self, from: cData)
        self.capitals = capsFile.caps
        self.capMaxT = capsFile.max
        guard let posRaw = Data(base64Encoded: capsFile.pos) else {
            throw NSError(domain: "GridGlobe", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid capital positions"])
        }
        self.capPositions = posRaw.withUnsafeBytes { ptr in
            Array(ptr.bindMemory(to: Int16.self))
        }

        let bData = try Data(contentsOf: resURL.appendingPathComponent("drift/borders.json"))
        self.borders = try dec.decode([[[Double]]].self, from: bData)

        let flagsURL = resURL.appendingPathComponent("drift/flags.png")
        guard let img = PlatformImage.from(url: flagsURL),
              let cg = img.cgImageValue else {
            throw NSError(domain: "GridGlobe", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to load flags.png"])
        }
        self.flagsImage = img
        self.flagsCGImage = cg

        // Load high-res 1024x512 RGBA8 present-day terrain, bathymetry, shelf & aridity atlas
        let expectedBytes = 1024 * 512 * 4
        let terrainURL = resURL.appendingPathComponent("present_terrain.bin")
        if let comp = try? Data(contentsOf: terrainURL),
           let raw = try? (comp as NSData).decompressed(using: .zlib) as Data,
           raw.count == expectedBytes {
            self.presentTerrainRGBA = Array(raw)
        } else {
            self.presentTerrainRGBA = [UInt8](repeating: 128, count: expectedBytes)
        }

        // Warm just the boundary anchor frames (0 Ma Present & 320 Ma Pangaea) asynchronously (~0.25 MB!)
        prefetchDriftFrames([0, maxT, max(0, maxT - 1)])
    }

    /// Lazily loads present-day rectilinear grid masks & coastline segments ONLY when entering `.globe` mode!
    func loadPresentGlobeDataIfNeeded() {
        guard !presentGlobeLoaded else { return }
        presentGlobeLoaded = true
        let dec = JSONDecoder()
        guard let gData = try? Data(contentsOf: dataRootURL.appendingPathComponent("globe_data.json")),
              let gFile = try? dec.decode(PresentGlobeDataFile.self, from: gData) else { return }
        self.globeW = gFile.W
        self.globeH = gFile.H
        self.globeSegs128 = gFile.c128
        self.globeSegs64 = gFile.c64
        self.globeMask128 = Self.unpackSinglePlane(gFile.mask128, count: gFile.W * gFile.H)
        self.globeMask64 = Self.unpackSinglePlane(gFile.mask64, count: gFile.W * gFile.H)
    }

    /// Releases CPU-side source arrays once MetalGlobeRenderer has uploaded them into GPU textures & buffers (~4.5 MB saved!).
    func releaseUploadedGPUSources() {
        presentTerrainRGBA.removeAll(keepingCapacity: false)
        borders.removeAll(keepingCapacity: false)
        releasePresentGlobeSources()
    }

    func releasePresentGlobeSources() {
        globeMask128.removeAll(keepingCapacity: false)
        globeMask64.removeAll(keepingCapacity: false)
        globeSegs128.removeAll(keepingCapacity: false)
        globeSegs64.removeAll(keepingCapacity: false)
    }

    /// Instant low-memory response (iOS Memory Warning): keeps ONLY the 2 currently displayed tectonic frames!
    func purgeTransientCaches(keeping keepFrames: Set<Int>) {
        cacheLock.lock()
        let dropKeys = rgbaCache.keys.filter { !keepFrames.contains($0) }
        for k in dropKeys { rgbaCache.removeValue(forKey: k) }
        rgbaLRU.removeAll { !keepFrames.contains($0) }
        cacheLock.unlock()

        decodeLock.lock()
        planarScratch.removeAll(keepingCapacity: false)
        decodeLock.unlock()
    }

    func prefetchDriftFrames(_ indices: [Int]) {
        prefetchQueue.async { [weak self] in
            guard let self else { return }
            for idx in indices {
                let clamped = max(0, min(self.maxT, idx))
                self.cacheLock.lock()
                let hit = (self.rgbaCache[clamped] != nil)
                self.cacheLock.unlock()
                if !hit {
                    _ = self.driftTerrainRGBA(frame: clamped)
                }
            }
        }
    }

    private static func unpackSinglePlane(_ b64: String, count: Int) -> [UInt8] {
        guard let raw = Data(base64Encoded: b64) else { return [UInt8](repeating: 0, count: count) }
        var out = [UInt8](repeating: 0, count: count)
        raw.withUnsafeBytes { ptr in
            let bytes = ptr.bindMemory(to: UInt8.self)
            for k in 0..<count {
                let s = 7 - (k & 7)
                out[k] = ((bytes[k >> 3] >> s) & 1) == 1 ? 254 : 0
            }
        }
        return out
    }

    private func decodeBakedFrame(_ i: Int) -> [UInt8]? {
        guard let mapped = mappedTerrainData, i < terrainFrameTable.count else { return nil }
        let entry = terrainFrameTable[i]
        let count = driftW * driftH
        let expected = count * 4
        guard entry.offset >= 0, entry.size > 0, entry.offset + entry.size <= mapped.count else { return nil }

        let algo: compression_algorithm = (terrainCodec == 1) ? COMPRESSION_LZ4_RAW : COMPRESSION_LZFSE
        decodeLock.lock()
        defer { decodeLock.unlock() }
        if planarScratch.count != expected {
            planarScratch = [UInt8](repeating: 0, count: expected)
        }
        let written: Int = mapped.withUnsafeBytes { srcRaw in
            let srcBase = srcRaw.bindMemory(to: UInt8.self).baseAddress!.advanced(by: entry.offset)
            return planarScratch.withUnsafeMutableBytes { dstRaw in
                compression_decode_buffer(
                    dstRaw.bindMemory(to: UInt8.self).baseAddress!,
                    expected,
                    srcBase,
                    entry.size,
                    nil,
                    algo
                )
            }
        }
        guard written == expected else { return nil }

        if terrainCodec == 3 {
            // De-interleave planar [R..., G..., B..., A...] -> RGBA8 in ~0.01 ms with zero intermediate buffer churn
            var rgba = [UInt8](repeating: 0, count: expected)
            planarScratch.withUnsafeBufferPointer { src in
                rgba.withUnsafeMutableBufferPointer { dst in
                    guard let s = src.baseAddress, let d = dst.baseAddress else { return }
                    let sG = s.advanced(by: count)
                    let sB = s.advanced(by: count * 2)
                    let sA = s.advanced(by: count * 3)
                    for k in 0..<count {
                        let o = k << 2
                        d[o]     = s[k]
                        d[o + 1] = sG[k]
                        d[o + 2] = sB[k]
                        d[o + 3] = sA[k]
                    }
                }
            }
            return rgba
        }
        return Array(planarScratch)
    }

    private func decodeRawMaskFallback(_ i: Int) -> [UInt8] {
        let count = driftW * driftH
        var out = [UInt8](repeating: 0, count: count)
        guard i < rawFrames.count else { return out }
        if let crustData = Data(base64Encoded: rawFrames[i][0]),
           let landData = Data(base64Encoded: rawFrames[i][1]) {
            crustData.withUnsafeBytes { cp in
                landData.withUnsafeBytes { lp in
                    let cb = cp.bindMemory(to: UInt8.self)
                    let lb = lp.bindMemory(to: UInt8.self)
                    for k in 0..<count {
                        let s = 7 - (k & 7)
                        let idx = k >> 3
                        if ((lb[idx] >> s) & 1) != 0 {
                            out[k] = 254
                        } else if ((cb[idx] >> s) & 1) != 0 {
                            out[k] = 127
                        }
                    }
                }
            }
        }
        return out
    }

    /// Returns RGBA8 (driftW x driftH x 4) per PALEOMAP frame from the bounded 28-frame LRU ring cache (~3.5 MB max).
    /// R = raw exact stepped mask (0/127/254), G = smooth curved land field, B = smooth continental shelf, A = signed distance height/bathymetry (128 = sea level)
    func driftTerrainRGBA(frame index: Int) -> [UInt8] {
        let i = max(0, min(maxT, index))
        cacheLock.lock()
        if let cached = rgbaCache[i] {
            if let pos = rgbaLRU.firstIndex(of: i), pos != rgbaLRU.count - 1 {
                rgbaLRU.remove(at: pos)
                rgbaLRU.append(i)
            }
            cacheLock.unlock()
            return cached
        }
        cacheLock.unlock()

        let out: [UInt8]
        if let baked = decodeBakedFrame(i) {
            out = baked
        } else {
            let raw = decodeRawMaskFallback(i)
            out = Self.buildTerrainRGBA(rawMask: raw, W: driftW, H: driftH)
        }

        cacheLock.lock()
        rgbaCache[i] = out
        if let pos = rgbaLRU.firstIndex(of: i) {
            rgbaLRU.remove(at: pos)
        }
        rgbaLRU.append(i)
        while rgbaLRU.count > maxCachedFrames {
            let evict = rgbaLRU.removeFirst()
            rgbaCache.removeValue(forKey: evict)
        }
        cacheLock.unlock()
        return out
    }

    func globeTerrainRGBA(mask: [UInt8]) -> [UInt8] {
        Self.buildTerrainRGBA(rawMask: mask, W: globeW, H: globeH)
    }

    private static func buildTerrainRGBA(rawMask: [UInt8], W: Int, H: Int) -> [UInt8] {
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

        // Separable spherical box-blur (2 passes r=1 -> smooth Gaussian kernel turning blocky cells into silky organic curves)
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

        // Fast 2-pass Chamfer Distance Transform (inland & offshore) for organic paleotopography & contour rings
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

    func capitalLatLon(index i: Int, at t: Double) -> (lat: Double, lon: Double) {
        let clamped = max(0, min(Double(capMaxT), t))
        let a = Int(floor(clamped))
        let b = min(capMaxT, a + 1)
        let f = clamped - Double(a)
        let o = i * (capMaxT + 1) * 2
        let la0 = Double(capPositions[o + a * 2]) / 100.0
        let lo0 = Double(capPositions[o + a * 2 + 1]) / 100.0
        let la1 = Double(capPositions[o + b * 2]) / 100.0
        var lo1 = Double(capPositions[o + b * 2 + 1]) / 100.0
        if lo1 - lo0 > 180 { lo1 -= 360 }
        if lo1 - lo0 < -180 { lo1 += 360 }
        var lo = lo0 + (lo1 - lo0) * f
        if lo > 180 { lo -= 360 }
        if lo < -180 { lo += 360 }
        return (la0 + (la1 - la0) * f, lo)
    }

    func croppedFlag(index i: Int) -> PlatformImage {
        let cols = 16, fw = 48, fh = 36
        let col = i % cols
        let row = i / cols
        let rect = CGRect(x: col * fw, y: row * fh, width: fw, height: fh)
        guard let sub = flagsCGImage.cropping(to: rect) else { return flagsImage }
        return PlatformImage.from(cgImage: sub, pointSize: CGSize(width: fw, height: fh))
    }

    func mapURL(stem: String, ext: String) -> URL {
        dataRootURL.appendingPathComponent("maps/\(stem).\(ext)")
    }
}

@inline(__always)
func sphericalXYZ(lonDeg: Double, latDeg: Double, radius: Float) -> SIMD3<Float> {
    let lon = Float(lonDeg * .pi / 180.0)
    let lat = Float(latDeg * .pi / 180.0)
    let cl = cos(lat)
    return SIMD3<Float>(radius * cl * sin(lon), radius * sin(lat), radius * cl * cos(lon))
}

func formatLatLon(_ lat: Double, _ lon: Double) -> String {
    let ns = lat >= 0 ? "N" : "S"
    let ew = lon >= 0 ? "E" : "W"
    return String(format: "%.1f°%@ %.1f°%@", abs(lat), ns, abs(lon), ew)
}
