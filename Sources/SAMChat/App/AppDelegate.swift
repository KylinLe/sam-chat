import AppKit
import SAMChatCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var viewModel: ChatViewModel?
    private var panelController: ChatPanelController?

    func applicationDidFinishLaunching(_ notification: Notification) {
#if DEBUG
        DebugTrace.log("applicationDidFinishLaunching entered")
#endif
        MainMenu.install()

#if DEBUG
        let usesEphemeralStores = ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_EPHEMERAL"] == "1"
        let viewModel = usesEphemeralStores
            ? SnapshotRenderer.makeDebugViewModel()
            : ChatViewModel()
#else
        let viewModel = ChatViewModel()
#endif
#if DEBUG
        DebugTrace.log("viewModel created")
#endif
        let panelController = ChatPanelController(viewModel: viewModel)
#if DEBUG
        DebugTrace.log("panel controller created")
#endif
        self.viewModel = viewModel
        self.panelController = panelController
        panelController.start()

#if DEBUG
        DebugSmokeTest.runIfRequested(viewModel: viewModel, controller: panelController)
        if ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_SHOW_PANEL"] == "1" {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 800_000_000)
                panelController.showPanel()
                DebugTrace.log("debug panel shown")
                try? await Task.sleep(nanoseconds: 400_000_000)
                DebugTrace.log(panelController.debugStatus())
            }
        }
#endif
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        panelController?.showPanel()
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
        true
    }
}
