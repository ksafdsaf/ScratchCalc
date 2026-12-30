import SwiftUI

@MainActor
private final class ContentUIState: ObservableObject {
    @Published var showClearAlert = false
    @Published var showTemplates = false
    @Published var showSettings = false
    @Published var showHelp = false
    let scrollSync = ScrollSyncCoordinator()
}

struct ContentView: View {
    @ObservedObject var appState: AppState

    @StateObject private var uiState = ContentUIState()

    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            Divider().opacity(0.4)

            GeometryReader { geo in
                HStack(spacing: 0) {
                    RuleTextView(
                        text: Binding(
                            get: { appState.activeTab.content },
                            set: { appState.updateActiveContent($0) }
                        ),
                        currentLineIndex: $appState.currentLineIndex,
                        tabID: appState.activeTabID,
                        fontSize: appState.settings.fontSize,
                        scrollSync: uiState.scrollSync,
                        onRegisterTextView: { tv in
                            appState.activeTextView = tv
                        }
                    )
                    .frame(width: geo.size.width * 0.65)

                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(width: 1)

                    ResultsColumnView(
                        results: appState.results,
                        currentLineIndex: appState.currentLineIndex,
                        fontSize: appState.settings.fontSize,
                        scrollSync: uiState.scrollSync,
                        onCopyLine: { value in
                            appState.copyToClipboard(value)
                        }
                    )
                    .frame(width: max(geo.size.width * 0.35 - 1, 80))
                }
            }

            Divider().opacity(0.4)
            bottomBar
        }
        .background(Color(nsColor: .textBackgroundColor))
        .background(WindowAccessor(
            alwaysOnTop: appState.settings.alwaysOnTop,
            appearanceMode: appState.settings.appearanceMode
        ))
        .preferredColorScheme(appState.settings.appearanceMode.colorScheme)
        .overlay(alignment: .bottom) {
            if let toast = appState.toastMessage {
                Text(toast)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.black.opacity(0.75))
                    )
                    .padding(.bottom, 42)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(.easeInOut(duration: 0.18), value: appState.toastMessage)
        .alert("确认清空当前页？", isPresented: $uiState.showClearAlert) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                appState.clearActiveTab()
            }
        } message: {
            Text("此操作将清空「\(appState.activeTab.title)」的所有内容。")
        }
    }

    private var topToolbar: some View {
        HStack(spacing: 8) {
            // Left action buttons
            HStack(spacing: 4) {
                ToolbarIconButton(systemName: "trash", helpText: "清空当前页") {
                    uiState.showClearAlert = true
                }
                ToolbarIconButton(systemName: "arrow.uturn.backward", helpText: "撤销 (⌘Z)") {
                    appState.undo()
                }
                ToolbarIconButton(systemName: "arrow.uturn.forward", helpText: "重做 (⇧⌘Z)") {
                    appState.redo()
                }
                Button(action: { uiState.showTemplates.toggle() }) {
                    HStack(spacing: 3) {
                        Image(systemName: "doc.text")
                            .font(.system(size: 11.5))
                        Text("模板")
                            .font(.system(size: 11.5))
                    }
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("插入预设模板")
                .popover(isPresented: $uiState.showTemplates, arrowEdge: .bottom) {
                    TemplatesPopoverView { template in
                        appState.applyTemplate(template)
                        uiState.showTemplates = false
                    }
                }
            }

            Divider()
                .frame(height: 16)
                .opacity(0.4)

            // Center minimal pure-text tab bar
            TabBarView(appState: appState)
                .frame(maxWidth: .infinity)

            Divider()
                .frame(height: 16)
                .opacity(0.4)

            // Right utility buttons
            HStack(spacing: 4) {
                ToolbarIconButton(
                    systemName: appState.settings.alwaysOnTop ? "pin.fill" : "pin",
                    helpText: appState.settings.alwaysOnTop ? "取消窗口置顶" : "窗口置顶",
                    isActive: appState.settings.alwaysOnTop
                ) {
                    appState.updateSettings { $0.alwaysOnTop.toggle() }
                }

                ToolbarIconButton(systemName: "gearshape", helpText: "设置") {
                    uiState.showSettings.toggle()
                }
                .popover(isPresented: $uiState.showSettings, arrowEdge: .bottom) {
                    SettingsPopoverView(
                        appState: appState,
                        currencyService: appState.currencyService
                    )
                }

                ToolbarIconButton(systemName: "questionmark.circle", helpText: "语法速查") {
                    uiState.showHelp.toggle()
                }
                .popover(isPresented: $uiState.showHelp, arrowEdge: .bottom) {
                    HelpPopoverView()
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var bottomBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                QuickInsertButton(title: "日期") {
                    let df = DateFormatter()
                    df.dateFormat = "yyyy/MM/dd"
                    appState.insertTextAtCursor(df.string(from: Date()))
                }
                QuickInsertButton(title: "时间") {
                    let df = DateFormatter()
                    df.dateFormat = "HH:mm"
                    appState.insertTextAtCursor(df.string(from: Date()))
                }
                QuickInsertButton(title: "根号") {
                    appState.insertTextAtCursor("√")
                }
                QuickInsertButton(title: "换算") {
                    appState.insertTextAtCursor(" -> ")
                }
            }

            Spacer()

            HStack(spacing: 6) {
                Text("点击单行复制数值，或")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                Button(action: {
                    appState.copyWholePage()
                }) {
                    Text("复制整页")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color.primary.opacity(0.07))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct ToolbarIconButton: View {
    let systemName: String
    let helpText: String
    var isActive: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12))
                .foregroundStyle(isActive ? .primary : .secondary)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isActive ? Color.primary.opacity(0.08) : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(helpText)
    }
}

private struct QuickInsertButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.primary.opacity(0.05))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
