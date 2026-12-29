import AppKit
import Observation
import EToDoListCore

@MainActor
@Observable
final class AppCoordinator {
    let store: TaskStore

    private(set) var shortcut: QuickAddShortcut
    private(set) var isHotKeyRegistered: Bool

    @ObservationIgnored private let hotKeyManager: HotKeyManager
    @ObservationIgnored private var quickAddPanel: QuickAddPanelController?
    @ObservationIgnored var openMainWindowAction: (() -> Void)?

    init(store: TaskStore) {
        self.store = store
        let savedShortcut = QuickAddShortcut.current
        self.shortcut = savedShortcut
        let manager = HotKeyManager()
        self.hotKeyManager = manager
        self.isHotKeyRegistered = manager.apply(savedShortcut)
        manager.onPressed = { [weak self] in
            self?.showQuickAdd()
        }
    }

    func setShortcut(_ newShortcut: QuickAddShortcut) {
        shortcut = newShortcut
        UserDefaults.standard.set(newShortcut.rawValue, forKey: QuickAddShortcut.defaultsKey)
        reapplyShortcut()
    }

    func reapplyShortcut() {
        isHotKeyRegistered = hotKeyManager.apply(shortcut)
    }

    func showQuickAdd() {
        quickAddPanel?.close()
        let controller = QuickAddPanelController(store: store, shortcutTitle: shortcut.title)
        quickAddPanel = controller
        controller.show()
    }

    func openMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        openMainWindowAction?()
    }
}
