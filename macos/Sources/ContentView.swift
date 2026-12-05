import SwiftUI

struct ContentView: View {
    @ObservedObject var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    private var accentColor: Color {
        colorScheme == .dark ? Color(hex: 0xF472B6) : Color(hex: 0xC2185B)
    }

    var body: some View {
        ZStack {
            if state.mode == .maps {
                MapsGalleryView(state: state)
                    .transition(.opacity)
            } else {
                globeWorkspace
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state.mode)
        .preferredColorScheme(state.theme.colorScheme)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("", selection: $state.mode) {
                    Text(state.l10n.modeDrift).tag(AppMode.drift)
                    Text(state.l10n.modeGlobe).tag(AppMode.globe)
                    Text(state.l10n.modeMaps).tag(AppMode.maps)
                }
                .pickerStyle(.segmented)
                .frame(width: 320)
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if state.mode != .maps {
                    Button {
                        state.showSearch.toggle()
                    } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    .help("\(state.l10n.searchTitle) (⌘F)")
                    .popover(isPresented: $state.showSearch, arrowEdge: .bottom) {
                        CapitalSearchPopover(state: state)
                    }

                    Button {
                        state.exportHighResPNG()
                    } label: {
                        Image(systemName: "camera")
                    }
                    .help("\(state.l10n.exportPNG) (⌘S)")
                }

                Button {
                    state.showInspector = true
                } label: {
                    Image(systemName: "info.circle")
                }
                .help("\(state.l10n.infoTitle) (⌘I)")

                Menu {
                    ForEach(AppLang.allCases) { l in
                        Button {
                            state.lang = l
                        } label: {
                            HStack {
                                Text(l.badge)
                                if state.lang == l { Image(systemName: "checkmark") }
                            }
                        }
                    }
                    Divider()
                    Menu(state.l10n.themeTitle) {
                        themeMenuItem(.system, label: state.l10n.themeSystem)
                        themeMenuItem(.light, label: state.l10n.themeLight)
                        themeMenuItem(.dark, label: state.l10n.themeDark)
                    }
                } label: {
                    Text(state.lang.badge)
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6)
                }
            }
        }
        .sheet(isPresented: $state.showInspector) {
            VerificationSheetView(state: state)
        }
        .frame(minWidth: 960, minHeight: 660)
    }

    @ViewBuilder
    private func themeMenuItem(_ choice: ThemeChoice, label: String) -> some View {
        Button {
            state.theme = choice
        } label: {
            HStack {
                Text(label)
                if state.theme == choice { Image(systemName: "checkmark") }
            }
        }
    }

    // MARK: - Full-bleed Metal Globe Workspace

    private var globeWorkspace: some View {
        GeometryReader { geo in
            ZStack {
                // Full-bleed 120Hz Metal Canvas (Sky + Globe + Clouds + Rayleigh/Mie Atmosphere)
                MetalGlobeView(state: state)
                    .ignoresSafeArea()

                // Left Floating Geological Time Column (Drift mode)
                if state.mode == .drift {
                    HStack {
                        TimeColumnView(state: state)
                            .padding(.leading, 18)
                            .padding(.top, 18)
                            .padding(.bottom, 86)
                        Spacer()
                    }
                }

                // Top-left floating Era / Event HUD (Drift mode)
                if state.mode == .drift {
                    VStack(alignment: .leading, spacing: 4) {
                        let period = GeoCatalog.period(at: state.timeMa)
                        let event = GeoCatalog.event(at: state.timeMa)
                        Text(state.l10n.ageText(state.timeMa))
                            .font(.system(size: 34, weight: .semibold, design: .default))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .animation(.easeOut(duration: 0.12), value: Int(state.timeMa.rounded()))
                        Text("\(Int(state.timeMa.rounded())) Ma · \(period.name(state.lang)) · \(period.era(state.lang))")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text(event.text(state.lang))
                            .font(.callout)
                            .foregroundStyle(.primary.opacity(0.9))
                            .frame(maxWidth: 370, alignment: .leading)
                            .padding(.top, 2)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(.ultraThinMaterial.opacity(0.86), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, 212)
                    .padding(.top, 18)
                    .allowsHitTesting(false)
                }

                // Top-right Legend (Drift mode)
                if state.mode == .drift {
                    VStack(alignment: .leading, spacing: 6) {
                        legendRow(color: Color(hex: 0xF6D32D), text: state.l10n.legLand)
                        legendRow(color: Color(hex: 0xFBECB2), text: state.l10n.legCrust)
                        legendRow(color: Color(hex: 0x81D8D0), text: state.l10n.legSea)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.trailing, 18)
                    .padding(.top, 18)
                    .allowsHitTesting(false)
                }

                // Limit Hint / Present Globe Cursor Readout / Planted Flags Pill
                VStack(spacing: 8) {
                    Spacer()

                    if state.mode == .drift && state.limitHintVisible {
                        Text(state.l10n.hintLimit)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .allowsHitTesting(false)
                    }

                    if state.mode == .drift && state.showCapitals && !state.plantedCapitals.isEmpty,
                       let lastIdx = state.plantedCapitals.last {
                        let cap = state.dataset.capitals[lastIdx]
                        let ll = state.dataset.capitalLatLon(index: lastIdx, at: state.timeMa)
                        HStack(spacing: 10) {
                            Image(nsImage: state.dataset.croppedFlag(index: lastIdx))
                                .resizable()
                                .frame(width: 22, height: 16)
                                .clipShape(RoundedRectangle(cornerRadius: 2.5))
                            Text(state.l10n.followText(
                                count: state.plantedCapitals.count,
                                capital: cap.capitalName(state.lang),
                                coords: formatLatLon(ll.lat, ll.lon)
                            ))
                            .font(.callout.monospacedDigit())
                            Button(state.l10n.clearFlags) {
                                state.clearFlags()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                        .padding(.leading, 12)
                        .padding(.trailing, 8)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
                    }

                    if state.mode == .globe && !state.cursorReadout.isEmpty {
                        Text(state.cursorReadout)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(.ultraThinMaterial, in: Capsule())
                            .allowsHitTesting(false)
                    }

                    bottomControlPill
                        .padding(.bottom, 16)
                }
                .padding(.horizontal, 18)

                // Floating Frosted-Glass Capital Hover Card
                if state.showCapitals, let hov = state.hoveredCapital {
                    capitalHoverCard(index: hov, containerSize: geo.size)
                        .allowsHitTesting(false)
                }
            }
        }
    }

    private func legendRow(color: Color, text: String) -> some View {
        HStack(spacing: 7) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 12, height: 12)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(Color.black.opacity(0.25), lineWidth: 0.7))
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Bottom Floating Glass Control Pill

    private var bottomControlPill: some View {
        let l10n = state.l10n
        return HStack(spacing: 10) {
            if state.mode == .drift {
                // Play / Pause + Restart
                Button {
                    state.togglePlay()
                } label: {
                    Label(state.playing ? l10n.pause : (state.timeMa <= 0.05 ? l10n.replay : l10n.play),
                          systemImage: state.playing ? "pause.fill" : "play.fill")
                        .font(.callout.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(colorScheme == .dark ? .white : .black)
                .foregroundStyle(colorScheme == .dark ? .black : .white)
                .controlSize(.regular)

                Button {
                    state.restartPangaea()
                } label: {
                    Label(l10n.restart, systemImage: "backward.end.fill")
                        .font(.callout)
                }
                .buttonStyle(.bordered)

                Divider().frame(height: 18)

                // Speed selector
                HStack(spacing: 3) {
                    ForEach([0.5, 1.0, 2.0, 4.0], id: \.self) { sp in
                        pillToggle(
                            title: sp == 0.5 ? "0.5×" : "\(Int(sp))×",
                            active: state.speed == sp
                        ) {
                            state.speed = sp
                        }
                    }
                }

                Divider().frame(height: 18)
            } else {
                // Present Globe: Block resolution
                HStack(spacing: 3) {
                    ForEach(GlobeResolution.allCases) { res in
                        pillToggle(title: res.label, active: state.globeResolution == res) {
                            state.globeResolution = res
                        }
                    }
                }

                Divider().frame(height: 18)

                // Region jump buttons
                HStack(spacing: 4) {
                    ForEach(GeoCatalog.regions) { reg in
                        Button(reg.name(state.lang)) {
                            state.flyTo(lon: reg.lon, lat: reg.lat)
                        }
                        .buttonStyle(.plain)
                        .font(.caption.weight(.medium))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                    }
                }

                Divider().frame(height: 18)
            }

            // Shared atmospheric & overlay toggles
            HStack(spacing: 5) {
                Menu {
                    cloudPresetRow(.subtle, label: l10n.cloudsSubtle)
                    cloudPresetRow(.vivid, label: l10n.cloudsVivid)
                    cloudPresetRow(.off, label: l10n.cloudsOff)
                    Divider()
                    Button {
                        state.atmosphereOn.toggle()
                    } label: {
                        HStack {
                            Text(l10n.atmosphere)
                            if state.atmosphereOn { Image(systemName: "checkmark") }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: state.cloudPreset == .off ? "cloud" : "cloud.fill")
                        Text(l10n.clouds)
                    }
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(state.cloudPreset != .off ? Color.primary.opacity(0.14) : Color.clear, in: Capsule())
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                pillIconToggle(title: l10n.spin, systemImage: "arrow.triangle.2.circlepath", active: state.autoRotate) {
                    state.autoRotate.toggle()
                }
                pillIconToggle(title: l10n.graticule, systemImage: "globe", active: state.showGraticule) {
                    state.showGraticule.toggle()
                }
                pillIconToggle(title: l10n.capitals, systemImage: "mappin.and.ellipse", active: state.showCapitals) {
                    state.showCapitals.toggle()
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.10), lineWidth: 1))
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.40 : 0.12), radius: 18, y: 6)
    }

    private func cloudPresetRow(_ preset: CloudPreset, label: String) -> some View {
        Button {
            state.cloudPreset = preset
        } label: {
            HStack {
                Text(label)
                if state.cloudPreset == preset { Image(systemName: "checkmark") }
            }
        }
    }

    private func pillToggle(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(active ? .semibold : .regular).monospacedDigit())
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(active ? Color.primary : Color.clear, in: Capsule())
                .foregroundStyle(active ? (colorScheme == .dark ? Color.black : Color.white) : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func pillIconToggle(title: String, systemImage: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.caption.weight(active ? .semibold : .medium))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(active ? Color.primary : Color.primary.opacity(0.05), in: Capsule())
            .foregroundStyle(active ? (colorScheme == .dark ? Color.black : Color.white) : Color.primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Floating Frosted-Glass Capital Hover Card

    private func capitalHoverCard(index i: Int, containerSize: CGSize) -> some View {
        let cap = state.dataset.capitals[i]
        let t = (state.mode == .drift) ? state.timeMa : 0.0
        let ll = state.dataset.capitalLatLon(index: i, at: t)
        let l10n = state.l10n
        let planted = state.plantedCapitals.contains(i)
        let cardW: CGFloat = 264
        let cardH: CGFloat = 175

        var x = state.hoverPoint.x + 18
        var y = state.hoverPoint.y + 18
        if x + cardW > containerSize.width - 14 { x = state.hoverPoint.x - cardW - 18 }
        if y + cardH > containerSize.height - 84 { y = state.hoverPoint.y - cardH - 18 }
        x = max(14, x)
        y = max(14, y)

        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                Image(nsImage: state.dataset.croppedFlag(index: i))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 44, height: 33)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.7))

                VStack(alignment: .leading, spacing: 1) {
                    Text(cap.countryName(state.lang))
                        .font(.headline)
                    if state.lang != .en {
                        Text(cap.en)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 4) {
                Text(l10n.capLabel).foregroundStyle(.secondary)
                Text(cap.capitalName(state.lang))
                    .fontWeight(.semibold)
                    .foregroundStyle(accentColor)
                if state.lang != .en {
                    Text("· \(cap.cap)").foregroundStyle(.secondary)
                }
            }
            .font(.callout)

            let posTitle = (t < 0.5) ? l10n.posPresent : l10n.posPast(l10n.ageText(t))
            Text("\(posTitle): \(formatLatLon(ll.lat, ll.lon))")
                .font(.caption.monospacedDigit())

            if let n = cap.note(state.lang) {
                Text(n).font(.caption2).foregroundStyle(.secondary)
            }
            if state.mode == .drift && t > Double(cap.from) + 0.5 {
                Text(l10n.noteFrom(cap.from)).font(.caption2).foregroundStyle(.secondary)
            }
            if state.mode == .drift && cap.kind == "ocean" && t > 0.5 {
                Text(l10n.noteOcean).font(.caption2).foregroundStyle(.secondary)
            }
            if state.mode == .drift {
                Text(planted ? l10n.tipUnplant : l10n.tipPlant)
                    .font(.caption2)
                    .foregroundStyle(.secondary.opacity(0.85))
                    .padding(.top, 2)
            }
        }
        .padding(12)
        .frame(width: cardW, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
        .shadow(color: Color.black.opacity(0.22), radius: 18, y: 6)
        .position(x: x + cardW * 0.5, y: y + cardH * 0.5)
    }
}
