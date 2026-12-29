import SwiftUI
import AppKit
import Combine
import UniformTypeIdentifiers
import EToDoListCore

private struct PendingImport: Identifiable {
    let id = UUID()
    let candidate: AppData
    let sourceName: String
}

private enum ActiveAlert: Identifiable {
    case saveError(String)
    case message(title: String, message: String)
    case confirmImport(PendingImport)

    var id: String {
        switch self {
        case .saveError(let message):
            return "save-\(message)"
        case .message(let title, let message):
            return "message-\(title)-\(message)"
        case .confirmImport(let pending):
            return "import-\(pending.id.uuidString)"
        }
    }
}

struct RootView: View {
    let store: TaskStore

    @Environment(AppCoordinator.self) private var coordinator
    @Environment(\.openWindow) private var openWindow

    @State private var selectedFilter: TaskFilter? = .all
    @State private var activeAlert: ActiveAlert?
    @State private var notice: String?
    @State private var noticeTask: Task<Void, Never>?

    private var activeFilter: TaskFilter {
        selectedFilter ?? .all
    }

    private var filterTitle: String {
        switch activeFilter {
        case .all:
            return "全部"
        case .incomplete:
            return "未完成"
        case .today:
            return "今日到期"
        case .overdue:
            return "已逾期"
        case .completed:
            return "已完成"
        case .group(let id):
            return store.group(for: id)?.name ?? "分组"
        case .ungrouped:
            return "未分组"
        }
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store, selection: $selectedFilter)
                .navigationSplitViewColumnWidth(min: 205, ideal: 228, max: 300)
        } detail: {
            TaskListView(store: store, filter: activeFilter, title: filterTitle)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button(action: exportJSON) {
                    Label("导出 JSON", systemImage: "square.and.arrow.up")
                }
                .help("导出全部数据为 JSON")

                Button(action: chooseImportFile) {
                    Label("导入 JSON", systemImage: "square.and.arrow.down")
                }
                .help("从 JSON 文件导入并恢复")

                SettingsLink {
                    Label("设置", systemImage: "gearshape")
                }
                .help("设置")
            }
        }
        .overlay(alignment: .bottom) {
            if let notice {
                StatusToast(message: notice)
                    .padding(.bottom, 22)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .alert(item: $activeAlert) { alert in
            alertContent(for: alert)
        }
        .onAppear {
            coordinator.openMainWindowAction = {
                openWindow(id: "main")
            }
            store.refreshNow()
            if let loadError = store.loadError {
                store.loadError = nil
                activeAlert = .message(title: "数据文件读取失败", message: loadError)
            } else if let saveError = store.saveError {
                activeAlert = .saveError(saveError)
            }
        }
        .onChange(of: store.saveError) { _, newValue in
            if let newValue {
                activeAlert = .saveError(newValue)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            store.refreshNow()
        }
        .onDisappear {
            noticeTask?.cancel()
        }
    }

    private func alertContent(for alert: ActiveAlert) -> Alert {
        switch alert {
        case .saveError(let message):
            return Alert(
                title: Text("保存失败"),
                message: Text("\(message)\n\n修改仍保留在当前窗口中，请检查磁盘空间或目录权限后重试。"),
                primaryButton: .default(Text("重试保存")) {
                    store.saveError = nil
                    DispatchQueue.main.async {
                        store.retrySave()
                    }
                },
                secondaryButton: .cancel(Text("关闭")) {
                    store.saveError = nil
                }
            )

        case .message(let title, let message):
            return Alert(
                title: Text(title),
                message: Text(message),
                dismissButton: .default(Text("好"))
            )

        case .confirmImport(let pending):
            let currentSummary = "\(store.data.tasks.count) 条待办、\(store.data.groups.count) 个分组"
            let incomingSummary = "\(pending.candidate.tasks.count) 条待办、\(pending.candidate.groups.count) 个分组"
            return Alert(
                title: Text("导入并覆盖当前数据？"),
                message: Text("将用“\(pending.sourceName)”中的 \(incomingSummary)覆盖当前的 \(currentSummary)。\n\n导入前会自动备份当前数据到 backups 目录。"),
                primaryButton: .destructive(Text("覆盖并导入")) {
                    performImport(pending)
                },
                secondaryButton: .cancel(Text("取消"))
            )
        }
    }

    private func chooseImportFile() {
        let panel = NSOpenPanel()
        panel.title = "导入 JSON"
        panel.message = "选择由 EToDoList 导出的 JSON 文件"
        panel.prompt = "选择"
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            let candidate = try store.backupService.readAndValidate(from: url)
            activeAlert = .confirmImport(PendingImport(candidate: candidate, sourceName: url.lastPathComponent))
        } catch {
            activeAlert = .message(
                title: "导入失败",
                message: "\(error.localizedDescription)\n\n当前数据未被修改。"
            )
        }
    }

    private func performImport(_ pending: PendingImport) {
        do {
            let backupURL = try store.importData(pending.candidate)
            selectedFilter = .all
            showNotice("导入成功，原数据已备份为 \(backupURL.lastPathComponent)")
        } catch {
            activeAlert = .message(
                title: "导入失败",
                message: "\(error.localizedDescription)\n\n当前数据未被修改。"
            )
        }
    }

    private func exportJSON() {
        let panel = NSSavePanel()
        panel.title = "导出 JSON"
        panel.prompt = "导出"
        panel.allowedContentTypes = [.json]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = "EToDoList-\(BackupService.fileTimestamp(for: Date())).json"

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try store.exportJSON(to: url)
            showNotice("已导出到 \(url.lastPathComponent)")
        } catch {
            activeAlert = .message(
                title: "导出失败",
                message: "\(error.localizedDescription)\n\n当前数据未受影响，请检查目标位置是否可写。"
            )
        }
    }

    private func showNotice(_ message: String) {
        noticeTask?.cancel()
        withAnimation(.easeOut(duration: 0.18)) {
            notice = message
        }
        noticeTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) {
                notice = nil
            }
        }
    }
}
