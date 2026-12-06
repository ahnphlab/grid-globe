import SwiftUI
import AppKit

@main
struct GridGlobeApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("Grid Globe") {
            ContentView(state: state)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1400, height: 860)
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button(state.l10n.exportPNG) {
                    state.exportHighResPNG()
                }
                .keyboardShortcut("s", modifiers: .command)
                .disabled(state.mode == .maps)
            }

            CommandMenu(state.l10n.pick("탐색", "Navigate", "ナビゲート")) {
                Button(state.l10n.modeDrift) { state.mode = .drift }
                    .keyboardShortcut("1", modifiers: .command)
                Button(state.l10n.modeGlobe) { state.mode = .globe }
                    .keyboardShortcut("2", modifiers: .command)
                Button(state.l10n.modeMaps) { state.mode = .maps }
                    .keyboardShortcut("3", modifiers: .command)

                Divider()

                Button(state.l10n.pick("우주 타임라인 패널 토글", "Toggle Cosmic Timeline Panel", "宇宙タイムライン切替")) {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                        state.showCosmicTimeline.toggle()
                    }
                }
                .keyboardShortcut("t", modifiers: .command)
                .disabled(state.mode != .drift)

                Button(state.l10n.pick("가로 파노라마 타임라인 열기", "Open Full-Width Panorama", "ワイドパノラマを開く")) {
                    state.showPanorama = true
                }
                .keyboardShortcut("t", modifiers: [.command, .shift])

                Button(state.l10n.pick("현재 시대 생물 도감 열기", "Open Era Fauna Encyclopedia", "時代生物図鑑を開く")) {
                    state.selectedEraDetail = state.currentSpecimen
                }
                .keyboardShortcut("e", modifiers: .command)

                Divider()

                Button(state.l10n.searchTitle) { state.showSearch = true }
                    .keyboardShortcut("f", modifiers: .command)
                    .disabled(state.mode == .maps)

                Button(state.l10n.infoTitle) { state.showInspector = true }
                    .keyboardShortcut("i", modifiers: .command)

                Divider()

                Button(state.playing ? state.l10n.pause : state.l10n.play) { state.togglePlay() }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(state.mode != .drift)

                Button(state.l10n.restart) { state.restartPangaea() }
                    .keyboardShortcut("r", modifiers: .command)
                    .disabled(state.mode != .drift)
            }

            CommandMenu(state.l10n.pick("보기", "View", "表示")) {
                Menu(state.l10n.pick("좌측 아코디언 확대", "Left Accordion Focus", "左アコーディオン拡大")) {
                    ForEach(AccordionFocus.allCases) { f in
                        Button(f.shortLabel(state.lang)) {
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                state.accordionFocus = f
                            }
                        }
                    }
                }

                Divider()

                Button(state.l10n.cloudsSubtle) { state.cloudPreset = .subtle }
                Button(state.l10n.cloudsVivid) { state.cloudPreset = .vivid }
                Button(state.l10n.cloudsOff) { state.cloudPreset = .off }

                Divider()

                Toggle(state.l10n.atmosphere, isOn: $state.atmosphereOn)
                Toggle(state.l10n.spin, isOn: $state.autoRotate)
                Toggle(state.l10n.graticule, isOn: $state.showGraticule)
                Toggle(state.l10n.capitals, isOn: $state.showCapitals)

                Divider()

                Menu(state.l10n.pick("언어", "Language", "言語")) {
                    ForEach(AppLang.allCases) { l in
                        Button(l.badge) { state.lang = l }
                    }
                }
                Menu(state.l10n.themeTitle) {
                    Button(state.l10n.themeSystem) { state.theme = .system }
                    Button(state.l10n.themeLight) { state.theme = .light }
                    Button(state.l10n.themeDark) { state.theme = .dark }
                }
            }
        }
    }
}
