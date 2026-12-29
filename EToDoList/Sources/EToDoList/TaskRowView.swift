import SwiftUI
import EToDoListCore

struct TaskRowView: View {
    let task: TodoTask
    let group: TodoGroup?
    let now: Date
    let onToggle: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    private var status: DueStatus {
        ReminderService.status(for: task, now: now)
    }

    private var titleColor: Color {
        switch status.urgency {
        case .overdue:
            return .red
        case .completed:
            return .secondary
        default:
            return .primary
        }
    }

    private var titleWeight: Font.Weight {
        switch status.urgency {
        case .today:
            return .semibold
        case .overdue:
            return .medium
        default:
            return .regular
        }
    }

    private var dueColor: Color {
        switch status.urgency {
        case .overdue, .today:
            return .red
        default:
            return .secondary
        }
    }

    private var hasNotes: Bool {
        !task.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Button(action: onToggle) {
                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(task.isCompleted ? Color.accentColor.opacity(0.8) : Color.secondary)
                    .frame(width: 22, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(task.isCompleted ? "标记为未完成" : "标记为已完成")

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(task.title)
                        .font(.system(size: 14, weight: titleWeight))
                        .strikethrough(task.isCompleted, color: .secondary)
                        .foregroundStyle(titleColor)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    if hasNotes {
                        Image(systemName: "note.text")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                            .help(task.notes)
                    }
                }

                metadata
            }
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                onEdit()
            }

            Spacer(minLength: 8)

            HStack(spacing: 2) {
                Button(action: onEdit) {
                    Image(systemName: "square.and.pencil")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .help("编辑")
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .help("删除")
            }
            .buttonStyle(.plain)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
            .opacity(isHovering ? 1 : 0)
            .allowsHitTesting(isHovering)
        }
        .padding(.vertical, 7)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button(task.isCompleted ? "标记为未完成" : "标记为已完成") {
                onToggle()
            }
            Button("编辑…") {
                onEdit()
            }
            Divider()
            Button("删除…", role: .destructive) {
                onDelete()
            }
        }
    }

    private var metadata: some View {
        HStack(spacing: 7) {
            HStack(spacing: 4) {
                Circle()
                    .fill(Color(hex: group?.color ?? GroupPalette.ungroupedColor))
                    .frame(width: 6, height: 6)
                Text(group?.name ?? "未分组")
                    .lineLimit(1)
            }
            .foregroundStyle(.secondary)

            if let absolute = status.absoluteText {
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                        .font(.system(size: 10))
                    Text(absolute)
                        .monospacedDigit()
                    if let relative = status.relativeText {
                        Text("· \(relative)")
                            .monospacedDigit()
                    }
                }
                .foregroundStyle(dueColor)

                if let badge = status.badgeText {
                    Text(badge)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(Color.red.opacity(0.10)))
                        .fixedSize()
                }
            } else {
                Text("无截止")
                    .foregroundStyle(.secondary)
            }

            if task.isCompleted, let completedAt = task.completedAt {
                Text("完成于 \(DateFormats.short(completedAt))")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .font(.caption)
        .lineLimit(1)
    }
}
