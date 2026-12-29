import SwiftUI
import AppKit
import EToDoListCore

struct SettingsView: View {
    let store: TaskStore
    let coordinator: AppCoordinator

    private var shortcutBinding: Binding<QuickAddShortcut> {
        Binding(
            get: { coordinator.shortcut },
            set: { coordinator.setShortcut($0) }
        )
    }

    var body: some View {
        Form {
            Section("快速添加") {
                Picker("全局快捷键", selection: shortcutBinding) {
                    ForEach(QuickAddShortcut.allCases) { shortcut in
                        Text(shortcut.title).tag(shortcut)
                    }
                }

                LabeledContent("状态") {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(coordinator.isHotKeyRegistered ? Color.green : Color.red)
                            .frame(width: 6, height: 6)
                        Text(coordinator.isHotKeyRegistered
                            ? "已启用，可在任何应用中呼出快速添加窗口"
                            : "注册失败，快捷键可能被其他应用占用，请更换")
                            .foregroundStyle(coordinator.isHotKeyRegistered ? Color.secondary : Color.red)
                    }
                }

                Text("按下 \(coordinator.shortcut.title) 呼出快速添加；输入标题后按回车创建，Esc 关闭。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("数据") {
                LabeledContent("数据文件") {
                    Text(store.storage.dataFileURL.path)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                }

                LabeledContent("导入前备份") {
                    Text(store.storage.backupsDirectoryURL.path)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(2)
                        .multilineTextAlignment(.trailing)
                }

                HStack(spacing: 14) {
                    Button("在访达中显示数据文件") {
                        NSWorkspace.shared.activateFileViewerSelecting([store.storage.dataFileURL])
                    }
                    Button("打开数据文件夹") {
                        NSWorkspace.shared.open(store.storage.baseDirectory)
                    }
                }

                Text("所有数据仅保存在本机，不发起任何网络请求；每次修改后自动原子写入 data.json。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 580, height: 380)
    }
}
