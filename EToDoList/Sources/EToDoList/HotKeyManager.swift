import Foundation
import Carbon.HIToolbox

enum QuickAddShortcut: String, CaseIterable, Identifiable {
    case optionCommandN
    case controlOptionN
    case optionCommandSpace
    case controlOptionSpace

    static let defaultsKey = "quickAddShortcut"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .optionCommandN:
            return "⌥⌘N"
        case .controlOptionN:
            return "⌃⌥N"
        case .optionCommandSpace:
            return "⌥⌘Space"
        case .controlOptionSpace:
            return "⌃⌥Space"
        }
    }

    var keyCode: UInt32 {
        switch self {
        case .optionCommandN, .controlOptionN:
            return UInt32(kVK_ANSI_N)
        case .optionCommandSpace, .controlOptionSpace:
            return UInt32(kVK_Space)
        }
    }

    var modifiers: UInt32 {
        switch self {
        case .optionCommandN, .optionCommandSpace:
            return UInt32(cmdKey | optionKey)
        case .controlOptionN, .controlOptionSpace:
            return UInt32(controlKey | optionKey)
        }
    }

    static var current: QuickAddShortcut {
        if let raw = UserDefaults.standard.string(forKey: defaultsKey),
           let shortcut = QuickAddShortcut(rawValue: raw) {
            return shortcut
        }
        return .optionCommandN
    }
}

/// 基于 Carbon RegisterEventHotKey 的全局快捷键，不需要辅助功能权限，也不依赖第三方库。
@MainActor
final class HotKeyManager {
    var onPressed: (() -> Void)?

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var handlerInstalled = false
    private let hotKeyIdentifier: UInt32 = 1
    private let signature: OSType = 0x45544C53 // 'ETLS'

    init() {
        installHandler()
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    @discardableResult
    func apply(_ shortcut: QuickAddShortcut) -> Bool {
        unregister()
        guard handlerInstalled else {
            return false
        }

        var reference: EventHotKeyRef?
        let identifier = EventHotKeyID(signature: signature, id: hotKeyIdentifier)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            identifier,
            GetApplicationEventTarget(),
            0,
            &reference
        )
        guard status == noErr, let reference else {
            return false
        }
        hotKeyRef = reference
        return true
    }

    var isRegistered: Bool {
        hotKeyRef != nil
    }

    private func unregister() {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
            self.hotKeyRef = nil
        }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else {
                return OSStatus(eventNotHandledErr)
            }
            var identifier = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &identifier
            )
            guard status == noErr else {
                return OSStatus(eventNotHandledErr)
            }
            let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                manager.handleHotKey(identifier: identifier)
            }
            return noErr
        }
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
        handlerInstalled = (status == noErr)
    }

    private func handleHotKey(identifier: EventHotKeyID) {
        guard identifier.signature == signature, identifier.id == hotKeyIdentifier else {
            return
        }
        onPressed?()
    }
}
