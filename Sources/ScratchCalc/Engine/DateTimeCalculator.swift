import Foundation

enum DateTimeResult: Equatable {
    case formatted(String)
    case duration(seconds: Double, displayText: String)

    var displayText: String {
        switch self {
        case .formatted(let s): return s
        case .duration(_, let s): return s
        }
    }
}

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

    static func evaluate(_ expr: String) -> DateTimeResult? {
        let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. Date difference: "2025/10/01 - 2024/10/01"
        if let diff = evaluateDateDifference(trimmed) {
            return diff
        }

        // 2. Time difference: "13:59 - 11:59" or "13:59:30 - 11:59:00"
        if let timeDiff = evaluateTimeDifference(trimmed) {
            return timeDiff
        }

        // 3. Date arithmetic: "2025/10/01 + 30 天" or "2025/10/01 + 30\d"
        if let dateArith = evaluateDateArithmetic(trimmed) {
            return dateArith
        }

        // 4. Time arithmetic: "09:30 + 45 分钟" or "13:58 + 700\min"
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
        let wd = calendar.component(.weekday, from: date)
        let wdText = (1...7).contains(wd) ? weekdays[wd - 1] : ""
        return "\(base) (\(wdText))"
    }

    private static func evaluateDateDifference(_ expr: String) -> DateTimeResult? {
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
        return .duration(seconds: seconds, displayText: "\(days) 天 (\(totalHours) 小时)")
    }

    private static func evaluateTimeDifference(_ expr: String) -> DateTimeResult? {
        let pattern = #"^(\d{1,2}):(\d{2})(?::(\d{2}))?\s*-\s*(\d{1,2}):(\d{2})(?::(\d{2}))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: expr, range: NSRange(expr.startIndex..., in: expr)),
              let rH1 = Range(match.range(at: 1), in: expr),
              let rM1 = Range(match.range(at: 2), in: expr),
              let rH2 = Range(match.range(at: 4), in: expr),
              let rM2 = Range(match.range(at: 5), in: expr),
              let h1 = Int(expr[rH1]), let m1 = Int(expr[rM1]),
              let h2 = Int(expr[rH2]), let m2 = Int(expr[rM2]),
              (0...23).contains(h1), (0...59).contains(m1),
              (0...23).contains(h2), (0...59).contains(m2) else {
            return nil
        }

        let s1: Int
        if let rS1 = Range(match.range(at: 3), in: expr), let v = Int(expr[rS1]), (0...59).contains(v) {
            s1 = v
        } else {
            s1 = 0
        }
        let s2: Int
        if let rS2 = Range(match.range(at: 6), in: expr), let v = Int(expr[rS2]), (0...59).contains(v) {
            s2 = v
        } else {
            s2 = 0
        }

        let total1 = h1 * 3600 + m1 * 60 + s1
        let total2 = h2 * 3600 + m2 * 60 + s2
        let diff = total1 - total2

        let signStr = diff < 0 ? "-" : ""
        let absDiff = abs(diff)
        let hrs = absDiff / 3600
        let mins = (absDiff % 3600) / 60
        let secs = absDiff % 60

        var parts: [String] = []
        if hrs > 0 { parts.append("\(hrs) 小时") }
        if mins > 0 { parts.append("\(mins) 分钟") }
        if secs > 0 || parts.isEmpty { parts.append("\(secs) 秒") }

        let primary = signStr + parts.joined(separator: " ")
        let detail: String
        if absDiff % 60 == 0 {
            detail = "\(diff / 60) 分钟"
        } else {
            detail = "\(diff) 秒"
        }
        let display = (hrs > 0 || (mins > 0 && secs > 0)) ? "\(primary) (\(detail))" : primary
        return .duration(seconds: Double(diff), displayText: display)
    }

    private static func evaluateDateArithmetic(_ expr: String) -> DateTimeResult? {
        let pattern = #"^(\d{4}[/-]\d{1,2}[/-]\d{1,2}(?:\s+\d{1,2}:\d{2}(?::\d{2})?)?)\s*([+-])\s*(\d+)\s*\\?\s*(天|日|周|月|年|小时|时|分钟|分|秒|秒钟|d|days?|wk|weeks?|months?|y|yr|years?|h|hrs?|hours?|mins?|minutes?|s|secs?|seconds?)$"#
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
        case "天", "日", "d", "day", "days":
            component = .day; multiplier = 1
        case "周", "wk", "week", "weeks":
            component = .day; multiplier = 7
        case "月", "month", "months":
            component = .month; multiplier = 1
        case "年", "y", "yr", "year", "years":
            component = .year; multiplier = 1
        case "小时", "时", "h", "hr", "hrs", "hour", "hours":
            component = .hour; multiplier = 1
        case "分钟", "分", "min", "mins", "minute", "minutes":
            component = .minute; multiplier = 1
        case "秒", "秒钟", "s", "sec", "secs", "second", "seconds":
            component = .second; multiplier = 1
        default:
            return nil
        }

        guard let resultDate = calendar.date(byAdding: component, value: delta * multiplier, to: baseDate) else {
            return nil
        }
        return .formatted(formatDateWithWeekday(resultDate))
    }

    private static func evaluateTimeArithmetic(_ expr: String) -> DateTimeResult? {
        let pattern = #"^(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-])\s*(\d+)\s*\\?\s*(小时|时|分钟|分|秒|秒钟|h|hrs?|hours?|mins?|minutes?|s|secs?|seconds?)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let match = regex.firstMatch(in: expr, range: NSRange(expr.startIndex..., in: expr)),
              let rHour = Range(match.range(at: 1), in: expr),
              let rMin = Range(match.range(at: 2), in: expr),
              let rOp = Range(match.range(at: 4), in: expr),
              let rAmount = Range(match.range(at: 5), in: expr),
              let rUnit = Range(match.range(at: 6), in: expr),
              let hour = Int(expr[rHour]),
              let minute = Int(expr[rMin]),
              let amount = Int(expr[rAmount]),
              (0...23).contains(hour),
              (0...59).contains(minute) else {
            return nil
        }

        let hasSecondsInInput = match.range(at: 3).location != NSNotFound
        let second: Int
        if let rSec = Range(match.range(at: 3), in: expr), let s = Int(expr[rSec]), (0...59).contains(s) {
            second = s
        } else {
            second = 0
        }

        let sign = (expr[rOp] == "-") ? -1 : 1
        let unit = String(expr[rUnit]).lowercased()
        let deltaSeconds: Int
        var isSecondUnit = false
        switch unit {
        case "小时", "时", "h", "hr", "hrs", "hour", "hours":
            deltaSeconds = sign * amount * 3600
        case "分钟", "分", "min", "mins", "minute", "minutes":
            deltaSeconds = sign * amount * 60
        case "秒", "秒钟", "s", "sec", "secs", "second", "seconds":
            deltaSeconds = sign * amount
            isSecondUnit = true
        default:
            return nil
        }

        let daySeconds = 86400
        let rawTotal = hour * 3600 + minute * 60 + second + deltaSeconds
        let dayOffset = Int(floor(Double(rawTotal) / Double(daySeconds)))
        let wrapped = ((rawTotal % daySeconds) + daySeconds) % daySeconds

        let resHour = wrapped / 3600
        let resMin = (wrapped % 3600) / 60
        let resSec = wrapped % 60

        let timeStr: String
        if hasSecondsInInput || isSecondUnit || resSec != 0 {
            timeStr = String(format: "%02d:%02d:%02d", resHour, resMin, resSec)
        } else {
            timeStr = String(format: "%02d:%02d", resHour, resMin)
        }

        if dayOffset == 0 {
            return .formatted(timeStr)
        } else if dayOffset > 0 {
            return .formatted("\(timeStr) (+\(dayOffset) 天)")
        } else {
            return .formatted("\(timeStr) (\(dayOffset) 天)")
        }
    }
}
