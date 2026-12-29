import SwiftUI
import EToDoListCore

struct TaskListView: View {
    let store: TaskStore
    let filter: TaskFilter
    let title: String

    @State private var quickTitle = ""
    @State private var quickGroupId: UUID?
    @State private var quickDueAt: Date?
    @State private var editingTask: TodoTask?
    @State private var taskToDelete: TodoTask?

    private var tasks: [TodoTask] {
        store.tasks(for: filter)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onChange(of: filter, initial: true) { _, newFilter in
            if case .group(let id) = newFilter {
                quickGroupId = id
            } else {
                quickGroupId = nil
            }
            quickDueAt = nil
        }
        .onChange(of: store.groups.map(\.id)) { _, ids in
            if let quickGroupId, !ids.contains(quickGroupId) {
                self.quickGroupId = nil
            }
        }
        .sheet(item: $editingTask) { task in
            TaskEditorView(store: store, task: task) {
                editingTask = nil
            }
        }
        .alert(item: $taskToDelete) { task in
            Alert(
                title: Text("删除待办？"),
                message: Text("“\(task.title)”将被永久删除，此操作无法撤销。"),
                primaryButton: .destructive(Text("删除")) {
                    store.deleteTask(id: task.id)
                    taskToDelete = nil
                },
                secondaryButton: .cancel(Text("取消")) {
                    taskToDelete = nil
                }
            )
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .font(.system(size: 26, weight: .bold))
                Text("共 \(tasks.count) 项")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer()
            }

            QuickAddBar(
                store: store,
                title: $quickTitle,
                groupId: $quickGroupId,
                dueAt: $quickDueAt,
                onSubmit: addQuickTask
            )
        }
        .padding(.horizontal, 24)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    @ViewBuilder
    private var content: some View {
        if tasks.isEmpty {
            let info = emptyStateInfo
            ContentUnavailableView {
                Label(info.title, systemImage: info.icon)
            } description: {
                Text(info.description)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                ForEach(tasks) { task in
                    TaskRowView(
                        task: task,
                        group: store.group(for: task.groupId),
                        now: store.now,
                        onToggle: {
                            store.toggleCompletion(id: task.id)
                        },
                        onEdit: {
                            editingTask = task
                        },
                        onDelete: {
                            taskToDelete = task
                        }
                    )
                    .listRowInsets(EdgeInsets(top: 3, leading: 14, bottom: 3, trailing: 14))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.inset(alternatesRowBackgrounds: false))
            .scrollContentBackground(.hidden)
        }
    }

    private var emptyStateInfo: (title: String, icon: String, description: String) {
        switch filter {
        case .today:
            return ("今天没有到期的待办", "sun.max", "给今天留点余量，或者去完成其他事项。")
        case .overdue:
            return ("没有逾期的待办", "checkmark.circle", "当前所有待办都在计划之内。")
        case .completed:
            return ("还没有已完成的待办", "checkmark.circle", "完成一项待办后，它会出现在这里。")
        default:
            return ("暂无待办", "checklist", "在上方输入标题，按回车即可添加。")
        }
    }

    private func addQuickTask() {
        let trimmed = quickTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard store.addTask(title: trimmed, groupId: quickGroupId, dueAt: quickDueAt) != nil else {
            return
        }
        quickTitle = ""
        quickDueAt = nil
    }
}
