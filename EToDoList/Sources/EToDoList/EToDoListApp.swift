import SwiftUI
import AppKit
import EToDoListCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
@MainActor
struct EToDoListApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store: TaskStore
    @State private var coordinator: AppCoordinator

    init() {
        let store = TaskStore()
        let coordinator = AppCoordinator(store: store)
        _store = State(initialValue: store)
        _coordinator = State(initialValue: coordinator)
    }

    var body: some Scene {
        Window("EToDoList", id: "main") {
            RootView(store: store)
                .environment(coordinator)
                .frame(minWidth: 820, minHeight: 540)
        }
        .defaultSize(width: 980, height: 660)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("快速添加待办") {
                    coordinator.showQuickAdd()
                }
                .keyboardShortcut("n", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra("EToDoList", systemImage: "checklist") {
            MenuBarView(store: store)
                .environment(coordinator)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(store: store, coordinator: coordinator)
        }
    }
}
