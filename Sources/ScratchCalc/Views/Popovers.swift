import SwiftUI

struct TemplatesPopoverView: View {
    let onSelect: (CalcTemplate) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("预设模板")
                .font(.system(size: 13, weight: .semibold))
                .padding(.bottom, 2)

            ForEach(Templates.all) { template in
                Button(action: { onSelect(template) }) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(template.title)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.primary)
                        Text(template.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.05))
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 240)
    }
}

struct SettingsPopoverView: View {
    @ObservedObject var appState: AppState
    @ObservedObject var currencyService: CurrencyService

    private var dateText: String {
        guard let date = currencyService.lastUpdated else {
            return "内置离线汇率"
        }
        let df = DateFormatter()
        df.dateFormat = "yyyy/MM/dd HH:mm"
        return "上次更新: \(df.string(from: date))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("计算设置")
                .font(.system(size: 13, weight: .semibold))

            VStack(alignment: .leading, spacing: 6) {
                Text("外观主题")
                    .font(.system(size: 12, weight: .medium))
                BlueSegmentedControl(
                    options: AppearanceMode.allCases,
                    selection: Binding(
                        get: { appState.settings.appearanceMode },
                        set: { mode in appState.updateSettings { $0.appearanceMode = mode } }
                    ),
                    titleForOption: { $0.displayName }
                )
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text("百分比模式")
                    .font(.system(size: 12, weight: .medium))
                BlueSegmentedControl(
                    options: PercentageMode.allCases,
                    selection: Binding(
                        get: { appState.settings.percentageMode },
                        set: { mode in appState.updateSettings { $0.percentageMode = mode } }
                    ),
                    titleForOption: { $0.displayName }
                )

                Text(appState.settings.percentageMode.descriptionText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack {
                Text("字体大小")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Stepper(
                    "\(Int(appState.settings.fontSize)) pt",
                    value: Binding(
                        get: { Int(appState.settings.fontSize) },
                        set: { val in appState.updateSettings { $0.fontSize = Double(val) } }
                    ),
                    in: 11...24
                )
                .font(.system(size: 12))
            }

            HStack {
                Text("小数位数")
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Stepper(
                    "\(appState.settings.decimalPlaces) 位",
                    value: Binding(
                        get: { appState.settings.decimalPlaces },
                        set: { val in appState.updateSettings { $0.decimalPlaces = val } }
                    ),
                    in: 0...6
                )
                .font(.system(size: 12))
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("汇率数据")
                        .font(.system(size: 12, weight: .medium))
                    Spacer()
                    Button(action: {
                        Task {
                            await currencyService.updateRates()
                        }
                    }) {
                        if currencyService.isUpdating {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text("立即更新汇率")
                                .font(.system(size: 11.5))
                        }
                    }
                    .disabled(currencyService.isUpdating)
                }

                Text(currencyService.statusMessage ?? dateText)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(width: 280)
    }
}

struct BlueSegmentedControl<Option: Identifiable & Equatable>: View {
    let options: [Option]
    @Binding var selection: Option
    let titleForOption: (Option) -> String

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.14)) {
                        selection = option
                    }
                }) {
                    Text(titleForOption(option))
                        .font(.system(size: 11.5, weight: isSelected ? .medium : .regular))
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 5.5)
                                .fill(isSelected ? Color(nsColor: .systemBlue) : Color.clear)
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(Color.primary.opacity(0.08))
        )
    }
}

struct HelpPopoverView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("ScratchCalc 语法速查")
                    .font(.system(size: 13.5, weight: .semibold))

                helpSection("基础与高级数学", items: [
                    ("四则与幂运算", "(12 + 8) * 2 ^ 3"),
                    ("平方根与 n 次方根", "√16   或   3 √ 27"),
                    ("百分比（设置可切换）", "100 + 10%")
                ])

                helpSection("变量与注释", items: [
                    ("定义变量（支持中文）", "单价 = 15.5"),
                    ("引用变量", "总价 = 单价 * 12"),
                    ("行内注释", "房租 = 4200 ; 每月固定"),
                    ("Markdown 标题", "# 每月开销")
                ])

                helpSection("单位与汇率换算 (-> 与 \\)", items: [
                    ("重量 / 长度 / 温度", "5 kg -> 斤   |   25 C -> F"),
                    ("面积 / 体积 / 存储", "1 GB -> MB   |   2 亩 -> m2"),
                    ("时分秒换算", "2 小时 -> 分钟   |   1.5 h -> s"),
                    ("160+ 货币换算", "100 USD -> CNY   |   500 日元 -> 人民币"),
                    ("赋予单位与行内转换", "mony = 4 \\usd   |   mony\\cny * 12")
                ])

                helpSection("日期与时间", items: [
                    ("日期加减", "2025/10/01 + 30 天"),
                    ("日期差值", "2025/10/01 - 2024/10/01"),
                    ("时间加减", "09:30 + 45 分钟")
                ])
            }
            .padding(14)
        }
        .frame(width: 340, height: 360)
    }

    private func helpSection(_ title: String, items: [(String, String)]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.primary)
            ForEach(items, id: \.0) { label, example in
                HStack(alignment: .top) {
                    Text(label)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .frame(width: 115, alignment: .leading)
                    Text(example)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.primary)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
