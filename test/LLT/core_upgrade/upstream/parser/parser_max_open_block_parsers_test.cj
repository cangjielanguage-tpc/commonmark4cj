// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/ParserTest.java
// 覆盖方法：maxOpenBlockParsersMustBeZeroOrGreater / maxOpenBlockParsersIsOptIn /
//   maxOpenBlockParsersPreservesSevenLogicalListLevelsAtSeventeenBlocks /
//   maxOpenBlockParsersPreservesEightLogicalListLevelsAtSeventeenBlocks /
//   maxOpenBlockParsersDegradesTheNinthLogicalListLevelToPlainText /
//   maxOpenBlockParsersAlsoLimitsMixedListAndBlockQuoteNesting
//
// AI 补充：maxOpenBlockParsers(0) 完全禁用新块起始、超大上限等价于默认行为。

import commonmark4cj.commonmark.*
import std.core.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ParserMaxOpenBlockParsersTest {
    @TestCase
    public func maxOpenBlockParsersMustBeZeroOrGreater(): Unit {
        @AssertThrows[IllegalArgumentException](Parser.builder().maxOpenBlockParsers(-1))
    }

    @TestCase
    public func maxOpenBlockParsersIsOptIn(): Unit {
        let parser = Parser.builder().build()
        let document = parser.parse(alternatingNestedList(9))
        checkEquals("isOptIn", renderText(deepestStructuredParagraph(document, 9)), "level9")
    }

    @TestCase
    public func maxOpenBlockParsersPreservesSevenLogicalListLevelsAtSeventeenBlocks(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()
        let document = parser.parse(alternatingNestedList(7))
        checkEquals("sevenLevels", renderText(deepestStructuredParagraph(document, 7)), "level7")
    }

    @TestCase
    public func maxOpenBlockParsersPreservesEightLogicalListLevelsAtSeventeenBlocks(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()
        let document = parser.parse(alternatingNestedList(8))
        checkEquals("eightLevels", renderText(deepestStructuredParagraph(document, 8)), "level8")
    }

    @TestCase
    public func maxOpenBlockParsersDegradesTheNinthLogicalListLevelToPlainText(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(17).build()
        let document = parser.parse(alternatingNestedList(9))
        let deepestParagraph = deepestStructuredParagraph(document, 8)
        checkEquals("ninthDegraded", renderText(deepestParagraph), "level8\n\\- level9")
        if (deepestParagraph.getNext().isSome()) {
            println("FAIL ninthDegraded: expected no next sibling")
        }
        @PowerAssert(!(deepestParagraph.getNext().isSome()))
    }

    @TestCase
    public func maxOpenBlockParsersAlsoLimitsMixedListAndBlockQuoteNesting(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(5).build()
        let document = parser.parse("- level1\n  > level2\n  > > level3\n  > > > level4")

        let listBlockOpt = document.getFirstChild()
        let listBlock = listBlockOpt.getOrThrow()
        if (!(listBlock is ListBlock)) {
            println("FAIL mixed: expected BulletList as first child")
        }
        @PowerAssert(listBlock is ListBlock)
        let listItem = listBlock.getFirstChild().getOrThrow()
        let blockQuote1 = listItem.getLastChild().getOrThrow()
        if (!(blockQuote1 is BlockQuote)) {
            println("FAIL mixed: expected BlockQuote at level 2")
        }
        @PowerAssert(blockQuote1 is BlockQuote)
        let blockQuote2 = blockQuote1.getLastChild().getOrThrow()
        if (!(blockQuote2 is BlockQuote)) {
            println("FAIL mixed: expected BlockQuote at level 3")
        }
        @PowerAssert(blockQuote2 is BlockQuote)
        let deepestParagraph = blockQuote2.getLastChild().getOrThrow()
        if (!(deepestParagraph is Paragraph)) {
            println("FAIL mixed: expected Paragraph at level 4")
        }
        @PowerAssert(deepestParagraph is Paragraph)
        checkEquals("mixedText", renderText(deepestParagraph), "level3\n\\> level4")
        if (deepestParagraph.getNext().isSome()) {
            println("FAIL mixedText: expected no next sibling")
        }
        @PowerAssert(!(deepestParagraph.getNext().isSome()))
    }

    // AI：上限为 0 时所有新块起始都退化为段落文本。
    @TestCase
    public func aiZeroDisablesBlockStarts(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(0).build()
        let document = parser.parse("- a\n\n# h")
        let html = HtmlRenderer.builder().build().render(document)
        checkEquals("zeroHtml", html, "<p>- a</p>\n<p># h</p>\n")
    }

    // AI：超大上限不应影响默认行为。
    @TestCase
    public func aiHugeLimitPreservesNineLevels(): Unit {
        let parser = Parser.builder().maxOpenBlockParsers(1000).build()
        let document = parser.parse(alternatingNestedList(9))
        checkEquals("hugeLimit", renderText(deepestStructuredParagraph(document, 9)), "level9")
    }
}

func alternatingNestedList(levels: Int): String {
    var indent = 0
    var result = ""
    for (level in 1..=levels) {
        let ordered = level % 2 == 0
        let marker = if (ordered) { "1. " } else { "- " }
        if (level > 1) {
            result += "\n"
        }
        result += spaces(indent) + marker + "level" + level.toString()
        indent += marker.size
    }
    return result
}

func spaces(count: Int): String {
    var s = ""
    for (_ in 0..count) {
        s += " "
    }
    return s
}

func deepestStructuredParagraph(document: Node, levels: Int): Node {
    var node = document.getFirstChild().getOrThrow()
    for (level in 1..=levels) {
        if (!(node is ListBlock)) {
            println("FAIL deepest: level ${level} is not a list")
            @PowerAssert(node is ListBlock)
            return document
        }
        let listItem = node.getFirstChild().getOrThrow()
        if (level == levels) {
            let paragraph = listItem.getFirstChild().getOrThrow()
            if (!(paragraph is Paragraph)) {
                println("FAIL deepest: level ${level} child is not a paragraph")
            }
            @PowerAssert(paragraph is Paragraph)
            return paragraph
        }
        node = listItem.getLastChild().getOrThrow()
    }
    return document
}

func renderText(node: Node): String {
    return MarkdownRenderer.builder().build().render(node).trimAscii()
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
