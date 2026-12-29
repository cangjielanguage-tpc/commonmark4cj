// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/TextContentRendererTest.java（全部用例）
//   commonmark/src/test/java/org/commonmark/test/TextContentWriterTest.java（全部用例）
//   另补 TextContentWriter 前缀栈 / 紧凑语义（0.29.0 引入）用例
//
// 覆盖项：C4（TextContentWriter 前缀栈、tight/block 语义、CoreTextContentNodeRenderer 0.33）

import commonmark4cj.commonmark.*
import std.core.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

let parser: Parser = Parser.builder().build()
let compactRenderer: TextContentRenderer = TextContentRenderer.builder().build()
let separateRenderer: TextContentRenderer = TextContentRenderer.builder()
    .lineBreakRendering(LineBreakRendering.SEPARATE_BLOCKS).build()
let strippedRenderer: TextContentRenderer = TextContentRenderer.builder()
    .lineBreakRendering(LineBreakRendering.STRIP).build()

@Test
public class TextContentRenderer033Test {
    @TestCase
    public func textContentText(): Unit {
        assertCompact("foo bar", "foo bar")
        assertStripped("foo bar", "foo bar")

        let s = "foo foo\n\nbar\nbar"
        assertCompact(s, "foo foo\nbar\nbar")
        assertSeparate(s, "foo foo\n\nbar\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    @TestCase
    public func textContentHeading(): Unit {
        let s = "# Heading\n\nFoo\n"
        assertCompact(s, "Heading\nFoo")
        assertSeparate(s, "Heading\n\nFoo")
        assertStripped(s, "Heading: Foo")
    }

    @TestCase
    public func textContentEmphasis(): Unit {
        assertCompact("***foo***", "foo")
        assertStripped("***foo***", "foo")

        assertCompact("foo ***foo*** bar ***bar***", "foo foo bar bar")
        assertStripped("foo ***foo*** bar ***bar***", "foo foo bar bar")

        let s = "foo\n***foo***\nbar\n\n***bar***\n"
        assertCompact(s, "foo\nfoo\nbar\nbar")
        assertSeparate(s, "foo\nfoo\nbar\n\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    @TestCase
    public func textContentQuotes(): Unit {
        let s = "foo\n>foo\nbar\n\nbar\n"
        assertCompact(s, "foo\n«foo\nbar»\nbar")
        assertSeparate(s, "foo\n\n«foo\nbar»\n\nbar")
        assertStripped(s, "foo «foo bar» bar")
    }

    @TestCase
    public func textContentLinks(): Unit {
        assertAll("foo [text](http://link \"title\") bar", "foo \"text\" (title: http://link) bar") /*cjlint-ignore !G.OTH.03 */
        assertAll("foo [text](http://link \"http://link\") bar", "foo \"text\" (http://link) bar") /*cjlint-ignore !G.OTH.03 */
        assertAll("foo [text](http://link) bar", "foo \"text\" (http://link) bar") /*cjlint-ignore !G.OTH.03 */
        assertAll("foo [text]() bar", "foo \"text\" bar")
        assertAll("foo http://link bar", "foo http://link bar") /*cjlint-ignore !G.OTH.03 */
    }

    @TestCase
    public func textContentImages(): Unit {
        assertAll("foo ![text](http://link \"title\") bar", "foo \"text\" (title: http://link) bar") /*cjlint-ignore !G.OTH.03 */
        assertAll("foo ![text](http://link) bar", "foo \"text\" (http://link) bar") /*cjlint-ignore !G.OTH.03 */
        assertAll("foo ![text]() bar", "foo \"text\" bar")
    }

    @TestCase
    public func textContentLists(): Unit {
        var s: String

        s = "foo\n* foo\n* bar\n\nbar"
        assertCompact(s, "foo\n* foo\n* bar\nbar")
        assertSeparate(s, "foo\n\n* foo\n* bar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n- foo\n- bar\n\nbar\n"
        assertCompact(s, "foo\n- foo\n- bar\nbar")
        assertSeparate(s, "foo\n\n- foo\n- bar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n1. foo\n2. bar\n\nbar\n"
        assertCompact(s, "foo\n1. foo\n2. bar\nbar")
        assertSeparate(s, "foo\n\n1. foo\n2. bar\n\nbar")
        assertStripped(s, "foo 1. foo 2. bar bar")

        s = "foo\n0) foo\n1) bar\n\nbar\n"
        assertCompact(s, "foo\n0) foo\n1) bar\nbar")
        assertSeparate(s, "foo\n0) foo\n\n1) bar\n\nbar")
        assertStripped(s, "foo 0) foo 1) bar bar")

        s = "bar\n1. foo\n   1. bar\n2. foo\n"
        assertCompact(s, "bar\n1. foo\n   1. bar\n2. foo")
        assertSeparate(s, "bar\n\n1. foo\n   1. bar\n2. foo")
        assertStripped(s, "bar 1. foo 1. bar 2. foo")

        s = "bar\n* foo\n  - bar\n* foo\n"
        assertCompact(s, "bar\n* foo\n  - bar\n* foo")
        assertSeparate(s, "bar\n\n* foo\n  - bar\n* foo")
        assertStripped(s, "bar foo bar foo")

        s = "bar\n* foo\n  1. bar\n  2. bar\n* foo\n"
        assertCompact(s, "bar\n* foo\n  1. bar\n  2. bar\n* foo")
        assertSeparate(s, "bar\n\n* foo\n  1. bar\n  2. bar\n* foo")
        assertStripped(s, "bar foo 1. bar 2. bar foo")

        s = "bar\n1. foo\n   * bar\n   * bar\n2. foo\n"
        assertCompact(s, "bar\n1. foo\n   * bar\n   * bar\n2. foo")
        assertSeparate(s, "bar\n\n1. foo\n   * bar\n   * bar\n2. foo")
        assertStripped(s, "bar 1. foo bar bar 2. foo")

        // For a loose list (not tight)
        s = "foo\n\n* bar\n\n* baz\n"
        assertCompact(s, "foo\n* bar\n* baz")
        assertSeparate(s, "foo\n\n* bar\n\n* baz")
        assertStripped(s, "foo bar baz")
    }

    @TestCase
    public func textContentCode(): Unit {
        assertAll("foo `code` bar", "foo \"code\" bar")
    }

    @TestCase
    public func textContentCodeBlock(): Unit {
        var s: String
        s = "foo\n```\nfoo\nbar\n```\nbar\n"
        assertCompact(s, "foo\nfoo\nbar\nbar")
        assertSeparate(s, "foo\n\nfoo\nbar\n\nbar")
        assertStripped(s, "foo foo bar bar")

        s = "foo\n\n    foo\n     bar\nbar\n"
        assertCompact(s, "foo\nfoo\n bar\nbar")
        assertSeparate(s, "foo\n\nfoo\n bar\n\nbar")
        assertStripped(s, "foo foo bar bar")
    }

    @TestCase
    public func textContentBreaks(): Unit {
        var s: String

        s = "foo\nbar\n"
        assertCompact(s, "foo\nbar")
        assertSeparate(s, "foo\nbar")
        assertStripped(s, "foo bar")

        s = "foo  \nbar\n"
        assertCompact(s, "foo\nbar")
        assertSeparate(s, "foo\nbar")
        assertStripped(s, "foo bar")

        s = "foo\n___\nbar\n"
        assertCompact(s, "foo\n***\nbar")
        assertSeparate(s, "foo\n\n***\n\nbar")
        assertStripped(s, "foo bar")
    }

    @TestCase
    public func textContentHtml(): Unit {
        let html = "<table>\n" + "  <tr>\n" + "    <td>\n" + "           foobar\n" + "    </td>\n" + "  </tr>\n" +
            "</table>"
        assertCompact(html, html)
        assertSeparate(html, html)

        let inlineHtml = "foo <foo>foobar</foo> bar"
        assertAll(inlineHtml, inlineHtml)
    }

    @TestCase
    public func testContentNestedLists(): Unit {
        let s = "List:\n1. 2) 3. \nend"
        assertCompact(s, s)

        let s2 = "1. A\n   1) B\n      1. Test"
        assertCompact(s2, s2)
    }

    @TestCase
    public func writerWhitespace(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("foo")
        writer.whitespace()
        writer.write("bar")
        @Expect("foo bar", sb.toString())
    }

    @TestCase
    public func writerColon(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("foo")
        writer.colon()
        writer.write("bar")
        @Expect("foo:bar", sb.toString())
    }

    @TestCase
    public func writerLine(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("foo")
        writer.line()
        writer.write("bar")
        @Expect("foo\nbar", sb.toString())
    }

    @TestCase
    public func writerWriteStripped(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.writeStripped("foo\n bar")
        @Expect("foo bar", sb.toString())
    }

    @TestCase
    public func writerWrite(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("foo bar")
        @Expect("foo bar", sb.toString())
    }

    @TestCase
    public func writerPrefixStack(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("foo")
        writer.pushPrefix("> ")
        writer.line()
        writer.write("bar")
        writer.popPrefix()
        writer.line()
        writer.write("baz")
        @Expect("foo\n> bar\nbaz", sb.toString())
    }

    @TestCase
    public func writerBlockTight(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("a")
        writer.pushTight(false)
        writer.block()
        writer.write("b")
        writer.pushTight(true)
        writer.block()
        writer.write("c")
        @Expect("a\nb\nc", sb.toString())
    }

    @TestCase
    public func writerBlockSeparate(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb, LineBreakRendering.SEPARATE_BLOCKS)
        writer.write("a")
        writer.pushTight(false)
        writer.block()
        writer.write("b")
        writer.pushTight(true)
        writer.block()
        writer.write("c")
        @Expect("a\n\nb\nc", sb.toString())
    }

    @TestCase
    public func writerLinePrefixes(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("a")
        writer.pushPrefix("> ")
        writer.line()
        writer.line()
        writer.write("b")
        @Expect("a\n> \n> b", sb.toString())
    }

    @TestCase
    public func testOverrideNodeRendering(): Unit {
        let nodeRendererFactory: TextContentNodeRendererFactory = {
            context: TextContentNodeRendererContext => QuoteLinkNodeRenderer(context)
        }
        let renderer = TextContentRenderer.builder().nodeRendererFactory(nodeRendererFactory).build()
        let source = "Hi [Example](https://example.com)"
        @Expect("Hi \"Example\"", renderer.render(parser.parse(source)))
    }
}

class QuoteLinkNodeRenderer <: NodeRenderer {
    private let context: TextContentNodeRendererContext

    init(context: TextContentNodeRendererContext) {
        this.context = context
    }

    public func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>(["Link"])
    }

    public func render(node: Node): Unit {
        let writer = context.getWriter()
        writer.write(r'"')
        var child = node.getFirstChild()
        while (let Some(current) <- child) {
            child = current.getNext()
            context.render(current)
        }
        writer.write(r'"')
    }
}

func assertCompact(source: String, expected: String): Unit {
    @Expect(expected, compactRenderer.render(parser.parse(source)))
}

func assertSeparate(source: String, expected: String): Unit {
    @Expect(expected, separateRenderer.render(parser.parse(source)))
}

func assertStripped(source: String, expected: String): Unit {
    @Expect(expected, strippedRenderer.render(parser.parse(source)))
}

func assertAll(source: String, expected: String): Unit {
    assertCompact(source, expected)
    assertSeparate(source, expected)
    assertStripped(source, expected)
}
