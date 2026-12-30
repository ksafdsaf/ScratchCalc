import SwiftUI
import AppKit

struct RuleTextView: NSViewRepresentable {
    @Binding var text: String
    @Binding var currentLineIndex: Int
    let tabID: UUID
    let fontSize: Double
    let scrollSync: ScrollSyncCoordinator
    let onRegisterTextView: (NSTextView) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = RuledScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textStorage = NSTextStorage()
        let layoutManager = NSLayoutManager()
        layoutManager.usesFontLeading = false
        layoutManager.delegate = context.coordinator

        let textContainer = NSTextContainer(size: NSSize(width: 100_000, height: CGFloat.greatestFiniteMagnitude))
        textContainer.lineFragmentPadding = 0
        textContainer.widthTracksTextView = false
        layoutManager.addTextContainer(textContainer)
        textStorage.addLayoutManager(layoutManager)

        let textView = RuledNSTextView(frame: .zero, textContainer: textContainer)
        textView.delegate = context.coordinator
        textView.isEditable = true
        textView.isSelectable = true
        textView.allowsUndo = true
        textView.isRichText = false
        textView.usesFindBar = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: EditorLayout.horizontalPadding, height: EditorLayout.topPadding)
        textView.minSize = NSSize(width: 0, height: 0)
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isHorizontallyResizable = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]

        let metrics = EditorMetrics(fontSize: fontSize)
        context.coordinator.metrics = metrics
        let style = Self.makeParagraphStyle(metrics: metrics)
        textView.metrics = metrics
        textView.defaultParagraphStyle = style
        textView.typingAttributes = Self.baseAttributes(paragraphStyle: style, metrics: metrics)

        scrollView.documentView = textView
        scrollSync.attachLeft(scrollView)

        context.coordinator.textView = textView
        context.coordinator.lastTabID = tabID
        textView.string = text
        Self.applySyntaxHighlighting(to: textView, metrics: metrics)
        textView.activeLineIndex = currentLineIndex

        DispatchQueue.main.async {
            onRegisterTextView(textView)
        }

        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        context.coordinator.parent = self
        guard let textView = context.coordinator.textView else { return }

        let metrics = EditorMetrics(fontSize: fontSize)
        let metricsChanged = context.coordinator.metrics != metrics
        if metricsChanged {
            context.coordinator.metrics = metrics
            textView.metrics = metrics
            let style = Self.makeParagraphStyle(metrics: metrics)
            textView.defaultParagraphStyle = style
            textView.typingAttributes = Self.baseAttributes(paragraphStyle: style, metrics: metrics)
        }

        let tabChanged = context.coordinator.lastTabID != tabID
        if tabChanged {
            context.coordinator.lastTabID = tabID
            context.coordinator.isProgrammaticUpdate = true
            textView.string = text
            Self.applySyntaxHighlighting(to: textView, metrics: metrics)
            textView.undoManager?.removeAllActions()
            context.coordinator.isProgrammaticUpdate = false
            scrollView.contentView.scroll(to: .zero)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        } else if textView.string != text && !textView.hasMarkedText() {
            let selected = textView.selectedRange()
            context.coordinator.isProgrammaticUpdate = true
            textView.string = text
            Self.applySyntaxHighlighting(to: textView, metrics: metrics)
            let safeLoc = min(selected.location, (text as NSString).length)
            textView.setSelectedRange(NSRange(location: safeLoc, length: 0))
            context.coordinator.isProgrammaticUpdate = false
        } else if metricsChanged && !textView.hasMarkedText() {
            context.coordinator.isProgrammaticUpdate = true
            Self.applySyntaxHighlighting(to: textView, metrics: metrics)
            if let lm = textView.layoutManager, let tc = textView.textContainer, let storage = textView.textStorage {
                lm.invalidateLayout(forCharacterRange: NSRange(location: 0, length: storage.length), actualCharacterRange: nil)
                lm.ensureLayout(for: tc)
            }
            context.coordinator.isProgrammaticUpdate = false
            textView.needsDisplay = true
            scrollSync.syncScrollPositionFromLeft()
        }

        if textView.activeLineIndex != currentLineIndex {
            textView.activeLineIndex = currentLineIndex
            textView.needsDisplay = true
        }
    }

    static func makeParagraphStyle(metrics: EditorMetrics) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = metrics.lineHeight
        style.maximumLineHeight = metrics.lineHeight
        style.lineBreakMode = .byClipping
        return style
    }

    static func baseAttributes(paragraphStyle: NSParagraphStyle, metrics: EditorMetrics) -> [NSAttributedString.Key: Any] {
        [
            .font: NSFont.systemFont(ofSize: metrics.fontSize, weight: .regular),
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraphStyle
        ]
    }

    static func applySyntaxHighlighting(to textView: NSTextView, metrics: EditorMetrics) {
        guard !textView.hasMarkedText(),
              let storage = textView.textStorage else { return }

        let fullString = storage.string
        let nsString = fullString as NSString
        let fullRange = NSRange(location: 0, length: nsString.length)
        let style = makeParagraphStyle(metrics: metrics)
        let baseAttrs = baseAttributes(paragraphStyle: style, metrics: metrics)

        let selectedRanges = textView.selectedRanges

        storage.beginEditing()
        storage.setAttributes(baseAttrs, range: fullRange)

        var knownVariables = Set<String>()
        var lineStart = 0

        nsString.enumerateSubstrings(in: fullRange, options: [.byLines, .substringNotRequired]) { _, substringRange, enclosingRange, _ in
            let lineStr = nsString.substring(with: substringRange)

            // 1. Check inline comment ';'
            var codeEndInLine = lineStr.count
            if let semiIdx = lineStr.firstIndex(of: ";") {
                let semiOffset = lineStr.distance(from: lineStr.startIndex, to: semiIdx)
                let commentNSRange = NSRange(
                    location: substringRange.location + semiOffset,
                    length: substringRange.length - semiOffset
                )
                storage.addAttribute(.foregroundColor, value: EditorLayout.commentGray, range: commentNSRange)
                codeEndInLine = semiOffset
            }

            let codePart = String(lineStr.prefix(codeEndInLine))
            let trimmedCode = codePart.trimmingCharacters(in: .whitespaces)

            // 2. Check '#' heading
            if trimmedCode.hasPrefix("#") {
                let headingRange = NSRange(location: substringRange.location, length: codeEndInLine)
                storage.addAttributes([
                    .font: NSFont.systemFont(ofSize: metrics.headingFontSize, weight: .semibold),
                    .foregroundColor: NSColor.labelColor
                ], range: headingRange)
                lineStart = enclosingRange.upperBound
                return
            }

            // 3. Check variable assignment LHS
            var rhsSearchStart = 0
            if let eqIdx = codePart.firstIndex(of: "=") {
                let lhsRaw = String(codePart[..<eqIdx])
                let lhsTrimmed = lhsRaw.trimmingCharacters(in: .whitespaces)
                if !lhsTrimmed.isEmpty && isIdentifier(lhsTrimmed) {
                    knownVariables.insert(lhsTrimmed)
                    if let lhsRangeInCode = codePart.range(of: lhsTrimmed) {
                        let offset = codePart.distance(from: codePart.startIndex, to: lhsRangeInCode.lowerBound)
                        let len = (lhsTrimmed as NSString).length
                        storage.addAttribute(
                            .foregroundColor,
                            value: EditorLayout.variableBlue,
                            range: NSRange(location: substringRange.location + offset, length: len)
                        )
                    }
                    rhsSearchStart = codePart.distance(from: codePart.startIndex, to: codePart.index(after: eqIdx))
                }
            }

            // 4. Highlight known variable references in expression
            if !knownVariables.isEmpty && rhsSearchStart < codeEndInLine {
                let rhsStartIdx = codePart.index(codePart.startIndex, offsetBy: rhsSearchStart)
                let rhsStr = String(codePart[rhsStartIdx...])
                highlightVariableReferences(
                    in: rhsStr,
                    baseLocation: substringRange.location + rhsSearchStart,
                    knownVariables: knownVariables,
                    storage: storage
                )
            }

            lineStart = enclosingRange.upperBound
        }

        _ = lineStart
        storage.endEditing()
        textView.selectedRanges = selectedRanges
        textView.typingAttributes = baseAttrs
    }

    private static func highlightVariableReferences(
        in text: String,
        baseLocation: Int,
        knownVariables: Set<String>,
        storage: NSTextStorage
    ) {
        var idx = text.startIndex
        while idx < text.endIndex {
            let ch = text[idx]
            if let scalar = ch.unicodeScalars.first, isIdentifierStart(scalar) {
                let start = idx
                idx = text.index(after: idx)
                while idx < text.endIndex,
                      let sc = text[idx].unicodeScalars.first,
                      isIdentifierContinue(sc) {
                    idx = text.index(after: idx)
                }
                let word = String(text[start..<idx])
                if knownVariables.contains(word) {
                    let utf16Start = text[..<start].utf16.count
                    let utf16Len = word.utf16.count
                    storage.addAttribute(
                        .foregroundColor,
                        value: EditorLayout.variableBlue,
                        range: NSRange(location: baseLocation + utf16Start, length: utf16Len)
                    )
                }
            } else {
                idx = text.index(after: idx)
            }
        }
    }

    private static func isIdentifier(_ s: String) -> Bool {
        guard !s.isEmpty else { return false }
        for (i, sc) in s.unicodeScalars.enumerated() {
            if i == 0 ? !isIdentifierStart(sc) : !isIdentifierContinue(sc) {
                return false
            }
        }
        return true
    }

    private static func isIdentifierStart(_ scalar: UnicodeScalar) -> Bool {
        scalar == "_" || CharacterSet.letters.contains(scalar)
    }

    private static func isIdentifierContinue(_ scalar: UnicodeScalar) -> Bool {
        scalar == "_" || CharacterSet.alphanumerics.contains(scalar)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate, NSLayoutManagerDelegate {
        var parent: RuleTextView
        weak var textView: RuledNSTextView?
        var lastTabID: UUID?
        var isProgrammaticUpdate = false
        nonisolated(unsafe) var metrics = EditorMetrics()

        init(_ parent: RuleTextView) {
            self.parent = parent
            self.metrics = EditorMetrics(fontSize: parent.fontSize)
        }

        nonisolated func layoutManager(
            _ layoutManager: NSLayoutManager,
            shouldSetLineFragmentRect lineFragmentRect: UnsafeMutablePointer<NSRect>,
            lineFragmentUsedRect: UnsafeMutablePointer<NSRect>,
            baselineOffset: UnsafeMutablePointer<CGFloat>,
            in textContainer: NSTextContainer,
            forGlyphRange glyphRange: NSRange
        ) -> Bool {
            lineFragmentRect.pointee.size.height = metrics.lineHeight
            lineFragmentUsedRect.pointee.size.height = metrics.lineHeight
            baselineOffset.pointee = metrics.baselineOffset
            return true
        }

        func textDidChange(_ notification: Notification) {
            guard !isProgrammaticUpdate, let tv = textView else { return }
            if !tv.hasMarkedText() {
                RuleTextView.applySyntaxHighlighting(to: tv, metrics: metrics)
            }
            parent.text = tv.string
            updateCurrentLine(tv)
            parent.scrollSync.syncScrollPositionFromLeft()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let tv = textView else { return }
            updateCurrentLine(tv)
        }

        private func updateCurrentLine(_ tv: RuledNSTextView) {
            let sel = tv.selectedRange()
            let nsString = tv.string as NSString
            let safeLoc = min(sel.location, nsString.length)
            let prefix = nsString.substring(to: safeLoc)
            let lineIdx = prefix.reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
            if parent.currentLineIndex != lineIdx {
                parent.currentLineIndex = lineIdx
            }
            if tv.activeLineIndex != lineIdx {
                tv.activeLineIndex = lineIdx
                tv.needsDisplay = true
            }
        }
    }
}

final class RuledScrollView: NSScrollView {
    override func layout() {
        super.layout()
        if let tv = documentView as? NSTextView {
            let minH = contentSize.height
            if abs(tv.minSize.height - minH) > 0.5 {
                tv.minSize = NSSize(width: 0, height: minH)
            }
            if tv.frame.height < minH {
                var f = tv.frame
                f.size.height = minH
                tv.frame = f
            }
        }
    }
}

final class RuledNSTextView: NSTextView {
    var activeLineIndex: Int = 0
    var metrics = EditorMetrics()

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        let targetLine = max(0, Int(floor((pt.y - EditorLayout.topPadding) / metrics.lineHeight)))
        let currentLines = self.string.components(separatedBy: "\n").count

        if event.clickCount == 1,
           !event.modifierFlags.contains(.shift),
           targetLine >= currentLines {
            let newlinesNeeded = targetLine - currentLines + 1
            let endLoc = (self.string as NSString).length
            window?.makeFirstResponder(self)
            insertText(
                String(repeating: "\n", count: newlinesNeeded),
                replacementRange: NSRange(location: endLoc, length: 0)
            )
            let newEnd = (self.string as NSString).length
            setSelectedRange(NSRange(location: newEnd, length: 0))
            activeLineIndex = targetLine
            needsDisplay = true
            return
        }

        super.mouseDown(with: event)
    }

    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn flag: Bool) {
        let caretHeight = metrics.caretHeight
        var adjusted = rect
        adjusted.size.height = caretHeight
        adjusted.origin.y = rect.minY + (rect.height - caretHeight) / 2.0
        super.drawInsertionPoint(in: adjusted, color: color, turnedOn: flag)
    }

    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)

        let lineHeight = metrics.lineHeight
        let topPad = EditorLayout.topPadding

        // Draw active line highlight
        let highlightY = topPad + CGFloat(activeLineIndex) * lineHeight
        let highlightRect = NSRect(x: rect.minX, y: highlightY, width: rect.width, height: lineHeight)
        if highlightRect.intersects(rect) {
            EditorLayout.activeLineHighlightColor.setFill()
            highlightRect.fill()
        }

        // Draw horizontal ruled lines
        EditorLayout.ruleLineColor.setStroke()
        let path = NSBezierPath()
        path.lineWidth = 1.0

        let firstLine = max(1, Int(floor((rect.minY - topPad) / lineHeight)))
        let lastLine = max(firstLine, Int(ceil((rect.maxY - topPad) / lineHeight)) + 1)

        for i in firstLine...lastLine {
            let y = topPad + CGFloat(i) * lineHeight - 0.5
            path.move(to: NSPoint(x: rect.minX, y: y))
            path.line(to: NSPoint(x: rect.maxX, y: y))
        }
        path.stroke()
    }
}
