import SwiftUI
import MetalKit

#if os(macOS)
import AppKit

final class InteractiveMTKView: MTKView {
    var renderer: MetalGlobeRenderer?
    var state: AppState?
    private var trackingAreaRef: NSTrackingArea?
    private var downPoint: CGPoint?
    private var lastDragPoint: CGPoint?

    override var acceptsFirstResponder: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingAreaRef { removeTrackingArea(ta) }
        let opts: NSTrackingArea.Options = [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect]
        let ta = NSTrackingArea(rect: bounds, options: opts, owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingAreaRef = ta
    }

    private func topLeftPoint(from event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: p.x, y: bounds.height - p.y)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let pt = topLeftPoint(from: event)
        if event.clickCount == 2 {
            renderer?.resetZoomOrZoomIn()
            return
        }
        downPoint = pt
        lastDragPoint = pt
        renderer?.isDragging = true
        renderer?.velLon = 0
        renderer?.velLat = 0
        NSCursor.closedHand.push()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let renderer = renderer, let prev = lastDragPoint, bounds.height > 0 else { return }
        let pt = topLeftPoint(from: event)
        let dx = Double(pt.x - prev.x)
        let dy = Double(pt.y - prev.y)
        lastDragPoint = pt

        let distFactor = min(3.4, max(0.35, renderer.dist - 1.0))
        let k = 60.0 / Double(bounds.height) * distFactor
        renderer.velLon = -dx * k
        renderer.velLat = dy * k
        renderer.lonDeg += renderer.velLon
        renderer.latDeg = max(-89.5, min(89.5, renderer.latDeg + renderer.velLat))
        renderer.markDirty()
        if state?.hoveredCapital != nil {
            state?.hoveredCapital = nil
        }
    }

    override func mouseUp(with event: NSEvent) {
        NSCursor.pop()
        renderer?.isDragging = false
        let pt = topLeftPoint(from: event)
        if let down = downPoint, hypot(pt.x - down.x, pt.y - down.y) < 5.0 {
            if let renderer = renderer, let state = state {
                if let idx = renderer.pickCapital(at: pt, in: bounds.size) {
                    if state.mode == .drift {
                        state.togglePlant(index: idx)
                    }
                    state.hoveredCapital = idx
                    state.hoverPoint = pt
                } else {
                    state.hoveredCapital = nil
                }
            }
        }
        downPoint = nil
        lastDragPoint = nil
    }

    override func mouseMoved(with event: NSEvent) {
        guard let renderer = renderer, let state = state, !renderer.isDragging else { return }
        let pt = topLeftPoint(from: event)
        if let idx = renderer.pickCapital(at: pt, in: bounds.size) {
            if state.hoveredCapital != idx {
                state.hoveredCapital = idx
                renderer.markDirty()
            }
            state.hoverPoint = pt
        } else if state.hoveredCapital != nil {
            state.hoveredCapital = nil
            renderer.markDirty()
        }

        if state.mode == .globe {
            if let info = renderer.surfaceCoord(at: pt, in: bounds.size) {
                let coords = formatLatLon(info.lat, info.lon)
                state.cursorReadout = "\(coords)  ·  \(state.l10n.cellReadout(cx: info.cx, cy: info.cy))"
            } else if !state.cursorReadout.isEmpty {
                state.cursorReadout = ""
            }
        }
    }

    override func mouseExited(with event: NSEvent) {
        state?.hoveredCapital = nil
        state?.cursorReadout = ""
        renderer?.markDirty()
    }

    override func scrollWheel(with event: NSEvent) {
        guard let renderer = renderer else { return }
        let dy = event.hasPreciseScrollingDeltas ? Double(event.scrollingDeltaY) * 0.0045 : Double(event.scrollingDeltaY) * 0.035
        renderer.zoom(factor: exp(-dy))
    }

    override func magnify(with event: NSEvent) {
        guard let renderer = renderer else { return }
        renderer.zoom(factor: exp(-Double(event.magnification) * 1.15))
    }

    override func keyDown(with event: NSEvent) {
        guard let state = state else { super.keyDown(with: event); return }
        if state.mode == .drift {
            switch event.keyCode {
            case 49: // Space / Shift+Space
                if event.modifierFlags.contains(.shift) {
                    state.toggleGenesisDescent()
                } else {
                    state.togglePlay()
                }
                return
            case 126:
                state.stepTime(by: -1)
                return
            case 125:
                state.stepTime(by: 1)
                return
            case 116:
                state.stepTime(by: -10)
                return
            case 121:
                state.stepTime(by: 10)
                return
            default:
                break
            }
        }
        super.keyDown(with: event)
    }
}

struct MetalGlobeView: NSViewRepresentable {
    let state: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeNSView(context: Context) -> InteractiveMTKView {
        let renderer = context.coordinator.renderer
        let view = InteractiveMTKView(frame: .zero, device: renderer?.device)
        view.colorPixelFormat = .bgra8Unorm
        if renderer?.usesMemorylessMSAA == true {
            view.sampleCount = 1
            view.depthStencilPixelFormat = .invalid
        } else {
            view.sampleCount = 4
            view.depthStencilPixelFormat = .depth32Float
        }
        let maxHz = NSScreen.main?.maximumFramesPerSecond ?? 60
        let clampedHz = max(60, min(120, maxHz))
        let targetHz = DevicePerformanceProfile.targetMaxFPS(hardwareMaxHz: clampedHz)
        view.preferredFramesPerSecond = targetHz
        view.autoResizeDrawable = true
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.layer?.isOpaque = true

        view.renderer = renderer
        view.state = state
        view.delegate = renderer
        renderer?.hardwareMaxHz = clampedHz
        renderer?.nativeMaxHz = targetHz
        renderer?.mtkView = view
        return view
    }

    func updateNSView(_ nsView: InteractiveMTKView, context: Context) {
    }

    @MainActor
    final class Coordinator {
        let renderer: MetalGlobeRenderer?
        init(state: AppState) {
            self.renderer = MetalGlobeRenderer(state: state)
        }
    }
}

#elseif os(iOS)
import UIKit

/// Native 120 Hz ProMotion Multi-Touch Metal Canvas for iPad, Foldable iPhone (Folded/Unfolded), & iPhone!
final class TouchMTKView: MTKView, UIGestureRecognizerDelegate {
    var renderer: MetalGlobeRenderer?
    var state: AppState?
    private var lastPanPoint: CGPoint = .zero
    private var lastPinchScale: CGFloat = 1.0

    func installGestures() {
        isMultipleTouchEnabled = true

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 2
        pan.delegate = self
        addGestureRecognizer(pan)

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        addGestureRecognizer(pinch)

        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)

        let singleTap = UITapGestureRecognizer(target: self, action: #selector(handleSingleTap(_:)))
        singleTap.numberOfTapsRequired = 1
        singleTap.require(toFail: doubleTap)
        addGestureRecognizer(singleTap)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        return (gestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer is UIPinchGestureRecognizer)
            || (gestureRecognizer is UIPinchGestureRecognizer && otherGestureRecognizer is UIPanGestureRecognizer)
    }

    @objc private func handlePan(_ g: UIPanGestureRecognizer) {
        guard let renderer = renderer, bounds.height > 0 else { return }
        let pt = g.location(in: self)
        switch g.state {
        case .began:
            lastPanPoint = pt
            renderer.isDragging = true
            renderer.velLon = 0
            renderer.velLat = 0
            if state?.hoveredCapital != nil { state?.hoveredCapital = nil }
        case .changed:
            let dx = Double(pt.x - lastPanPoint.x)
            let dy = Double(pt.y - lastPanPoint.y)
            lastPanPoint = pt
            let distFactor = min(3.4, max(0.35, renderer.dist - 1.0))
            let k = 66.0 / Double(bounds.height) * distFactor
            renderer.velLon = -dx * k
            renderer.velLat = dy * k
            renderer.lonDeg += renderer.velLon
            renderer.latDeg = max(-89.5, min(89.5, renderer.latDeg + renderer.velLat))
            renderer.markDirty()
        case .ended, .cancelled, .failed:
            renderer.isDragging = false
            renderer.markDirty()
        default:
            break
        }
    }

    @objc private func handlePinch(_ g: UIPinchGestureRecognizer) {
        guard let renderer = renderer else { return }
        switch g.state {
        case .began:
            lastPinchScale = g.scale
            renderer.markDirty()
        case .changed:
            let ratio = Double(max(0.5, min(2.0, lastPinchScale / max(0.01, g.scale))))
            lastPinchScale = g.scale
            renderer.zoom(factor: pow(ratio, 1.25))
        case .ended, .cancelled:
            lastPinchScale = 1.0
        default:
            break
        }
    }

    @objc private func handleSingleTap(_ g: UITapGestureRecognizer) {
        guard let renderer = renderer, let state = state else { return }
        let pt = g.location(in: self)
        if let idx = renderer.pickCapital(at: pt, in: bounds.size) {
            if state.mode == .drift {
                state.togglePlant(index: idx)
            }
            state.hoveredCapital = idx
            state.hoverPoint = pt
        } else {
            state.hoveredCapital = nil
        }
        renderer.markDirty()
    }

    @objc private func handleDoubleTap(_ g: UITapGestureRecognizer) {
        renderer?.resetZoomOrZoomIn()
        PlatformHaptics.alignment()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        refreshDisplayHz()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        refreshDisplayHz()
        renderer?.markDirty()
    }

    private func refreshDisplayHz() {
        if let screen = window?.windowScene?.screen {
            let hwHz = max(60, min(120, screen.maximumFramesPerSecond))
            renderer?.hardwareMaxHz = hwHz
            let targetHz = DevicePerformanceProfile.targetMaxFPS(hardwareMaxHz: hwHz)
            if preferredFramesPerSecond != targetHz {
                preferredFramesPerSecond = targetHz
            }
            renderer?.nativeMaxHz = targetHz
            let targetScale = DevicePerformanceProfile.targetContentScale(nativeScale: screen.nativeScale)
            if abs(contentScaleFactor - targetScale) > 0.05 {
                contentScaleFactor = targetScale
            }
        }
    }
}

struct MetalGlobeView: UIViewRepresentable {
    let state: AppState

    func makeCoordinator() -> Coordinator {
        Coordinator(state: state)
    }

    func makeUIView(context: Context) -> TouchMTKView {
        let renderer = context.coordinator.renderer
        let view = TouchMTKView(frame: .zero, device: renderer?.device)
        view.colorPixelFormat = .bgra8Unorm
        if renderer?.usesMemorylessMSAA == true {
            view.sampleCount = 1
            view.depthStencilPixelFormat = .invalid
        } else {
            view.sampleCount = 4
            view.depthStencilPixelFormat = .depth32Float
        }
        let sceneScreen = (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen
        let hwHz = max(60, min(120, sceneScreen?.maximumFramesPerSecond ?? 120))
        let targetHz = DevicePerformanceProfile.targetMaxFPS(hardwareMaxHz: hwHz)
        view.preferredFramesPerSecond = targetHz
        if let nativeScale = sceneScreen?.nativeScale {
            view.contentScaleFactor = DevicePerformanceProfile.targetContentScale(nativeScale: nativeScale)
        }
        view.autoResizeDrawable = true
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.isOpaque = true

        view.renderer = renderer
        view.state = state
        view.delegate = renderer
        view.installGestures()
        renderer?.hardwareMaxHz = hwHz
        renderer?.nativeMaxHz = targetHz
        renderer?.mtkView = view
        return view
    }

    func updateUIView(_ uiView: TouchMTKView, context: Context) {
    }

    @MainActor
    final class Coordinator {
        let renderer: MetalGlobeRenderer?
        init(state: AppState) {
            self.renderer = MetalGlobeRenderer(state: state)
        }
    }
}
#endif
