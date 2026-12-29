import SwiftUI
import EToDoListCore

/// 快速添加栏与快速添加面板共用的截止时间选择控件。
struct DueDatePickerButton: View {
    @Binding var dueAt: Date?
    var nilLabel: String = "截止时间"

    @State private var isPresented = false
    @State private var draft = Date()

    var body: some View {
        Button {
            draft = dueAt ?? DateFormats.todayEnd()
            isPresented = true
        } label: {
            HStack(spacing: 4) {
                Image(systemName: dueAt == nil ? "calendar" : "calendar.circle.fill")
                    .font(.system(size: 12))
                Text(dueAt.map { DateFormats.absolute($0) } ?? nilLabel)
                    .lineLimit(1)
                    .monospacedDigit()
                if dueAt != nil {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.callout)
            .foregroundStyle(dueAt == nil ? Color.secondary : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("设置截止时间")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            popoverContent
        }
    }

    private var popoverContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("截止时间")
                .font(.headline)

            Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 8) {
                GridRow {
                    Text("日期")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    DatePicker("日期", selection: $draft, displayedComponents: .date)
                        .labelsHidden()
                }
                GridRow {
                    Text("时间")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    DatePicker("时间", selection: $draft, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                }
            }

            HStack(spacing: 14) {
                Button("今天 23:59") {
                    draft = DateFormats.todayEnd()
                }
                Button("明天 23:59") {
                    let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
                    draft = DateFormats.endOfDay(for: tomorrow)
                }
            }
            .buttonStyle(.link)
            .font(.callout)

            Divider()

            HStack {
                if dueAt != nil {
                    Button("清除") {
                        dueAt = nil
                        isPresented = false
                    }
                    .buttonStyle(.link)
                }
                Spacer()
                Button("取消") {
                    isPresented = false
                }
                .keyboardShortcut(.cancelAction)
                Button("确定") {
                    dueAt = draft
                    isPresented = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 310)
    }
}
