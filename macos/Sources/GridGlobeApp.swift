import SwiftUI
#if os(macOS)
import AppKit
#endif

@main
struct GridGlobeApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup("Grid Globe") {
            ContentView(state: state)
                #if os(macOS)
                .onAppear {
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate(ignoringOtherApps: true)
                }
                #endif
        }
        #if os(macOS)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified)
        .defaultSize(width: 1400, height: 860)
        #endif
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button(state.l10n.exportPNG) {
                    state.exportHighResPNG()
                }
                .keyboardShortcut("s", modifiers: .command)
            }

            CommandMenu(state.l10n.pick("탐색", "Navigate", "ナビゲート")) {
                Button(state.l10n.modeDrift) { state.mode = .drift }
                    .keyboardShortcut("1", modifiers: .command)
                Button(state.l10n.modeGlobe) { state.mode = .globe }
                    .keyboardShortcut("2", modifiers: .command)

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

                Button(state.l10n.infoTitle) { state.showInspector = true }
                    .keyboardShortcut("i", modifiers: .command)

                Divider()

                Button(state.isPlayingForward ? state.l10n.pause : state.l10n.play) { state.togglePlay() }
                    .keyboardShortcut(.space, modifiers: [])
                    .disabled(state.mode != .drift)

                Button(state.l10n.pick("우주 시작(빅뱅)부터 다시 재생", "Restart from Big Bang (-13.8 Ga)", "ビッグバンから最初から再生")) {
                    state.startFromBigBang()
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(state.mode != .drift)

                Button(state.l10n.pick("태초 → 현재 지구 생성 하강", "Big Bang → Earth Genesis Descent", "太古→現在 形成降下")) {
                    state.toggleGenesisDescent()
                }
                .keyboardShortcut(.space, modifiers: .shift)
                .disabled(state.mode != .drift)

                Button(state.l10n.pick("지구 → 우주 끝(태초) 역행", "Rewind Outward to Big Bang", "地球→宇宙の果てへ遡る")) {
                    state.startCosmicRewind()
                }
                .disabled(state.mode != .drift)

                Button(state.l10n.pick("지구로 즉시 복귀", "Return to Earth", "地球へ戻る")) {
                    state.returnToEarth()
                }
                .keyboardShortcut("0", modifiers: .command)
                .disabled(state.mode != .drift)

                Menu(state.l10n.pick("우주 스케일 이동", "Jump to Cosmic Scale", "宇宙スケール移動")) {
                    ForEach(CosmicScaleCatalog.tiers) { tier in
                        Button("\(tier.id + 1). \(tier.name(state.lang))") {
                            state.jumpToScaleTier(tier.id)
                        }
                        .keyboardShortcut(KeyEquivalent(Character("\(tier.id + 1)")), modifiers: .option)
                    }
                }
                .disabled(state.mode != .drift)

                Button(state.l10n.restart) { state.restartPangaea() }
                    .keyboardShortcut("r", modifiers: [.command, .option])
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

                Toggle(state.l10n.pick("우주 3D 천체 라벨", "Cosmic 3D Labels", "宇宙3D天体ラベル"), isOn: $state.showCosmicLabels)
                Toggle(state.l10n.pick("축소 시 생성 시대 연동", "Link Zoom-Out to Formation Era", "縮小時に形成時代を連動"), isOn: $state.cosmicGenesisLinked)

                Divider()

                Menu(state.l10n.pick("대륙 표현 방식", "Continent Style", "大陸の表示スタイル")) {
                    Button(ContinentStyle.stepped.fullLabel(state.lang)) { state.continentStyle = .stepped }
                        .keyboardShortcut("1", modifiers: .control)
                    Button(ContinentStyle.curved.fullLabel(state.lang)) { state.continentStyle = .curved }
                        .keyboardShortcut("2", modifiers: .control)
                    Button(ContinentStyle.relief.fullLabel(state.lang)) { state.continentStyle = .relief }
                        .keyboardShortcut("3", modifiers: .control)
                    Divider()
                    Button(state.l10n.pick("다음 대륙 스타일로 전환", "Cycle Continent Style", "次の大陸スタイルに切替")) {
                        state.cycleContinentStyle()
                    }
                    .keyboardShortcut("g", modifiers: .command)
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
                Menu(state.l10n.pick("크리스털 글래스 UI", "Crystal Glass UI", "クリスタルガラスUI")) {
                    ForEach(CrystalGlassStyle.allCases) { gs in
                        Button(gs.title(state.lang)) {
                            withAnimation(.easeInOut(duration: 0.22)) { state.glassStyle = gs }
                        }
                    }
                    Divider()
                    Button(state.l10n.pick("크리스털 글래스 전환 (균형 ↔ 초투명)", "Toggle Crystal Glass (Balanced ↔ Ultra-Clear)", "クリスタルガラス切替")) {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            state.glassStyle = (state.glassStyle == .balanced) ? .ultraClear : .balanced
                        }
                    }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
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
