// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-footnotes/src/test/java/org/commonmark/ext/footnotes/FootnoteHtmlRendererTest.java

import commonmark4cj.footnotes.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class FootnoteHtmlRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([FootnotesExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    private func render(source: String): String {
        return RENDERER.render(PARSER.parse(source))
    }

    private func assertRendering(source: String, expected: String): Unit {
        assertEquals(expected, render(source))
    }

    private func assertRenderingInline(source: String, expected: String): Unit {
        let extension = FootnotesExtension.builder().inlineFootnotes(true).build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()
        assertEquals(expected, renderer.render(parser.parse(source)))
    }

    @TestCase
    public func testOne(): Unit {
        assertRendering(
            "Test [^foo]\n\n[^foo]: note\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<p>note <a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testLabelNormalization(): Unit {
        // Labels match via their normalized form. For the href and IDs to match, rendering needs to
        // use the label from the definition consistently.
        assertRendering(
            "Test [^bar]\n\n[^BAR]: note\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-BAR\" id=\"fnref-BAR\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-BAR\">\n" +
            "<p>note <a href=\"#fnref-BAR\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testMultipleReferences(): Unit {
        // Tests a few things:
        // - Numbering is based on the reference order, not the definition order
        // - The same number is used when a definition is referenced multiple times
        // - Multiple backrefs are rendered
        assertRendering(
            "First [^foo]\n\nThen [^bar]\n\nThen [^foo] again\n\n[^bar]: b\n[^foo]: f\n",
            "<p>First <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<p>Then <sup class=\"footnote-ref\"><a href=\"#fn-bar\" id=\"fnref-bar\" data-footnote-ref>2</a></sup></p>\n" +
            "<p>Then <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo-2\" data-footnote-ref>1</a></sup> again</p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<p>f <a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a> " +
            "<a href=\"#fnref-foo-2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1-2\" aria-label=\"Back to reference 1-2\">" +
            "<sup class=\"footnote-ref\">2</sup>↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-bar\">\n" +
            "<p>b <a href=\"#fnref-bar\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testDefinitionWithTwoParagraphs(): Unit {
        // With two paragraphs, the backref <a> should be added to the second one
        assertRendering(
            "Test [^foo]\n\n[^foo]: one\n    \n    two\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<p>one</p>\n" +
            "<p>two <a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testDefinitionWithList(): Unit {
        assertRendering(
            "Test [^foo]\n\n[^foo]:\n    - one\n    - two\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<ul>\n" +
            "<li>one</li>\n" +
            "<li>two</li>\n" +
            "</ul>\n" +
            "<a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    // See docs on FootnoteHtmlNodeRenderer about nested footnotes.

    @TestCase
    public func testNestedFootnotesSimple(): Unit {
        assertRendering(
            "[^foo1]\n\n[^foo1]: one [^foo2]\n[^foo2]: two\n",
            "<p><sup class=\"footnote-ref\"><a href=\"#fn-foo1\" id=\"fnref-foo1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo1\">\n" +
            "<p>one <sup class=\"footnote-ref\"><a href=\"#fn-foo2\" id=\"fnref-foo2\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref-foo1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-foo2\">\n" +
            "<p>two <a href=\"#fnref-foo2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testNestedFootnotesOrder(): Unit {
        // GitHub has a strange result here, the definitions are in order: 1. bar, 2. foo.
        // The reason is that the number is done based on all references in document order,
        // including references in definitions. So [^bar] from the first line is first.
        assertRendering(
            "[^foo]: foo [^bar]\n\n[^foo]\n\n[^bar]: bar\n",
            "<p><sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<p>foo <sup class=\"footnote-ref\"><a href=\"#fn-bar\" id=\"fnref-bar\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-bar\">\n" +
            "<p>bar <a href=\"#fnref-bar\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testNestedFootnotesOrder2(): Unit {
        assertRendering(
            "[^1]\n\n[^4]: four\n[^3]: three [^4]\n[^2]: two [^4]\n[^1]: one [^2][^3]\n",
            "<p><sup class=\"footnote-ref\"><a href=\"#fn-1\" id=\"fnref-1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-1\">\n" +
            "<p>one <sup class=\"footnote-ref\"><a href=\"#fn-2\" id=\"fnref-2\" data-footnote-ref>2</a></sup>" +
            "<sup class=\"footnote-ref\"><a href=\"#fn-3\" id=\"fnref-3\" data-footnote-ref>3</a></sup> " +
            "<a href=\"#fnref-1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-2\">\n" +
            "<p>two <sup class=\"footnote-ref\"><a href=\"#fn-4\" id=\"fnref-4\" data-footnote-ref>4</a></sup> " +
            "<a href=\"#fnref-2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-3\">\n" +
            "<p>three <sup class=\"footnote-ref\"><a href=\"#fn-4\" id=\"fnref-4-2\" data-footnote-ref>4</a></sup> " +
            "<a href=\"#fnref-3\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"3\" aria-label=\"Back to reference 3\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-4\">\n" +
            "<p>four <a href=\"#fnref-4\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"4\" aria-label=\"Back to reference 4\">↩</a> " +
            "<a href=\"#fnref-4-2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"4-2\" aria-label=\"Back to reference 4-2\">" +
            "<sup class=\"footnote-ref\">2</sup>↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testNestedFootnotesCycle(): Unit {
        // Footnotes can contain cycles, lol.
        assertRendering(
            "[^foo1]\n\n[^foo1]: one [^foo2]\n[^foo2]: two [^foo1]\n",
            "<p><sup class=\"footnote-ref\"><a href=\"#fn-foo1\" id=\"fnref-foo1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo1\">\n" +
            "<p>one <sup class=\"footnote-ref\"><a href=\"#fn-foo2\" id=\"fnref-foo2\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref-foo1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a> " +
            "<a href=\"#fnref-foo1-2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1-2\" aria-label=\"Back to reference 1-2\">" +
            "<sup class=\"footnote-ref\">2</sup>↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-foo2\">\n" +
            "<p>two <sup class=\"footnote-ref\"><a href=\"#fn-foo1\" id=\"fnref-foo1-2\" data-footnote-ref>1</a></sup> " +
            "<a href=\"#fnref-foo2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testNestedFootnotesUnreferenced(): Unit {
        // This should not result in any footnotes, as baz itself isn't referenced.
        // But GitHub renders bar only, with a broken backref, because bar is referenced from foo.
        assertRendering(
            "[^foo]: foo[^bar]\n[^bar]: bar\n",
            "")

        // And here only 1 is rendered.
        assertRendering(
            "[^1]\n\n[^1]: one\n[^foo]: foo[^bar]\n[^bar]: bar\n",
            "<p><sup class=\"footnote-ref\"><a href=\"#fn-1\" id=\"fnref-1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-1\">\n" +
            "<p>one <a href=\"#fnref-1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testInlineFootnotes(): Unit {
        assertRenderingInline(
            "Test ^[inline *footnote*]",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn1\" id=\"fnref1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn1\">\n" +
            "<p>inline <em>footnote</em> <a href=\"#fnref1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testInlineFootnotesNested(): Unit {
        assertRenderingInline(
            "Test ^[inline ^[nested]]",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn1\" id=\"fnref1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn1\">\n" +
            "<p>inline <sup class=\"footnote-ref\"><a href=\"#fn2\" id=\"fnref2\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn2\">\n" +
            "<p>nested <a href=\"#fnref2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testInlineFootnoteWithReference(): Unit {
        // This is a bit tricky because the IDs need to be unique.
        assertRenderingInline(
            "Test ^[inline [^1]]\n\n[^1]: normal",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn1\" id=\"fnref1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn1\">\n" +
            "<p>inline <sup class=\"footnote-ref\"><a href=\"#fn-1\" id=\"fnref-1\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn-1\">\n" +
            "<p>normal <a href=\"#fnref-1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testInlineFootnoteInsideDefinition(): Unit {
        assertRenderingInline(
            "Test [^1]\n\n[^1]: Definition ^[inline]\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-1\" id=\"fnref-1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-1\">\n" +
            "<p>Definition <sup class=\"footnote-ref\"><a href=\"#fn2\" id=\"fnref2\" data-footnote-ref>2</a></sup> " +
            "<a href=\"#fnref-1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn2\">\n" +
            "<p>inline <a href=\"#fnref2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testInlineFootnoteInsideDefinition2(): Unit {
        // Tricky because of the nested inline footnote which we want to visit after foo
        // (breadth-first).
        assertRenderingInline(
            "Test [^1]\n\n[^1]: Definition ^[inline ^[nested]] ^[foo]\n",
            "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-1\" id=\"fnref-1\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-1\">\n" +
            "<p>Definition <sup class=\"footnote-ref\"><a href=\"#fn2\" id=\"fnref2\" data-footnote-ref>2</a></sup> " +
            "<sup class=\"footnote-ref\"><a href=\"#fn3\" id=\"fnref3\" data-footnote-ref>3</a></sup> " +
            "<a href=\"#fnref-1\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn2\">\n" +
            "<p>inline <sup class=\"footnote-ref\"><a href=\"#fn4\" id=\"fnref4\" data-footnote-ref>4</a></sup> " +
            "<a href=\"#fnref2\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"2\" aria-label=\"Back to reference 2\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn3\">\n" +
            "<p>foo <a href=\"#fnref3\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"3\" aria-label=\"Back to reference 3\">↩</a></p>\n" +
            "</li>\n" +
            "<li id=\"fn4\">\n" +
            "<p>nested <a href=\"#fnref4\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"4\" aria-label=\"Back to reference 4\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n")
    }

    @TestCase
    public func testRenderNodesDirectly(): Unit {
        // Everything should work as expected when rendering from nodes directly (no parsing step).
        let doc = Document()
        let p = Paragraph()
        p.appendChild(Text("Test "))
        p.appendChild(FootnoteReference("foo"))
        let def = FootnoteDefinition("foo")
        let note = Paragraph()
        note.appendChild(Text("note!"))
        def.appendChild(note)
        doc.appendChild(p)
        doc.appendChild(def)

        let expected = "<p>Test <sup class=\"footnote-ref\"><a href=\"#fn-foo\" id=\"fnref-foo\" data-footnote-ref>1</a></sup></p>\n" +
            "<section class=\"footnotes\" data-footnotes>\n" +
            "<ol>\n" +
            "<li id=\"fn-foo\">\n" +
            "<p>note! <a href=\"#fnref-foo\" class=\"footnote-backref\" data-footnote-backref data-footnote-backref-idx=\"1\" aria-label=\"Back to reference 1\">↩</a></p>\n" +
            "</li>\n" +
            "</ol>\n" +
            "</section>\n"
        assertEquals(expected, RENDERER.render(doc))
    }
}
