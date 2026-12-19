import Foundation

public enum MarkdownTableAlignment: Equatable, Sendable {
    case leading
    case center
    case trailing
}

public enum MarkdownBlock: Equatable, Sendable {
    case prose(String)
    case code(language: String, code: String)
    case table(
        headers: [String],
        rows: [[String]],
        alignments: [MarkdownTableAlignment]
    )
}

public enum MarkdownBlockParser {
    public static func parse(_ text: String) -> [MarkdownBlock] {
        let lines = text.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var proseBuffer: [String] = []
        var codeBuffer: [String] = []
        var isInCodeBlock = false
        var codeLanguage = ""

        func flushProse() {
            let joined = proseBuffer
                .joined(separator: "\n")
                .trimmingCharacters(in: .newlines)
            if !joined.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                blocks.append(.prose(joined))
            }
            proseBuffer.removeAll()
        }

        var index = 0
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                if isInCodeBlock {
                    blocks.append(
                        .code(language: codeLanguage, code: codeBuffer.joined(separator: "\n"))
                    )
                    codeBuffer.removeAll()
                    isInCodeBlock = false
                    codeLanguage = ""
                } else {
                    flushProse()
                    isInCodeBlock = true
                    codeLanguage = String(trimmed.dropFirst(3))
                        .trimmingCharacters(in: .whitespaces)
                }
                index += 1
                continue
            }

            if isInCodeBlock {
                codeBuffer.append(line)
                index += 1
                continue
            }

            if let table = parseTable(in: lines, startingAt: index) {
                flushProse()
                blocks.append(table.block)
                index = table.nextIndex
                continue
            }

            proseBuffer.append(line)
            index += 1
        }

        if isInCodeBlock {
            blocks.append(
                .code(language: codeLanguage, code: codeBuffer.joined(separator: "\n"))
            )
        } else {
            flushProse()
        }
        return blocks
    }

    private struct ParsedTable {
        let block: MarkdownBlock
        let nextIndex: Int
    }

    private static func parseTable(in lines: [String], startingAt start: Int) -> ParsedTable? {
        guard start + 1 < lines.count else { return nil }
        let headerLine = lines[start]
        guard headerLine.contains("|") else { return nil }

        let headers = splitRow(headerLine)
        guard let alignments = parseDelimiterRow(lines[start + 1]),
              alignments.count == headers.count
        else {
            return nil
        }

        var rows: [[String]] = []
        var index = start + 2
        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("```") || !line.contains("|") {
                break
            }
            rows.append(splitRow(line))
            index += 1
        }

        let columnCount = max(headers.count, rows.map(\.count).max() ?? 0)
        let paddedHeaders = headers + Array(repeating: "", count: columnCount - headers.count)
        let paddedAlignments = alignments
            + Array(repeating: MarkdownTableAlignment.leading, count: columnCount - alignments.count)
        let paddedRows = rows.map { row in
            row + Array(repeating: "", count: columnCount - row.count)
        }

        return ParsedTable(
            block: .table(
                headers: paddedHeaders,
                rows: paddedRows,
                alignments: paddedAlignments
            ),
            nextIndex: index
        )
    }

    private static func parseDelimiterRow(_ line: String) -> [MarkdownTableAlignment]? {
        let cells = splitRow(line)
        guard !cells.isEmpty else { return nil }

        var alignments: [MarkdownTableAlignment] = []
        for cell in cells {
            var marker = cell.trimmingCharacters(in: .whitespaces)
            guard !marker.isEmpty else { return nil }

            let hasLeadingColon = marker.hasPrefix(":")
            if hasLeadingColon {
                marker.removeFirst()
            }
            let hasTrailingColon = marker.hasSuffix(":")
            if hasTrailingColon {
                marker.removeLast()
            }
            guard !marker.isEmpty, marker.allSatisfy({ $0 == "-" }) else {
                return nil
            }

            if hasLeadingColon && hasTrailingColon {
                alignments.append(.center)
            } else if hasTrailingColon {
                alignments.append(.trailing)
            } else {
                alignments.append(.leading)
            }
        }
        return alignments
    }

    private static func splitRow(_ line: String) -> [String] {
        var text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("|") {
            text.removeFirst()
        }
        if text.hasSuffix("|"), !isEscaped(text, at: text.index(before: text.endIndex)) {
            text.removeLast()
        }

        let characters = Array(text)
        var cells: [String] = []
        var current = ""
        var codeSpanLength = 0
        var index = 0

        while index < characters.count {
            let character = characters[index]

            if character == "\\", index + 1 < characters.count, characters[index + 1] == "|" {
                current.append("|")
                index += 2
                continue
            }

            if character == "`" {
                var end = index
                while end < characters.count, characters[end] == "`" {
                    end += 1
                }
                let runLength = end - index
                if codeSpanLength == 0 {
                    codeSpanLength = runLength
                } else if codeSpanLength == runLength {
                    codeSpanLength = 0
                }
                current.append(String(characters[index..<end]))
                index = end
                continue
            }

            if character == "|", codeSpanLength == 0 {
                cells.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            } else {
                current.append(character)
            }
            index += 1
        }

        cells.append(current.trimmingCharacters(in: .whitespaces))
        return cells
    }

    private static func isEscaped(_ text: String, at index: String.Index) -> Bool {
        var backslashCount = 0
        var cursor = index
        while cursor > text.startIndex {
            cursor = text.index(before: cursor)
            if text[cursor] == "\\" {
                backslashCount += 1
            } else {
                break
            }
        }
        return backslashCount % 2 == 1
    }
}
