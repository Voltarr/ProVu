import AppKit
import SwiftUI

/// Borderless, always-on-top, draggable meter panel with adjustable opacity.
@MainActor
final class FloatingMeterWindow {
    private var panel: NSPanel?
    private let capture: AudioCaptureService
    init(capture: AudioCaptureService) { self.capture = capture }

    var isVisible: Bool { panel?.isVisible ?? false }

    func toggle() { isVisible ? hide() : show() }

    func show() {
        if panel == nil {
            let p = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 320 / VUMeterView.aspect),
                            styleMask: [.borderless, .nonactivatingPanel, .resizable],
                            backing: .buffered, defer: false)
            p.level = .floating
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.isMovableByWindowBackground = true
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = true
            p.hidesOnDeactivate = false
            p.contentAspectRatio = NSSize(width: VUMeterView.aspect, height: 1)
            p.contentView = NSHostingView(rootView: VUMeterView(capture: capture))
            p.setFrameAutosaveName("ProVuFloatingMeter")
            let onScreen = NSScreen.screens.contains { screen in
                let visible = screen.visibleFrame
                return visible.intersects(p.frame)
            }
            if !onScreen || p.frame.origin.x == 0 && p.frame.origin.y == 0 {
                p.center()
            }
            panel = p
        }
        panel?.orderFrontRegardless()
    }

    func hide() { panel?.orderOut(nil) }
    func setOpacity(_ a: Double) { panel?.alphaValue = CGFloat(a) }
}
