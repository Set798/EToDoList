import SwiftUI
import AppKit
import EToDoListCore

struct MenuBarView: View {
    let store: TaskStore
    @Environment(AppCoordinator.self) private var coordinator

    var body: some View {
        Button("快速添加待办（\(coordinator.shortcut.title)）") {
            coordinator.showQuickAdd()
        }
        Button("打开 EToDoList") {
            coordinator.openMainWindow()
        }
        Divider()
        Text("未完成 \(store.incompleteCount) · 今日到期 \(store.todayCount) · 已逾期 \(store.overdueCount)")
        Divider()
        Button("退出 EToDoList") {
            NSApp.terminate(nil)
        }
    }
}
