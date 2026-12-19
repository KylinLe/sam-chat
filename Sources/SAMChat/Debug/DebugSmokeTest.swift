#if DEBUG
import AppKit
import Carbon
import Foundation
import SAMChatCore

@MainActor
enum DebugSmokeTest {
    static func runIfRequested(viewModel: ChatViewModel, controller: ChatPanelController) {
        guard ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_SELF_TEST"] == "1" else {
            return
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 800_000_000)
            controller.showPanel()
            try? await Task.sleep(nanoseconds: 500_000_000)
            DebugTrace.log("smoke after show: \(controller.debugStatus())")

            if let finder = NSWorkspace.shared.runningApplications.first(where: {
                $0.bundleIdentifier == "com.apple.finder"
            }) {
                finder.activate(options: [])
                try? await Task.sleep(nanoseconds: 500_000_000)
                DebugTrace.log("smoke after switching app: \(controller.debugStatus())")
                controller.showPanel()
                try? await Task.sleep(nanoseconds: 400_000_000)
                DebugTrace.log("smoke after refocusing: \(controller.debugStatus())")
            }

            let responder = NSApp.keyWindow?.firstResponder
            if let textView = responder as? NSTextView {
                textView.setMarkedText(
                    "nihao",
                    selectedRange: NSRange(location: 5, length: 0),
                    replacementRange: NSRange(location: NSNotFound, length: 0)
                )
                DebugTrace.log(
                    "IME marked before return: hasMarked=\(textView.hasMarkedText()) draft=\(viewModel.draft.debugDescription)"
                )
                controller.debugPostKey(keyCode: 36, characters: "\r", modifiers: [])
                try? await Task.sleep(nanoseconds: 400_000_000)
                DebugTrace.log(
                    "IME marked after return: hasMarked=\(textView.hasMarkedText()) draft=\(viewModel.draft.debugDescription) messages=\(viewModel.messages.count)"
                )
                if textView.hasMarkedText() {
                    textView.unmarkText()
                }
                viewModel.draft = ""
            } else {
                DebugTrace.log(
                    "IME test skipped; first responder is \(responder.map { String(describing: type(of: $0)) } ?? "nil")"
                )
            }

            viewModel.draft = "你好"
            controller.debugPostKey(keyCode: 36, characters: "\r", modifiers: [])
            try? await Task.sleep(nanoseconds: 600_000_000)
            DebugTrace.log(
                "smoke after return: draft=\(viewModel.draft.debugDescription) messages=\(viewModel.messages.count) streaming=\(viewModel.isStreaming) screen=\(viewModel.screen)"
            )

            controller.debugPostKey(keyCode: 16, characters: "y", modifiers: [.command])
            try? await Task.sleep(nanoseconds: 400_000_000)
            DebugTrace.log(
                "smoke after cmd-y: screen=\(viewModel.screen) conversations=\(viewModel.conversations.count)"
            )

            controller.debugPostKey(keyCode: 45, characters: "n", modifiers: [.command])
            try? await Task.sleep(nanoseconds: 400_000_000)
            DebugTrace.log("smoke after cmd-n: messages=\(viewModel.messages.count)")

            controller.debugPostKey(keyCode: 43, characters: ",", modifiers: [.command])
            try? await Task.sleep(nanoseconds: 400_000_000)
            DebugTrace.log("smoke after cmd-comma: screen=\(viewModel.screen)")

            controller.debugSendHotKeyEvent()
            try? await Task.sleep(nanoseconds: 400_000_000)
            DebugTrace.log("smoke after simulated hot key: \(controller.debugStatus())")

            controller.showPanel()
            try? await Task.sleep(nanoseconds: 300_000_000)
            controller.debugPostKey(keyCode: 53, characters: "\u{1B}", modifiers: [])
            try? await Task.sleep(nanoseconds: 300_000_000)
            DebugTrace.log("smoke after escape: \(controller.debugStatus())")

            controller.showPanel()
            try? await Task.sleep(nanoseconds: 300_000_000)
            controller.debugPostKey(keyCode: 13, characters: "w", modifiers: [.command])
            try? await Task.sleep(nanoseconds: 300_000_000)
            DebugTrace.log("smoke after cmd-w: \(controller.debugStatus())")
            exit(0)
        }
    }
}
#endif
