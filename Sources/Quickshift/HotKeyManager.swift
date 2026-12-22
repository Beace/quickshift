import Carbon
import Foundation
import os

final class HotKeyManager {
    private static let logger = Logger(subsystem: "com.local.quickshift", category: "hotkey")
    private static let signature: OSType = 0x5153_4846 // "QSHF"
    private static let hotKeyID: UInt32 = 1

    private var eventHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: () -> Void

    fileprivate static weak var activeInstance: HotKeyManager?

    init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
    }

    @discardableResult
    func registerCommandSpace() -> Bool {
        unregister()
        Self.activeInstance = self

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            hotKeyEventHandler,
            1,
            &eventType,
            nil,
            &eventHandlerRef
        )
        guard installStatus == noErr else {
            Self.logger.error("Failed to install Carbon event handler: \(installStatus)")
            return false
        }

        let id = EventHotKeyID(signature: Self.signature, id: Self.hotKeyID)
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(cmdKey),
            id,
            GetApplicationEventTarget(),
            0,
            &eventHotKeyRef
        )
        guard registerStatus == noErr else {
            Self.logger.error("Failed to register Cmd+Space hotkey: \(registerStatus)")
            unregister()
            return false
        }

        Self.logger.notice("Registered global Cmd+Space hotkey")
        return true
    }

    func unregister() {
        if let eventHotKeyRef {
            UnregisterEventHotKey(eventHotKeyRef)
            self.eventHotKeyRef = nil
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
        if Self.activeInstance === self {
            Self.activeInstance = nil
        }
    }

    fileprivate func handlePressed() {
        onTrigger()
    }
}

nonisolated private func hotKeyEventHandler(
    _: EventHandlerCallRef?,
    event: EventRef?,
    _: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard status == noErr else { return status }

    if hotKeyID.signature == 0x5153_4846 && hotKeyID.id == 1 {
        Task { @MainActor in
            HotKeyManager.activeInstance?.handlePressed()
        }
        return noErr
    }
    return OSStatus(eventNotHandledErr)
}
