// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.commonmark.*
import commonmark4cj.strikethrough.*
import commonmark4cj.table.*
import std.collection.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class MarkdownRendererTest {
    @TestCase
    public func leafBlocks(): Unit {
        check("___\n", "___\n")
        check("foo\n\nbar\n", "foo\n\nbar\n")
        check("# foo\n", "# foo\n")
        check("### foo\n", "### foo\n")
        check("Foo\nbar\n===\n", "Foo\nbar\n===\n")
        check("    hi\n    code\n", "    hi\n    code\n")
        check("```\ntest\n```\n", "```\ntest\n```\n")
        check("```info\ntest\n```\n", "```info\ntest\n```\n")
        check("<div>test</div>\n", "<div>test</div>\n")
    }

    @TestCase
    public func containerBlocks(): Unit {
        check("> foo\n> bar\n", "> foo\n> bar\n")
        check("* foo\n* bar\n", "* foo\n* bar\n")
        check("1. foo\n2. bar\n", "1. foo\n2. bar\n")
    }

    @TestCase
    public func inlines(): Unit {
        check("*foo* **bar**\n", "*foo* **bar**\n")
        check("[foo](/url \"title\")\n", "[foo](/url \"title\")\n")
        check("![alt](/img)\n", "![alt](/img)\n")
        check("`code`\n", "`code`\n")
        check("foo\\*bar\n", "foo\\*bar\n")
        check("a  \nb\n", "a  \nb\n")
    }

    @TestCase
    public func extensions(): Unit {
        checkWithExtensions("~~foo~~\n", "~~foo~~\n", [StrikethroughExtension.create()])
        checkWithExtensions("| a | b |\n| --- | --- |\n| c | d |\n", "|a|b|\n|---|---|\n|c|d|\n",
            [TablesExtension.create()])
        checkWithExtensions("| a | b |\n| :-- | --: |\n| c | d |\n", "|a|b|\n|:---|---:|\n|c|d|\n",
            [TablesExtension.create()])
    }
}

func checkWithExtensions(source: String, expected: String, extensions: Array<Extension>): Unit {
    let extensionList: ArrayList<Extension> = ArrayList<Extension>(extensions)
    let parser: Parser = Parser.builder().extensions(extensionList).build()
    let document: Node = parser.parse(source)
    let actual: String = MarkdownRenderer.builder().extensions(extensionList).build().render(document)
    assertEquals(source, expected, actual)
}

func render(markdown: String): String {
    let parser: Parser = Parser.builder().build()
    let document: Node = parser.parse(markdown)
    return MarkdownRenderer.builder().build().render(document)
}

func check(source: String, expected: String): Unit {
    let actual: String = render(source)
    assertEquals(source, expected, actual)
}
