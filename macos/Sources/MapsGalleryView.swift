import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct MapsGalleryView: View {
    @ObservedObject var state: AppState
    @State private var selectedMap: FlatMapItem?
    @State private var zoom: CGFloat = 1.0

    private let columns = [GridItem(.adaptive(minimum: 280, maximum: 380), spacing: 18)]

    var body: some View {
        let l10n = state.l10n
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(l10n.pick("평면 격자 세계지도", "Flat Grid World Maps", "平面・格子世界地図"))
                        .font(.largeTitle.weight(.semibold))
                    Text(l10n.pick(
                        "직사각형 분할, 외곽선 전용, 혼합 해상도 및 유럽 세밀 표현을 담은 11종의 SVG·PNG 지도",
                        "11 flat world maps spanning quadtree rectangles, outline-only coastlines, hybrid resolutions, and Europe detail",
                        "四分木矩形分割・輪郭線・混合解像度・ヨーロッパ詳細を含む11種類のSVG／PNG地図コレクション"
                    ))
                    .foregroundStyle(.secondary)
                }
                .padding(.top, 20)

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(state.dataset.flatMaps) { item in
                        mapCard(item)
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 36)
        }
        .background(Color(NSColor.windowBackgroundColor))
        .sheet(item: $selectedMap) { item in
            mapDetailSheet(item)
        }
    }

    @ViewBuilder
    private func mapCard(_ item: FlatMapItem) -> some View {
        let pngURL = state.dataset.mapURL(stem: item.stem, ext: "png")
        let img = DownsampledImageLoader.thumbnail(at: pngURL, maxPixelSize: 760)

        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                Color.white
                if let img = img {
                    Image(nsImage: img)
                        .resizable()
                        .aspectRatio(2.0, contentMode: .fit)
                        .padding(6)
                }
            }
            .aspectRatio(2.0, contentMode: .fit)
            .onTapGesture {
                zoom = 1.0
                selectedMap = item
            }

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.category(state.lang))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(item.title(state.lang))
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                }
                Spacer()
                Menu {
                    Button("PNG \(state.l10n.saveFile)") { saveMap(item, ext: "png") }
                    Button("SVG \(state.l10n.saveFile)") { saveMap(item, ext: "svg") }
                } label: {
                    Image(systemName: "square.and.arrow.down")
                        .font(.callout)
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(12)
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func mapDetailSheet(_ item: FlatMapItem) -> some View {
        let pngURL = state.dataset.mapURL(stem: item.stem, ext: "png")
        let img = NSImage(contentsOf: pngURL)

        VStack(spacing: 0) {
            HStack {
                Text(item.title(state.lang))
                    .font(.headline)
                Spacer()
                HStack(spacing: 8) {
                    Button { zoom = max(1.0, zoom - 0.5) } label: { Image(systemName: "minus.magnifyingglass") }
                    Text("\(Int(zoom * 100))%").font(.caption.monospacedDigit()).frame(width: 44)
                    Button { zoom = min(5.0, zoom + 0.5) } label: { Image(systemName: "plus.magnifyingglass") }
                }
                Button("SVG") { saveMap(item, ext: "svg") }
                Button("PNG") { saveMap(item, ext: "png") }
                Button { selectedMap = nil } label: { Image(systemName: "xmark.circle.fill").font(.title3) }
                    .buttonStyle(.plain)
            }
            .padding(14)

            Divider()

            ScrollView([.horizontal, .vertical]) {
                if let img = img {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.none)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 920 * zoom, height: 460 * zoom)
                        .background(Color.white)
                }
            }
            .background(Color.white)
        }
        .frame(width: 960, height: 560)
    }

    private func saveMap(_ item: FlatMapItem, ext: String) {
        let src = state.dataset.mapURL(stem: item.stem, ext: ext)
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "\(item.stem).\(ext)"
        panel.allowedContentTypes = ext == "svg" ? [.svg] : [.png]
        if panel.runModal() == .OK, let dst = panel.url {
            try? FileManager.default.removeItem(at: dst)
            try? FileManager.default.copyItem(at: src, to: dst)
        }
    }
}
