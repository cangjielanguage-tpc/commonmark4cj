// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/SpecialInputTest.java
// 覆盖方法：linkReferenceDefinitionWithUnbalancedParens（0.32）/
//   listCanNotInterruptParagraphWithOnlyLinkReferenceDefinitions（0.32）
//
// AI 补充：行内链接目标的不平衡括号（同一 LinkScanner 修复）、块引用内定义行、闭合括号计数下溢。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class LinkReferenceDefinition032Test {

    @TestCase
    public func linkReferenceDefinitionWithUnbalancedParens(): Unit {
        assertRendering("unbalanced1", "[foo]: (", "<p>[foo]: (</p>\n")
        assertRendering("unbalanced2", "[foo]: (\nbar", "<p>[foo]: (\nbar</p>\n")
        assertRendering("unbalanced3", "[foo]: a(b\n\n[foo]", "<p>[foo]: a(b</p>\n<p>[foo]</p>\n")
        assertRendering("balanced", "[foo]: a(b) \"t\"\n\n[foo]",
            "<p><a href=\"a(b)\" title=\"t\">foo</a></p>\n")
    }

    @TestCase
    public func listCanNotInterruptParagraphWithOnlyLinkReferenceDefinitions(): Unit {
        assertRendering("orderedNotOne", "[foo]: /url\n2. a\n\n[foo]",
            "<p>2. a</p>\n<p><a href=\"/url\">foo</a></p>\n")
        assertRendering("emptyItem", "[foo]: /url\n-\n\n[foo]",
            "<p>-</p>\n<p><a href=\"/url\">foo</a></p>\n")
        assertRendering("titleThenOrdered", "[foo]: /url \"t\"\n2. a", "<p>2. a</p>\n")
        assertRendering("blockQuote", "> [foo]: /url\n> 2. a",
            "<blockquote>\n<p>2. a</p>\n</blockquote>\n")
        // 这些可以打断
        assertRendering("orderedOne", "[foo]: /url\n1. a", "<ol>\n<li>a</li>\n</ol>\n")
        assertRendering("bulletItem", "[foo]: /url\n- a", "<ul>\n<li>a</li>\n</ul>\n")
    }

    // AI：行内链接目标同样要求括号平衡。
    @TestCase
    public func aiInlineLinkUnbalancedParens(): Unit {
        assertRendering("inlineUnbalanced", "[a](b(c)", "<p>[a](b(c)</p>\n")
        assertRendering("inlineBalanced", "[a](b(c))", "<p><a href=\"b(c)\">a</a></p>\n")
        // 目标本身平衡；多出的 ')' 是链接之后的普通文本。
        assertRendering("inlineClosingOnly", "[a](b))", "<p><a href=\"b\">a</a>)</p>\n")
    }

    // AI：块引用内仅定义段落同样不能被列表打断。
    @TestCase
    public func aiDefinitionInBlockQuote(): Unit {
        assertRendering("quoteDefinition", "> [foo]: /url\n> 2. a\n\n> [foo]",
            "<blockquote>\n<p>2. a</p>\n</blockquote>\n<blockquote>\n<p><a href=\"/url\">foo</a></p>\n</blockquote>\n")
    }
}

func assertRendering(name: String, source: String, expected: String): Unit {
    let actual = HtmlRenderer.builder().build().render(Parser.builder().build().parse(source))
    if (actual != expected) {
        println("FAIL ${name}: expected [${escape(expected)}] but was [${escape(actual)}]")
    }
    @Expect(expected, actual)
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}
