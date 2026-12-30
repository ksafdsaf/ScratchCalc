import Foundation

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
        var variables: [String: Double] = [:]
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
        variables: inout [String: Double]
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
            let fullCopy = assignedName != nil ? "\(assignedName!) = \(dtResult)" : "\(exprString) = \(dtResult)"
            return EvaluationResult(
                lineIndex: index,
                rawLine: rawLine,
                assignedVariableName: assignedName,
                displayText: dtResult,
                copyValue: dtResult,
                fullLineForCopy: fullCopy
            )
        }

        // 2. Try Unit / Currency conversion: "<expr> <fromUnit> -> <toUnit>"
        if exprString.contains("->") {
            if let converted = evaluateConversion(exprString, variables: variables) {
                if let varName = assignedName {
                    variables[varName] = converted
                }
                let formatted = formatNumber(converted)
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

        // 3. Try Math expression
        if let numericValue = evaluateMath(exprString, variables: variables),
           numericValue.isFinite {
            if let varName = assignedName {
                variables[varName] = numericValue
            }
            let formatted = formatNumber(numericValue)
            let fullCopy = assignedName != nil ? "\(assignedName!) = \(formatted)" : "\(exprString) = \(formatted)"
            return EvaluationResult(
                lineIndex: index,
                rawLine: rawLine,
                assignedVariableName: assignedName,
                displayText: formatted,
                copyValue: formatted,
                fullLineForCopy: fullCopy
            )
        }

        return .empty(lineIndex: index, rawLine: rawLine)
    }

    private func evaluateConversion(_ expr: String, variables: [String: Double]) -> Double? {
        let parts = expr.components(separatedBy: "->")
        guard parts.count == 2 else { return nil }
        let left = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        let toUnit = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !left.isEmpty, !toUnit.isEmpty else { return nil }

        // Split left into "<mathExpr> <fromUnit>"
        // Try splitting at the last whitespace first
        if let lastSpace = left.lastIndex(where: { $0.isWhitespace }) {
            let numExpr = String(left[..<lastSpace]).trimmingCharacters(in: .whitespacesAndNewlines)
            let fromUnit = String(left[left.index(after: lastSpace)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if let val = evaluateMath(numExpr, variables: variables),
               let result = UnitConverter.convert(value: val, from: fromUnit, to: toUnit, currencyRates: currencyRates) {
                return result
            }
        }

        // Fallback: split trailing non-numeric unit attached directly like "100USD" or "5kg"
        if let splitIdx = left.lastIndex(where: { $0.isNumber || $0 == ")" || $0 == "." }) {
            let afterNum = left.index(after: splitIdx)
            if afterNum < left.endIndex {
                let numExpr = String(left[..<afterNum]).trimmingCharacters(in: .whitespacesAndNewlines)
                let fromUnit = String(left[afterNum...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if let val = evaluateMath(numExpr, variables: variables),
                   let result = UnitConverter.convert(value: val, from: fromUnit, to: toUnit, currencyRates: currencyRates) {
                    return result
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

    // MARK: - Math Tokenizer & Recursive Descent Parser

    private enum Token {
        case number(Double, isPercent: Bool)
        case identifier(String)
        case plus
        case minus
        case multiply
        case divide
        case power
        case sqrt
        case lparen
        case rparen
    }

    private func evaluateMath(_ expr: String, variables: [String: Double]) -> Double? {
        guard let tokens = tokenize(expr), !tokens.isEmpty else { return nil }
        var parser = MathParser(tokens: tokens, variables: variables, percentageMode: percentageMode)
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
        let variables: [String: Double]
        let percentageMode: PercentageMode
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
        mutating func parseExpression() -> Double? {
            guard var left = parseTerm() else { return nil }

            while let tok = peek() {
                switch tok {
                case .plus:
                    _ = advance()
                    // Check for business percentage on right side: lhs + p%
                    if percentageMode == .business, case .number(let p, true)? = peek() {
                        _ = advance()
                        left = left + left * (p / 100.0)
                    } else {
                        guard let right = parseTerm() else { return nil }
                        left += right
                    }
                case .minus:
                    _ = advance()
                    if percentageMode == .business, case .number(let p, true)? = peek() {
                        _ = advance()
                        left = left - left * (p / 100.0)
                    } else {
                        guard let right = parseTerm() else { return nil }
                        left -= right
                    }
                default:
                    return left
                }
            }
            return left
        }

        // Term: Power (('*' | '/') Power)*
        private mutating func parseTerm() -> Double? {
            guard var left = parsePower() else { return nil }

            while let tok = peek() {
                switch tok {
                case .multiply:
                    _ = advance()
                    guard let right = parsePower() else { return nil }
                    left *= right
                case .divide:
                    _ = advance()
                    guard let right = parsePower(), right != 0 else { return nil }
                    left /= right
                default:
                    return left
                }
            }
            return left
        }

        // Power & n-th root: Unary ('^' Power | '√' Power)?
        private mutating func parsePower() -> Double? {
            guard let base = parseUnary() else { return nil }

            if let tok = peek() {
                switch tok {
                case .power:
                    _ = advance()
                    guard let exp = parsePower() else { return nil }
                    return pow(base, exp)
                case .sqrt:
                    // n-th root: e.g. 3 √ 27
                    _ = advance()
                    guard base != 0, let radicand = parsePower() else { return nil }
                    if radicand < 0 {
                        // Allow odd integer roots of negative numbers
                        let rounded = base.rounded()
                        if abs(base - rounded) < 1e-9 && Int(rounded) % 2 != 0 {
                            return -pow(-radicand, 1.0 / base)
                        }
                        return nil
                    }
                    return pow(radicand, 1.0 / base)
                default:
                    break
                }
            }
            return base
        }

        // Unary: ('+' | '-' | '√') Unary | Primary
        private mutating func parseUnary() -> Double? {
            guard let tok = peek() else { return nil }
            switch tok {
            case .plus:
                _ = advance()
                return parseUnary()
            case .minus:
                _ = advance()
                guard let val = parseUnary() else { return nil }
                return -val
            case .sqrt:
                _ = advance()
                guard let val = parseUnary(), val >= 0 else { return nil }
                return Foundation.sqrt(val)
            default:
                return parsePrimary()
            }
        }

        // Primary: Number | Identifier | '(' Expression ')'
        private mutating func parsePrimary() -> Double? {
            guard let tok = peek() else { return nil }
            switch tok {
            case .number(let val, let isPercent):
                _ = advance()
                return isPercent ? (val / 100.0) : val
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
