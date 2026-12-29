import AppKit
import SwiftUI
import EToDoListCore

private final class QuickAddPanel: NSPanel {
    var onCancel: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func cancelOperation(_ sender: Any?) {
        onCancel?()
    }
}

@MainActor
final class QuickAddPanelController: NSObject, NSWindowDelegate {
    private let store: TaskStore
    private let shortcutTitle: String
    private var panel: QuickAddPanel?

    init(store: TaskStore, shortcutTitle: String) {
        self.store = store
        self.shortcutTitle = shortcutTitle
        super.init()
    }

    func show() {
        if panel == nil {
            buildPanel()
        }
        guard let panel else { return }
        position(panel)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
    }

    func close() {
        guard let panel else { return }
        panel.delegate = nil
        panel.onCancel = nil
        panel.orderOut(nil)
        panel.close()
        self.panel = nil
    }

    func windowWillClose(_ notification: Notification) {
        if (notification.object as? NSWindow) === panel {
            panel = nil
        }
    }

    private func buildPanel() {
        let contentSize = NSSize(width: 540, height: 184)
        let newPanel = QuickAddPanel(
            contentRect: NSRect(origin: .zero, size: contentSize),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        newPanel.title = "快速添加待办"
        newPanel.isOpaque = false
        newPanel.backgroundColor = .clear
        newPanel.hasShadow = true
        newPanel.level = .floating
        newPanel.isFloatingPanel = true
        newPanel.hidesOnDeactivate = false
        newPanel.isMovableByWindowBackground = true
        newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        newPanel.isReleasedWhenClosed = false
        newPanel.delegate = self
        newPanel.onCancel = { [weak self] in
            self?.close()
        }

        let rootView = QuickAddPanelView(store: store, shortcutTitle: shortcutTitle) { [weak self] in
            self?.close()
        }
        let hostingView = NSHostingView(rootView: rootView)
        hostingView.frame = NSRect(origin: .zero, size: contentSize)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        newPanel.contentView = hostingView

        panel = newPanel
    }

    private func position(_ panel: NSPanel) {
        let mouseLocation = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let visibleFrame = screen?.visibleFrame else {
            panel.center()
            return
        }
        let size = panel.frame.size
        let x = visibleFrame.midX - size.width / 2
        let y = visibleFrame.maxY - size.height - 140
        panel.setFrameOrigin(NSPoint(x: x, y: max(visibleFrame.minY, y)))
    }
}
