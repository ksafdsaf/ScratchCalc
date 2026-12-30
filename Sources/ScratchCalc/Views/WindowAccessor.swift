import SwiftUI
import AppKit

extension AppearanceMode {
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

struct WindowAccessor: NSViewRepresentable {
    let alwaysOnTop: Bool
    let appearanceMode: AppearanceMode

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            apply(to: view.window)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            apply(to: nsView.window)
        }
    }

    private func apply(to window: NSWindow?) {
        let appearance = appearanceMode.nsAppearance
        NSApp.appearance = appearance
        if let window {
            window.level = alwaysOnTop ? .floating : .normal
            window.minSize = NSSize(width: 640, height: 420)
            window.appearance = appearance
        }
    }
}
