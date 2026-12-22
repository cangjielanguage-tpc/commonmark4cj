// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-footnotes/src/test/java/org/commonmark/ext/footnotes/FootnoteMarkdownRendererTest.java

import commonmark4cj.footnotes.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class FootnoteMarkdownRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([
        FootnotesExtension.builder().inlineFootnotes(true).build()
    ])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func testSimple(): Unit {
        assertRoundTrip("Test [^foo]\n\n[^foo]: note\n")
    }

    @TestCase
    public func testUnreferenced(): Unit {
        // Whether a reference has a corresponding definition or vice versa shouldn't matter for
        // Markdown rendering.
        assertRoundTrip("Test [^foo]\n\n[^foo]: one\n\n[^bar]: two\n")
    }

    @TestCase
    public func testFootnoteWithBlock(): Unit {
        assertRoundTrip("Test [^foo]\n\n[^foo]: - foo\n    - bar\n")
    }

    @TestCase
    public func testBackslashInLabel(): Unit {
        assertRoundTrip("[^\\foo]\n\n[^\\foo]: note\n")
    }

    @TestCase
    public func testMultipleLines(): Unit {
        assertRoundTrip("Test [^1]\n\n[^1]: footnote l1\n    footnote l2\n")
    }

    @TestCase
    public func testMultipleParagraphs(): Unit {
        // Note that the line between p1 and p2 could be blank too (instead of 4 spaces), but we
        // currently don't preserve that information.
        assertRoundTrip("Test [^1]\n\n[^1]: footnote p1\n    \n    footnote p2\n")
    }

    @TestCase
    public func testInline(): Unit {
        assertRoundTrip("^[test *foo*]\n")
    }

    private func assertRoundTrip(input: String): Unit {
        let rendered = RENDERER.render(PARSER.parse(input))
        assertEquals(input, rendered)
    }
}
