// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-autolink/src/test/java/org/commonmark/ext/autolink/AutolinkTest.java
//     - oneTextNode
//     - textNodeAndOthers
//     - tricky
//     - emailUsesMailto
//     - emailWithTldNotLinked
//     - dontLinkTextWithinLinks
//     - wwwLinks
//     - noWwwLinks
//     - sourceSpans
// 另补充自研 LinkExtractor 的边界用例（scheme 规则、尾部标点/括号、Unicode、linkTypes 过滤等）。

import commonmark4cj.autolink.*
import commonmark4cj.commonmark.*
import commonmark4cj.strikethrough.*
import commonmark4cj.table.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class AutolinkTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([AutolinkExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    private static let NO_WWW_EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([
        AutolinkExtension.builder()
            .linkTypes(HashSet<AutolinkType>([AutolinkType.URL, AutolinkType.EMAIL]))
            .build()
    ])
    private static let NO_WWW_PARSER: Parser = Parser.builder().extensions(NO_WWW_EXTENSIONS).build()
    private static let NO_WWW_RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(NO_WWW_EXTENSIONS).build()

    @TestCase
    public func oneTextNode(): Unit {
        assertRendering(
            "foo http://one.org/ bar http://two.org/",
            "<p>foo <a href=\"http://one.org/\">http://one.org/</a> bar <a href=\"http://two.org/\">http://two.org/</a></p>\n")
    }

    @TestCase
    public func textNodeAndOthers(): Unit {
        assertRendering(
            "foo http://one.org/ bar `code` baz http://two.org/",
            "<p>foo <a href=\"http://one.org/\">http://one.org/</a> bar <code>code</code> baz <a href=\"http://two.org/\">http://two.org/</a></p>\n")
    }

    @TestCase
    public func tricky(): Unit {
        assertRendering(
            "http://example.com/one. Example 2 (see http://example.com/two). Example 3: http://example.com/foo_(bar)",
            "<p><a href=\"http://example.com/one\">http://example.com/one</a>. " +
            "Example 2 (see <a href=\"http://example.com/two\">http://example.com/two</a>). " +
            "Example 3: <a href=\"http://example.com/foo_(bar)\">http://example.com/foo_(bar)</a></p>\n")
    }

    @TestCase
    public func emailUsesMailto(): Unit {
        assertRendering(
            "foo@example.com",
            "<p><a href=\"mailto:foo@example.com\">foo@example.com</a></p>\n")
    }

    @TestCase
    public func emailWithTldNotLinked(): Unit {
        assertRendering("foo@com", "<p>foo@com</p>\n")
    }

    @TestCase
    public func dontLinkTextWithinLinks(): Unit {
        assertRendering(
            "<http://example.com>",
            "<p><a href=\"http://example.com\">http://example.com</a></p>\n")
    }

    @TestCase
    public func wwwLinks(): Unit {
        assertRendering(
            "www.example.com",
            "<p><a href=\"http://www.example.com\">www.example.com</a></p>\n")
    }

    @TestCase
    public func noWwwLinks(): Unit {
        let html = NO_WWW_RENDERER.render(NO_WWW_PARSER.parse("www.example.com"))
        assertEquals("<p>www.example.com</p>\n", html)
    }

    @TestCase
    public func sourceSpans(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()
        let s = "abc\nhttp://example.com/one\ndef http://example.com/two\nghi http://example.com/three jkl\n"
        let document = parser.parse(s)

        let paragraph = document.getFirstChild()() as Paragraph
        let abc = paragraph().getFirstChild()() as Text
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 3)]), abc().getSourceSpans())

        assertTrue(abc().getNext()() is SoftLineBreak)

        let softBreak1 = abc().getNext()() as SoftLineBreak
        let one = softBreak1().getNext()() as Link
        assertEquals("http://example.com/one", one().getDestination())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(1, 0, 4, 22)]), one().getSourceSpans())

        assertTrue(one().getNext()() is SoftLineBreak)

        let softBreak2 = one().getNext()() as SoftLineBreak
        let def = softBreak2().getNext()() as Text
        assertEquals("def ", def().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(2, 0, 27, 4)]), def().getSourceSpans())

        let two = def().getNext()() as Link
        assertEquals("http://example.com/two", two().getDestination())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(2, 4, 31, 22)]), two().getSourceSpans())

        assertTrue(two().getNext()() is SoftLineBreak)

        let softBreak3 = two().getNext()() as SoftLineBreak
        let ghi = softBreak3().getNext()() as Text
        assertEquals("ghi ", ghi().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(3, 0, 54, 4)]), ghi().getSourceSpans())

        let three = ghi().getNext()() as Link
        assertEquals("http://example.com/three", three().getDestination())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(3, 4, 58, 24)]), three().getSourceSpans())

        let jkl = three().getNext()() as Text
        assertEquals(" jkl", jkl().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(3, 28, 82, 4)]), jkl().getSourceSpans())
    }

    @TestCase
    public func urlSchemeRules(): Unit {
        // "1abc://foo" must not extract "abc://foo", but ".abc://foo" is fine.
        assertRendering("1abc://foo", "<p>1abc://foo</p>\n")
        assertRendering(".abc://foo", "<p>.<a href=\"abc://foo\">abc://foo</a></p>\n")
        assertRendering("foo://bar", "<p><a href=\"foo://bar\">foo://bar</a></p>\n")
        assertRendering("http://", "<p>http://</p>\n")
        assertRendering("://foo", "<p>://foo</p>\n")
        assertRendering("a+b-c.d://foo", "<p><a href=\"a+b-c.d://foo\">a+b-c.d://foo</a></p>\n")
    }

    @TestCase
    public func urlTrailingPunctuationAndBrackets(): Unit {
        assertRendering("http://example.com/one.", "<p><a href=\"http://example.com/one\">http://example.com/one</a>.</p>\n")
        assertRendering("(see http://example.com/two).",
            "<p>(see <a href=\"http://example.com/two\">http://example.com/two</a>).</p>\n")
        assertRendering("http://example.com/foo_(bar)",
            "<p><a href=\"http://example.com/foo_(bar)\">http://example.com/foo_(bar)</a></p>\n")
        assertRendering("http://example.com/foo(bar",
            "<p><a href=\"http://example.com/foo(bar\">http://example.com/foo(bar</a></p>\n")
        assertRendering("http://example.com/a)b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>)b</p>\n")
        assertRendering("http://example.com/a'b'",
            "<p><a href=\"http://example.com/a'b'\">http://example.com/a'b'</a></p>\n")
        assertRendering("http://example.com/path/",
            "<p><a href=\"http://example.com/path/\">http://example.com/path/</a></p>\n")
    }

    @TestCase
    public func urlUnicodeWhitespaceTerminates(): Unit {
        assertRendering("http://example.com/a\u{3000}b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>\u{3000}b</p>\n")
        assertRendering("http://example.com/a\u{00A0}b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>\u{00A0}b</p>\n")
    }

    @TestCase
    public func emailEdgeCases(): Unit {
        assertRendering("foo@example.com.", "<p><a href=\"mailto:foo@example.com\">foo@example.com</a>.</p>\n")
        assertRendering("foo@-example.com", "<p>foo@-example.com</p>\n")
        assertRendering("foo@example-.com", "<p>foo@example-.com</p>\n")
        assertRendering("foo.bar@example.co.uk",
            "<p><a href=\"mailto:foo.bar@example.co.uk\">foo.bar@example.co.uk</a></p>\n")
        assertRendering("用户@例子.公司",
            "<p><a href=\"mailto:用户@例子.公司\">用户@例子.公司</a></p>\n")
    }

    @TestCase
    public func wwwEdgeCases(): Unit {
        assertRendering("www.example.com.", "<p><a href=\"http://www.example.com\">www.example.com</a>.</p>\n")
        assertRendering("www.example", "<p>www.example</p>\n")
        assertRendering("xwww.example.com", "<p>xwww.example.com</p>\n")
        assertRendering(".www.example.com", "<p>.www.example.com</p>\n")
        assertRendering("(www.example.com)",
            "<p>(<a href=\"http://www.example.com\">www.example.com</a>)</p>\n")
        assertRendering("WWW.example.com", "<p>WWW.example.com</p>\n")
    }

    @TestCase
    public func linkTypesFilter(): Unit {
        let urlOnlyExtensions: Iterable<Extension> = ArrayList<Extension>([
            AutolinkExtension.builder().linkTypes([AutolinkType.URL]).build()
        ])
        let urlOnlyParser = Parser.builder().extensions(urlOnlyExtensions).build()
        let urlOnlyRenderer = HtmlRenderer.builder().extensions(urlOnlyExtensions).build()
        assertEquals(
            "<p><a href=\"http://example.com\">http://example.com</a> foo@example.com www.example.com</p>\n",
            urlOnlyRenderer.render(urlOnlyParser.parse("http://example.com foo@example.com www.example.com")))

        let emailOnlyExtensions: Iterable<Extension> = ArrayList<Extension>([
            AutolinkExtension.builder().linkTypes(HashSet<AutolinkType>([AutolinkType.EMAIL])).build()
        ])
        let emailOnlyParser = Parser.builder().extensions(emailOnlyExtensions).build()
        let emailOnlyRenderer = HtmlRenderer.builder().extensions(emailOnlyExtensions).build()
        assertEquals(
            "<p>http://example.com <a href=\"mailto:foo@example.com\">foo@example.com</a> www.example.com</p>\n",
            emailOnlyRenderer.render(emailOnlyParser.parse("http://example.com foo@example.com www.example.com")))
    }

    @TestCase
    public func emptyLinkTypesRejected(): Unit {
        try {
            AutolinkExtension.builder().linkTypes(Array<AutolinkType>())
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
        try {
            AutolinkExtension.builder().linkTypes(HashSet<AutolinkType>())
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    @TestCase
    public func notInsideExistingLink(): Unit {
        assertRendering("[http://example.com](http://other.com)",
            "<p><a href=\"http://other.com\">http://example.com</a></p>\n")
    }

    @TestCase
    public func sourceSpansWithUnicode(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()
        let document = parser.parse("前缀 http://example.com/one 后缀")
        let paragraph = document.getFirstChild()() as Paragraph

        let prefix = paragraph().getFirstChild()() as Text
        assertEquals("前缀 ", prefix().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 7)]), prefix().getSourceSpans())

        let link = prefix().getNext()() as Link
        assertEquals("http://example.com/one", link().getDestination())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 7, 7, 22)]), link().getSourceSpans())

        let suffix = link().getNext()() as Text
        assertEquals(" 后缀", suffix().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 29, 29, 7)]), suffix().getSourceSpans())
    }

    @TestCase
    public func sourceSpansWithEmoji(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()
        let document = parser.parse("😀 http://example.com/😀 尾")
        let paragraph = document.getFirstChild()() as Paragraph

        let prefix = paragraph().getFirstChild()() as Text
        assertEquals("😀 ", prefix().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 5)]), prefix().getSourceSpans())

        let link = prefix().getNext()() as Link
        assertEquals("http://example.com/😀", link().getDestination())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 5, 5, 23)]), link().getSourceSpans())

        let suffix = link().getNext()() as Text
        assertEquals(" 尾", suffix().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 28, 28, 4)]), suffix().getSourceSpans())
    }

    @TestCase
    public func mixedLinkTypesInOneTextNode(): Unit {
        assertRendering(
            "http://example.com foo@example.com www.example.com",
            "<p><a href=\"http://example.com\">http://example.com</a> " +
            "<a href=\"mailto:foo@example.com\">foo@example.com</a> " +
            "<a href=\"http://www.example.com\">www.example.com</a></p>\n")
    }

    @TestCase
    public func nestedContainers(): Unit {
        assertRendering("*http://example.com*",
            "<p><em><a href=\"http://example.com\">http://example.com</a></em></p>\n")
        assertRendering("**www.example.com**",
            "<p><strong><a href=\"http://www.example.com\">www.example.com</a></strong></p>\n")
        assertRendering("# foo@example.com",
            "<h1><a href=\"mailto:foo@example.com\">foo@example.com</a></h1>\n")
        assertRendering("- http://example.com",
            "<ul>\n<li><a href=\"http://example.com\">http://example.com</a></li>\n</ul>\n")
        assertRendering("> www.example.com",
            "<blockquote>\n<p><a href=\"http://www.example.com\">www.example.com</a></p>\n</blockquote>\n")
    }

    @TestCase
    public func worksWithOtherExtensions(): Unit {
        let extensions: Iterable<Extension> = ArrayList<Extension>([
            AutolinkExtension.create(),
            StrikethroughExtension.create(),
            TablesExtension.create()
        ])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        assertEquals(
            "<p><del><a href=\"http://example.com\">http://example.com</a></del></p>\n",
            renderer.render(parser.parse("~~http://example.com~~")))

        assertEquals(
            "<table>\n<thead>\n<tr>\n<th><a href=\"http://example.com\">http://example.com</a></th>\n</tr>\n</thead>\n</table>\n",
            renderer.render(parser.parse("| http://example.com |\n|---|\n")))
    }

    @TestCase
    public func emailLocalPartAndDomainRules(): Unit {
        assertRendering("foo+bar@example.com",
            "<p><a href=\"mailto:foo+bar@example.com\">foo+bar@example.com</a></p>\n")
        assertRendering("foo_bar@example.com",
            "<p><a href=\"mailto:foo_bar@example.com\">foo_bar@example.com</a></p>\n")
        assertRendering("foo.@example.com", "<p>foo.@example.com</p>\n")
        assertRendering("foo..bar@example.com",
            "<p>foo..<a href=\"mailto:bar@example.com\">bar@example.com</a></p>\n")
        assertRendering("foo@.example.com", "<p>foo@.example.com</p>\n")
        assertRendering("foo@example..com", "<p>foo@example..com</p>\n")
        assertRendering("foo@example.", "<p>foo@example.</p>\n")
        assertRendering("foo@a.b",
            "<p><a href=\"mailto:foo@a.b\">foo@a.b</a></p>\n")
    }

    @TestCase
    public func urlBracketAndTerminatorRules(): Unit {
        assertRendering("http://example.com/a[b]",
            "<p><a href=\"http://example.com/a[b]\">http://example.com/a[b]</a></p>\n")
        assertRendering("http://example.com/a]b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>]b</p>\n")
        assertRendering("http://example.com/a{b}",
            "<p><a href=\"http://example.com/a{b}\">http://example.com/a{b}</a></p>\n")
        assertRendering("http://example.com/a}b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>}b</p>\n")
        assertRendering("http://.", "<p>http://.</p>\n")
        assertRendering("http://)", "<p>http://)</p>\n")
        assertRendering("http://?", "<p>http://?</p>\n")
        assertRendering("http://example.com/a\"b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>&quot;b</p>\n")
        assertRendering("http://example.com/a>b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>&gt;b</p>\n")
        assertRendering("http://example.com/a`b",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>`b</p>\n")
        assertRendering("x_y://foo",
            "<p>x_<a href=\"y://foo\">y://foo</a></p>\n")
    }

    @TestCase
    public func urlTrailingPunctuationAndQueryEscaping(): Unit {
        assertRendering("http://example.com/a!",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>!</p>\n")
        assertRendering("http://example.com/a?",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>?</p>\n")
        assertRendering("http://example.com/a,",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>,</p>\n")
        assertRendering("http://example.com/a:",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>:</p>\n")
        assertRendering("http://example.com/a;",
            "<p><a href=\"http://example.com/a\">http://example.com/a</a>;</p>\n")
        assertRendering("http://example.com/?a=1&b=2",
            "<p><a href=\"http://example.com/?a=1&amp;b=2\">http://example.com/?a=1&amp;b=2</a></p>\n")
    }

    @TestCase
    public func wwwBoundaryRules(): Unit {
        assertRendering("www.", "<p>www.</p>\n")
        assertRendering("www.)", "<p>www.)</p>\n")
        assertRendering("wwww.example.com", "<p>wwww.example.com</p>\n")
        assertRendering("www.example.com/path?x=1",
            "<p><a href=\"http://www.example.com/path?x=1\">www.example.com/path?x=1</a></p>\n")
        assertRendering("www.example.com,",
            "<p><a href=\"http://www.example.com\">www.example.com</a>,</p>\n")
    }

    @TestCase
    public func sourceSpansLinkOnlyAndPlainText(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()

        let linkOnly = parser.parse("http://example.com")
        let paragraph = linkOnly.getFirstChild()() as Paragraph
        let link = paragraph().getFirstChild()() as Link
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 18)]), link().getSourceSpans())
        let linkText = link().getFirstChild()() as Text
        assertEquals("http://example.com", linkText().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 18)]), linkText().getSourceSpans())

        let plain = parser.parse("plain text")
        let plainParagraph = plain.getFirstChild()() as Paragraph
        let text = plainParagraph().getFirstChild()() as Text
        assertEquals("plain text", text().getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 0, 0, 10)]), text().getSourceSpans())
    }

    @TestCase
    public func emptyAndPlainText(): Unit {
        assertRendering("", "")
        assertRendering("plain text", "<p>plain text</p>\n")
    }

    @TestCase
    public func autolinkTypeAndBuilderSemantics(): Unit {
        assertEquals("URL", AutolinkType.URL.toString())
        assertEquals("EMAIL", AutolinkType.EMAIL.toString())
        assertEquals("WWW", AutolinkType.WWW.toString())
        assertTrue(AutolinkType.URL == AutolinkType.URL)
        assertTrue(AutolinkType.URL != AutolinkType.EMAIL)
        assertEquals(2, HashSet<AutolinkType>([AutolinkType.URL, AutolinkType.URL, AutolinkType.EMAIL]).size)

        let types = HashSet<AutolinkType>([AutolinkType.URL])
        let builder = AutolinkExtension.builder().linkTypes(types)
        types.add(AutolinkType.EMAIL)
        let firstExtensions: Iterable<Extension> = ArrayList<Extension>([builder.build()])
        let firstParser = Parser.builder().extensions(firstExtensions).build()
        let firstRenderer = HtmlRenderer.builder().extensions(firstExtensions).build()
        assertEquals(
            "<p><a href=\"http://example.com\">http://example.com</a> foo@example.com</p>\n",
            firstRenderer.render(firstParser.parse("http://example.com foo@example.com")))

        let secondExtensions: Iterable<Extension> = ArrayList<Extension>([
            builder.linkTypes([AutolinkType.EMAIL]).build()
        ])
        let secondParser = Parser.builder().extensions(secondExtensions).build()
        let secondRenderer = HtmlRenderer.builder().extensions(secondExtensions).build()
        assertEquals(
            "<p>http://example.com <a href=\"mailto:foo@example.com\">foo@example.com</a></p>\n",
            secondRenderer.render(secondParser.parse("http://example.com foo@example.com")))
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}
