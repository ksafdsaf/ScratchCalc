import Foundation

struct CalcValue: Equatable {
    let number: Double
    let unit: String?

    init(number: Double, unit: String? = nil) {
        self.number = number
        self.unit = unit
    }
}

struct CalcEngine {
    let percentageMode: PercentageMode
    let decimalPlaces: Int
    let currencyRates: [String: Double]

    init(
        percentageMode: PercentageMode = .standard,
        decimalPlaces: Int = 2,
        currencyRates: [String: Double] = CurrencyData.defaultRates
    ) {
        self.percentageMode = percentageMode
        self.decimalPlaces = max(0, min(decimalPlaces, 8))
        self.currencyRates = currencyRates
    }

    func evaluateAll(_ text: String) -> [EvaluationResult] {
        let lines = text.components(separatedBy: "\n")
        var variables: [String: CalcValue] = [:]
        var results: [EvaluationResult] = []
        results.reserveCapacity(lines.count)

        for (index, rawLine) in lines.enumerated() {
            let result = evaluateLine(index: index, rawLine: rawLine, variables: &variables)
            results.append(result)
        }
        return results
    }

    private func evaluateLine(
        index: Int,
        rawLine: String,
        variables: inout [String: CalcValue]
    ) -> EvaluationResult {
        // Strip inline comment starting with ';'
        let codePart: String
        if let semiIdx = rawLine.firstIndex(of: ";") {
            codePart = String(rawLine[..<semiIdx])
        } else {
            codePart = rawLine
        }

        let trimmed = codePart.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed.hasPrefix("#") {
            return .empty(lineIndex: index, rawLine: rawLine)
        }

        // Check for assignment: "<varName> = <rhs>"
        var assignedName: String? = nil
        var exprString = trimmed

        if let eqIdx = trimmed.firstIndex(of: "=") {
            let lhs = trimmed[..<eqIdx].trimmingCharacters(in: .whitespacesAndNewlines)
            let rhs = trimmed[trimmed.index(after: eqIdx)...].trimmingCharacters(in: .whitespacesAndNewlines)
            if isValidIdentifier(lhs), !rhs.isEmpty {
                assignedName = lhs
                exprString = rhs
            } else {
                return .empty(lineIndex: index, rawLine: rawLine)
            }
        }

        // 1. Try Date/Time calculation
        if let dtResult = DateTimeCalculator.evaluate(exprString) {
            if case .duration(let seconds, _) = dtResult, let varName = assignedName {
                variables[varName] = CalcValue(number: seconds, unit: "s")
            }
            let display = dtResult.displayText
            let fullCopy = assignedName != nil ? "\(assignedName!) = \(display)" : "\(exprString) = \(display)"
            return EvaluationResult(
                lineIndex: index,
                rawLine: rawLine,
                assignedVariableName: assignedName,
                displayText: display,
                copyValue: display,
                fullLineForCopy: fullCopy
            )
        }

        // 2. Try Unit / Currency conversion: "<expr> <fromUnit> -> <toUnit>" or "<unitTaggedExpr> -> <toUnit>"
        if exprString.contains("->") {
            if let converted = evaluateConversion(exprString, variables: variables) {
                if let varName = assignedName {
                    variables[varName] = converted
                }
                let formatted = formatNumber(converted.number)
                let fullCopy = assignedName != nil ? "\(assignedName!) = \(formatted)" : "\(exprString) = \(formatted)"
                return EvaluationResult(
                    lineIndex: index,
                    rawLine: rawLine,
                    assignedVariableName: assignedName,
                    displayText: formatted,
                    copyValue: formatted,
                    fullLineForCopy: fullCopy
                )
            } else {
                return .empty(lineIndex: index, rawLine: rawLine)
            }
        }

        // 3. Try Math expression (with optional unit tags & inline \unit conversions)
        if let calcValue = evaluateMath(exprString, variables: variables),
           calcValue.number.isFinite {
            if let varName = assignedName {
                variables[varName] = calcValue
            }
            let formattedNum = formatNumber(calcValue.number)
            let display = calcValue.unit.map { "\(formattedNum) \($0)" } ?? formattedNum
            let fullCopy = assignedName != nil ? "\(assignedName!) = \(display)" : "\(exprString) = \(display)"
            return EvaluationResult(
                lineIndex: index,
                rawLine: rawLine,
                assignedVariableName: assignedName,
                displayText: display,
                copyValue: formattedNum,
                fullLineForCopy: fullCopy
            )
        }

        return .empty(lineIndex: index, rawLine: rawLine)
    }

    private func evaluateConversion(_ expr: String, variables: [String: CalcValue]) -> CalcValue? {
        let parts = expr.components(separatedBy: "->")
        guard parts.count == 2 else { return nil }
        let left = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        let toUnit = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !left.isEmpty, !toUnit.isEmpty else { return nil }

        // 0. If left evaluates to a DateTime duration (e.g. "2026/12/30 - 2026/11/11 -> s")
        if case .duration(let seconds, _)? = DateTimeCalculator.evaluate(left),
           let result = UnitConverter.convert(value: seconds, from: "s", to: toUnit, currencyRates: currencyRates) {
            return CalcValue(number: result, unit: UnitConverter.canonicalUnitDisplay(toUnit))
        }

        // 1. If left already evaluates to a unit-tagged value (e.g. "mony -> cny" or "time -> min")
        if let val = evaluateMath(left, variables: variables),
           let fromUnit = val.unit,
           let result = UnitConverter.convert(value: val.number, from: fromUnit, to: toUnit, currencyRates: currencyRates) {
            return CalcValue(number: result, unit: UnitConverter.canonicalUnitDisplay(toUnit))
        }

        // 2. Split left at the last whitespace: "<mathExpr> <fromUnit>"
        if let lastSpace = left.lastIndex(where: { $0.isWhitespace }) {
            let numExpr = String(left[..<lastSpace]).trimmingCharacters(in: .whitespacesAndNewlines)
            let fromUnit = String(left[left.index(after: lastSpace)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if let val = evaluateMath(numExpr, variables: variables),
               let result = UnitConverter.convert(value: val.number, from: fromUnit, to: toUnit, currencyRates: currencyRates) {
                return CalcValue(number: result, unit: UnitConverter.canonicalUnitDisplay(toUnit))
            }
        }

        // 3. Fallback: split trailing non-numeric unit attached directly like "100USD" or "5kg"
        if let splitIdx = left.lastIndex(where: { $0.isNumber || $0 == ")" || $0 == "." }) {
            let afterNum = left.index(after: splitIdx)
            if afterNum < left.endIndex {
                let numExpr = String(left[..<afterNum]).trimmingCharacters(in: .whitespacesAndNewlines)
                let fromUnit = String(left[afterNum...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if let val = evaluateMath(numExpr, variables: variables),
                   let result = UnitConverter.convert(value: val.number, from: fromUnit, to: toUnit, currencyRates: currencyRates) {
                    return CalcValue(number: result, unit: UnitConverter.canonicalUnitDisplay(toUnit))
                }
            }
        }

        return nil
    }

    func formatNumber(_ value: Double) -> String {
        let normalized = abs(value) < 1e-12 ? 0.0 : value
        return String(format: "%.\(decimalPlaces)f", normalized)
    }

    private func isValidIdentifier(_ s: String) -> Bool {
        guard !s.isEmpty else { return false }
        for (i, ch) in s.unicodeScalars.enumerated() {
            if i == 0 {
                if !isIdentifierStart(ch) { return false }
            } else {
                if !isIdentifierContinue(ch) { return false }
            }
        }
        return true
    }

    private func isIdentifierStart(_ scalar: UnicodeScalar) -> Bool {
        if scalar == "_" { return true }
        if CharacterSet.letters.contains(scalar) { return true }
        return false
    }

    private func isIdentifierContinue(_ scalar: UnicodeScalar) -> Bool {
        if scalar == "_" { return true }
        if CharacterSet.alphanumerics.contains(scalar) { return true }
        return false
    }

    private func isUnitChar(_ ch: Character) -> Bool {
        if ch.isWhitespace { return false }
        let forbidden: Set<Character> = ["+", "-", "−", "*", "×", "/", "÷", "^", "√", "(", ")", "（", "）", "\\", "%", "=", ";"]
        return !forbidden.contains(ch)
    }

    // MARK: - Math Tokenizer & Recursive Descent Parser

    private enum Token {
        case number(Double, isPercent: Bool)
        case identifier(String)
        case unitTag(String)
        case plus
        case minus
        case multiply
        case divide
        case power
        case sqrt
        case lparen
        case rparen
    }

    private func evaluateMath(_ expr: String, variables: [String: CalcValue]) -> CalcValue? {
        guard let tokens = tokenize(expr), !tokens.isEmpty else { return nil }
        var parser = MathParser(
            tokens: tokens,
            variables: variables,
            percentageMode: percentageMode,
            currencyRates: currencyRates
        )
        guard let value = parser.parseExpression(), parser.isAtEnd else {
            return nil
        }
        return value
    }

    private func tokenize(_ input: String) -> [Token]? {
        var tokens: [Token] = []
        var idx = input.startIndex

        while idx < input.endIndex {
            let ch = input[idx]
            if ch.isWhitespace {
                idx = input.index(after: idx)
                continue
            }

            switch ch {
            case "+":
                tokens.append(.plus)
                idx = input.index(after: idx)
            case "-", "−":
                tokens.append(.minus)
                idx = input.index(after: idx)
            case "*", "×":
                tokens.append(.multiply)
                idx = input.index(after: idx)
            case "/", "÷":
                tokens.append(.divide)
                idx = input.index(after: idx)
            case "^":
                tokens.append(.power)
                idx = input.index(after: idx)
            case "√":
                tokens.append(.sqrt)
                idx = input.index(after: idx)
            case "(", "（":
                tokens.append(.lparen)
                idx = input.index(after: idx)
            case ")", "）":
                tokens.append(.rparen)
                idx = input.index(after: idx)
            case "\\":
                idx = input.index(after: idx)
                while idx < input.endIndex && input[idx].isWhitespace {
                    idx = input.index(after: idx)
                }
                let start = idx
                while idx < input.endIndex && isUnitChar(input[idx]) {
                    idx = input.index(after: idx)
                }
                let unitStr = String(input[start..<idx])
                guard !unitStr.isEmpty else { return nil }
                tokens.append(.unitTag(unitStr))
            default:
                if ch.isNumber || ch == "." {
                    let start = idx
                    var dotCount = 0
                    while idx < input.endIndex && (input[idx].isNumber || input[idx] == ".") {
                        if input[idx] == "." { dotCount += 1 }
                        if dotCount > 1 { return nil }
                        idx = input.index(after: idx)
                    }
                    let numStr = String(input[start..<idx])
                    guard let val = Double(numStr) else { return nil }

                    var isPercent = false
                    if idx < input.endIndex && input[idx] == "%" {
                        isPercent = true
                        idx = input.index(after: idx)
                    }
                    tokens.append(.number(val, isPercent: isPercent))
                } else if let scalar = ch.unicodeScalars.first, isIdentifierStart(scalar) {
                    let start = idx
                    idx = input.index(after: idx)
                    while idx < input.endIndex,
                          let sc = input[idx].unicodeScalars.first,
                          isIdentifierContinue(sc) {
                        idx = input.index(after: idx)
                    }
                    let name = String(input[start..<idx])
                    tokens.append(.identifier(name))
                } else {
                    return nil
                }
            }
        }

        return tokens
    }

    private struct MathParser {
        let tokens: [Token]
        let variables: [String: CalcValue]
        let percentageMode: PercentageMode
        let currencyRates: [String: Double]
        var pos: Int = 0

        var isAtEnd: Bool { pos >= tokens.count }

        private func peek() -> Token? {
            guard pos < tokens.count else { return nil }
            return tokens[pos]
        }

        private mutating func advance() -> Token {
            let tok = tokens[pos]
            pos += 1
            return tok
        }

        // Expression: Term (('+' | '-') Term)*
        mutating func parseExpression() -> CalcValue? {
            guard var left = parseTerm() else { return nil }

            while let tok = peek() {
                switch tok {
                case .plus:
                    _ = advance()
                    if percentageMode == .business, case .number(let p, true)? = peek() {
                        _ = advance()
                        left = CalcValue(number: left.number + left.number * (p / 100.0), unit: left.unit)
                    } else {
                        guard let right = parseTerm() else { return nil }
                        guard let combined = combineAdditive(left, right, isSubtract: false) else { return nil }
                        left = combined
                    }
                case .minus:
                    _ = advance()
                    if percentageMode == .business, case .number(let p, true)? = peek() {
                        _ = advance()
                        left = CalcValue(number: left.number - left.number * (p / 100.0), unit: left.unit)
                    } else {
                        guard let right = parseTerm() else { return nil }
                        guard let combined = combineAdditive(left, right, isSubtract: true) else { return nil }
                        left = combined
                    }
                default:
                    return left
                }
            }
            return left
        }

        private func combineAdditive(_ left: CalcValue, _ right: CalcValue, isSubtract: Bool) -> CalcValue? {
            let sign = isSubtract ? -1.0 : 1.0
            if let lu = left.unit, let ru = right.unit {
                if lu.lowercased() == ru.lowercased() {
                    return CalcValue(number: left.number + sign * right.number, unit: lu)
                }
                guard let convertedRight = UnitConverter.convert(
                    value: right.number,
                    from: ru,
                    to: lu,
                    currencyRates: currencyRates
                ) else {
                    return nil
                }
                return CalcValue(number: left.number + sign * convertedRight, unit: lu)
            }
            return CalcValue(number: left.number + sign * right.number, unit: left.unit ?? right.unit)
        }

        // Term: Power (('*' | '/') Power)*
        private mutating func parseTerm() -> CalcValue? {
            guard var left = parsePower() else { return nil }

            while let tok = peek() {
                switch tok {
                case .multiply:
                    _ = advance()
                    guard let right = parsePower() else { return nil }
                    left = CalcValue(number: left.number * right.number, unit: left.unit ?? right.unit)
                case .divide:
                    _ = advance()
                    guard let right = parsePower(), right.number != 0 else { return nil }
                    if let lu = left.unit, let ru = right.unit {
                        if lu.lowercased() == ru.lowercased() {
                            left = CalcValue(number: left.number / right.number, unit: nil)
                        } else if let convertedRight = UnitConverter.convert(
                            value: right.number,
                            from: ru,
                            to: lu,
                            currencyRates: currencyRates
                        ), convertedRight != 0 {
                            left = CalcValue(number: left.number / convertedRight, unit: nil)
                        } else {
                            return nil
                        }
                    } else {
                        left = CalcValue(number: left.number / right.number, unit: left.unit)
                    }
                default:
                    return left
                }
            }
            return left
        }

        // Power & n-th root: Unary ('^' Power | '√' Power)?
        private mutating func parsePower() -> CalcValue? {
            guard let base = parseUnary() else { return nil }

            if let tok = peek() {
                switch tok {
                case .power:
                    _ = advance()
                    guard let exp = parsePower() else { return nil }
                    return CalcValue(number: pow(base.number, exp.number), unit: base.unit)
                case .sqrt:
                    _ = advance()
                    guard base.number != 0, let radicand = parsePower() else { return nil }
                    if radicand.number < 0 {
                        let rounded = base.number.rounded()
                        if abs(base.number - rounded) < 1e-9 && Int(rounded) % 2 != 0 {
                            return CalcValue(number: -pow(-radicand.number, 1.0 / base.number), unit: radicand.unit)
                        }
                        return nil
                    }
                    return CalcValue(number: pow(radicand.number, 1.0 / base.number), unit: radicand.unit)
                default:
                    break
                }
            }
            return base
        }

        // Unary: ('+' | '-' | '√') Unary | Postfix
        private mutating func parseUnary() -> CalcValue? {
            guard let tok = peek() else { return nil }
            switch tok {
            case .plus:
                _ = advance()
                return parseUnary()
            case .minus:
                _ = advance()
                guard let val = parseUnary() else { return nil }
                return CalcValue(number: -val.number, unit: val.unit)
            case .sqrt:
                _ = advance()
                guard let val = parseUnary(), val.number >= 0 else { return nil }
                return CalcValue(number: Foundation.sqrt(val.number), unit: val.unit)
            default:
                return parsePostfix()
            }
        }

        // Postfix: Primary ('\' unit)*
        private mutating func parsePostfix() -> CalcValue? {
            guard var val = parsePrimary() else { return nil }

            while case .unitTag(let rawUnit)? = peek() {
                _ = advance()
                guard UnitConverter.isKnownUnit(rawUnit) else { return nil }
                let targetDisplay = UnitConverter.canonicalUnitDisplay(rawUnit)
                if let currentUnit = val.unit {
                    if currentUnit.lowercased() == targetDisplay.lowercased() {
                        val = CalcValue(number: val.number, unit: targetDisplay)
                    } else {
                        guard let converted = UnitConverter.convert(
                            value: val.number,
                            from: currentUnit,
                            to: rawUnit,
                            currencyRates: currencyRates
                        ) else {
                            return nil
                        }
                        val = CalcValue(number: converted, unit: targetDisplay)
                    }
                } else {
                    val = CalcValue(number: val.number, unit: targetDisplay)
                }
            }
            return val
        }

        // Primary: Number | Identifier | '(' Expression ')'
        private mutating func parsePrimary() -> CalcValue? {
            guard let tok = peek() else { return nil }
            switch tok {
            case .number(let val, let isPercent):
                _ = advance()
                return CalcValue(number: isPercent ? (val / 100.0) : val, unit: nil)
            case .identifier(let name):
                _ = advance()
                return variables[name]
            case .lparen:
                _ = advance()
                guard let inner = parseExpression() else { return nil }
                guard case .rparen? = peek() else { return nil }
                _ = advance()
                return inner
            default:
                return nil
            }
        }
    }
}
