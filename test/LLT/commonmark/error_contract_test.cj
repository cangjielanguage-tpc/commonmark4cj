// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// P2 断言强度审查：错误契约（异常类型 + 消息文案）与空输入边界。
// 异常消息与 commonmark-java 0.33.0 上游保持一致（SourceSpan / Delimiter / FencedCodeBlock /
// Parser.Builder / AlertsExtension / AutolinkExtension / DelimiterProcessor 冲突）。

import commonmark4cj.commonmark.*
import commonmark4cj.alerts.*
import commonmark4cj.autolink.*
import std.collection.*
import std.io.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ErrorContractTest {
    @TestCase
    public func sourceSpanRejectsNegativeValues(): Unit {
        expectIllegalArgument("lineIndex -1 must be >= 0", { =>
            SourceSpan.of(-1, 0, 0, 0)
        })
        expectIllegalArgument("columnIndex -1 must be >= 0", { =>
            SourceSpan.of(0, -1, 0, 0)
        })
        expectIllegalArgument("inputIndex -1 must be >= 0", { =>
            SourceSpan.of(0, 0, -1, 0)
        })
        expectIllegalArgument("length -1 must be >= 0", { =>
            SourceSpan.of(0, 0, 0, -1)
        })

        let span = SourceSpan.of(2, 3, 10, 4)
        @PowerAssert(span.getLineIndex() == 2)
        @PowerAssert(span.getColumnIndex() == 3)
        @PowerAssert(span.getInputIndex() == 10)
        @PowerAssert(span.getLength() == 4)
        @PowerAssert(span.subSpan(1, 3) == SourceSpan.of(2, 4, 11, 2))
    }

    @TestCase
    public func sourceSpanSubSpanRejectsOutOfRangeIndexes(): Unit {
        let span = SourceSpan.of(0, 0, 0, 4)
        expectIndexOutOfBounds("beginIndex -1 + must be >= 0", { =>
            span.subSpan(-1)
        })
        expectIndexOutOfBounds("beginIndex 5 must be <= length 4", { =>
            span.subSpan(5)
        })
        expectIndexOutOfBounds("endIndex -1 + must be >= 0", { =>
            span.subSpan(0, -1)
        })
        expectIndexOutOfBounds("endIndex 5 must be <= length 4", { =>
            span.subSpan(0, 5)
        })
        expectIndexOutOfBounds("beginIndex 3 must be <= endIndex 2", { =>
            span.subSpan(3, 2)
        })
    }

    @TestCase
    public func delimiterRunLengthValidation(): Unit {
        let characters = ArrayList<Text>([Text("*"), Text("*"), Text("*")])
        let delimiter = Delimiter(characters, r'*', true, true, None)
        @Expect(3, delimiter.getLength())
        @Expect(3, delimiter.getOriginalLength())
        @Expect(1, delimiter.getOpeners(1).size)
        @Expect(3, delimiter.getOpeners(3).size)
        @Expect(1, delimiter.getClosers(1).size)
        @Expect(3, delimiter.getClosers(3).size)
        @PowerAssert(refEq(delimiter.getOpeners(1)[0], characters[2]))
        @PowerAssert(refEq(delimiter.getClosers(1)[0], characters[0]))

        expectIllegalArgument("length must be between 1 and 3, was 0", { =>
            delimiter.getOpeners(0)
        })
        expectIllegalArgument("length must be between 1 and 3, was 4", { =>
            delimiter.getOpeners(4)
        })
        expectIllegalArgument("length must be between 1 and 3, was 0", { =>
            delimiter.getClosers(0)
        })
        expectIllegalArgument("length must be between 1 and 3, was 4", { =>
            delimiter.getClosers(4)
        })
    }

    @TestCase
    public func fencedCodeBlockFenceLengthMessages(): Unit {
        let block = FencedCodeBlock()
        expectIllegalArgument("openingFenceLength needs to be >= 3", { =>
            block.setOpeningFenceLength(2)
        })
        expectIllegalArgument("closingFenceLength needs to be >= 3", { =>
            block.setClosingFenceLength(2)
        })

        block.setOpeningFenceLength(5)
        expectIllegalArgument("fence lengths required to be: closingFenceLength >= openingFenceLength", { =>
            block.setClosingFenceLength(4)
        })

        let block2 = FencedCodeBlock()
        block2.setClosingFenceLength(4)
        expectIllegalArgument("fence lengths required to be: closingFenceLength >= openingFenceLength", { =>
            block2.setOpeningFenceLength(6)
        })

        // 边界：最小合法围栏长度 3，且 closing == opening 合法
        let block3 = FencedCodeBlock()
        block3.setOpeningFenceLength(3)
        block3.setClosingFenceLength(3)
        @PowerAssert(block3.getOpeningFenceLength() == Some(3))
        @PowerAssert(block3.getClosingFenceLength() == Some(3))
    }

    @TestCase
    public func parserBuilderLimitMessages(): Unit {
        expectIllegalArgument("maxOpenBlockParsers must be >= 0", { =>
            Parser.builder().maxOpenBlockParsers(-1)
        })
        expectIllegalArgument("maxInlineNesting must be >= 0", { =>
            Parser.builder().maxInlineNesting(-1)
        })
        // 边界：0 是合法下限
        let parser = Parser.builder().maxOpenBlockParsers(0).maxInlineNesting(0).build()
        @Expect("<p>plain</p>\n", HtmlRenderer.builder().build().render(parser.parse("plain")))
    }

    @TestCase
    public func alertsValidationMessages(): Unit {
        expectIllegalArgument("Type must not be empty", { =>
            AlertsExtension.builder().addCustomType("", "Title").build()
        })
        expectIllegalArgument("Type must be uppercase: info", { =>
            AlertsExtension.builder().addCustomType("info", "Information").build()
        })
        expectIllegalArgument("Default title must not be empty: INFO", { =>
            AlertsExtension.builder().addCustomType("INFO", "").build()
        })
        expectIllegalArgument("allowedTypes must not be empty", { =>
            AlertsExtension.builder().setAllowedTypes(HashMap<String, String>()).build()
        })
        expectIllegalArgument("Type must be uppercase: info", { =>
            AlertsExtension.builder().setAllowedTypes(stringMapOf([("info", "Info")])).build()
        })
        expectIllegalArgument("Type must not be empty", { =>
            AlertsExtension.builder().setAllowedTypes(stringMapOf([("", "Info")])).build()
        })
        expectIllegalArgument("Default title must not be empty: INFO", { =>
            AlertsExtension.builder().setAllowedTypes(stringMapOf([("INFO", "")])).build()
        })
    }

    @TestCase
    public func autolinkValidationMessages(): Unit {
        expectIllegalArgument("linkTypes must not be empty", { =>
            AutolinkExtension.builder().linkTypes(Array<AutolinkType>())
        })
        expectIllegalArgument("linkTypes must not be empty", { =>
            AutolinkExtension.builder().linkTypes(HashSet<AutolinkType>())
        })
    }

    @TestCase
    public func bitSetAsciiByteBoundary(): Unit {
        let bitSet = BitSet()
        bitSet.set(b'a')
        @PowerAssert(bitSet.get(b'a'))
        @PowerAssert(!bitSet.get(b'b'))
        // 边界：最高合法 ASCII 字节 127 可设置，128 抛出 "Not ASCII Byte"
        bitSet.set(UInt8(127))
        @PowerAssert(bitSet.get(UInt8(127)))
        @PowerAssert(!bitSet.get(UInt8(128)))
        expectIllegalArgument("Not ASCII Byte", { =>
            bitSet.set(UInt8(128))
        })
    }

    @TestCase
    public func scannerPositionValidationMessages(): Unit {
        let lines = ArrayList<SourceLine>()
        lines.add(SourceLine.of("abc", None))
        let scanner = Scanner.of(SourceLines.of(lines))
        expectIllegalArgument("Line index 5 out of range, number of lines: 1", { =>
            scanner.setPosition(SourcePosition(5, 0))
        })
        expectIllegalArgument("Line index -1 out of range, number of lines: 1", { =>
            scanner.setPosition(SourcePosition(-1, 0))
        })
        expectIllegalArgument("Index 9 out of range, line length: 3", { =>
            scanner.setPosition(SourcePosition(0, 9))
        })
        expectIllegalArgument("Index -1 out of range, line length: 3", { =>
            scanner.setPosition(SourcePosition(0, -1))
        })
        // 边界：行尾位置 index == line length 合法
        scanner.setPosition(SourcePosition(0, 3))
        @Expect(3, scanner.position().index)
    }

    @TestCase
    public func delimiterProcessorConflictMessages(): Unit {
        // 同字符同最小长度的两个对称处理器：StaggeredDelimiterProcessor 冲突
        expectIllegalArgument("Cannot add two delimiter processors for char '+' and minimum length 1", { =>
            Parser.builder()
                .customDelimiterProcessor(SimpleDelimiterProcessor(r'+', r'+', 1))
                .customDelimiterProcessor(SimpleDelimiterProcessor(r'+', r'+', 1))
                .build()
        })
        // 不同处理器共用同一 opening 字符：addDelimiterProcessorForChar 冲突
        expectIllegalArgument("Delimiter processor conflict with delimiter char ':'", { =>
            Parser.builder()
                .customDelimiterProcessor(SimpleDelimiterProcessor(r':', r';', 1))
                .customDelimiterProcessor(SimpleDelimiterProcessor(r':', r'>', 1))
                .build()
        })
    }

    @TestCase
    public func emptyAndWhitespaceOnlyInputs(): Unit {
        let parser = Parser.builder().build()
        let htmlRenderer = HtmlRenderer.builder().build()
        let textRenderer = TextContentRenderer.builder().build()
        let markdownRenderer = MarkdownRenderer.builder().build()

        let empty = parser.parse("")
        @PowerAssert(empty.getFirstChild().isNone())
        @PowerAssert(empty.getLastChild().isNone())
        @Expect("", htmlRenderer.render(empty))
        @Expect("", textRenderer.render(empty))
        // 上游 MarkdownRenderer.visit(Document) 总是补一个换行：空文档渲染为 "\n"
        @Expect("\n", markdownRenderer.render(empty))

        @Expect("", htmlRenderer.render(parser.parse("   \n\t\n")))
        @Expect("", htmlRenderer.render(parser.parse("\n\n")))
        @Expect("", htmlRenderer.render(parser.parse("\r\n")))

        let emptyBuffer = ByteBuffer()
        @Expect("", htmlRenderer.render(parser.parseReader(emptyBuffer)))

        let whitespaceBuffer = ByteBuffer()
        whitespaceBuffer.write("   \n\t\n".toArray())
        whitespaceBuffer.seek(SeekPosition.Begin(0))
        @Expect("", htmlRenderer.render(parser.parseReader(whitespaceBuffer)))
    }
}

class SimpleDelimiterProcessor <: DelimiterProcessor {
    private let opening: Rune
    private let closing: Rune
    private let minLen: Int64

    init(opening: Rune, closing: Rune, minLen: Int64) {
        this.opening = opening
        this.closing = closing
        this.minLen = minLen
    }

    public override func getOpeningCharacter(): Rune {
        return opening
    }

    public override func getClosingCharacter(): Rune {
        return closing
    }

    public override func getMinLength(): Int64 {
        return minLen
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        return 0
    }
}

func stringMapOf(entries: Array<(String, String)>): HashMap<String, String> {
    let map = HashMap<String, String>()
    for ((key, value) in entries) {
        map.add(key, value)
    }
    return map
}

func expectIllegalArgument(expectedMessage: String, action: () -> Unit): Unit {
    var caught = false
    try {
        action()
    } catch (e: IllegalArgumentException) {
        caught = true
        @PowerAssert(e.toString().contains(expectedMessage))
    }
    @PowerAssert(caught)
}

func expectIndexOutOfBounds(expectedMessage: String, action: () -> Unit): Unit {
    var caught = false
    try {
        action()
    } catch (e: IndexOutOfBoundsException) {
        caught = true
        @PowerAssert(e.toString().contains(expectedMessage))
    }
    @PowerAssert(caught)
}
