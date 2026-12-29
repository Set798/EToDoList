import SwiftUI
import EToDoListCore

struct QuickAddBar: View {
    let store: TaskStore
    @Binding var title: String
    @Binding var groupId: UUID?
    @Binding var dueAt: Date?
    let onSubmit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "plus")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.tertiary)

            TextField("添加待办，按回车创建", text: $title)
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .onSubmit(onSubmit)

            DueDatePickerButton(dueAt: $dueAt)

            GroupMenuButton(groups: store.groups, selection: $groupId)
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.45), lineWidth: 0.5)
        )
    }
}
