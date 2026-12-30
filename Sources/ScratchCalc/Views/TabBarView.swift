import SwiftUI
import AppKit

private final class TabBarUIState: ObservableObject {
    @Published var renamingTabID: UUID? = nil
    @Published var renameDraft: String = ""
}

struct TabBarView: View {
    @ObservedObject var appState: AppState
    @StateObject private var uiState = TabBarUIState()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(appState.tabs) { tab in
                        TabItemView(
                            tab: tab,
                            isSelected: tab.id == appState.activeTabID,
                            isRenaming: uiState.renamingTabID == tab.id,
                            renameDraft: $uiState.renameDraft,
                            onSelect: {
                                appState.selectTab(tab.id)
                            },
                            onStartRename: {
                                uiState.renameDraft = tab.title
                                uiState.renamingTabID = tab.id
                            },
                            onCommitRename: {
                                appState.renameTab(tab.id, to: uiState.renameDraft)
                                uiState.renamingTabID = nil
                            },
                            onCancelRename: {
                                uiState.renamingTabID = nil
                            },
                            onClose: {
                                if uiState.renamingTabID == tab.id {
                                    uiState.renamingTabID = nil
                                }
                                appState.closeTab(tab.id)
                            }
                        )
                        .id(tab.id)
                    }

                    Button(action: {
                        appState.createNewTab()
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("新建标签页 (⌘T)")
                }
                .padding(.horizontal, 4)
            }
            .onChange(of: appState.activeTabID) { _, newID in
                withAnimation(.easeInOut(duration: 0.15)) {
                    proxy.scrollTo(newID, anchor: .center)
                }
            }
        }
    }
}

private struct TabItemView: View {
    let tab: NoteTab
    let isSelected: Bool
    let isRenaming: Bool
    @Binding var renameDraft: String
    let onSelect: () -> Void
    let onStartRename: () -> Void
    let onCommitRename: () -> Void
    let onCancelRename: () -> Void
    let onClose: () -> Void

    @FocusState private var isTextFieldFocused: Bool

    var body: some View {
        ZStack {
            if isRenaming {
                TextField("", text: $renameDraft)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, weight: .medium))
                    .frame(minWidth: 48, maxWidth: 120)
                    .focused($isTextFieldFocused)
                    .onAppear {
                        isTextFieldFocused = true
                    }
                    .onSubmit {
                        onCommitRename()
                    }
                    .onKeyPress(.escape) {
                        onCancelRename()
                        return .handled
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
            } else {
                Text(tab.title)
                    .font(.system(size: 12, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        onStartRename()
                    }
                    .onTapGesture(count: 1) {
                        onSelect()
                    }
                    .overlay(
                        MiddleClickInterceptor(onMiddleClick: onClose)
                    )
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.primary.opacity(0.08) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isSelected ? Color.primary.opacity(0.16) : Color.clear, lineWidth: 1)
        )
        .contextMenu {
            Button("重命名") {
                onStartRename()
            }
            Divider()
            Button("关闭标签页") {
                onClose()
            }
        }
    }
}

/// Lightweight AppKit overlay that intercepts middle-mouse-button clicks (buttonNumber == 2)
/// while passing left-click, double-click, and right-click events straight through to SwiftUI.
private struct MiddleClickInterceptor: NSViewRepresentable {
    let onMiddleClick: () -> Void

    func makeNSView(context: Context) -> MiddleClickNSView {
        let view = MiddleClickNSView()
        view.onMiddleClick = onMiddleClick
        return view
    }

    func updateNSView(_ nsView: MiddleClickNSView, context: Context) {
        nsView.onMiddleClick = onMiddleClick
    }

    final class MiddleClickNSView: NSView {
        var onMiddleClick: (() -> Void)?

        override func hitTest(_ point: NSPoint) -> NSView? {
            guard let event = NSApp.currentEvent else { return nil }
            if event.type == .otherMouseDown || event.type == .otherMouseUp {
                let local = convert(point, from: superview)
                return bounds.contains(local) ? self : nil
            }
            return nil
        }

        override func otherMouseUp(with event: NSEvent) {
            if event.buttonNumber == 2 {
                onMiddleClick?()
            } else {
                super.otherMouseUp(with: event)
            }
        }
    }
}
