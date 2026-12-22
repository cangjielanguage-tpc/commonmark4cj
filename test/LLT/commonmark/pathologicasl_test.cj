// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj -Woff unused
// EXEC: ./main

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.unicode.*
import std.fs.*
import std.reflect.{TypeInfo}

main() {
    let tester = PathologicalTest()
    tester.nestedStrongEmphasis()
    tester.emphasisClosersWithNoOpeners()
    tester.emphasisOpenersWithNoClosers()
    tester.linkClosersWithNoOpeners()
    tester.linkClosersWithNoOpeners()
    tester.linkOpenersWithNoClosers()
    tester.linkOpenersAndEmphasisClosers()
    tester.mismatchedOpenersAndClosers()
    tester.nestedBrackets()
    tester.nestedBlockQuotes()
    tester.hugeHorizontalRule()
    tester.backslashInLink()
    tester.unclosedInlineLinks()
    return 0
}

@Test
public class PathologicalTest {
    private let RENDERER: HtmlRenderer = HtmlRenderer.builder().build()
    private let PARSER: Parser = Parser.builder().build()
    var x: Int64 = 100000

    @TestCase
    public func nestedStrongEmphasis(): Unit {
        x = 5
        assertRendering(
            Strings.repeat("*a **a ", x) + "b" + Strings.repeat(" a** a*", x),
            "<p>" + Strings.repeat("<em>a <strong>a ", x) + "b" + Strings.repeat(" a</strong> a</em>", x) + "</p>\n"
        )
    }

    @TestCase
    public func emphasisClosersWithNoOpeners(): Unit {
        assertRendering(
            Strings.repeat("a_ ", x),
            "<p>" + Strings.repeat("a_ ", x - 1) + "a_</p>\n"
        )
    }

    @TestCase
    public func emphasisOpenersWithNoClosers(): Unit {
        assertRendering(
            Strings.repeat("_a ", x),
            "<p>" + Strings.repeat("_a ", x - 1) + "_a</p>\n"
        )
    }

    @TestCase
    public func linkClosersWithNoOpeners(): Unit {
        assertRendering(
            Strings.repeat("a] ", x),
            "<p>" + Strings.repeat("a] ", x - 1) + "a]</p>\n"
        )
    }

    @TestCase
    public func linkOpenersWithNoClosers(): Unit {
        assertRendering(
            Strings.repeat("[a ", x),
            "<p>" + Strings.repeat("[a ", x - 1) + "[a</p>\n"
        )
    }

    @TestCase
    public func linkOpenersAndEmphasisClosers(): Unit {
        assertRendering(
            Strings.repeat("[ a_ ", x),
            "<p>" + Strings.repeat("[ a_ ", x - 1) + "[ a_</p>\n"
        )
    }

    @TestCase
    public func mismatchedOpenersAndClosers(): Unit {
        assertRendering(
            Strings.repeat("*a_ ", x),
            "<p>" + Strings.repeat("*a_ ", x - 1) + "*a_</p>\n"
        )
    }

    @TestCase
    public func nestedBrackets(): Unit {
        assertRendering(
            Strings.repeat("[", x) + "a" + Strings.repeat("]", x),
            "<p>" + Strings.repeat("[", x) + "a" + Strings.repeat("]", x) + "</p>\n"
        )
    }

    @TestCase
    public func nestedBlockQuotes(): Unit {
        x = 1000
        // 0.30+ 默认 maxOpenBlockParsers=100；本用例专门验证深层渲染栈，显式关闭块解析器上限（同上游 0.33 PathologicalTest）。
        let parser = Parser.builder().maxOpenBlockParsers(Int.Max).build()
        let source = Strings.repeat("> ", x) + "a\n"
        let expected = Strings.repeat("<blockquote>\n", x) + "<p>a</p>\n" + Strings.repeat("</blockquote>\n", x)
        let actual = RENDERER.render(parser.parse(source))
        assertEquals(showTabs(expected + "\n\n" + source), showTabs(actual + "\n\n" + source))
    }

    @TestCase
    public func hugeHorizontalRule(): Unit {
        assertRendering(
            Strings.repeat("*", 10000) + "\n",
            "<hr />\n"
        )
    }

    @TestCase
    public func backslashInLink(): Unit {
        assertRendering(
            "[" + Strings.repeat("\\", x) + "\n",
            "<p>" + "[" + Strings.repeat("\\", x / 2) + "</p>\n"
        )
    }

    @TestCase
    public func unclosedInlineLinks(): Unit {
        assertRendering(
            Strings.repeat("[](", x) + "\n",
            "<p>" + Strings.repeat("[](", x) + "</p>\n"
        )
    }

    func render(source: String): String {
        let node = PARSER.parse(source)
        return RENDERER.render(node)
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
