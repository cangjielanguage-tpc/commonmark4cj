// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.headinganchor.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class HeadingAnchorTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([HeadingAnchorExtension.create()])
    private static let PARSER: Parser = Parser.builder().build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func baseCaseSingleHeader(): Unit {
        assertRendering("# Heading here\n", "<h1 id=\"heading-here\">Heading here</h1>\n")
    }

    @TestCase
    public func singleHeaderWithCodeBlock(): Unit {
        assertRendering("Hi there\n# Heading `here`\n",
            "<p>Hi there</p>\n<h1 id=\"heading-here\">Heading <code>here</code></h1>\n")
    }

    @TestCase
    public func duplicateHeadersMakeUniqueIds(): Unit {
        assertRendering("# Heading here\n# Heading here",
            "<h1 id=\"heading-here\">Heading here</h1>\n<h1 id=\"heading-here-1\">Heading here</h1>\n")
    }

    @TestCase
    public func testSupplementalDiacriticalMarks(): Unit {
        assertRendering("# a\u{1DC0}", "<h1 id=\"a\u{1DC0}\">a\u{1DC0}</h1>\n")
    }

    @TestCase
    public func testUndertieUnicodeDisplayed(): Unit {
        assertRendering("# undertie \u{203F}", "<h1 id=\"undertie-\u{203F}\">undertie \u{203F}</h1>\n")
    }

    @TestCase
    public func testExplicitHeaderCollision(): Unit {
        assertRendering("# Header\n# Header\n# Header-1",
            "<h1 id=\"header\">Header</h1>\n" +
            "<h1 id=\"header-1\">Header</h1>\n" +
            "<h1 id=\"header-1\">Header-1</h1>\n")
    }

    @TestCase
    public func testCaseIsIgnoredWhenComparingIds(): Unit {
        assertRendering("# HEADING here\n# heading here",
            "<h1 id=\"heading-here\">HEADING here</h1>\n" +
            "<h1 id=\"heading-here-1\">heading here</h1>\n")
    }

    @TestCase
    public func testNestedBlocks(): Unit {
        assertRendering("## `h` `e` **l** *l* o",
            "<h2 id=\"h-e-l-l-o\"><code>h</code> <code>e</code> <strong>l</strong> <em>l</em> o</h2>\n")
    }

    @TestCase
    public func boldEmphasisCharacters(): Unit {
        assertRendering("# _hello_ **there**", "<h1 id=\"hello-there\"><em>hello</em> <strong>there</strong></h1>\n")
    }

    @TestCase
    public func testStrongEmphasis(): Unit {
        assertRendering("# _**Hi there**_", "<h1 id=\"hi-there\"><em><strong>Hi there</strong></em></h1>\n")
    }

    @TestCase
    public func testMultipleSpacesKept(): Unit {
        assertRendering("# Hi  There", "<h1 id=\"hi--there\">Hi  There</h1>\n")
    }

    @TestCase
    public func testNonAsciiCharacterHeading(): Unit {
        assertRendering("# bär", "<h1 id=\"bär\">bär</h1>\n")
    }

    @TestCase
    public func testCombiningDiaeresis(): Unit {
        assertRendering("# Product\u{036D}\u{036B}", "<h1 id=\"product\u{036D}\u{036B}\">Product\u{036D}\u{036B}</h1>\n")
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}

@Test
public class HeadingAnchorConfigurationTest {
    private static let PARSER: Parser = Parser.builder().build()

    private func buildRenderer(defaultId: String, prefix: String, suffix: String): HtmlRenderer {
        let ext: Extension = HeadingAnchorExtension.builder()
            .defaultId(defaultId)
            .idPrefix(prefix)
            .idSuffix(suffix)
            .build()
        return HtmlRenderer.builder().extensions(ArrayList<Extension>([ext])).build()
    }

    @TestCase
    public func testDefaultConfigurationHasNoAdditions(): Unit {
        let renderer: HtmlRenderer = HtmlRenderer.builder()
            .extensions(ArrayList<Extension>([HeadingAnchorExtension.create()])).build()
        assertEquals("<h1 id=\"id\"></h1>\n", doRender(renderer, "# "))
    }

    @TestCase
    public func testDefaultIdWhenNoTextOnHeader(): Unit {
        let renderer = buildRenderer("defid", "", "")
        assertEquals("<h1 id=\"defid\"></h1>\n", doRender(renderer, "# "))
    }

    @TestCase
    public func testPrefixAddedToHeader(): Unit {
        let renderer = buildRenderer("", "pre-", "")
        assertEquals("<h1 id=\"pre-text\">text</h1>\n", doRender(renderer, "# text"))
    }

    @TestCase
    public func testSuffixAddedToHeader(): Unit {
        let renderer = buildRenderer("", "", "-post")
        assertEquals("<h1 id=\"text-post\">text</h1>\n", doRender(renderer, "# text"))
    }

    private func doRender(renderer: HtmlRenderer, text: String): String {
        return renderer.render(PARSER.parse(text))
    }
}
