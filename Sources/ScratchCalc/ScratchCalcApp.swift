import SwiftUI
import AppKit

@main
struct ScratchCalcApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup("ScratchCalc") {
            ContentView(appState: appState)
        }
        .defaultSize(width: 780, height: 540)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建标签页") {
                    appState.createNewTab()
                }
                .keyboardShortcut("t", modifiers: .command)
            }

            CommandGroup(replacing: .saveItem) {
                Button("关闭标签页") {
                    appState.closeActiveTab()
                }
                .keyboardShortcut("w", modifiers: .command)
            }

            CommandGroup(after: .windowList) {
                Divider()
                ForEach(1...8, id: \.self) { index in
                    Button("切换到标签页 \(index)") {
                        appState.selectTab(at: index - 1)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index)")), modifiers: .command)
                }
                Button("切换到最后一个标签页") {
                    appState.selectLastTab()
                }
                .keyboardShortcut("9", modifiers: .command)
            }
        }
    }
}
