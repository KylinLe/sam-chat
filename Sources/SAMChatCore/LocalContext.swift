import AppKit
import Darwin
import Foundation
import IOKit.ps

public protocol LocalContextProviding {
    func contextText() -> String?
}

/// Builds a small, read-only snapshot of the Mac using public system APIs.
/// It deliberately does not read files, the clipboard, the screen, or any
/// other app's content.
public final class MacLocalContextProvider: LocalContextProviding {
    public init() {}

    public func contextText() -> String? {
        let now = Date()
        let timeZone = TimeZone.current
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "zh_CN")
        timeFormatter.timeZone = timeZone
        timeFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss EEEE"
        let timeText = timeFormatter.string(from: now)

        let offset = timeZone.secondsFromGMT(for: now)
        let offsetSign = offset >= 0 ? "+" : "-"
        let absoluteOffset = abs(offset)
        let offsetText = String(
            format: "UTC%@%02d:%02d",
            offsetSign,
            absoluteOffset / 3600,
            (absoluteOffset % 3600) / 60
        )

        let version = ProcessInfo.processInfo.operatingSystemVersion
        var operatingSystem = "macOS \(version.majorVersion).\(version.minorVersion)"
        if version.patchVersion > 0 {
            operatingSystem += ".\(version.patchVersion)"
        }

        var lines: [String] = [
            "[本机只读上下文] 以下是发送这条消息时的本机快照，可用于回答时间、系统或电脑状态相关的问题。",
            "- 当前时间：\(timeText)（\(timeZone.identifier)，\(offsetText)）",
            "- 操作系统：\(operatingSystem)"
        ]

        if let model = sysctlString("hw.model") {
            var device = model
            if let chip = sysctlString("machdep.cpu.brand_string"), !chip.isEmpty {
                device += "（\(chip)）"
            }
            lines.append("- 设备型号：\(device)")
        }

        let memory = ByteCountFormatter.string(
            fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory),
            countStyle: .memory
        )
        lines.append("- 内存：\(memory)")

        if let disk = diskSummary() {
            lines.append("- 磁盘：\(disk)")
        }

        if let battery = batterySummary() {
            lines.append("- 电源：\(battery)")
        }

        if Thread.isMainThread,
           let application = NSWorkspace.shared.frontmostApplication,
           application.processIdentifier != ProcessInfo.processInfo.processIdentifier,
           let name = application.localizedName,
           !name.isEmpty {
            let bundleSuffix = application.bundleIdentifier.map { "（\($0)）" } ?? ""
            lines.append("- 当前前台应用：\(name)\(bundleSuffix)")
        }

        lines.append("- 这是只读快照；未读取文件、屏幕、剪贴板或其他应用的内容。")
        return lines.joined(separator: "\n")
    }

    private func sysctlString(_ name: String) -> String? {
        var size = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else {
            return nil
        }
        return String(cString: buffer)
    }

    private func diskSummary() -> String? {
        let url = URL(fileURLWithPath: NSHomeDirectory())
        guard let values = try? url.resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeTotalCapacityKey
        ]),
            let available = values.volumeAvailableCapacityForImportantUsage,
            let total = values.volumeTotalCapacity
        else {
            return nil
        }
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        let availableText = formatter.string(fromByteCount: available)
        let totalText = formatter.string(fromByteCount: Int64(total))
        return "可用 \(availableText) / 总计 \(totalText)"
    }

    private func batterySummary() -> String? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef]
        else {
            return nil
        }

        for source in sources {
            guard let rawDescription = IOPSGetPowerSourceDescription(blob, source)?
                    .takeUnretainedValue(),
                  let description = rawDescription as? [String: Any],
                  (description[kIOPSTypeKey as String] as? String)
                    == (kIOPSInternalBatteryType as String)
            else {
                continue
            }

            let current = (description[kIOPSCurrentCapacityKey as String] as? NSNumber)?.intValue
            let maximum = (description[kIOPSMaxCapacityKey as String] as? NSNumber)?.intValue
            let isCharging = (description[kIOPSIsChargingKey as String] as? NSNumber)?.boolValue ?? false
            let powerState = description[kIOPSPowerSourceStateKey as String] as? String
            let onACPower = powerState == (kIOPSACPowerValue as String)

            var parts: [String] = []
            if let current, let maximum, maximum > 0 {
                let percent = Int((Double(current) / Double(maximum) * 100).rounded())
                parts.append("电池 \(percent)%")
            }
            if isCharging {
                parts.append("正在充电")
            } else if onACPower {
                parts.append("已接通电源")
            } else {
                parts.append("使用电池")
            }
            return parts.joined(separator: "，")
        }
        return nil
    }
}
