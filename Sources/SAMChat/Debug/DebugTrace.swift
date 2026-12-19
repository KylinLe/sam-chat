#if DEBUG
import Foundation

enum DebugTrace {
    static func log(_ message: String) {
        guard let path = ProcessInfo.processInfo.environment["SAMCHAT_DEBUG_LOG"] else {
            return
        }
        let line = message + "\n"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(Data(line.utf8))
            handle.closeFile()
        } else {
            try? line.data(using: .utf8)?.write(to: URL(fileURLWithPath: path))
        }
    }
}
#endif
