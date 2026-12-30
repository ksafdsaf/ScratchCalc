import Foundation

enum PercentageMode: String, Codable, CaseIterable, Identifiable {
    case standard = "standard"
    case business = "business"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .standard:
            return "标准数学模式"
        case .business:
            return "商务会计模式"
        }
    }

    var descriptionText: String {
        switch self {
        case .standard:
            return "100 + 10% = 100.10（按 0.1 计算）"
        case .business:
            return "100 + 10% = 110.00（按基准增减 10%）"
        }
    }
}

enum AppearanceMode: String, Codable, CaseIterable, Identifiable {
    case system = "system"
    case light = "light"
    case dark = "dark"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "日间"
        case .dark: return "夜间"
        }
    }
}

struct AppSettings: Codable, Equatable {
    var percentageMode: PercentageMode = .standard
    var decimalPlaces: Int = 2
    var fontSize: Double = 14.0
    var alwaysOnTop: Bool = false
    var appearanceMode: AppearanceMode = .system
    var lastCurrencyUpdate: Date? = nil

    init(
        percentageMode: PercentageMode = .standard,
        decimalPlaces: Int = 2,
        fontSize: Double = 14.0,
        alwaysOnTop: Bool = false,
        appearanceMode: AppearanceMode = .system,
        lastCurrencyUpdate: Date? = nil
    ) {
        self.percentageMode = percentageMode
        self.decimalPlaces = decimalPlaces
        self.fontSize = fontSize
        self.alwaysOnTop = alwaysOnTop
        self.appearanceMode = appearanceMode
        self.lastCurrencyUpdate = lastCurrencyUpdate
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        percentageMode = try c.decodeIfPresent(PercentageMode.self, forKey: .percentageMode) ?? .standard
        decimalPlaces = try c.decodeIfPresent(Int.self, forKey: .decimalPlaces) ?? 2
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? 14.0
        alwaysOnTop = try c.decodeIfPresent(Bool.self, forKey: .alwaysOnTop) ?? false
        appearanceMode = try c.decodeIfPresent(AppearanceMode.self, forKey: .appearanceMode) ?? .system
        lastCurrencyUpdate = try c.decodeIfPresent(Date.self, forKey: .lastCurrencyUpdate)
    }
}
