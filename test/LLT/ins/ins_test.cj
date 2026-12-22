// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.ins.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class InsTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([InsExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let HTML_RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()
    private static let CONTENT_RENDERER: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS).build()

    @TestCase
    public func onePlusIsNotEnough(): Unit {
        assertRendering("+foo+", "<p>+foo+</p>\n")
    }

    @TestCase
    public func twoPlusesYay(): Unit {
        assertRendering("++foo++", "<p><ins>foo</ins></p>\n")
    }

    @TestCase
    public func fourPlusesNope(): Unit {
        assertRendering("foo ++++", "<p>foo ++++</p>\n")
    }

    @TestCase
    public func unmatched(): Unit {
        assertRendering("++foo", "<p>++foo</p>\n")
        assertRendering("foo++", "<p>foo++</p>\n")
    }

    @TestCase
    public func threeInnerThree(): Unit {
        assertRendering("+++foo+++", "<p>+<ins>foo</ins>+</p>\n")
    }

    @TestCase
    public func twoInnerThree(): Unit {
        assertRendering("++foo+++", "<p><ins>foo</ins>+</p>\n")
    }

    @TestCase
    public func plusesInside(): Unit {
        assertRendering("++foo+bar++", "<p><ins>foo+bar</ins></p>\n")
        assertRendering("++foo++bar++", "<p><ins>foo</ins>bar++</p>\n")
        assertRendering("++foo+++bar++", "<p><ins>foo</ins>+bar++</p>\n")
        assertRendering("++foo++++bar++", "<p><ins>foo</ins><ins>bar</ins></p>\n")
        assertRendering("++foo+++++bar++", "<p><ins>foo</ins>+<ins>bar</ins></p>\n")
        assertRendering("++foo++++++bar++", "<p><ins>foo</ins>++<ins>bar</ins></p>\n")
        assertRendering("++foo+++++++bar++", "<p><ins>foo</ins>+++<ins>bar</ins></p>\n")
    }

    @TestCase
    public func insWholeParagraphWithOtherDelimiters(): Unit {
        assertRendering("++Paragraph with *emphasis* and __strong emphasis__++",
            "<p><ins>Paragraph with <em>emphasis</em> and <strong>strong emphasis</strong></ins></p>\n")
    }

    @TestCase
    public func insideBlockQuote(): Unit {
        assertRendering("> underline ++that++",
            "<blockquote>\n<p>underline <ins>that</ins></p>\n</blockquote>\n")
    }

    @TestCase
    public func delimited(): Unit {
        let document = PARSER.parse("++foo++")
        let paragraph = document.getFirstChild()() as Paragraph
        let ins = paragraph().getFirstChild()() as Ins
        assertEquals("++", ins().getOpeningDelimiter())
        assertEquals("++", ins().getClosingDelimiter())
    }

    @TestCase
    public func textContentRenderer(): Unit {
        let document = PARSER.parse("++foo++")
        assertEquals("foo", CONTENT_RENDERER.render(document))
    }

    @TestCase
    public func sourceSpans(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()

        let document = parser.parse("hey ++there++\n")
        let block = document.getFirstChild()() as Paragraph
        let ins = block().getLastChild()
        let spans = ins().getSourceSpans()
        assertEquals(1, spans.size)
        assertEquals(SourceSpan.of(0, 4, 4, 9), spans[0])
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, HTML_RENDERER.render(PARSER.parse(source)))
    }
}

@Test
public class InsMarkdownRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([InsExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func roundTrip(): Unit {
        assertRoundTrip("++foo++\n")
        assertRoundTrip("\\+\\+foo\\+\\+\n")
    }

    private func assertRoundTrip(input: String): Unit {
        assertEquals(input, RENDERER.render(PARSER.parse(input)))
    }
}
