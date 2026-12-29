import SwiftUI
import EToDoListCore

struct TaskEditorView: View {
    let store: TaskStore
    let task: TodoTask
    let onClose: () -> Void

    @State private var title: String
    @State private var notes: String
    @State private var groupId: UUID?
    @State private var hasDue: Bool
    @State private var dueAt: Date
    @State private var errorMessage: String?
    @FocusState private var titleFocused: Bool

    init(store: TaskStore, task: TodoTask, onClose: @escaping () -> Void) {
        self.store = store
        self.task = task
        self.onClose = onClose
        _title = State(initialValue: task.title)
        _notes = State(initialValue: task.notes)
        _groupId = State(initialValue: task.groupId)
        _hasDue = State(initialValue: task.dueAt != nil)
        _dueAt = State(initialValue: task.dueAt ?? DateFormats.todayEnd())
    }

    private var dueBinding: Binding<Date> {
        Binding(
            get: { dueAt },
            set: { dueAt = $0 }
        )
    }

    private var hasDueBinding: Binding<Bool> {
        Binding(
            get: { hasDue },
            set: { newValue in
                hasDue = newValue
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("编辑待办")
                    .font(.title3.weight(.semibold))
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("关闭")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("标题")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("标题", text: $title)
                    .textFieldStyle(.roundedBorder)
                    .focused($titleFocused)
                    .onSubmit(save)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("备注")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("可选备注", text: $notes, axis: .vertical)
                    .lineLimit(3...6)
                    .textFieldStyle(.roundedBorder)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("分组")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Picker("分组", selection: $groupId) {
                    Text("未分组").tag(UUID?.none)
                    ForEach(store.groups) { group in
                        Text(group.name).tag(Optional(group.id))
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            VStack(alignment: .leading, spacing: 10) {
                Toggle("截止时间", isOn: hasDueBinding)
                    .toggleStyle(.checkbox)
                    .font(.callout)

                if hasDue {
                    Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                        GridRow {
                            Text("日期")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            DatePicker("日期", selection: dueBinding, displayedComponents: .date)
                                .labelsHidden()
                        }
                        GridRow {
                            Text("时间")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                            DatePicker("时间", selection: dueBinding, displayedComponents: .hourAndMinute)
                                .labelsHidden()
                        }
                    }

                    HStack(spacing: 14) {
                        Button("今天 23:59") {
                            dueAt = DateFormats.todayEnd()
                        }
                        Button("明天 23:59") {
                            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                            dueAt = DateFormats.endOfDay(for: tomorrow)
                        }
                        Spacer()
                    }
                    .buttonStyle(.link)
                    .font(.caption)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 3) {
                Text("创建于 \(DateFormats.detail(task.createdAt))")
                Text("更新于 \(DateFormats.detail(task.updatedAt))")
                if let completedAt = task.completedAt {
                    Text("完成于 \(DateFormats.detail(completedAt))")
                }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("取消", action: onClose)
                    .keyboardShortcut(.cancelAction)
                Button("保存") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 470)
        .onAppear {
            DispatchQueue.main.async {
                titleFocused = true
            }
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "标题不能为空"
            return
        }
        let updated = store.updateTask(
            id: task.id,
            title: trimmed,
            notes: notes,
            groupId: groupId,
            dueAt: hasDue ? dueAt : nil
        )
        guard updated else {
            errorMessage = "无法保存：标题无效或待办已不存在"
            return
        }
        if let saveError = store.saveError {
            errorMessage = saveError
            return
        }
        onClose()
    }
}
