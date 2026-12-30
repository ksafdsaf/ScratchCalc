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

struct AppSettings: Codable, Equatable {
    var percentageMode: PercentageMode = .standard
    var decimalPlaces: Int = 2
    var alwaysOnTop: Bool = false
    var lastCurrencyUpdate: Date? = nil
}
