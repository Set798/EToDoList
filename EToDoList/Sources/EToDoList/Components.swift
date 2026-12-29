import SwiftUI
import EToDoListCore

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        if cleaned.count == 6 {
            let red = Double((value >> 16) & 0xFF) / 255.0
            let green = Double((value >> 8) & 0xFF) / 255.0
            let blue = Double(value & 0xFF) / 255.0
            self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
        } else {
            self.init(.sRGB, red: 142.0 / 255.0, green: 142.0 / 255.0, blue: 147.0 / 255.0, opacity: 1)
        }
    }
}

enum GroupPalette {
    static let colors: [String] = [
        "#FF3B30", "#FF9500", "#FFCC00", "#34C759", "#00C7BE", "#32ADE6",
        "#007AFF", "#5856D6", "#AF52DE", "#FF2D55", "#8E8E93",
    ]
    static let defaultColor = "#007AFF"
    static let ungroupedColor = "#8E8E93"
}

struct CountBadge: View {
    let count: Int
    var urgent: Bool = false

    var body: some View {
        Text("\(count)")
            .font(.system(size: 11, weight: isHighlighted ? .semibold : .regular).monospacedDigit())
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, isHighlighted ? 6 : 2)
            .padding(.vertical, isHighlighted ? 1.5 : 0)
            .background(
                Capsule().fill(isHighlighted ? Color.red.opacity(0.10) : Color.clear)
            )
            .frame(minWidth: 22, alignment: .trailing)
    }

    private var isHighlighted: Bool {
        urgent && count > 0
    }

    private var foregroundColor: Color {
        if isHighlighted { return .red }
        return count == 0 ? Color.secondary.opacity(0.55) : .secondary
    }
}

struct GroupMenuButton: View {
    let groups: [TodoGroup]
    @Binding var selection: UUID?

    var body: some View {
        Menu {
            Button {
                selection = nil
            } label: {
                if selection == nil {
                    Label("未分组", systemImage: "checkmark")
                } else {
                    Text("未分组")
                }
            }
            if !groups.isEmpty {
                Divider()
            }
            ForEach(groups) { group in
                Button {
                    selection = group.id
                } label: {
                    if selection == group.id {
                        Label(group.name, systemImage: "checkmark")
                    } else {
                        Text(group.name)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color(hex: selectedColor))
                    .frame(width: 7, height: 7)
                Text(selectedName)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("选择分组")
    }

    private var selectedGroup: TodoGroup? {
        guard let selection else { return nil }
        return groups.first { $0.id == selection }
    }

    private var selectedName: String {
        selectedGroup?.name ?? "未分组"
    }

    private var selectedColor: String {
        selectedGroup?.color ?? GroupPalette.ungroupedColor
    }
}

struct StatusToast: View {
    let message: String

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.secondary)
            Text(message)
                .font(.callout)
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5))
        .shadow(color: Color.black.opacity(0.10), radius: 10, y: 3)
    }
}
