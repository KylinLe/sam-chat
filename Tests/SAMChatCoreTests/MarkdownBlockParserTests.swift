import Testing

@testable import SAMChatCore

@Suite("Markdown block parser")
struct MarkdownBlockParserTests {
    @Test func parsesPipeTableWithAlignment() {
        let markdown = """
        对比一下：

        | 方案 | 优点 | 适用 |
        | :--- | :---: | ---: |
        | Glass | 通透 | 浮层 |
        | Solid | 清晰 | 正文 |
        """

        let blocks = MarkdownBlockParser.parse(markdown)
        #expect(
            blocks == [
                .prose("对比一下："),
                .table(
                    headers: ["方案", "优点", "适用"],
                    rows: [["Glass", "通透", "浮层"], ["Solid", "清晰", "正文"]],
                    alignments: [.leading, .center, .trailing]
                )
            ]
        )
    }

    @Test func splitHandlesEscapedAndInlineCodePipes() {
        let markdown = """
        | 列 A | 列 B |
        | --- | --- |
        | `a|b` | x\\|y |
        """

        let blocks = MarkdownBlockParser.parse(markdown)
        #expect(
            blocks == [
                .table(
                    headers: ["列 A", "列 B"],
                    rows: [["`a|b`", "x|y"]],
                    alignments: [.leading, .leading]
                )
            ]
        )
    }

    @Test func tableEndsBeforeAFollowingParagraph() {
        let markdown = """
        | 名称 | 状态 |
        | --- | --- |
        | A | 完成 |
        这是表后面的正文。
        """

        let blocks = MarkdownBlockParser.parse(markdown)
        #expect(blocks.count == 2)
        #expect(blocks.last == .prose("这是表后面的正文。"))
    }

    @Test func codeFenceWithTableSyntaxStaysCode() {
        let markdown = """
        ```markdown
        | a | b |
        | --- | --- |
        | 1 | 2 |
        ```
        """
        #expect(
            MarkdownBlockParser.parse(markdown) == [
                .code(
                    language: "markdown",
                    code: "| a | b |\n| --- | --- |\n| 1 | 2 |"
                )
            ]
        )
    }

    @Test func requiresMatchingDelimiterColumnCount() {
        let markdown = """
        | a | b |
        | --- |
        """
        #expect(MarkdownBlockParser.parse(markdown) == [.prose(markdown)])
    }
}
