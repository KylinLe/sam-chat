import AppKit

@main
enum SAMChatMain {
    @MainActor
    private static var appDelegate: AppDelegate?

    @MainActor
    static func main() {
#if DEBUG
        DebugTrace.log("main entered")
#endif
        let application = NSApplication.shared
#if DEBUG
        if SnapshotRenderer.renderIfRequested() {
            return
        }
#endif
        let delegate = AppDelegate()
        appDelegate = delegate
        application.delegate = delegate
        application.setActivationPolicy(.accessory)
#if DEBUG
        DebugTrace.log("calling application.run")
#endif
        application.run()
    }
}
