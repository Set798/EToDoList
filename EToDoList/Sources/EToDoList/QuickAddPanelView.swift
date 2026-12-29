import SwiftUI
import EToDoListCore

struct QuickAddPanelView: View {
    let store: TaskStore
    let shortcutTitle: String
    let onClose: () -> Void

    @State private var title = ""
    @State private var groupId: UUID?
    @State private var dueAt: Date?
    @State private var errorMessage: String?
    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(.tint)
                Text("快速添加")
                    .font(.headline)
                Spacer()
                Text(shortcutTitle)
                    .font(.caption.monospaced())
                    .foregroundStyle(.tertiary)
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(width: 22, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .help("关闭 (Esc)")
            }

            TextField("要做什么？按回车创建", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 19, weight: .medium))
                .focused($titleFocused)
                .onSubmit(add)

            Divider()
                .opacity(0.6)

            HStack(spacing: 12) {
                DueDatePickerButton(dueAt: $dueAt)
                GroupMenuButton(groups: store.groups, selection: $groupId)
                Spacer()
                Button("添加") {
                    add()
                }
                .buttonStyle(.bordered)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            if let errorMessage {
                HStack(spacing: 8) {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(2)
                    Spacer()
                    if store.saveError != nil {
                        Button("重试保存") {
                            retrySave()
                        }
                        .buttonStyle(.link)
                        .font(.caption)
                    }
                }
            }
        }
        .padding(20)
        .frame(width: 540, height: 184, alignment: .center)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onAppear {
            DispatchQueue.main.async {
                titleFocused = true
            }
        }
        .onExitCommand {
            onClose()
        }
    }

    private func add() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard store.addTask(title: trimmed, groupId: groupId, dueAt: dueAt) != nil else {
            errorMessage = "无法添加待办"
            return
        }
        if let saveError = store.saveError {
            errorMessage = "已添加，但\(saveError)"
            title = ""
            dueAt = nil
            return
        }
        onClose()
    }

    private func retrySave() {
        store.saveError = nil
        store.retrySave()
        if let saveError = store.saveError {
            errorMessage = "仍无法保存：\(saveError)"
        } else {
            onClose()
        }
    }
}
