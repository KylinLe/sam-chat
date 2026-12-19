import AppKit
import Carbon
import SAMChatCore
import SwiftUI

final class ChatPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class ChatPanelController: NSObject {
    private let viewModel: ChatViewModel
    private let statusItem: NSStatusItem
    private let panel: ChatPanel
    private let hostingView: NSHostingView<RootView>

    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var previousActiveApp: NSRunningApplication?
    private static let hotKeySignature: OSType = 0x53414D43

    init(viewModel: ChatViewModel) {
        self.viewModel = viewModel
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        let size = NSSize(
            width: SAMChatDefaults.panelWidth,
            height: SAMChatDefaults.panelHeight
        )
        self.panel = ChatPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.hostingView = NSHostingView(rootView: RootView(model: viewModel))
        super.init()

        configurePanel(size: size)
        configureStatusItem()
        installMonitors()
        installGlobalHotKey()
    }

    func start() {
        guard !viewModel.isConfigured else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.showPanel()
        }
    }

    private func configurePanel(size: NSSize) {
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovable = false
        panel.isMovableByWindowBackground = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = false
        panel.acceptsMouseMovedEvents = true
        panel.animationBehavior = .utilityWindow
        panel.isRestorable = false
        panel.title = "SAM Chat"
        panel.isExcludedFromWindowsMenu = true

        hostingView.frame = NSRect(origin: .zero, size: size)
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.layer?.isOpaque = false
        panel.contentView = hostingView
    }

    private func configureStatusItem() {
        guard let button = statusItem.button else { return }
        button.target = self
        button.action = #selector(togglePanel(_:))
        _ = button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        button.image = makeStatusImage()
        button.imagePosition = .imageOnly
        button.imageScaling = .scaleProportionallyDown
        button.toolTip = "SAM Chat · ⌥Space 呼出"
        button.setAccessibilityLabel("SAM Chat")
    }

    private func makeStatusImage() -> NSImage {
        if let url = Bundle.main.url(forResource: "MenuBarIcon", withExtension: "svg"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = true
            image.size = NSSize(width: 18, height: 18)
            return image
        }

        let fallback = NSImage(
            systemSymbolName: "sparkles",
            accessibilityDescription: "SAM Chat"
        ) ?? NSImage(size: NSSize(width: 18, height: 18))
        fallback.isTemplate = true
        fallback.size = NSSize(width: 16, height: 16)
        return fallback
    }

    private func installMonitors() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self,
                      self.panel.isVisible,
                      NSApp.modalWindow == nil,
                      self.panel.attachedSheet == nil
                else {
                    return
                }
                self.hidePanel(restoreFocus: false)
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            MainActor.assumeIsolated {
                guard let self, self.panel.isKeyWindow else {
                    return event
                }

#if DEBUG
                if ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_LOG"] != nil {
                    DebugTrace.log(
                        "keyDown code=\(event.keyCode) keyWindow=\(self.panel.isKeyWindow) screen=\(self.viewModel.screen)"
                    )
                }
#endif

                let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])
                if event.keyCode == 53, modifiers.isEmpty {
                    self.hidePanel()
                    return nil
                }

                if modifiers.contains(.command),
                   !modifiers.contains(.control),
                   !modifiers.contains(.option) {
                    switch event.charactersIgnoringModifiers?.lowercased() {
                    case "n":
                        if self.viewModel.screen == .chat || self.viewModel.screen == .history {
                            self.viewModel.newConversation()
                            return nil
                        }
                    case "y":
                        if self.viewModel.screen == .chat {
                            self.viewModel.openHistory()
                            return nil
                        }
                    case ",":
                        self.viewModel.openSettings()
                        return nil
                    case "w":
                        self.hidePanel()
                        return nil
                    default:
                        break
                    }
                }
                return event
            }
        }
    }

    private func installGlobalHotKey() {
#if DEBUG
        debugLog("installing global hot key")
#endif
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let handler: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else {
                return OSStatus(eventNotHandledErr)
            }
            var identifier = EventHotKeyID()
            let parameterStatus = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &identifier
            )
            guard parameterStatus == noErr,
                  identifier.signature == ChatPanelController.hotKeySignature
            else {
                return OSStatus(eventNotHandledErr)
            }

            let controller = Unmanaged<ChatPanelController>
                .fromOpaque(userData)
                .takeUnretainedValue()
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    controller.toggleFromHotKey()
                }
            }
            return noErr
        }

        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            userData,
            &hotKeyHandler
        )
        guard status == noErr else {
            NSLog("SAM Chat: unable to install global hot key handler (%d)", status)
#if DEBUG
            print("SAM Chat: unable to install global hot key handler (\(status))")
            fflush(stdout)
#endif
            return
        }

        let hotKeyID = EventHotKeyID(signature: Self.hotKeySignature, id: 1)
        let registerStatus = RegisterEventHotKey(
            UInt32(kVK_Space),
            UInt32(optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if registerStatus != noErr {
            NSLog("SAM Chat: unable to register Option-Space (%d)", registerStatus)
        } else {
#if DEBUG
            NSLog("SAM Chat: registered the Option-Space global hot key")
#endif
        }
#if DEBUG
        print(
            registerStatus == noErr
                ? "SAM Chat: Option-Space global hot key registered"
                : "SAM Chat: Option-Space registration failed (\(registerStatus))"
        )
        fflush(stdout)
        debugLog(
            registerStatus == noErr
                ? "Option-Space registered"
                : "Option-Space registration failed: \(registerStatus)"
        )
#endif
    }

    private func toggleFromHotKey() {
#if DEBUG
        if ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_LOG"] != nil {
            DebugTrace.log("hot key handler fired; visible=\(panel.isVisible) key=\(panel.isKeyWindow)")
        }
#endif
        guard NSApp.modalWindow == nil, panel.attachedSheet == nil else { return }
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

#if DEBUG
    private func debugLog(_ message: String) {
        guard let path = ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_LOG"],
              let data = (message + "\n").data(using: .utf8)
        else {
            return
        }
        if FileManager.default.fileExists(atPath: path) {
            if let handle = FileHandle(forWritingAtPath: path) {
                handle.seekToEndOfFile()
                handle.write(data)
                handle.closeFile()
            }
        } else {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
#endif

    @objc private func togglePanel(_ sender: Any?) {
        if NSApp.currentEvent?.type == .rightMouseUp {
            showStatusMenu()
            return
        }

        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func showStatusMenu() {
        let menu = NSMenu(title: "SAM Chat")

        let openItem = NSMenuItem(
            title: "打开 SAM Chat",
            action: #selector(openPanelFromMenu(_:)),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        let settingsItem = NSMenuItem(
            title: "设置…",
            action: #selector(openSettingsFromMenu(_:)),
            keyEquivalent: ""
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let hideItem = NSMenuItem(
            title: "隐藏面板",
            action: #selector(hidePanelFromMenu(_:)),
            keyEquivalent: ""
        )
        hideItem.target = self
        hideItem.isEnabled = panel.isVisible
        menu.addItem(hideItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "退出 SAM Chat",
            action: #selector(quitFromMenu(_:)),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        guard let button = statusItem.button else { return }
        menu.popUp(
            positioning: nil,
            at: NSPoint(x: 4, y: button.bounds.height + 4),
            in: button
        )
    }

    @objc private func openPanelFromMenu(_ sender: Any?) {
        showPanel()
    }

    @objc private func openSettingsFromMenu(_ sender: Any?) {
        showPanel()
        viewModel.openSettings()
    }

    @objc private func hidePanelFromMenu(_ sender: Any?) {
        hidePanel()
    }

    @objc private func quitFromMenu(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    func showPanel() {
        _ = viewModel.pruneExpiredConversations(now: Date())
        if panel.isVisible, panel.isKeyWindow {
            panel.makeKey()
            viewModel.requestComposerFocus()
            return
        }

        if !panel.isVisible,
           let frontmost = NSWorkspace.shared.frontmostApplication,
           frontmost.processIdentifier != ProcessInfo.processInfo.processIdentifier {
            previousActiveApp = frontmost
        }

        // A non-activating panel can normally become key without activating
        // the app, but macOS does not do this reliably when another app was
        // active. Activate explicitly so typing and keyboard shortcuts always
        // land in the panel.
        NSApp.activate(ignoringOtherApps: true)
        positionPanel()
        panel.makeKeyAndOrderFront(nil)
        panel.makeKey()
        viewModel.requestComposerFocus()
    }

    func hidePanel(restoreFocus: Bool = true) {
        panel.orderOut(nil)
        guard NSApp.isActive else { return }
        if restoreFocus,
           let previousActiveApp,
           !previousActiveApp.isTerminated,
           previousActiveApp.activate(options: []) {
            self.previousActiveApp = nil
        } else {
            NSApp.deactivate()
        }
    }

#if DEBUG
    func debugStatus() -> String {
        "visible=\(panel.isVisible) key=\(panel.isKeyWindow) appActive=\(NSApp.isActive) frame=\(panel.frame) hotKeyRegistered=\(hotKeyRef != nil)"
    }

    func debugPostKey(
        keyCode: UInt16,
        characters: String,
        modifiers: NSEvent.ModifierFlags
    ) {
        guard let event = NSEvent.keyEvent(
            with: .keyDown,
            location: .zero,
            modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: panel.windowNumber,
            context: nil,
            characters: characters,
            charactersIgnoringModifiers: characters,
            isARepeat: false,
            keyCode: keyCode
        ) else {
            return
        }
        NSApp.postEvent(event, atStart: false)
    }

    func debugSendHotKeyEvent() {
        var event: EventRef?
        guard CreateEvent(
            nil,
            UInt32(kEventClassKeyboard),
            UInt32(kEventHotKeyPressed),
            0,
            0,
            &event
        ) == noErr, let event else {
            return
        }
        var identifier = EventHotKeyID(signature: Self.hotKeySignature, id: 1)
        SetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            MemoryLayout<EventHotKeyID>.size,
            &identifier
        )
        SendEventToEventTarget(event, GetApplicationEventTarget())
    }
#endif

    private func positionPanel() {
        let size = panel.frame.size

        guard let button = statusItem.button,
              let buttonWindow = button.window
        else {
            panel.center()
            return
        }

        let buttonRect = buttonWindow.convertToScreen(
            button.convert(button.bounds, to: nil)
        )
        guard let screen = buttonWindow.screen ?? NSScreen.main else {
            panel.center()
            return
        }
        let visible = screen.visibleFrame

        let minX = visible.minX + 8
        let maxX = max(minX, visible.maxX - size.width - 8)
        let x = min(max(buttonRect.midX - size.width / 2, minX), maxX)

        let minY = visible.minY + 8
        let y = max(buttonRect.minY - size.height - 8, minY)

        panel.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }
}
