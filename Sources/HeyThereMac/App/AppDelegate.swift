import AppKit
import Carbon.HIToolbox
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var quickChatPanelController: QuickChatPanelController?
    private var hotKeyRef: EventHotKeyRef?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenuBarIcon()
        registerGlobalHotkey()
        quickChatPanelController = QuickChatPanelController()
    }

    // MARK: - Menu Bar Icon

    private func setupMenuBarIcon() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem?.button {
            button.image = NSImage(
                systemSymbolName: "bubble.left.and.text.bubble.right.fill",
                accessibilityDescription: "HeyThere Quick Chat"
            )
            button.image?.size = NSSize(width: 18, height: 18)
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        menu.addItem(
            NSMenuItem(
                title: "Quick Chat",
                action: #selector(toggleQuickChat),
                keyEquivalent: ""
            ))
        menu.items.last?.keyEquivalentModifierMask = [.control]
        menu.items.last?.keyEquivalent = " "
        menu.items.last?.target = self

        menu.addItem(NSMenuItem.separator())

        menu.addItem(
            NSMenuItem(
                title: "Show Main Window",
                action: #selector(showMainWindow),
                keyEquivalent: "1"
            ))
        menu.items.last?.keyEquivalentModifierMask = [.command]
        menu.items.last?.target = self

        menu.addItem(NSMenuItem.separator())

        menu.addItem(
            NSMenuItem(
                title: "Quit HeyThere",
                action: #selector(NSApplication.terminate(_:)),
                keyEquivalent: "q"
            ))

        statusItem?.menu = menu
    }

    // MARK: - Global Hotkey (Ctrl+Space)

    private func registerGlobalHotkey() {
        let hotKeyID = EventHotKeyID(
            signature: OSType(0x4854_5143),  // "HTQC" - HeyThere Quick Chat
            id: 1
        )

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let handler: EventHandlerUPP = { _, event, _ -> OSStatus in
            guard let event = event else { return OSStatus(eventNotHandledErr) }

            var hotKeyID = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )

            if hotKeyID.id == 1 {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .toggleQuickChat, object: nil)
                }
            }

            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            nil,
            nil
        )

        RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(controlKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }

    // MARK: - Actions

    @objc private func toggleQuickChat() {
        quickChatPanelController?.toggle()
    }

    @objc private func showMainWindow() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        if let window = NSApplication.shared.windows.first(where: {
            $0 != quickChatPanelController?.panel
        }) {
            window.makeKeyAndOrderFront(nil)
        }
    }

    deinit {
        if let hotKeyRef = hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }
}

// MARK: - Notification

extension Notification.Name {
    static let toggleQuickChat = Notification.Name("toggleQuickChat")
}
