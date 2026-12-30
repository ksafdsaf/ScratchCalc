import Foundation

enum DateTimeCalculator {
    private static let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.locale = Locale(identifier: "zh_CN")
        return cal
    }()

    private static let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy/MM/dd HH:mm:ss"
        return df
    }()

    private static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "HH:mm"
        return df
    }()

    static func evaluate(_ expr: String) -> String? {
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Date difference: "2025/10/01 - 2024/10/01"
        if let diff = evaluateDateDifference(trimmed) {
            return diff
        }

        // 2. Date arithmetic: "2025/10/01 + 30 天"
        if let dateArith = evaluateDateArithmetic(trimmed) {
            return dateArith
        }

        // 3. Time arithmetic: "09:30 + 45 分钟"
        if let timeArith = evaluateTimeArithmetic(trimmed) {
            return timeArith
        }

        return nil
    }

    private static func parseDate(_ str: String) -> Date? {
        let s = str.trimmingCharacters(in: .whitespacesAndNewlines)
        let formats = ["yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy-MM-dd HH:mm", "yyyy/MM/dd", "yyyy-MM-dd"]
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        for fmt in formats {
            df.dateFormat = fmt
            if let d = df.date(from: s) {
                return d
            }
        }
        return nil
    }

    private static func formatDateWithWeekday(_ date: Date) -> String {
        let base = dateFormatter.string(from: date)
        let wd = calendar.component(.weekday, from: date) // 1 = Sunday ... 7 = Saturday
        let wdText = (1...7).contains(wd) ? weekdays[wd - 1] : ""
        return "\(base) (\(wdText))"
    }

    private static func evaluateDateDifference(_ expr: String) -> String? {
        let pattern = #"^(\d{4}[/-]\d{1,2}[/-]\d{1,2}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?)\s*-\s*(\d{4}[/-]\d{1,2}[/-]\d{1,2}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: expr, range: NSRange(expr.startIndex..., in: expr)),
              let r1 = Range(match.range(at: 1), in: expr),
              let r2 = Range(match.range(at: 2), in: expr),
              let d1 = parseDate(String(expr[r1])),
              let d2 = parseDate(String(expr[r2])) else {
            return nil
        }

        let seconds = d1.timeIntervalSince(d2)
        let totalHours = Int((seconds / 3600.0).rounded())
        let days = Int((seconds / 86400.0).rounded())
        return "\(days) 天 (\(totalHours) 小时)"
    }

    private static func evaluateDateArithmetic(_ expr: String) -> String? {
        let pattern = #"^(\d{4}[/-]\d{1,2}[/-]\d{1,2}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?)\s*([+-])\s*(\d+)\s*(天|日|周|月|年|小时|时|分钟|分|days?|weeks?|months?|years?|hours?|minutes?)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: expr, range: NSRange(expr.startIndex..., in: expr)),
              let rDate = Range(match.range(at: 1), in: expr),
              let rOp = Range(match.range(at: 2), in: expr),
              let rAmount = Range(match.range(at: 3), in: expr),
              let rUnit = Range(match.range(at: 4), in: expr),
              let baseDate = parseDate(String(expr[rDate])),
              let amount = Int(expr[rAmount]) else {
            return nil
        }

        let sign = (expr[rOp] == "-") ? -1 : 1
        let delta = sign * amount
        let unit = String(expr[rUnit]).lowercased()

        let component: Calendar.Component
        let multiplier: Int
        switch unit {
        case "天", "日", "day", "days":
            component = .day; multiplier = 1
        case "周", "week", "weeks":
            component = .day; multiplier = 7
        case "月", "month", "months":
            component = .month; multiplier = 1
        case "年", "year", "years":
            component = .year; multiplier = 1
        case "小时", "时", "hour", "hours":
            component = .hour; multiplier = 1
        case "分钟", "分", "minute", "minutes":
            component = .minute; multiplier = 1
        default:
            return nil
        }

        guard let resultDate = calendar.date(byAdding: component, value: delta * multiplier, to: baseDate) else {
            return nil
        }
        return formatDateWithWeekday(resultDate)
    }

    private static func evaluateTimeArithmetic(_ expr: String) -> String? {
        let pattern = #"^(\d{1,2}):(\d{2})\s*([+-])\s*(\d+)\s*(小时|时|分钟|分|hours?|minutes?)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: expr, range: NSRange(expr.startIndex..., in: expr)),
              let rHour = Range(match.range(at: 1), in: expr),
              let rMin = Range(match.range(at: 2), in: expr),
              let rOp = Range(match.range(at: 3), in: expr),
              let rAmount = Range(match.range(at: 4), in: expr),
              let rUnit = Range(match.range(at: 5), in: expr),
              let hour = Int(expr[rHour]),
              let minute = Int(expr[rMin]),
              let amount = Int(expr[rAmount]),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return nil
        }

        let sign = (expr[rOp] == "-") ? -1 : 1
        let unit = String(expr[rUnit]).lowercased()
        let deltaMinutes: Int
        switch unit {
        case "小时", "时", "hour", "hours":
            deltaMinutes = sign * amount * 60
        case "分钟", "分", "minute", "minutes":
            deltaMinutes = sign * amount
        default:
            return nil
        }

        var totalMinutes = (hour * 60 + minute + deltaMinutes) % (24 * 60)
        if totalMinutes < 0 { totalMinutes += 24 * 60 }
        let resHour = totalMinutes / 60
        let resMin = totalMinutes % 60
        return String(format: "%02d:%02d", resHour, resMin)
    }
}

private extension Locale {
    static let en_US_POSIX = Locale(identifier: "en_US_POSIX")
}
