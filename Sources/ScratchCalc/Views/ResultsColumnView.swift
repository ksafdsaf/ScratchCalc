import SwiftUI
import AppKit

struct ResultsColumnView: NSViewRepresentable {
    let results: [EvaluationResult]
    let currentLineIndex: Int
    let fontSize: Double
    let scrollSync: ScrollSyncCoordinator
    let onCopyLine: (String) -> Void

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = false
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let canvas = ResultsCanvasView()
        canvas.onCopyLine = onCopyLine
        scrollView.documentView = canvas
        scrollSync.attachRight(scrollView)

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let canvas = scrollView.documentView as? ResultsCanvasView else { return }
        let metrics = EditorMetrics(fontSize: fontSize)
        canvas.results = results
        canvas.activeLineIndex = currentLineIndex
        canvas.metrics = metrics
        canvas.onCopyLine = onCopyLine

        let leftDocHeight = scrollSync.leftScrollView?.documentView?.frame.height ?? 0
        let minHeight = max(
            scrollView.contentSize.height,
            leftDocHeight,
            EditorLayout.topPadding * 2 + CGFloat(max(results.count, 1)) * metrics.lineHeight
        )
        let width = max(scrollView.contentSize.width, 120)
        if abs(canvas.frame.height - minHeight) > 0.5 || abs(canvas.frame.width - width) > 0.5 {
            canvas.frame = NSRect(x: 0, y: 0, width: width, height: minHeight)
        }
        scrollSync.syncScrollPositionFromLeft()
        canvas.needsDisplay = true
    }
}

final class ResultsCanvasView: NSView {
    var results: [EvaluationResult] = []
    var activeLineIndex: Int = 0
    var metrics = EditorMetrics()
    var hoveredLineIndex: Int? = nil
    var onCopyLine: ((String) -> Void)?

    private var trackingArea: NSTrackingArea?

    override var isFlipped: Bool { true }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    private func lineIndex(at point: NSPoint) -> Int? {
        let relY = point.y - EditorLayout.topPadding
        guard relY >= 0 else { return nil }
        let idx = Int(floor(relY / metrics.lineHeight))
        guard idx >= 0 && idx < results.count else { return nil }
        return idx
    }

    override func mouseMoved(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        let idx = lineIndex(at: pt)
        let validIdx = (idx != nil && !results[idx!].isEmpty) ? idx : nil
        if hoveredLineIndex != validIdx {
            hoveredLineIndex = validIdx
            needsDisplay = true
        }
        if validIdx != nil {
            NSCursor.pointingHand.set()
        } else {
            NSCursor.arrow.set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredLineIndex != nil {
            hoveredLineIndex = nil
            needsDisplay = true
        }
        NSCursor.arrow.set()
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if let idx = lineIndex(at: pt), !results[idx].isEmpty {
            onCopyLine?(results[idx].copyValue)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let lineHeight = metrics.lineHeight
        let topPad = EditorLayout.topPadding

        // 1. Active line highlight
        let activeY = topPad + CGFloat(activeLineIndex) * lineHeight
        let activeRect = NSRect(x: dirtyRect.minX, y: activeY, width: dirtyRect.width, height: lineHeight)
        if activeRect.intersects(dirtyRect) {
            EditorLayout.activeLineHighlightColor.setFill()
            activeRect.fill()
        }

        // 2. Hovered row subtle highlight
        if let hIdx = hoveredLineIndex, hIdx != activeLineIndex {
            let hoverY = topPad + CGFloat(hIdx) * lineHeight
            let hoverRect = NSRect(x: dirtyRect.minX, y: hoverY, width: dirtyRect.width, height: lineHeight)
            if hoverRect.intersects(dirtyRect) {
                NSColor.labelColor.withAlphaComponent(0.03).setFill()
                hoverRect.fill()
            }
        }

        // 3. Horizontal ruled lines
        EditorLayout.ruleLineColor.setStroke()
        let path = NSBezierPath()
        path.lineWidth = 1.0
        let firstLine = max(1, Int(floor((dirtyRect.minY - topPad) / lineHeight)))
        let lastLine = max(firstLine, Int(ceil((dirtyRect.maxY - topPad) / lineHeight)) + 1)
        for i in firstLine...lastLine {
            let y = topPad + CGFloat(i) * lineHeight - 0.5
            path.move(to: NSPoint(x: dirtyRect.minX, y: y))
            path.line(to: NSPoint(x: dirtyRect.maxX, y: y))
        }
        path.stroke()

        // 4. Draw result texts
        let font = NSFont.monospacedDigitSystemFont(ofSize: metrics.resultFontSize, weight: .medium)
        let greenAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: EditorLayout.resultGreen
        ]
        let blueAttrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: EditorLayout.variableBlue
        ]

        for result in results {
            guard !result.isEmpty else { continue }
            let rowY = topPad + CGFloat(result.lineIndex) * lineHeight
            let rowRect = NSRect(x: 0, y: rowY, width: bounds.width, height: lineHeight)
            guard rowRect.intersects(dirtyRect) else { continue }

            let attrStr = NSMutableAttributedString()
            if let varName = result.assignedVariableName {
                attrStr.append(NSAttributedString(string: varName, attributes: blueAttrs))
                attrStr.append(NSAttributedString(string: " = \(result.displayText)", attributes: greenAttrs))
            } else {
                attrStr.append(NSAttributedString(string: result.displayText, attributes: greenAttrs))
            }

            let textSize = attrStr.size()
            let drawY = rowY + (lineHeight - textSize.height) / 2.0
            let maxWidth = max(bounds.width - 24, 40)
            let drawRect = NSRect(x: 12, y: drawY, width: maxWidth, height: textSize.height + 2)
            attrStr.draw(with: drawRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
        }
    }
}
