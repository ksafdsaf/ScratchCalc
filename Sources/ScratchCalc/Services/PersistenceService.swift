import Foundation

final class PersistenceService {
    static let shared = PersistenceService()

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    private init() {
        encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
    }

    private var appSupportDirectory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("ScratchCalc", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var tabsFileURL: URL {
        appSupportDirectory.appendingPathComponent("tabs.json")
    }

    private var settingsFileURL: URL {
        appSupportDirectory.appendingPathComponent("settings.json")
    }

    private var ratesCacheFileURL: URL {
        appSupportDirectory.appendingPathComponent("rates_cache.json")
    }

    func loadTabs() -> [NoteTab] {
        guard let data = try? Data(contentsOf: tabsFileURL),
              let tabs = try? decoder.decode([NoteTab].self, from: data),
              !tabs.isEmpty else {
            return [NoteTab(title: "未命名", content: "")]
        }
        return tabs
    }

    func saveTabs(_ tabs: [NoteTab]) {
        guard let data = try? encoder.encode(tabs) else { return }
        try? data.write(to: tabsFileURL, options: .atomic)
    }

    func loadSettings() -> AppSettings {
        guard let data = try? Data(contentsOf: settingsFileURL),
              let settings = try? decoder.decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    func saveSettings(_ settings: AppSettings) {
        guard let data = try? encoder.encode(settings) else { return }
        try? data.write(to: settingsFileURL, options: .atomic)
    }

    struct CachedRates: Codable {
        let updatedAt: Date
        let rates: [String: Double]
    }

    func loadCachedRates() -> CachedRates? {
        guard let data = try? Data(contentsOf: ratesCacheFileURL),
              let cached = try? decoder.decode(CachedRates.self, from: data) else {
            return nil
        }
        return cached
    }

    func saveCachedRates(_ rates: [String: Double], updatedAt: Date = Date()) {
        let payload = CachedRates(updatedAt: updatedAt, rates: rates)
        guard let data = try? encoder.encode(payload) else { return }
        try? data.write(to: ratesCacheFileURL, options: .atomic)
    }

    static func nextDefaultTabTitle(existingTitles: [String]) -> String {
        let titleSet = Set(existingTitles)
        if !titleSet.contains("未命名") {
            return "未命名"
        }
        var index = 1
        while titleSet.contains("未命名\(index)") {
            index += 1
        }
        return "未命名\(index)"
    }
}
