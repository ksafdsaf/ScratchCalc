import SwiftUI
import AppKit

struct WindowAccessor: NSViewRepresentable {
    let alwaysOnTop: Bool

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.level = alwaysOnTop ? .floating : .normal
                window.minSize = NSSize(width: 640, height: 420)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                window.level = alwaysOnTop ? .floating : .normal
            }
        }
    }
}
