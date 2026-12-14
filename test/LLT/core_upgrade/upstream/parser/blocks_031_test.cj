// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0（0.31.0 修复）
//   commonmark/src/test/java/org/commonmark/test/SpecialInputTest.java
//     htmlBlockInBlockQuoteAfterPartiallyConsumedTab
//   commonmark/src/test/java/org/commonmark/test/ListTightLooseTest.java
//     looseBlankLineAfterHtmlBlock / looseBlankLineAfterIndentedCodeBlock
//   commonmark/src/main/java/org/commonmark/internal/FencedCodeBlockParser.java
//     checkOpener 允许 info string 以另一种围栏字符开头（#464）
//   commonmark/src/test/java/org/commonmark/internal/LinkReferenceDefinitionParserTest.java
//     testUnclosedMultilineTitleKeepsParagraphSourceSpans（#460 的渲染侧等价断言）
// 覆盖项：C1-0.31

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class Blocks031Test {
    // #460：未闭合的链接引用定义标题必须丢弃，不能出现在 title 属性中。
    @TestCase
    public func unclosedTitleIsDiscarded(): Unit {
        assertRendering("unclosed title definition",
            "[foo]: /url\n(partial title\n\n[foo]",
            "<p>(partial title</p>\n<p><a href=\"/url\">foo</a></p>\n")
        assertRendering("unclosed quote title definition",
            "[foo]: /url\n\"partial title\n\n[foo]",
            "<p>&quot;partial title</p>\n<p><a href=\"/url\">foo</a></p>\n")
    }

    // #462：块引用中 HTML 块起始/继续时，部分消费的 tab 需保留剩余列。
    @TestCase
    public func htmlBlockInBlockQuoteAfterPartiallyConsumedTab(): Unit {
        assertRendering("tab html block start", ">\t<div>", "<blockquote>\n  <div>\n</blockquote>\n")
        assertRendering("tab html block continue", "> <div>\n>\tfoo", "<blockquote>\n<div>\n  foo\n</blockquote>\n")
    }

    // #463：HTML 块后的空行使列表变 loose。
    @TestCase
    public func looseBlankLineAfterHtmlBlock(): Unit {
        assertRendering("loose after html block",
            "- <!-- comment -->\n\n  bar",
            "<ul>\n<li>\n<!-- comment -->\n<p>bar</p>\n</li>\n</ul>\n")
    }

    // #463：缩进代码块后的空行使列表变 loose。
    @TestCase
    public func looseBlankLineAfterIndentedCodeBlock(): Unit {
        assertRendering("loose after indented code",
            "-     foo\n\n  bar",
            "<ul>\n<li>\n<pre><code>foo\n</code></pre>\n<p>bar</p>\n</li>\n</ul>\n")
    }

    // #464：围栏 info string 可以紧接另一种围栏字符。
    @TestCase
    public func fencedInfoStartingWithOtherFenceChar(): Unit {
        // tilde 围栏 + 以反引号开头的 info
        assertRendering("tilde fence backtick info",
            "~~~`js\nfoo\n~~~",
            "<pre><code class=\"language-`js\">foo\n</code></pre>\n")
        // backtick 围栏 + 以 tilde 开头的 info
        assertRendering("backtick fence tilde info",
            "```~\nfoo\n```",
            "<pre><code class=\"language-~\">foo\n</code></pre>\n")
        // tilde 围栏的 info 里仍可包含 tilde
        assertRendering("tilde fence tilde info",
            "~~~a~b\nfoo\n~~~",
            "<pre><code class=\"language-a~b\">foo\n</code></pre>\n")
    }
}

func assertRendering(name: String, source: String, expected: String): Unit {
    let actual = HtmlRenderer.builder().build().render(Parser.builder().build().parse(source))
    if (actual != expected) {
        println("FAIL ${name}: expected [${escape(expected)}] but was [${escape(actual)}]")
    }
    @PowerAssert(actual == expected)
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}
