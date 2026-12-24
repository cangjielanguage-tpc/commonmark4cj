// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 针对性能优化快速路径的专项回归用例：覆盖 ParserState.getNextLine、自定义块解析器
// addSourceSpan、Unicode 字母行预筛、自定义 EmphasisDelimiterProcessor、
// Scanner 非 ASCII matchMultiple / find(END)、LRD 空行状态、快速 HTML 渲染器与慢路径一致性。

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*

@Test
public class OptimizationParityTest {
    @TestCase
    public func nextLineMatchesBaselineInStringParsing(): Unit {
        let lf = NextLineRecorder()
        let lfParser = Parser.builder().customBlockParserFactory(RecordNextLineFactory(lf)).build()
        lfParser.parse("1 a\nb\nc\n")
        @Expect(1, lf.values.size)
        @Expect("b", lf.values[0])

        let crlf = NextLineRecorder()
        let crlfParser = Parser.builder().customBlockParserFactory(RecordNextLineFactory(crlf)).build()
        crlfParser.parse("1 a\r\nb\r\nc\r\n")
        @Expect(1, crlf.values.size)
        @Expect("b", crlf.values[0])

        // 下一行位于输入末尾且无换行时，基线 getNextLine 返回空串
        let tail = NextLineRecorder()
        let tailParser = Parser.builder().customBlockParserFactory(RecordNextLineFactory(tail)).build()
        tailParser.parse("1 a\nb")
        @Expect(1, tail.values.size)
        @Expect("", tail.values[0])
    }

    @TestCase
    public func customBlockParserAddSourceSpanIsStillCalled(): Unit {
        let custom = SpanCountingBlockParser()
        let parser = Parser.builder()
            .customBlockParserFactory(StartOnBangFactory(custom))
            .includeSourceSpans(IncludeSourceSpans.BLOCKS)
            .build()
        parser.parse("! x\n")
        @Expect(1, custom.spanCount)
    }

    @TestCase
    public func unicodeLetterLineDoesNotStartCustomBlock(): Unit {
        let factory = CountingAnyLineFactory()
        let parser = Parser.builder().customBlockParserFactory(factory).build()
        let renderer = HtmlRenderer.builder().build()
        let html = renderer.render(parser.parse("中文"))
        @Expect(0, factory.calls)
        @Expect("<p>中文</p>\n", html)
    }

    @TestCase
    public func customEmphasisDelimiterProcessorUsesFastPath(): Unit {
        let processor = TildeEmphasisProcessor()
        let parser = Parser.builder().customDelimiterProcessor(processor).build()
        let renderer = HtmlRenderer.builder().build()
        @Expect("<p><em>a</em></p>\n", renderer.render(parser.parse("~a~")))
        @Expect("<p><strong>a</strong></p>\n", renderer.render(parser.parse("~~a~~")))
        @Expect("<p>~a</p>\n", renderer.render(parser.parse("~a")))
    }

    @TestCase
    public func scannerMatchMultipleNonAsciiByte(): Unit {
        let scanner = Scanner.of(SourceLines.of(SourceLine.of("éé", None)))
        @Expect(2, scanner.matchMultiple(UInt8(0xC3)))
        @Expect(4, scanner.position().index)
        @Expect(false, scanner.hasNext())

        let prefixed = Scanner.of(SourceLines.of(SourceLine.of("aééb", None)))
        @Expect(true, prefixed.next(b'a'))
        @Expect(2, prefixed.matchMultiple(UInt8(0xC3)))
        @Expect(b'b', prefixed.peek())
    }

    @TestCase
    public func scannerFindEndByteKeepsBaselineSemantics(): Unit {
        let scanner = Scanner.of(SourceLines.of(SourceLine.of("a\u{0}b", None)))
        @Expect(-1, scanner.find(Scanner.END))
        // 与基线一致：停在首个 NUL 处
        @Expect(1, scanner.position().index)
    }

    @TestCase
    public func linkReferenceDefinitionEmptyLineState(): Unit {
        let parser = LinkReferenceDefinitionParser()
        parser.parse(SourceLine.of("", None))
        @Expect(State.START_DEFINITION, parser.getState())
    }

    @TestCase
    public func fencedCodeBlockInfoWithLeadingSpace(): Unit {
        let block = FencedCodeBlock()
        block.setInfo(" cj")
        block.setLiteral("x")
        let fast = HtmlRenderer.builder().build()
        @Expect("<pre><code class=\"language-\">x</code></pre>\n", fast.render(block))
        let factory: AttributeProviderFactory = { _: AttributeProviderContext => NoopAttributeProvider() }
        let slow = HtmlRenderer.builder().attributeProviderFactory(factory).build()
        @Expect(slow.render(block), fast.render(block))

        let titled = FencedCodeBlock()
        titled.setInfo("cj extra")
        titled.setLiteral("x")
        @Expect("<pre><code class=\"language-cj\">x</code></pre>\n", fast.render(titled))
        @Expect(slow.render(titled), fast.render(titled))
    }

    @TestCase
    public func fastAndSlowHtmlRendererParity(): Unit {
        let composite = "# H & <x>\n\n" +
            "Para *em* **strong** `code & < >` [l](http://e.com/a b?x=1&y=2 \"t & q\") " +
            "[bad](javascript:alert(1)) ![alt *x*](i.png \"ti\")\n\n" +
            "> quote\n\n- a\n- b\n\n1. one\n2. two\n\n" +
            "```js\nlet s = \"<tag>\";\n```\n\n" +
            "<div>raw & html</div>\n\ninline <span x=\"1\">html</span>\n\n---\n"
        let single = "only *one* paragraph\n"
        let parser = Parser.builder().build()
        let configs: Array<(Bool, Bool, Bool, Bool)> = [
            (false, false, false, false),
            (true, false, false, false),
            (true, true, true, false),
            (true, true, true, true)
        ]
        for ((escapeHtml, sanitizeUrls, percentEncodeUrls, omitSingleParagraphP) in configs) {
            let md = if (omitSingleParagraphP) {
                single
            } else {
                composite
            }
            let doc = parser.parse(md)
            let fast = HtmlRenderer.builder()
                .escapeHtml(escapeHtml)
                .sanitizeUrls(sanitizeUrls)
                .percentEncodeUrls(percentEncodeUrls)
                .omitSingleParagraphP(omitSingleParagraphP)
                .build()
            let factory: AttributeProviderFactory = { _: AttributeProviderContext => NoopAttributeProvider() }
            let slow = HtmlRenderer.builder()
                .escapeHtml(escapeHtml)
                .sanitizeUrls(sanitizeUrls)
                .percentEncodeUrls(percentEncodeUrls)
                .omitSingleParagraphP(omitSingleParagraphP)
                .attributeProviderFactory(factory)
                .build()
            @Expect(slow.render(doc), fast.render(doc))
        }
    }
}

class NoopAttributeProvider <: AttributeProvider {
    public func setAttributes(_: Node, _: String, _: HashMap<String, String>): Unit {}
}

class NextLineRecorder {
    let values: ArrayList<String> = ArrayList<String>()
}

class RecordNextLineFactory <: AbstractBlockParserFactory {
    private let recorder: NextLineRecorder

    init(recorder: NextLineRecorder) {
        this.recorder = recorder
    }

    public override func tryStart(state: ParserState, _: MatchedBlockParser): ?BlockStart {
        recorder.values.add(state.getNextLine())
        return BlockStart.none()
    }
}

class SpanCountingBlockParser <: AbstractBlockParser {
    private let para: Paragraph = Paragraph()
    var spanCount: Int = 0

    public override func getBlock(): Block {
        return para
    }

    public override func tryContinue(_: ParserState): ?BlockContinue {
        return BlockContinue.none()
    }

    public override func addSourceSpan(sourceSpan: SourceSpan): Unit {
        spanCount++
        super.addSourceSpan(sourceSpan)
    }
}

class StartOnBangFactory <: AbstractBlockParserFactory {
    private let parser: SpanCountingBlockParser

    init(parser: SpanCountingBlockParser) {
        this.parser = parser
    }

    public override func tryStart(state: ParserState, _: MatchedBlockParser): ?BlockStart {
        if (state.getLine().getContent() == "! x") {
            return BlockStart.of(parser)
        }
        return BlockStart.none()
    }
}

class CountingAnyLineFactory <: AbstractBlockParserFactory {
    var calls: Int = 0
    private let parser: SpanCountingBlockParser = SpanCountingBlockParser()

    public override func tryStart(_: ParserState, _: MatchedBlockParser): ?BlockStart {
        calls++
        return BlockStart.of(parser)
    }
}

class TildeEmphasisProcessor <: EmphasisDelimiterProcessor {
    init() {
        super(r'~')
    }
}
