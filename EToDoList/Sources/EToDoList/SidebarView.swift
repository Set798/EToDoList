import SwiftUI
import EToDoListCore

struct SidebarView: View {
    let store: TaskStore
    @Binding var selection: TaskFilter?

    @State private var groupEditorRequest: GroupEditorRequest?
    @State private var groupToDelete: TodoGroup?

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                Section("智能列表") {
                    SidebarRow(icon: "tray.full", title: "全部", count: store.count(for: .all))
                        .tag(TaskFilter.all)
                    SidebarRow(icon: "circle", title: "未完成", count: store.count(for: .incomplete))
                        .tag(TaskFilter.incomplete)
                    SidebarRow(icon: "calendar", title: "今日到期", count: store.todayCount, urgent: true)
                        .tag(TaskFilter.today)
                    SidebarRow(icon: "exclamationmark.circle", title: "已逾期", count: store.overdueCount, urgent: true)
                        .tag(TaskFilter.overdue)
                    SidebarRow(icon: "checkmark.circle", title: "已完成", count: store.completedCount)
                        .tag(TaskFilter.completed)
                }

                Section("分组") {
                    SidebarRow(colorHex: GroupPalette.ungroupedColor, title: "未分组", count: store.incompleteCount(forGroup: nil))
                        .tag(TaskFilter.ungrouped)

                    ForEach(store.groups) { group in
                        SidebarRow(colorHex: group.color, title: group.name, count: store.incompleteCount(forGroup: group.id))
                            .tag(TaskFilter.group(group.id))
                            .contextMenu {
                                Button("重命名…") {
                                    groupEditorRequest = GroupEditorRequest(group: group)
                                }
                                Button("上移") {
                                    store.moveGroup(id: group.id, offset: -1)
                                }
                                .disabled(!canMoveUp(group))
                                Button("下移") {
                                    store.moveGroup(id: group.id, offset: 1)
                                }
                                .disabled(!canMoveDown(group))
                                Divider()
                                Button("删除…", role: .destructive) {
                                    groupToDelete = group
                                }
                            }
                    }
                    .onMove { source, destination in
                        store.moveGroups(fromOffsets: source, toOffset: destination)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            HStack {
                Button {
                    groupEditorRequest = GroupEditorRequest(group: nil)
                } label: {
                    Label("新建分组", systemImage: "plus")
                }
                .buttonStyle(.plain)
                .font(.callout)
                .foregroundStyle(.secondary)
                .help("新建分组")
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .sheet(item: $groupEditorRequest) { request in
            GroupEditorView(store: store, existing: request.group) {
                groupEditorRequest = nil
            }
        }
        .alert(item: $groupToDelete) { group in
            let taskCount = store.data.tasks.filter { $0.groupId == group.id }.count
            return Alert(
                title: Text("删除分组“\(group.name)”？"),
                message: Text(taskCount > 0
                    ? "该分组下的 \(taskCount) 条待办将移到“未分组”，不会丢失。"
                    : "该分组下没有待办，删除后无法恢复。"),
                primaryButton: .destructive(Text("移到未分组并删除")) {
                    delete(group)
                },
                secondaryButton: .cancel(Text("取消")) {
                    groupToDelete = nil
                }
            )
        }
    }

    private func canMoveUp(_ group: TodoGroup) -> Bool {
        store.groups.first?.id != group.id
    }

    private func canMoveDown(_ group: TodoGroup) -> Bool {
        store.groups.last?.id != group.id
    }

    private func delete(_ group: TodoGroup) {
        if selection == .group(group.id) {
            selection = .ungrouped
        }
        store.deleteGroup(id: group.id)
        groupToDelete = nil
    }
}

private struct SidebarRow: View {
    var icon: String?
    var colorHex: String?
    let title: String
    let count: Int
    var urgent: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(.secondary)
                        .frame(width: 18)
                } else {
                    Circle()
                        .fill(Color(hex: colorHex ?? GroupPalette.ungroupedColor))
                        .frame(width: 8, height: 8)
                        .frame(width: 18)
                }
            }
            Text(title)
                .lineLimit(1)
            Spacer(minLength: 6)
            CountBadge(count: count, urgent: urgent)
        }
        .padding(.vertical, 1)
    }
}
