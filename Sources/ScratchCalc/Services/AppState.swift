import Foundation
import AppKit
import Combine

@MainActor
final class AppState: ObservableObject {
    @Published var tabs: [NoteTab]
    @Published var activeTabID: UUID
    @Published var settings: AppSettings
    @Published var results: [EvaluationResult] = []
    @Published var currentLineIndex: Int = 0
    @Published var toastMessage: String? = nil

    let currencyService = CurrencyService()
    private let persistence = PersistenceService.shared
    private var cancellables = Set<AnyCancellable>()
    private var toastTask: Task<Void, Never>? = nil

    /// Weak reference to the active NSTextView for quick inserts & undo/redo.
    weak var activeTextView: NSTextView?

    init() {
        let loadedTabs = persistence.loadTabs()
        self.tabs = loadedTabs
        self.activeTabID = loadedTabs.first!.id
        self.settings = persistence.loadSettings()

        currencyService.$rates
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.recalculate()
            }
            .store(in: &cancellables)

        currencyService.$lastUpdated
            .receive(on: RunLoop.main)
            .sink { [weak self] date in
                guard let self, let date else { return }
                self.settings.lastCurrencyUpdate = date
                self.persistence.saveSettings(self.settings)
            }
            .store(in: &cancellables)

        recalculate()
    }

    var activeTabIndex: Int {
        tabs.firstIndex(where: { $0.id == activeTabID }) ?? 0
    }

    var activeTab: NoteTab {
        get {
            tabs.first(where: { $0.id == activeTabID }) ?? tabs[0]
        }
        set {
            if let idx = tabs.firstIndex(where: { $0.id == activeTabID }) {
                tabs[idx] = newValue
                persistence.saveTabs(tabs)
                recalculate()
            }
        }
    }

    func updateActiveContent(_ newContent: String) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabID }) else { return }
        if tabs[idx].content != newContent {
            tabs[idx].content = newContent
            persistence.saveTabs(tabs)
            recalculate()
        }
    }

    func recalculate() {
        let engine = CalcEngine(
            percentageMode: settings.percentageMode,
            decimalPlaces: settings.decimalPlaces,
            currencyRates: currencyService.rates
        )
        results = engine.evaluateAll(activeTab.content)
    }

    func updateSettings(_ mutate: (inout AppSettings) -> Void) {
        mutate(&settings)
        persistence.saveSettings(settings)
        recalculate()
    }

    // MARK: - Tab Management

    func selectTab(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        activeTabID = id
        currentLineIndex = 0
        recalculate()
    }

    func selectTab(at index: Int) {
        guard index >= 0 && index < tabs.count else { return }
        selectTab(tabs[index].id)
    }

    func selectLastTab() {
        guard let last = tabs.last else { return }
        selectTab(last.id)
    }

    func createNewTab() {
        let title = PersistenceService.nextDefaultTabTitle(existingTitles: tabs.map(\.title))
        let newTab = NoteTab(title: title, content: "")
        tabs.append(newTab)
        activeTabID = newTab.id
        currentLineIndex = 0
        persistence.saveTabs(tabs)
        recalculate()
    }

    func renameTab(_ id: UUID, to newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        tabs[idx].title = trimmed
        persistence.saveTabs(tabs)
    }

    func closeTab(_ id: UUID) {
        guard let idx = tabs.firstIndex(where: { $0.id == id }) else { return }
        if tabs.count == 1 {
            // Last tab: reset to blank "未命名" without closing window
            let reset = NoteTab(id: tabs[0].id, title: "未命名", content: "")
            tabs[0] = reset
            activeTabID = reset.id
            currentLineIndex = 0
            persistence.saveTabs(tabs)
            recalculate()
            return
        }

        let wasActive = (tabs[idx].id == activeTabID)
        tabs.remove(at: idx)
        if wasActive {
            let nextIdx = min(idx, tabs.count - 1)
            activeTabID = tabs[nextIdx].id
            currentLineIndex = 0
        }
        persistence.saveTabs(tabs)
        recalculate()
    }

    func closeActiveTab() {
        closeTab(activeTabID)
    }

    func clearActiveTab() {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabID }) else { return }
        tabs[idx].content = ""
        currentLineIndex = 0
        persistence.saveTabs(tabs)
        recalculate()
    }

    func applyTemplate(_ template: CalcTemplate) {
        guard let idx = tabs.firstIndex(where: { $0.id == activeTabID }) else { return }
        if tabs[idx].content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            tabs[idx].content = template.content
        } else {
            tabs[idx].content += "\n\n" + template.content
        }
        persistence.saveTabs(tabs)
        recalculate()
    }

    // MARK: - Editor Actions

    func insertTextAtCursor(_ text: String) {
        if let tv = activeTextView {
            tv.window?.makeFirstResponder(tv)
            tv.insertText(text, replacementRange: tv.selectedRange())
        } else {
            var content = activeTab.content
            content.append(text)
            updateActiveContent(content)
        }
    }

    func undo() {
        activeTextView?.undoManager?.undo()
    }

    func redo() {
        activeTextView?.undoManager?.redo()
    }

    // MARK: - Clipboard & Toast

    func copyToClipboard(_ text: String) {
        guard !text.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        showToast("已复制")
    }

    func copyWholePage() {
        let lines = results.compactMap { $0.isEmpty ? nil : $0.fullLineForCopy }
        guard !lines.isEmpty else {
            showToast("当前页暂无有效结果")
            return
        }
        copyToClipboard(lines.joined(separator: "\n"))
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled {
                self.toastMessage = nil
            }
        }
    }
}
