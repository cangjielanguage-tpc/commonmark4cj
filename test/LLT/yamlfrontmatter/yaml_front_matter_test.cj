// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.yamlfrontmatter.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

let TestNodeType: NodeType = "TestNode"

class TestNode <: CustomNode {
    public func getNodeType(): NodeType {
        return TestNodeType
    }
}

@Test
public class YamlFrontMatterDataTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([YamlFrontMatterExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func simpleValue(): Unit {
        let input = "---\nhello: world\n...\n\ngreat"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals("hello", data.keys().toArray()[0])
        assertEquals(ArrayList<String>(["world"]), data["hello"])

        assertRendering(input, rendered)
    }

    @TestCase
    public func emptyValue(): Unit {
        let input = "---\nkey:\n---\n\ngreat"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals("key", data.keys().toArray()[0])
        assertEquals(0, data["key"].size)

        assertRendering(input, rendered)
    }

    @TestCase
    public func listValues(): Unit {
        let input = "---\nlist:\n  - value1\n  - value2\n...\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals(2, data["list"].size)
        assertEquals("value1", data["list"][0])
        assertEquals("value2", data["list"][1])

        assertRendering(input, rendered)
    }

    @TestCase
    public func literalValue1(): Unit {
        let input = "---\nliteral: |\n  hello markdown!\n  literal thing...\n---\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals(1, data["literal"].size)
        assertEquals("hello markdown!\nliteral thing...", data["literal"][0])

        assertRendering(input, rendered)
    }

    @TestCase
    public func literalValue2(): Unit {
        let input = "---\nliteral: |\n  - hello markdown!\n---\n\ngreat\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals(1, data["literal"].size)
        assertEquals("- hello markdown!", data["literal"][0])

        assertRendering(input, rendered)
    }

    @TestCase
    public func complexValues(): Unit {
        let input = "---\n" +
            "simple: value\n" +
            "literal: |\n" +
            "  hello markdown!\n" +
            "\n" +
            "  literal literal\n" +
            "list:\n" +
            "    - value1\n" +
            "    - value2\n" +
            "---\n" +
            "great\n"
        let rendered = "<p>great</p>\n"

        let data = getFrontMatterData(input)

        assertEquals(3, data.size)
        assertEquals(ArrayList<String>(["value"]), data["simple"])
        assertEquals(ArrayList<String>(["hello markdown!\n\nliteral literal"]), data["literal"])
        assertEquals(ArrayList<String>(["value1", "value2"]), data["list"])

        assertRendering(input, rendered)
    }

    @TestCase
    public func empty(): Unit {
        let input = "---\n---\ntest\n"
        let rendered = "<p>test</p>\n"

        let data = getFrontMatterData(input)

        assertTrue(data.isEmpty())

        assertRendering(input, rendered)
    }

    @TestCase
    public func yamlInParagraph(): Unit {
        let input = "# hello\n\nhello markdown world!\n---\nhello: world\n---\n"
        let rendered = "<h1>hello</h1>\n<h2>hello markdown world!</h2>\n<h2>hello: world</h2>\n"

        let data = getFrontMatterData(input)

        assertTrue(data.isEmpty())

        assertRendering(input, rendered)
    }

    @TestCase
    public func yamlOnSecondLine(): Unit {
        let input = "hello\n\n---\nhello: world\n---\n"
        let rendered = "<p>hello</p>\n<hr />\n<h2>hello: world</h2>\n"

        let data = getFrontMatterData(input)

        assertTrue(data.isEmpty())

        assertRendering(input, rendered)
    }

    @TestCase
    public func nonMatchedStartTag(): Unit {
        let input = "----\ntest\n"
        let rendered = "<hr />\n<p>test</p>\n"

        let data = getFrontMatterData(input)

        assertTrue(data.isEmpty())

        assertRendering(input, rendered)
    }

    @TestCase
    public func inList(): Unit {
        let input = "* ---\n  ---\ntest\n"
        let rendered = "<ul>\n<li>\n<hr />\n<hr />\n</li>\n</ul>\n<p>test</p>\n"

        let data = getFrontMatterData(input)

        assertTrue(data.isEmpty())

        assertRendering(input, rendered)
    }

    @TestCase
    public func visitorIgnoresOtherCustomNodes(): Unit {
        let input = "---\nhello: world\n---\n"

        let visitor = YamlFrontMatterVisitor()
        let document = PARSER.parse(input)
        document.appendChild(TestNode())
        document.accept(visitor)

        let data = visitor.getData()
        assertEquals(1, data.size)
        assertEquals(ArrayList<String>(["world"]), data["hello"])
    }

    @TestCase
    public func nodesCanBeModified(): Unit {
        let input = "---\nhello: world\n---\n"

        let document = PARSER.parse(input)
        let block = document.getFirstChild()() as YamlFrontMatterBlock
        let node = block().getFirstChild()() as YamlFrontMatterNode
        node().setKey("see")
        node().setValues(ArrayList<String>(["you"]))

        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        let data = visitor.getData()
        assertEquals(1, data.size)
        assertEquals(ArrayList<String>(["you"]), data["see"])
    }

    @TestCase
    public func dotInKeys(): Unit {
        let input = "---\nms.author: author\n---\n"

        let data = getFrontMatterData(input)

        assertEquals(1, data.size)
        assertEquals(ArrayList<String>(["author"]), data["ms.author"])
    }

    @TestCase
    public func dataPreservesKeyOrder(): Unit {
        let input = "---\nzeta: 1\nalpha: 2\nmiddle: 3\n---\n"

        let data = getFrontMatterData(input)

        let keys = ArrayList<String>()
        for ((key, _) in data) {
            keys.add(key)
        }
        assertEquals(3, keys.size)
        assertEquals("zeta", keys[0])
        assertEquals("alpha", keys[1])
        assertEquals("middle", keys[2])
    }

    @TestCase
    public func singleQuotedLiterals(): Unit {
        let input = "---\nstring: 'It''s me'\nlist:\n  - 'I''m here'\n---\n"

        let data = getFrontMatterData(input)

        assertEquals(2, data.size)
        assertEquals("It's me", data["string"][0])
        assertEquals("I'm here", data["list"][0])
    }

    @TestCase
    public func doubleQuotedLiteral(): Unit {
        let input = "---\nstring: \"backslash: \\\\ quote: \\\"\"\nlist:\n  - \"hey\"\n---\n"

        let data = getFrontMatterData(input)

        assertEquals(2, data.size)
        assertEquals("backslash: \\ quote: \"", data["string"][0])
        assertEquals("hey", data["list"][0])
    }

    @TestCase
    public func contentNodesNotPresent(): Unit {
        let input = "---" + "\nhello: world" + "\n..." + "\n" + "\ngreat"

        let content = getFrontMatterContent(input)

        assertTrue(content.isEmpty())
    }

    @TestCase
    public func frontMatterPresent(): Unit {
        let input = "---" + "\nhello: world" + "\n..." + "\n" + "\ngreat"

        let document = PARSER.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        assertFalse(visitor.getData().isEmpty())
        assertTrue(visitor.isFrontMatterPresent())
    }

    @TestCase
    public func frontMatterNotPresent(): Unit {
        let input = "great!"

        let document = PARSER.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        assertTrue(visitor.getData().isEmpty())
        assertFalse(visitor.isFrontMatterPresent())
    }

    private func getFrontMatterContent(input: String): String {
        return YamlFrontMatterVisitor.readRawContent(PARSER.parse(input))
    }

    private func getFrontMatterData(input: String): Map<String, ArrayList<String>> {
        return YamlFrontMatterVisitor.readData(PARSER.parse(input))
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}

@Test
public class YamlFrontMatterRawContentTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([
        YamlFrontMatterExtension.createWithParser(RawContentParserFactory())
    ])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func frontMatterAsRawContent(): Unit {
        let input = "---" + "\n  first: foo" + "\n  second: bar" + "\n..." + "\n" + "\ngreat"
        let rendered = "<p>great</p>\n"

        let content = getFrontMatterContent(input)

        assertEquals("  first: foo\n" + "  second: bar\n", content)
        assertRendering(input, rendered)
    }

    @TestCase
    public func indentedDashesDoNotTerminateFrontMatter(): Unit {
        let input = "---" +
            "\n  first: foo" +
            "\n  second: |" +
            "\n    ---" +
            "\n  third: bar" +
            "\n..." +
            "\n" +
            "\ngreat"
        let rendered = "<p>great</p>\n"

        let content = getFrontMatterContent(input)

        assertEquals("  first: foo\n" + "  second: |\n" + "    ---\n" + "  third: bar\n", content)
        assertRendering(input, rendered)
    }

    @TestCase
    public func contentNodeCanBeModified(): Unit {
        let input = "---" + "\nhello: world" + "\n---" + "\n"

        let document = PARSER.parse(input)
        let block = document.getFirstChild()() as YamlFrontMatterBlock
        let contentNode = block().getFirstChild()() as YamlFrontMatterRawContent

        contentNode().setContent("see: you\n")

        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        assertTrue(visitor.isFrontMatterPresent())
        assertEquals("see: you\n", visitor.getRawContent())
    }

    @TestCase
    public func dataNodesNotPresent(): Unit {
        let input = "---" + "\nhello: world" + "\n..." + "\n" + "\ngreat"

        let data = YamlFrontMatterVisitor.readData(PARSER.parse(input))

        assertTrue(data.isEmpty())
    }

    @TestCase
    public func frontMatterPresent(): Unit {
        let input = "---" + "\nhello: world" + "\n..." + "\n" + "\ngreat"

        let document = PARSER.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        assertFalse(visitor.getRawContent().isEmpty())
        assertTrue(visitor.isFrontMatterPresent())
    }

    @TestCase
    public func frontMatterNotPresent(): Unit {
        let input = "great!"

        let document = PARSER.parse(input)
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)

        assertTrue(visitor.getRawContent().isEmpty())
        assertFalse(visitor.isFrontMatterPresent())
    }

    private func getFrontMatterContent(input: String): String {
        return YamlFrontMatterVisitor.readRawContent(PARSER.parse(input))
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}

@Test
public class YamlFrontMatterCustomParserTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([
        YamlFrontMatterExtension.createWithParser(CustomParserFactory())
    ])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func separatorCanBePartOfRawContent(): Unit {
        let input = "---" + "\nstring: '" + "\n---" + "\n'" + "\n..." + "\n" + "\ngreat"
        let rendered = "<p>great</p>\n"

        let content = YamlFrontMatterVisitor.readRawContent(PARSER.parse(input))

        assertEquals("string: '\n" + "---\n" + "'\n", content)
        assertEquals(rendered, RENDERER.render(PARSER.parse(input)))
    }
}

class CustomParser <: FrontMatterParser {
    private let content: StringBuilder = StringBuilder()
    private var separatorAsContent: Bool = false

    public func onNextLine(block: YamlFrontMatterBlock, line: SourceLine): Unit {
        content.append(line.getContent())
        content.append("\n")
    }

    public func onEndingSeparator(block: YamlFrontMatterBlock, separator: SourceLine): SeparatorRole {
        if (!separatorAsContent) {
            content.append(separator.getContent())
            content.append("\n")
            separatorAsContent = true
            return SeparatorRole.CONTENT
        } else {
            block.appendChild(YamlFrontMatterRawContent(content.toString()))
            return SeparatorRole.BLOCK_END
        }
    }
}

class CustomParserFactory <: FrontMatterParserFactory {
    public func create(): FrontMatterParser {
        return CustomParser()
    }
}

@Test
public class YamlFrontMatterMarkdownRendererDataTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([YamlFrontMatterExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func testRoundTripSimple(): Unit {
        assertRoundTrip("---\ntitle: My Document\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripEmptyValue(): Unit {
        assertRoundTrip("---\nkey:\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripMultipleKeys(): Unit {
        assertRoundTrip("---\ntitle: My Document\nauthor: John Doe\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripListValues(): Unit {
        assertRoundTrip("---\ntags:\n  - java\n  - markdown\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripLiteralBlock(): Unit {
        assertRoundTrip("---\ndescription: |\n  first line\n  second line\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripLiteralBlockDropsTrailingBlankLines(): Unit {
        // 对齐 Java String.split 丢弃尾部空串的语义：字面量块末尾的空行在回写时不会输出。
        let input = "---\ndescription: |\n  first line\n\n\n---\n\nMarkdown content\n"
        let expected = "---\ndescription: |\n  first line\n---\n\nMarkdown content\n"

        assertEquals(expected, RENDERER.render(PARSER.parse(input)))
    }

    @TestCase
    public func testRoundTripSingleQuotedValue(): Unit {
        assertRoundTrip("---\nkey: 'value with ''single quotes'''\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripDoubleQuotedValue(): Unit {
        // We don't know what the original escape character was and the markdown renderer always uses
        // single quotes, hence this technically doesn't round-trip.
        let input = "---\nkey: \"value with \\\"double quotes\\\"\"\n---\n\nMarkdown content\n"
        let expected = "---\nkey: 'value with \"double quotes\"'\n---\n\nMarkdown content\n"
        assertEquals(expected, RENDERER.render(PARSER.parse(input)))
    }

    @TestCase
    public func testRoundTripFlowList(): Unit {
        assertRoundTrip("---\ntags: [java, markdown]\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripFlowMapping(): Unit {
        assertRoundTrip("---\ndata: {key: value}\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testRoundTripEmptyFrontmatter(): Unit {
        assertRoundTrip("---\n---\n\nMarkdown content\n")
    }

    @TestCase
    public func testProgrammaticallyBuilt(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("title", ArrayList<String>(["My Document"]))
            ])
        )

        assertEquals("---\ntitle: My Document\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueWithColonSpace(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["value with a: colon inside"]))
            ])
        )

        assertEquals("---\nkey: 'value with a: colon inside'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueWithColonNoSpace(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("time", ArrayList<String>(["12:30:00"]))
            ])
        )

        assertEquals("---\ntime: 12:30:00\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithDash(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["- not a list"]))
            ])
        )

        assertEquals("---\nkey: '- not a list'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithUnmatchedBracket(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["[broken"]))
            ])
        )

        assertEquals("---\nkey: '[broken'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithMatchedBrackets(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("flowList", ArrayList<String>(["[1, 2, 3]"]))
            ])
        )

        assertEquals("---\nflowList: [1, 2, 3]\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithUnmatchedBrace(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["{broken"]))
            ])
        )

        assertEquals("---\nkey: '{broken'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithMatchedBraces(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("flowMapping", ArrayList<String>(["{key: val}"]))
            ])
        )

        assertEquals("---\nflowMapping: {key: val}\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueContainingHashComment(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["value # not a comment"]))
            ])
        )

        assertEquals("---\nkey: 'value # not a comment'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueContainingApostrophe(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["it's a test"]))
            ])
        )

        assertEquals("---\nkey: 'it''s a test'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testEmptyStringValue(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("empty", ArrayList<String>([""]))
            ])
        )

        assertEquals("---\nempty: ''\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    @TestCase
    public func testValueStartingWithDoubleQuote(): Unit {
        let doc = buildDocumentWithFrontMatter(
            ArrayList<YamlFrontMatterNode>([
                YamlFrontMatterNode("key", ArrayList<String>(["\"quotes within value\""]))
            ])
        )

        assertEquals("---\nkey: '\"quotes within value\"'\n---\n\nMarkdown content\n", RENDERER.render(doc))
    }

    private func buildDocumentWithFrontMatter(frontMatterNodes: ArrayList<YamlFrontMatterNode>): Document {
        let doc = Document()

        let frontmatter = YamlFrontMatterBlock()
        for (node in frontMatterNodes) {
            frontmatter.appendChild(node)
        }
        doc.appendChild(frontmatter)

        let para = Paragraph()
        para.appendChild(Text("Markdown content"))
        doc.appendChild(para)

        return doc
    }

    private func assertRoundTrip(input: String): Unit {
        assertEquals(input, RENDERER.render(PARSER.parse(input)))
    }
}

@Test
public class YamlFrontMatterMarkdownRendererRawContentTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([
        YamlFrontMatterExtension.createWithParser(RawContentParserFactory())
    ])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func testRoundTripSimple(): Unit {
        assertEquals("---\ntitle: My Document\n---\n\nMarkdown content\n",
            RENDERER.render(PARSER.parse("---\ntitle: My Document\n---\n\nMarkdown content\n")))
    }

    @TestCase
    public func testAppendMissingTrailingNewline(): Unit {
        let input = "---" + "\nhello: world" + "\n---" + "\n\ngreat"

        let document = PARSER.parse(input)
        let block = document.getFirstChild()() as YamlFrontMatterBlock
        let contentNode = block().getFirstChild()() as YamlFrontMatterRawContent

        contentNode().setContent("see: you    ")

        assertEquals("---" + "\nsee: you    " + "\n---" + "\n\ngreat\n", RENDERER.render(document))
    }
}
