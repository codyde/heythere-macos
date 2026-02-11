import AppKit
import SwiftUI

final class QuickChatPanelController: NSObject {
    let panel: NSPanel
    private let quickChatVM = QuickChatViewModel()
    private var notificationObserver: Any?
    private var isVisible = false

    private let panelWidth: CGFloat = 480
    private let panelHeight: CGFloat = 520

    override init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 520),
            styleMask: [.nonactivatingPanel, .titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        super.init()

        configurePanel()
        setupContent()
        setupNotifications()
    }

    private func configurePanel() {
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.animationBehavior = .utilityWindow
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false

        // Start offscreen above the notch
        positionPanel(offscreen: true)
    }

    private func setupContent() {
        let hostingView = NSHostingView(
            rootView: QuickChatView(viewModel: quickChatVM, onDismiss: { [weak self] in
                self?.dismiss()
            })
            .preferredColorScheme(.dark)
        )
        hostingView.frame = panel.contentView?.bounds ?? .zero
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView = hostingView
    }

    private func setupNotifications() {
        notificationObserver = NotificationCenter.default.addObserver(
            forName: .toggleQuickChat,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.toggle()
        }
    }

    // MARK: - Positioning

    private func positionPanel(offscreen: Bool) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        // Center horizontally on screen
        let x = screenFrame.midX - panelWidth / 2

        if offscreen {
            // Position above screen (hidden above menu bar/notch)
            let y = screenFrame.maxY + 20
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            // Position just below the menu bar area
            let menuBarBottom = visibleFrame.maxY
            let y = menuBarBottom - panelHeight
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    // MARK: - Toggle / Show / Dismiss

    func toggle() {
        if isVisible {
            dismiss()
        } else {
            show()
        }
    }

    func show() {
        guard !isVisible else { return }
        isVisible = true

        // Reset the view model for a fresh chat
        quickChatVM.reset()

        // Start offscreen
        positionPanel(offscreen: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        // Animate down from notch
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
            positionPanelAnimated(offscreen: false)
        }) {
            self.panel.makeKey()
        }
    }

    func dismiss() {
        guard isVisible else { return }
        isVisible = false

        // Animate back up to notch
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.25
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
            positionPanelAnimated(offscreen: true)
        }) {
            self.panel.orderOut(nil)
        }
    }

    private func positionPanelAnimated(offscreen: Bool) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.frame
        let visibleFrame = screen.visibleFrame

        let x = screenFrame.midX - panelWidth / 2

        if offscreen {
            let y = screenFrame.maxY + 20
            panel.animator().setFrameOrigin(NSPoint(x: x, y: y))
        } else {
            let menuBarBottom = visibleFrame.maxY
            let y = menuBarBottom - panelHeight
            panel.animator().setFrameOrigin(NSPoint(x: x, y: y))
        }
    }

    deinit {
        if let observer = notificationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
