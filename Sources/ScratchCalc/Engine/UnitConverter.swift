import Foundation

enum UnitCategory {
    case weight
    case length
    case temperature
    case area
    case volume
    case data
    case time
}

struct PhysicalUnit {
    let category: UnitCategory
    let toBaseFactor: Double // value * toBaseFactor = value in base unit (except temperature)
}

enum UnitConverter {
    private static let units: [String: PhysicalUnit] = {
        var map: [String: PhysicalUnit] = [:]

        // Weight (base: gram)
        let weight: [(Double, [String])] = [
            (1.0, ["g", "克"]),
            (0.001, ["mg", "毫克"]),
            (1000.0, ["kg", "公斤", "千克"]),
            (1_000_000.0, ["t", "ton", "吨"]),
            (453.59237, ["lb", "lbs", "磅"]),
            (28.349523125, ["oz", "盎司"]),
            (500.0, ["斤"]),
            (50.0, ["两"])
        ]
        for (factor, names) in weight {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .weight, toBaseFactor: factor)
            }
        }

        // Length (base: meter)
        let length: [(Double, [String])] = [
            (1.0, ["m", "米"]),
            (0.01, ["cm", "厘米"]),
            (0.001, ["mm", "毫米"]),
            (1000.0, ["km", "千米", "公里"]),
            (0.0254, ["inch", "in", "英寸"]),
            (0.3048, ["ft", "foot", "feet", "英尺"]),
            (1609.344, ["mile", "miles", "英里"]),
            (500.0, ["里", "华里"]),
            (1.0 / 3.0, ["尺", "市尺"])
        ]
        for (factor, names) in length {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .length, toBaseFactor: factor)
            }
        }

        // Temperature (special handling)
        for name in ["c", "°c", "℃", "摄氏度"] {
            map[name.lowercased()] = PhysicalUnit(category: .temperature, toBaseFactor: 1)
        }
        for name in ["f", "°f", "℉", "华氏度"] {
            map[name.lowercased()] = PhysicalUnit(category: .temperature, toBaseFactor: 2)
        }
        for name in ["k", "开尔文"] {
            map[name.lowercased()] = PhysicalUnit(category: .temperature, toBaseFactor: 3)
        }

        // Area (base: square meter)
        let area: [(Double, [String])] = [
            (1.0, ["m2", "m²", "sqm", "平方米", "平米"]),
            (0.0001, ["cm2", "cm²", "平方厘米"]),
            (1_000_000.0, ["km2", "km²", "平方公里", "平方千米"]),
            (0.09290304, ["ft2", "ft²", "平方英尺"]),
            (4046.8564224, ["acre", "英亩"]),
            (10_000.0, ["ha", "公顷"]),
            (666.6666666667, ["亩"])
        ]
        for (factor, names) in area {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .area, toBaseFactor: factor)
            }
        }

        // Volume (base: liter)
        let volume: [(Double, [String])] = [
            (1.0, ["l", "升"]),
            (0.001, ["ml", "毫升", "cm3", "cm³", "cc"]),
            (1000.0, ["m3", "m³", "立方米"]),
            (3.785411784, ["gal", "gallon", "加仑"])
        ]
        for (factor, names) in volume {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .volume, toBaseFactor: factor)
            }
        }

        // Data storage (base: Byte, 1024 binary multiples)
        let data: [(Double, [String])] = [
            (1.0, ["b", "byte", "bytes", "字节"]),
            (1024.0, ["kb", "kib"]),
            (1024.0 * 1024.0, ["mb", "mib"]),
            (1024.0 * 1024.0 * 1024.0, ["gb", "gib"]),
            (1024.0 * 1024.0 * 1024.0 * 1024.0, ["tb", "tib"]),
            (1024.0 * 1024.0 * 1024.0 * 1024.0 * 1024.0, ["pb", "pib"])
        ]
        for (factor, names) in data {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .data, toBaseFactor: factor)
            }
        }

        // Time duration (base: second)
        let time: [(Double, [String])] = [
            (0.001, ["ms", "毫秒"]),
            (1.0, ["s", "sec", "secs", "second", "seconds", "秒", "秒钟"]),
            (60.0, ["min", "mins", "minute", "minutes", "分", "分钟"]),
            (3600.0, ["h", "hr", "hrs", "hour", "hours", "时", "小时"]),
            (86400.0, ["d", "day", "days", "天", "日"]),
            (604800.0, ["wk", "week", "weeks", "周", "星期"])
        ]
        for (factor, names) in time {
            for name in names {
                map[name.lowercased()] = PhysicalUnit(category: .time, toBaseFactor: factor)
            }
        }

        return map
    }()

    static func isKnownUnit(_ token: String) -> Bool {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return false }
        if units[clean.lowercased()] != nil { return true }
        if CurrencyData.resolveCode(clean) != nil { return true }
        return false
    }

    static func canonicalUnitDisplay(_ token: String) -> String {
        let clean = token.trimmingCharacters(in: .whitespacesAndNewlines)
        if let code = CurrencyData.resolveCode(clean) {
            return code
        }
        return clean
    }

    static func convert(
        value: Double,
        from fromToken: String,
        to toToken: String,
        currencyRates: [String: Double]
    ) -> Double? {
        let fromClean = fromToken.trimmingCharacters(in: .whitespacesAndNewlines)
        let toClean = toToken.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Try physical units
        if let uFrom = units[fromClean.lowercased()],
           let uTo = units[toClean.lowercased()],
           uFrom.category == uTo.category {
            if uFrom.category == .temperature {
                return convertTemperature(value, fromType: Int(uFrom.toBaseFactor), toType: Int(uTo.toBaseFactor))
            }
            let base = value * uFrom.toBaseFactor
            return base / uTo.toBaseFactor
        }

        // 2. Try currency conversion
        if let cFrom = CurrencyData.resolveCode(fromClean),
           let cTo = CurrencyData.resolveCode(toClean),
           let rFrom = currencyRates[cFrom],
           let rTo = currencyRates[cTo],
           rFrom > 0 {
            return (value / rFrom) * rTo
        }

        return nil
    }

    private static func convertTemperature(_ value: Double, fromType: Int, toType: Int) -> Double {
        if fromType == toType { return value }
        let celsius: Double
        switch fromType {
        case 1: celsius = value
        case 2: celsius = (value - 32.0) * 5.0 / 9.0
        case 3: celsius = value - 273.15
        default: return value
        }
        switch toType {
        case 1: return celsius
        case 2: return celsius * 9.0 / 5.0 + 32.0
        case 3: return celsius + 273.15
        default: return celsius
        }
    }
}
