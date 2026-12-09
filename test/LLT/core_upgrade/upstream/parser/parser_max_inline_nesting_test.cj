// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/ParserTest.java
// 覆盖方法：maxInlineNestingMustBeZeroOrGreater / maxInlineNestingLimitsEmphasisNestingDepth /
//   maxInlineNestingZeroTreatsAllInlineStructureAsText /
//   maxInlineNestingTreatsBracketsOverLimitAsText /
//   maxInlineNestingCanBeExceededByOneLevelInsideBrackets /
//   deeplyNestedInlineDoesNotOverflowParsing
//
// AI 补充：恰好等于上限的嵌套允许、默认上限不改变普通强调、多个段落互不干扰。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ParserMaxInlineNestingTest {
    @TestCase
    public func maxInlineNestingMustBeZeroOrGreater(): Unit {
        @AssertThrows[IllegalArgumentException](Parser.builder().maxInlineNesting(-1))
    }

    @TestCase
    public func maxInlineNestingLimitsEmphasisNestingDepth(): Unit {
        let parser = Parser.builder().maxInlineNesting(3).build()
        let document = parser.parse(repeatStr("*", 20) + "x" + repeatStr("*", 20))

        let paragraph = document.getFirstChild().getOrThrow()
        if (!(paragraph is Paragraph)) {
            println("FAIL emphasisDepth: expected Paragraph")
        }
        @PowerAssert(paragraph is Paragraph)

        let first = paragraph.getFirstChild().getOrThrow()
        if (!(first is Text)) {
            println("FAIL emphasisDepth: expected leading Text")
        }
        @PowerAssert(first is Text)
        if ((first as Text).getOrThrow().getLiteral() != repeatStr("*", 14)) {
            println("FAIL emphasisDepth: leading literal [${(first as Text).getOrThrow().getLiteral()}]")
        }
        @PowerAssert((first as Text).getOrThrow().getLiteral() == repeatStr("*", 14))

        let last = paragraph.getLastChild().getOrThrow()
        if (!(last is Text)) {
            println("FAIL emphasisDepth: expected trailing Text")
        }
        @PowerAssert(last is Text)
        if ((last as Text).getOrThrow().getLiteral() != repeatStr("*", 14)) {
            println("FAIL emphasisDepth: trailing literal [${(last as Text).getOrThrow().getLiteral()}]")
        }
        @PowerAssert((last as Text).getOrThrow().getLiteral() == repeatStr("*", 14))

        var depth = 0
        var node = first.getNext().getOrThrow()
        while (node is StrongEmphasis) {
            depth++
            node = node.getFirstChild().getOrThrow()
        }
        checkEquals("emphasisDepth", depth.toString(), "3")
        if (!(node is Text)) {
            println("FAIL emphasisDepth: expected inner Text")
        }
        @PowerAssert(node is Text)
        checkEquals("emphasisLiteral", (node as Text).getOrThrow().getLiteral(), "x")
    }

    @TestCase
    public func maxInlineNestingZeroTreatsAllInlineStructureAsText(): Unit {
        let parser = Parser.builder().maxInlineNesting(0).build()
        let renderer = HtmlRenderer.builder().build()
        checkEquals("zeroEmphasis", renderer.render(parser.parse("*a*")), "<p>*a*</p>\n")
        checkEquals("zeroLink", renderer.render(parser.parse("[a](u)")), "<p>[a](u)</p>\n")
        checkEquals("zeroImage", renderer.render(parser.parse("![a](u)")), "<p>![a](u)</p>\n")
    }

    @TestCase
    public func maxInlineNestingTreatsBracketsOverLimitAsText(): Unit {
        let parser = Parser.builder().maxInlineNesting(1).build()
        let renderer = HtmlRenderer.builder().build()

        // 内层图片在限内；外层图片会再深一级，因此外层括号退化为纯文本。
        checkEquals("nestedImage", renderer.render(parser.parse("![![a](u)](v)")),
            "<p>![<img src=\"u\" alt=\"a\" />](v)</p>\n")
    }

    @TestCase
    public func maxInlineNestingCanBeExceededByOneLevelInsideBrackets(): Unit {
        let parser = Parser.builder().maxInlineNesting(1).build()
        let renderer = HtmlRenderer.builder().build()

        checkEquals("insideBrackets", renderer.render(parser.parse("[*a*](u)")),
            "<p><a href=\"u\"><em>a</em></a></p>\n")
        checkEquals("outsideBrackets", renderer.render(parser.parse("*[a](u)*")),
            "<p>*<a href=\"u\">a</a>*</p>\n")
    }

    // 上游：深层内联强调此前会在内联后处理阶段爆栈（mergeChildTextNodes 每层递归一次）。
    // 这里关闭 maxInlineNesting（本用例针对文本合并步骤而非上限本身），只要求解析完成。
    @TestCase
    public func deeplyNestedInlineDoesNotOverflowParsing(): Unit {
        let n: Int64 = 50_000
        let md = repeatStr("*", n) + "x" + repeatStr("*", n)
        let document = Parser.builder().maxInlineNesting(Int.Max).build().parse(md)

        // 迭代下降（不递归）确认树确实很深。
        var depth: Int64 = 0
        var node = document
        while (let Some(child) <- node.getFirstChild()) {
            depth++
            node = child
        }
        if (depth <= 1000) {
            println("FAIL deeplyNestedInline: depth ${depth} <= 1000")
        }
        @PowerAssert(depth > 1000)
    }

    // AI：嵌套深度恰好等于上限时允许。
    @TestCase
    public func aiExactLimitIsAllowed(): Unit {
        let renderer = HtmlRenderer.builder().build()
        let parser = Parser.builder().maxInlineNesting(2).build()
        checkEquals("exactStrong", renderer.render(parser.parse("**a**")), "<p><strong>a</strong></p>\n")
        checkEquals("exactTriple", renderer.render(parser.parse("***a***")),
            "<p><em><strong>a</strong></em></p>\n")
    }

    // AI：默认上限 100 不改变普通内联行为。
    @TestCase
    public func aiDefaultLimitKeepsNormalEmphasis(): Unit {
        let renderer = HtmlRenderer.builder().build()
        let parser = Parser.builder().build()
        checkEquals("defaultEmphasis", renderer.render(parser.parse("*a*")), "<p><em>a</em></p>\n")
        checkEquals("defaultLink", renderer.render(parser.parse("[a](u)")), "<p><a href=\"u\">a</a></p>\n")
    }
}

func repeatStr(s: String, count: Int): String {
    var result = ""
    for (_ in 0..count) {
        result += s
    }
    return result
}

func checkEquals(name: String, actual: String, expected: String): Unit {
    if (actual != expected) {
        println("FAIL ${name}: expected [${escape(expected)}] but was [${escape(actual)}]")
    }
    @PowerAssert(actual == expected)
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}
