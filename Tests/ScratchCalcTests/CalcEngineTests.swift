import Testing
@testable import ScratchCalc

@Suite("ScratchCalc Engine Tests")
struct CalcEngineTests {
    @Test("Basic and advanced math")
    func basicAndAdvancedMath() {
        let engine = CalcEngine()
        let text = """
        (10 + 5) * 2
        2 ^ 4
        √16
        3 √ 27
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].displayText == "30.00")
        #expect(results[1].displayText == "16.00")
        #expect(results[2].displayText == "4.00")
        #expect(results[3].displayText == "3.00")
    }

    @Test("Variables, inline comments, and headings")
    func variablesCommentsAndHeadings() {
        let engine = CalcEngine()
        let text = """
        # 每月开销
        单价 = 15.5 ; 12 月 A 批采购
        数量 = 10
        总价 = 单价 * 数量
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].isEmpty)
        #expect(results[1].assignedVariableName == "单价")
        #expect(results[1].displayText == "15.50")
        #expect(results[2].displayText == "10.00")
        #expect(results[3].assignedVariableName == "总价")
        #expect(results[3].displayText == "155.00")
    }

    @Test("Dual-mode percentages")
    func dualModePercentage() {
        let stdEngine = CalcEngine(percentageMode: .standard)
        let stdRes = stdEngine.evaluateAll("100 + 10%\n100 - 10%")
        #expect(stdRes[0].displayText == "100.10")
        #expect(stdRes[1].displayText == "99.90")

        let bizEngine = CalcEngine(percentageMode: .business)
        let bizRes = bizEngine.evaluateAll("100 + 10%\n100 - 10%")
        #expect(bizRes[0].displayText == "110.00")
        #expect(bizRes[1].displayText == "90.00")
    }

    @Test("Unit and 160+ currency conversions")
    func unitAndCurrencyConversions() {
        let engine = CalcEngine()
        let text = """
        5 kg -> 斤
        0 C -> F
        1 GB -> MB
        100 USD -> CNY
        100 美元 -> 人民币
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].displayText == "10.00")
        #expect(results[1].displayText == "32.00")
        #expect(results[2].displayText == "1024.00")
        #expect(results[3].displayText == "725.00")
        #expect(results[4].displayText == "725.00")
        #expect(CurrencyData.defaultRates.count >= 160)
    }

    @Test("Date and time calculations")
    func dateTimeCalculations() {
        let engine = CalcEngine()
        let text = """
        2025/10/01 + 30 天
        2025/10/01 - 2024/10/01
        09:30 + 45 分钟
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].displayText == "2025/10/31 00:00:00 (周五)")
        #expect(results[1].displayText == "365 天 (8760 小时)")
        #expect(results[2].displayText == "10:15")
    }

    @Test("Incomplete input produces empty result")
    func incompleteInputProducesEmptyResult() {
        let engine = CalcEngine()
        let text = """
        100 +
        未知变量 * 2
        100 USD ->
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].isEmpty)
        #expect(results[1].isEmpty)
        #expect(results[2].isEmpty)
    }

    @Test("Unit-tagged values and inline \\unit conversion")
    func unitTaggedValuesAndInlineConversion() {
        let engine = CalcEngine()
        let text = """
        mony = 4 \\usd
        total = mony\\cny * 12
        mony -> cny
        1 \\kg + 500 \\g
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].assignedVariableName == "mony")
        #expect(results[0].displayText == "4.00 USD")
        #expect(results[0].copyValue == "4.00")
        #expect(results[1].assignedVariableName == "total")
        #expect(results[1].displayText == "348.00 CNY")
        #expect(results[1].copyValue == "348.00")
        #expect(results[2].displayText == "29.00")
        #expect(results[3].displayText == "1.50 kg")
    }

    @Test("Hours, minutes, and seconds conversions")
    func timeUnitConversions() {
        let engine = CalcEngine()
        let text = """
        2 小时 -> 分钟
        1.5 h -> s
        3600 秒 -> 小时
        t = 2 \\h
        t\\min
        1 \\h + 30 \\min
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].displayText == "120.00")
        #expect(results[1].displayText == "5400.00")
        #expect(results[2].displayText == "1.00")
        #expect(results[3].displayText == "2.00 h")
        #expect(results[4].displayText == "120.00 min")
        #expect(results[5].displayText == "1.50 h")
    }

    @Test("Date/time difference conversion and \\unit time arithmetic")
    func dateTimeDiffConversionAndBackslashTimeArith() {
        let engine = CalcEngine()
        let text = """
        time = 2026/12/30 - 2026/11/11
        time\\s
        time\\min
        time -> min
        2026/12/30 - 2026/11/11 -> s
        13:58 + 700\\min
        13:59 - 11:59
        dt = 13:59 - 11:59
        dt\\s
        dt\\min
        """
        let results = engine.evaluateAll(text)
        #expect(results[0].displayText == "49 天 (1176 小时)")
        #expect(results[1].displayText == "4233600.00 s")
        #expect(results[2].displayText == "70560.00 min")
        #expect(results[3].displayText == "70560.00")
        #expect(results[4].displayText == "4233600.00")
        #expect(results[5].displayText == "01:38 (+1 天)")
        #expect(results[6].displayText == "2 小时 (120 分钟)")
        #expect(results[7].displayText == "2 小时 (120 分钟)")
        #expect(results[8].displayText == "7200.00 s")
        #expect(results[9].displayText == "120.00 min")
    }

    @Test("Incremental tab naming rule")
    func tabNamingRule() {
        #expect(PersistenceService.nextDefaultTabTitle(existingTitles: []) == "未命名")
        #expect(PersistenceService.nextDefaultTabTitle(existingTitles: ["未命名"]) == "未命名1")
        #expect(PersistenceService.nextDefaultTabTitle(existingTitles: ["未命名", "未命名1"]) == "未命名2")
        #expect(PersistenceService.nextDefaultTabTitle(existingTitles: ["未命名1", "未命名2"]) == "未命名")
        #expect(PersistenceService.nextDefaultTabTitle(existingTitles: ["未命名", "未命名2"]) == "未命名1")
    }
}
