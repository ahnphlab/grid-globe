import SwiftUI
import MetalKit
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
        // Natural trackpad two-finger scroll or mouse wheel zooms smoothly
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
            case 126: // Up arrow -> closer to present
                state.stepTime(by: -1)
                return
            case 125: // Down arrow -> deeper in past
                state.stepTime(by: 1)
                return
            case 116: // PageUp
                state.stepTime(by: -10)
                return
            case 121: // PageDown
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
            // Apple Silicon TBDR path: MetalGlobeRenderer owns zero-RAM `.memoryless` 4x MSAA Color + Depth tiles!
            view.sampleCount = 1
            view.depthStencilPixelFormat = .invalid
        } else {
            view.sampleCount = 4
            view.depthStencilPixelFormat = .depth32Float
        }
        let maxHz = NSScreen.main?.maximumFramesPerSecond ?? 60
        let clampedHz = max(60, min(120, maxHz))
        view.preferredFramesPerSecond = clampedHz
        view.enableSetNeedsDisplay = false
        view.isPaused = false
        view.layer?.isOpaque = true

        view.renderer = renderer
        view.state = state
        view.delegate = renderer
        renderer?.nativeMaxHz = clampedHz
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
