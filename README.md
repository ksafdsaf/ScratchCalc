# ScratchCalc

**ScratchCalc** 是一款轻量级 macOS 原生草稿纸实时计算器笔记本应用，基于纯 Swift Package Manager、SwiftUI 与 AppKit 实现，零第三方依赖。交互灵感参考自 Soulver、Numi 与 MarkCalc。

## 功能特性

- **双栏横格稿纸**：左侧 65% 输入区（`NSTextView` 原生中文输入法、撤销/重做与实时语法高亮），右侧 35% 同步滚动结果区，固定 `34pt` 行高逐行对齐，当前光标行高亮。
- **极简多标签页**：支持递增命名（`未命名`、`未命名1`...）、双击/右键原位重命名、鼠标中键直接关闭、`⌘T` / `⌘W` / `⌘1~⌘9` 全局快捷键，所有标签与内容实时持久化至 `~/Library/Application Support/ScratchCalc/`。
- **实时计算引擎 (`CalcEngine`)**：
  - 基础与高级数学：`+` `-` `*` `/` `^`、括号嵌套、平方根 `√16`、n 次方根 `3 √ 27`
  - 上下文变量（支持中文/英文/下划线）、`;` 行内注释、`#` Markdown 标题
  - 双模式百分比：标准数学模式（`100 + 10% = 100.10`）与商务会计模式（`100 + 10% = 110.00`）
  - 物理单位与 160+ 货币换算（`->` 语法），内置离线汇率并支持一键联网更新缓存
  - 日期与时间加减及差值计算

## 本地构建与测试

要求 macOS 15.0+（Apple Silicon `arm64`）及 Swift 6.0+ 工具链（无需完整 Xcode）：

```bash
swift test
swift build -c release --arch arm64
```

## 云端自动打包

推送到 GitHub 后，[`.github/workflows/build.yml`](.github/workflows/build.yml) 会在 `macos-latest` runner 上自动编译 `arm64` Release 二进制、生成极简黑白横格稿纸风格 `AppIcon.icns`、组装 `ScratchCalc.app`（`io.github.ksafdsaf.scratchcalc`）并执行 ad-hoc 签名，最终打包为 `ScratchCalc-macOS.dmg` 上传至 Actions Artifacts（推送 `v*` 标签时自动创建 GitHub Release 并附带 `.dmg`）。
