import Foundation

struct CalcTemplate: Identifiable {
    let id: String
    let title: String
    let subtitle: String
    let content: String
}

enum Templates {
    static let all: [CalcTemplate] = [
        CalcTemplate(
            id: "monthly-expense",
            title: "每月开销",
            subtitle: "房租、餐饮、交通与储蓄率统计",
            content: """
            # 每月开销
            月收入 = 18000 ; 税后实发
            房租 = 4200
            餐饮 = 85 * 30 ; 按每天 85 元估算
            交通 = 320
            水电网 = 280 + 120
            总支出 = 房租 + 餐饮 + 交通 + 水电网
            结余 = 月收入 - 总支出
            储蓄率 = 结余 / 月收入 * 100
            """
        ),
        CalcTemplate(
            id: "profit-calc",
            title: "利润核算",
            subtitle: "采购成本、税费与毛利率测算",
            content: """
            # 利润核算
            单价 = 15.5 ; 12 月 A 批采购
            数量 = 240
            进货成本 = 单价 * 数量
            物流包装 = 420
            总成本 = 进货成本 + 物流包装
            预期售价 = 26.8
            销售总额 = 预期售价 * 数量
            毛利润 = 销售总额 - 总成本
            """
        ),
        CalcTemplate(
            id: "fx-quote",
            title: "外币报价与账期",
            subtitle: "汇率换算、单位换算与回款日期",
            content: """
            # 外币报价与账期
            单箱重量 = 12.5 kg -> 斤
            货值美元 = 4800 USD -> CNY
            海运费 = 650 USD -> CNY
            总报价 = 货值美元 + 海运费
            发货日 = 2026/01/10
            预计到港 = 2026/01/10 + 28 天
            尾款账期 = 2026/01/10 + 45 天
            """
        )
    ]
}
