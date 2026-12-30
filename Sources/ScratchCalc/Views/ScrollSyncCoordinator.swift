import AppKit

struct EditorMetrics: Equatable {
    let fontSize: CGFloat

    init(fontSize: Double = 14.0) {
        self.fontSize = CGFloat(max(11.0, min(24.0, fontSize)))
    }

    var lineHeight: CGFloat {
        (fontSize * 2.0 + 6.0).rounded()
    }

    var baselineOffset: CGFloat {
        ((lineHeight + fontSize * 0.72) / 2.0).rounded()
    }

    var caretHeight: CGFloat {
        (fontSize * 1.28).rounded()
    }

    var headingFontSize: CGFloat {
        fontSize + 2.0
    }

    var resultFontSize: CGFloat {
        max(10.5, fontSize - 0.5)
    }
}

enum EditorLayout {
    static let lineHeight: CGFloat = 34.0
    static let topPadding: CGFloat = 6.0
    static let horizontalPadding: CGFloat = 14.0

    static let ruleLineColor = NSColor(
        name: nil,
        dynamicProvider: { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor.white.withAlphaComponent(0.16)
            } else {
                return NSColor.black.withAlphaComponent(0.08)
            }
        }
    )
    static let activeLineHighlightColor = NSColor(
        name: nil,
        dynamicProvider: { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor.white.withAlphaComponent(0.06)
            } else {
                return NSColor(red: 0xF2 / 255.0, green: 0xF3 / 255.0, blue: 0xF5 / 255.0, alpha: 1.0)
            }
        }
    )

    static let variableBlue = NSColor(
        name: nil,
        dynamicProvider: { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor(red: 0x60 / 255.0, green: 0xA5 / 255.0, blue: 0xFA / 255.0, alpha: 1.0)
            } else {
                return NSColor(red: 0x1A / 255.0, green: 0x73 / 255.0, blue: 0xE8 / 255.0, alpha: 1.0)
            }
        }
    )
    static let commentGray = NSColor(red: 0x9A / 255.0, green: 0xA0 / 255.0, blue: 0xA6 / 255.0, alpha: 1.0)
    static let resultGreen = NSColor(
        name: nil,
        dynamicProvider: { appearance in
            if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
                return NSColor(red: 0x34 / 255.0, green: 0xD3 / 255.0, blue: 0x99 / 255.0, alpha: 1.0)
            } else {
                return NSColor(red: 0x18 / 255.0, green: 0x80 / 255.0, blue: 0x38 / 255.0, alpha: 1.0)
            }
        }
    )
}

@MainActor
final class ScrollSyncCoordinator: NSObject {
    weak var leftScrollView: NSScrollView?
    weak var rightScrollView: NSScrollView?
    private var isSyncing = false

    func attachLeft(_ scrollView: NSScrollView) {
        leftScrollView = scrollView
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(leftDidScroll(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    func attachRight(_ scrollView: NSScrollView) {
        rightScrollView = scrollView
        scrollView.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(rightDidScroll(_:)),
            name: NSView.boundsDidChangeNotification,
            object: scrollView.contentView
        )
    }

    @objc private func leftDidScroll(_ notification: Notification) {
        guard !isSyncing,
              let left = leftScrollView,
              let right = rightScrollView else { return }
        isSyncing = true
        syncRightHeightToMatchLeft()
        let y = left.contentView.bounds.origin.y
        if abs(right.contentView.bounds.origin.y - y) > 0.5 {
            right.contentView.scroll(to: NSPoint(x: 0, y: y))
            right.reflectScrolledClipView(right.contentView)
        }
        isSyncing = false
    }

    @objc private func rightDidScroll(_ notification: Notification) {
        guard !isSyncing,
              let left = leftScrollView,
              let right = rightScrollView else { return }
        isSyncing = true
        let y = right.contentView.bounds.origin.y
        if abs(left.contentView.bounds.origin.y - y) > 0.5 {
            left.contentView.scroll(to: NSPoint(x: left.contentView.bounds.origin.x, y: y))
            left.reflectScrolledClipView(left.contentView)
        }
        isSyncing = false
    }

    func syncRightHeightToMatchLeft() {
        guard let left = leftScrollView,
              let right = rightScrollView,
              let leftDoc = left.documentView,
              let rightDoc = right.documentView else { return }
        let targetHeight = max(right.contentSize.height, leftDoc.frame.height)
        if abs(rightDoc.frame.height - targetHeight) > 0.5 {
            var frame = rightDoc.frame
            frame.size.height = targetHeight
            rightDoc.frame = frame
        }
    }

    func syncScrollPositionFromLeft() {
        guard let left = leftScrollView,
              let right = rightScrollView else { return }
        syncRightHeightToMatchLeft()
        let y = left.contentView.bounds.origin.y
        if abs(right.contentView.bounds.origin.y - y) > 0.5 {
            right.contentView.scroll(to: NSPoint(x: 0, y: y))
            right.reflectScrolledClipView(right.contentView)
        }
    }
}
