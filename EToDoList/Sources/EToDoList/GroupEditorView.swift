import SwiftUI
import EToDoListCore

struct GroupEditorRequest: Identifiable {
    let id = UUID()
    let group: TodoGroup?
}

struct GroupEditorView: View {
    let store: TaskStore
    let existing: TodoGroup?
    let onClose: () -> Void

    @State private var name: String
    @State private var colorHex: String
    @State private var errorMessage: String?
    @FocusState private var nameFocused: Bool

    init(store: TaskStore, existing: TodoGroup?, onClose: @escaping () -> Void) {
        self.store = store
        self.existing = existing
        self.onClose = onClose
        _name = State(initialValue: existing?.name ?? "")
        _colorHex = State(initialValue: existing?.color ?? GroupPalette.defaultColor)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(existing == nil ? "新建分组" : "编辑分组")
                .font(.title3.weight(.semibold))

            VStack(alignment: .leading, spacing: 6) {
                Text("名称")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextField("分组名称", text: $name)
                    .textFieldStyle(.roundedBorder)
                    .focused($nameFocused)
                    .onSubmit(save)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("颜色")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 8), count: 6), alignment: .leading, spacing: 8) {
                    ForEach(GroupPalette.colors, id: \.self) { hex in
                        Button {
                            colorHex = hex
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 20, height: 20)
                                .overlay(
                                    Circle()
                                        .stroke(Color.primary.opacity(colorHex == hex ? 0.75 : 0), lineWidth: 1.5)
                                        .padding(-3)
                                )
                                .frame(width: 30, height: 30)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(hex)
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Button("取消") {
                    onClose()
                }
                .keyboardShortcut(.cancelAction)
                Button("保存") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
        .frame(width: 360)
        .onAppear {
            DispatchQueue.main.async {
                nameFocused = true
            }
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "请输入分组名称"
            return
        }
        guard trimmed != "未分组" else {
            errorMessage = "“未分组”是保留名称，请换一个名称"
            return
        }
        guard !store.isGroupNameTaken(trimmed, excluding: existing?.id) else {
            errorMessage = "已存在同名分组"
            return
        }

        let succeeded: Bool
        if let existing {
            succeeded = store.updateGroup(id: existing.id, name: trimmed, colorHex: colorHex)
        } else {
            succeeded = store.addGroup(name: trimmed, colorHex: colorHex) != nil
        }

        guard succeeded else {
            errorMessage = "无法保存分组，请检查名称后重试"
            return
        }
        if let saveError = store.saveError {
            errorMessage = saveError
            return
        }
        onClose()
    }
}
