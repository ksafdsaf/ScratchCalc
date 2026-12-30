import Foundation

struct EvaluationResult: Equatable {
    let lineIndex: Int
    let rawLine: String
    let assignedVariableName: String?
    let displayText: String
    let copyValue: String
    let fullLineForCopy: String

    var isEmpty: Bool {
        displayText.isEmpty
    }

    static func empty(lineIndex: Int, rawLine: String) -> EvaluationResult {
        EvaluationResult(
            lineIndex: lineIndex,
            rawLine: rawLine,
            assignedVariableName: nil,
            displayText: "",
            copyValue: "",
            fullLineForCopy: ""
        )
    }
}
