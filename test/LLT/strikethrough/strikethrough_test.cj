// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj -Woff unused --test
// EXEC: ./main

import commonmark4cj.strikethrough.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.regex.*
import std.collection.*
import std.core.*

@Test
public class StrikethroughTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([StrikethroughExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let HTML_RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()
    private static let CONTENT_RENDERER: TextContentRenderer  = TextContentRenderer.builder()
            .extensions(EXTENSIONS).build()

    @TestCase
    public func oneTildeIsEnough(): Unit {
        assertRendering("~foo~", "<p><del>foo</del></p>\n")
    }

    @TestCase
    public func twoTildesYay() {
        assertRendering("~~foo~~", "<p><del>foo</del></p>\n")
    }

    @TestCase
    public func fourTildesNope() {
        assertRendering("foo ~~~~", "<p>foo ~~~~</p>\n")
    }

    @TestCase
    public func unmatched() {
        assertRendering("~~foo", "<p>~~foo</p>\n")
        assertRendering("foo~~", "<p>foo~~</p>\n")
    }

    @TestCase
    public func threeInnerThree() {
        assertRendering("a ~~~foo~~~", "<p>a ~~~foo~~~</p>\n")
    }

    @TestCase
    public func twoInnerThree() {
        assertRendering("~~foo~~~", "<p>~~foo~~~</p>\n")
    }

    @TestCase
    public func tildesInside() {
        assertRendering("~~foo~bar~~", "<p><del>foo~bar</del></p>\n")
        assertRendering("~~foo~~bar~~", "<p><del>foo</del>bar~~</p>\n")
        assertRendering("~~foo~~~bar~~", "<p><del>foo~~~bar</del></p>\n")
        assertRendering("~~foo~~~~bar~~", "<p><del>foo~~~~bar</del></p>\n")
        assertRendering("~~foo~~~~~bar~~", "<p><del>foo~~~~~bar</del></p>\n")
        assertRendering("~~foo~~~~~~bar~~", "<p><del>foo~~~~~~bar</del></p>\n")
        assertRendering("~~foo~~~~~~~bar~~", "<p><del>foo~~~~~~~bar</del></p>\n")
    }

    @TestCase
    public func strikethroughWholeParagraphWithOtherDelimiters() {
        assertRendering("~~Paragraph with *emphasis* and __strong emphasis__~~",
                "<p><del>Paragraph with <em>emphasis</em> and <strong>strong emphasis</strong></del></p>\n")
    }

    @TestCase
    public func insideBlockQuote() {
        assertRendering("> strike ~~that~~",
                "<blockquote>\n<p>strike <del>that</del></p>\n</blockquote>\n")
    }

    @TestCase
    public func delimited() {
        let document: Node = PARSER.parse("~~foo~~")
        let strikethrough: Strikethrough = (document.getFirstChild()().getFirstChild()() as Strikethrough)()
        assertEquals("~~", strikethrough.getOpeningDelimiter())
        assertEquals("~~", strikethrough.getClosingDelimiter())
    }

    @TestCase
    public func textContentRenderer() {
        let document: Node = PARSER.parse("~~foo~~")
        assertEquals("/foo/", CONTENT_RENDERER.render(document))
    }

    @TestCase
    public func requireTwoTildesOption(): Unit {
        let parser = Parser.builder()
            .extensions([StrikethroughExtension.builder().requireTwoTildes(true).build()])
            .customDelimiterProcessor(SubscriptDelimiterProcessor())
            .build()
        let document = parser.parse("~foo~ ~~bar~~")
        @Expect("(sub)foo(/sub) /bar/", CONTENT_RENDERER.render(document))
    }

    @TestCase
    public func sourceSpans(): Unit {
        let parser = Parser.builder().extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES).build()
        let document = parser.parse("hey ~~there~~\n")
        let paragraph = (document.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        let strikethrough = paragraph.getLastChild().getOrThrow()
        let spans = strikethrough.getSourceSpans()
        assertEquals(1, spans.size)
        assertEquals(SourceSpan.of(0, 4, 4, 9), spans[0])
    }

    func render(source: String): String {
        return HTML_RENDERER.render(PARSER.parse(source))
    }

    func assertRendering(source: String, expectedResult: String): Unit {
        let renderedContent: String = render(source)
        let expected: String = showTabs(expectedResult + "\n\n" + source)
        let actual: String = showTabs(renderedContent + "\n\n" + source)
        assertEquals(expected, actual)
    }

    func showTabs(s: String): String {
        return s.replace("\t", "\u{2192}")
    }
}

class SubscriptDelimiterProcessor <: DelimiterProcessor {
    public override func getOpeningCharacter(): Rune {
        return r'~'
    }

    public override func getClosingCharacter(): Rune {
        return r'~'
    }

    public override func getMinLength(): Int64 {
        return 1
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        openingRun.getOpener().insertAfter(Text("(sub)"))
        closingRun.getCloser().insertBefore(Text("(/sub)"))
        return 1
    }
}

