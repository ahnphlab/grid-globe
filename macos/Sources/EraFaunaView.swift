import SwiftUI

/// Loads museum natural-history era plates bundled in Resources/Data/EraPlates/
/// Uses Retina-sized thumbnails (~280px, ~130 KB) for the card and loads full plates on-demand for the sheet.
enum EraPlateLoader {
    private static func plateURL(named name: String) -> URL? {
        guard let dir = Bundle.main.resourceURL?.appendingPathComponent("Data/EraPlates") else { return nil }
        for ext in ["jpg", "png"] {
            let url = dir.appendingPathComponent("\(name).\(ext)")
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    static func thumbnail(named name: String) -> PlatformImage? {
        guard let url = plateURL(named: name) else { return nil }
        return DownsampledImageLoader.thumbnail(at: url, maxPixelSize: 280)
    }

    static func fullImage(named name: String) -> PlatformImage? {
        guard let url = plateURL(named: name) else { return nil }
        return PlatformImage.from(url: url)
    }
}

/// Bottom-right museum specimen frame showing the representative organism / animal of the active geological/cosmic era.
/// Clicking opens the rich EraLifeDetailSheet encyclopedia!
struct EraFaunaCard: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var isHovering = false

    private var accentColor: Color {
        colorScheme == .dark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        let sp = state.currentSpecimen
        let lang = state.lang
        let l10n = state.l10n

        Button {
            state.selectedEraDetail = sp
        } label: {
            HStack(spacing: 12) {
                // Archival framed illustration specimen plate
                ZStack {
                    Color(hex: 0xF7F5EE)
                    if let img = EraPlateLoader.thumbnail(named: sp.plateName) {
                        Image(platformImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "fossil.fill")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 112, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(Color(hex: 0x1B2A33).opacity(0.22), lineWidth: 1)
                )

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(sp.era(lang))
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(accentColor)
                            .lineLimit(1)
                        Spacer()
                        Image(systemName: "arrow.up.right.circle.fill")
                            .font(.caption)
                            .foregroundStyle(isHovering ? accentColor : .secondary.opacity(0.7))
                    }

                    Text(sp.primary(lang))
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(sp.scientificName)
                        .font(.system(size: 10.5).italic())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Text(sp.subtitle(lang))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 0)

                    HStack(spacing: 8) {
                        Label(sp.tempC, systemImage: "thermometer.medium")
                        Label("O₂ \(sp.o2Pct)", systemImage: "wind")
                        Spacer()
                        Text(l10n.pick("도감 열기", "Details", "詳細"))
                            .fontWeight(.semibold)
                            .foregroundStyle(accentColor)
                    }
                    .font(.system(size: 9.5).monospacedDigit())
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(10)
            .dimensionalFrostedGlass(
                cornerRadius: 16,
                palette: GlassPalette.forCosmic(ga: state.cosmicTimeGa, scale: state.cosmicScale, futureScenario: state.futureScenario),
                isDark: colorScheme == .dark
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isHovering ? accentColor.opacity(0.75) : Color.clear, lineWidth: 1.5)
            )
            .scaleEffect(isHovering ? 1.012 : 1.0)
            .animation(.easeOut(duration: 0.16), value: isHovering)
            .animation(.easeInOut(duration: 0.25), value: sp.id)
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}

/// Full Natural History & Paleoenvironment Encyclopedia Sheet opened when clicking the bottom-right EraFaunaCard
struct EraLifeDetailSheet: View {
    @ObservedObject var state: AppState
    @Binding var specimen: EraSpecimen?
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        colorScheme == .dark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        if let sp = specimen {
            let lang = state.lang
            let l10n = state.l10n
            let all = CosmicCatalog.specimens
            let curIdx = all.firstIndex(where: { $0.id == sp.id }) ?? 0

            VStack(spacing: 0) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sp.era(lang))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(accentColor)
                        Text(sp.primary(lang))
                            .font(.title2.weight(.bold))
                    }
                    Spacer()

                    // Navigate Previous / Next Era directly inside the encyclopedia!
                    HStack(spacing: 6) {
                        Button {
                            if curIdx > 0 { jump(to: all[curIdx - 1]) }
                        } label: {
                            Image(systemName: "chevron.left")
                        }
                        .disabled(curIdx == 0)

                        Text("\(curIdx + 1) / \(all.count)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 44)

                        Button {
                            if curIdx + 1 < all.count { jump(to: all[curIdx + 1]) }
                        } label: {
                            Image(systemName: "chevron.right")
                        }
                        .disabled(curIdx + 1 >= all.count)
                    }

                    Button {
                        specimen = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 8)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 16)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        // Large Museum Copperplate Illustration
                        ZStack {
                            Color(hex: 0xF7F5EE)
                            if let img = EraPlateLoader.fullImage(named: sp.plateName) {
                                Image(platformImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 270)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color(hex: 0x1B2A33).opacity(0.20), lineWidth: 1)
                        )

                        HStack(alignment: .firstTextBaseline) {
                            Text(sp.scientificName)
                                .font(.callout.italic())
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(CosmicCatalog.shortGaTag(sp.startGa)) → \(CosmicCatalog.shortGaTag(sp.endGa))")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(accentColor)
                        }

                        Text(sp.subtitle(lang))
                            .font(.headline)

                        Text(sp.story(lang))
                            .font(.body)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)

                        // Paleoenvironment Telemetry Cards
                        HStack(spacing: 10) {
                            envStat(icon: "thermometer.medium",
                                    label: l10n.pick("평균 기온", "Mean Temp", "平均気温"),
                                    value: sp.tempC)
                            envStat(icon: "wind",
                                    label: l10n.pick("대기 산소 O₂", "Atm. O₂", "大気酸素 O₂"),
                                    value: sp.o2Pct)
                            envStat(icon: "aqi.medium",
                                    label: l10n.pick("CO₂ (ppm)", "CO₂ (ppm)", "CO₂ (ppm)"),
                                    value: sp.co2Ppm)
                        }

                        // Habitat & Companion Organisms
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 6) {
                                Image(systemName: "leaf.fill").foregroundStyle(accentColor)
                                Text(l10n.pick("주요 서식 환경", "Primary Environment", "主な生息環境"))
                                    .font(.subheadline.weight(.semibold))
                                Text("· \(sp.habitat(lang))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Text(l10n.pick("함께 살았던 대표 생물 · 시대 특징", "Notable Contemporaries & Hallmarks", "同時代の代表的な生物・特徴"))
                                .font(.subheadline.weight(.semibold))
                                .padding(.top, 4)

                            HStack(spacing: 8) {
                                ForEach(sp.companions(lang), id: \.self) { comp in
                                    Text(comp)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.primary.opacity(0.07), in: Capsule())
                                }
                            }
                        }
                    }
                    .padding(22)
                }
            }
            #if os(macOS)
            .frame(width: 620, height: 640)
            #else
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            #endif
        }
    }

    private func jump(to target: EraSpecimen) {
        specimen = target
        let mid = (target.startGa + target.endGa) * 0.5
        let clampedMid = (target.id == "holocene") ? 0.0 : mid
        state.selectCosmicTime(clampedMid, pausePlayback: true, autoAccordion: true)
    }

    private func envStat(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(label, systemImage: icon)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.callout.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
