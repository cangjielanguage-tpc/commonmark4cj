// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-footnotes/src/test/java/org/commonmark/ext/footnotes/FootnotesTest.java

import commonmark4cj.footnotes.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

func findNodesBy(parent: Node, check: (Node) -> Bool): ArrayList<Node> {
    let nodes = ArrayList<Node>()
    var node = parent.getFirstChild()
    while (let Some(v) <- node) {
        if (check(v)) {
            nodes.add(v)
        }
        nodes.add(all: findNodesBy(v, check))
        node = v.getNext()
    }
    return nodes
}

func findFirstNodeBy(parent: Node, check: (Node) -> Bool): ?Node {
    let nodes = findNodesBy(parent, check)
    if (nodes.size == 0) {
        return None
    }
    return nodes[0]
}

func findDef(parent: Node): ?FootnoteDefinition {
    let node = findFirstNodeBy(parent, { n: Node => n is FootnoteDefinition })
    if (let Some(v) <- node) {
        return (v as FootnoteDefinition).getOrThrow()
    }
    return None
}

func findAllDefs(parent: Node): ArrayList<FootnoteDefinition> {
    let result = ArrayList<FootnoteDefinition>()
    for (node in findNodesBy(parent, { n: Node => n is FootnoteDefinition })) {
        result.add((node as FootnoteDefinition).getOrThrow())
    }
    return result
}

func findRef(parent: Node): ?FootnoteReference {
    let node = findFirstNodeBy(parent, { n: Node => n is FootnoteReference })
    if (let Some(v) <- node) {
        return (v as FootnoteReference).getOrThrow()
    }
    return None
}

func findInline(parent: Node): ?InlineFootnote {
    let node = findFirstNodeBy(parent, { n: Node => n is InlineFootnote })
    if (let Some(v) <- node) {
        return (v as InlineFootnote).getOrThrow()
    }
    return None
}

func findLinkRefDef(parent: Node): ?LinkReferenceDefinition {
    let node = findFirstNodeBy(parent, { n: Node => n is LinkReferenceDefinition })
    if (let Some(v) <- node) {
        return (v as LinkReferenceDefinition).getOrThrow()
    }
    return None
}

func findParagraph(parent: Node): ?Paragraph {
    let node = findFirstNodeBy(parent, { n: Node => n is Paragraph })
    if (let Some(v) <- node) {
        return (v as Paragraph).getOrThrow()
    }
    return None
}

func findHeading(parent: Node): ?Heading {
    let node = findFirstNodeBy(parent, { n: Node => n is Heading })
    if (let Some(v) <- node) {
        return (v as Heading).getOrThrow()
    }
    return None
}

func findEmphasis(parent: Node): ?Emphasis {
    let node = findFirstNodeBy(parent, { n: Node => n is Emphasis })
    if (let Some(v) <- node) {
        return (v as Emphasis).getOrThrow()
    }
    return None
}

func assertText(expected: String, node: ?Node): Unit {
    let text = (node.getOrThrow() as Text).getOrThrow()
    assertEquals(expected, text.getLiteral())
}

@Test
public class FootnotesTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([FootnotesExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func testDefBlockStart(): Unit {
        for (s in ["1", "a", "^", "*", "\\a", "🙂", "&0"]) {
            let doc = PARSER.parse("[^${s}]: footnote\n")
            let def = findDef(doc).getOrThrow()
            assertEquals(s, def.getLabel())
        }

        for (s in ["", " ", "a b", "]", "\r", "\n", "\t"]) {
            let input = "[^${s}]: footnote\n"
            let doc = PARSER.parse(input)
            assertTrue(findDef(doc).isNone())
        }
    }

    @TestCase
    public func testDefLabelTrimControlChars(): Unit {
        // Java String.trim() strips leading/trailing chars <= U+0020, so a control character
        // before the label is ignored during normalization.
        let doc = PARSER.parse("[^\u{0001}foo]: note\n\n[^foo]\n")
        let def = findDef(doc).getOrThrow()
        assertEquals("\u{0001}foo", def.getLabel())
        let ref = findRef(doc).getOrThrow()
        assertEquals("foo", ref.getLabel())
    }

    @TestCase
    public func testDefBlockStartInterrupts(): Unit {
        // This is different from a link reference definition, which can only be at the start of
        // paragraphs.
        let doc = PARSER.parse("test\n[^1]: footnote\n")
        let paragraph = findParagraph(doc).getOrThrow()
        let def = findDef(doc).getOrThrow()
        assertText("test", paragraph.getLastChild())
        assertEquals("1", def.getLabel())
    }

    @TestCase
    public func testDefBlockStartIndented(): Unit {
        let doc1 = PARSER.parse("   [^1]: footnote\n")
        assertEquals("1", findDef(doc1).getOrThrow().getLabel())
        let doc2 = PARSER.parse("    [^1]: footnote\n")
        assertTrue(findDef(doc2).isNone())
    }

    @TestCase
    public func testDefMultiple(): Unit {
        let doc = PARSER.parse("[^1]: foo\n[^2]: bar\n")
        let defs = findAllDefs(doc)
        assertEquals("1", defs[0].getLabel())
        assertEquals("2", defs[1].getLabel())
    }

    @TestCase
    public func testDefBlockStartAfterLinkReferenceDefinition(): Unit {
        let doc = PARSER.parse("[foo]: /url\n[^1]: footnote\n")
        let linkReferenceDef = findLinkRefDef(doc).getOrThrow()
        let footnotesDef = findDef(doc).getOrThrow()
        assertEquals("foo", linkReferenceDef.getLabel().getOrThrow())
        assertEquals("1", footnotesDef.getLabel())
    }

    @TestCase
    public func testDefContainsParagraph(): Unit {
        let doc = PARSER.parse("[^1]: footnote\n")
        let def = findDef(doc).getOrThrow()
        let paragraph = (def.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        assertText("footnote", paragraph.getFirstChild())
    }

    @TestCase
    public func testDefBlockStartSpacesAfterColon(): Unit {
        let doc = PARSER.parse("[^1]:        footnote\n")
        let def = findDef(doc).getOrThrow()
        let paragraph = (def.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        assertText("footnote", paragraph.getFirstChild())
    }

    @TestCase
    public func testDefContainsIndentedCodeBlock(): Unit {
        let doc = PARSER.parse("[^1]:\n        code\n")
        let def = findDef(doc).getOrThrow()
        let codeBlock = (def.getFirstChild().getOrThrow() as IndentedCodeBlock).getOrThrow()
        assertEquals("code\n", codeBlock.getLiteral())
    }

    @TestCase
    public func testDefContainsMultipleLines(): Unit {
        let doc = PARSER.parse("[^1]: footnote\nstill\n")
        let def = findDef(doc).getOrThrow()
        assertEquals("1", def.getLabel())
        let paragraph = (def.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        assertText("footnote", paragraph.getFirstChild())
        assertText("still", paragraph.getLastChild())
    }

    @TestCase
    public func testDefContainsMultipleParagraphs(): Unit {
        let doc = PARSER.parse("[^1]: footnote p1\n\n    footnote p2\n")
        let def = findDef(doc).getOrThrow()
        assertEquals("1", def.getLabel())
        let p1 = (def.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        assertText("footnote p1", p1.getFirstChild())
        let p2 = (p1.getNext().getOrThrow() as Paragraph).getOrThrow()
        assertText("footnote p2", p2.getFirstChild())
    }

    @TestCase
    public func testDefFollowedByParagraph(): Unit {
        let doc = PARSER.parse("[^1]: footnote\n\nnormal paragraph\n")
        let def = findDef(doc).getOrThrow()
        assertEquals("1", def.getLabel())
        assertText("footnote", def.getFirstChild().getOrThrow().getFirstChild())
        assertText("normal paragraph", def.getNext().getOrThrow().getFirstChild())
    }

    @TestCase
    public func testDefContainsList(): Unit {
        let doc = PARSER.parse("[^1]: - foo\n    - bar\n")
        let def = findDef(doc).getOrThrow()
        assertEquals("1", def.getLabel())
        let list = (def.getFirstChild().getOrThrow() as BulletList).getOrThrow()
        let item1 = (list.getFirstChild().getOrThrow() as ListItem).getOrThrow()
        let item2 = (list.getLastChild().getOrThrow() as ListItem).getOrThrow()
        assertText("foo", item1.getFirstChild().getOrThrow().getFirstChild())
        assertText("bar", item2.getFirstChild().getOrThrow().getFirstChild())
    }

    @TestCase
    public func testDefInterruptedByOthers(): Unit {
        let doc = PARSER.parse("[^1]: footnote\n# Heading\n")
        let def = findDef(doc).getOrThrow()
        let heading = findHeading(doc).getOrThrow()
        assertEquals("1", def.getLabel())
        assertText("Heading", heading.getFirstChild())
    }

    @TestCase
    public func testReference(): Unit {
        let doc = PARSER.parse("Test [^foo]\n\n[^foo]: /url\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("foo", ref.getLabel())
    }

    @TestCase
    public func testReferenceNoDefinition(): Unit {
        let doc = PARSER.parse("Test [^foo]\n")
        assertTrue(findRef(doc).isNone())
    }

    @TestCase
    public func testRefWithEmphasisInside(): Unit {
        // No emphasis inside footnote reference, should just be treated as text
        let doc = PARSER.parse("Test [^*foo*]\n\n[^*foo*]: def\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("*foo*", ref.getLabel())
        assertTrue(ref.getFirstChild().isNone())
        let paragraph = doc.getFirstChild().getOrThrow()
        let text = (paragraph.getFirstChild().getOrThrow() as Text).getOrThrow()
        assertEquals("Test ", text.getLiteral())
        assertTrue(text.getNext().getOrThrow() == ref)
        assertTrue(paragraph.getLastChild().getOrThrow() == ref)
    }

    @TestCase
    public func testRefWithEmphasisAround(): Unit {
        // Emphasis around footnote reference, the * inside needs to be removed from emphasis
        // processing
        let doc = PARSER.parse("Test *abc [^foo*] def*\n\n[^foo*]: def\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("foo*", ref.getLabel())
        assertText("abc ", ref.getPrevious())
        assertText(" def", ref.getNext())
        let em = findEmphasis(doc).getOrThrow()
        assertTrue(ref.getParent().getOrThrow() == em)
    }

    @TestCase
    public func testRefAfterBang(): Unit {
        let doc = PARSER.parse("Test![^foo]\n\n[^foo]: def\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("foo", ref.getLabel())
        let paragraph = doc.getFirstChild().getOrThrow()
        assertText("Test!", paragraph.getFirstChild())
    }

    @TestCase
    public func testRefAsLabelOnly(): Unit {
        // [^bar] is a footnote but [foo] is just text, because full reference links (text `foo`,
        // label `^bar`) don't resolve as footnotes. If `[foo][^bar]` fails to parse as a bracket,
        // `[^bar]` by itself needs to be tried.
        let doc = PARSER.parse("Test [foo][^bar]\n\n[^bar]: footnote\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("bar", ref.getLabel())
        let paragraph = doc.getFirstChild().getOrThrow()
        assertText("Test [foo]", paragraph.getFirstChild())
    }

    @TestCase
    public func testRefWithEmptyLabel(): Unit {
        // [^bar] is a footnote but [] is just text, because collapsed reference links don't resolve
        // as footnotes
        let doc = PARSER.parse("Test [^bar][]\n\n[^bar]: footnote\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("bar", ref.getLabel())
        let paragraph = doc.getFirstChild().getOrThrow()
        assertText("Test ", paragraph.getFirstChild())
        assertText("[]", paragraph.getLastChild())
    }

    @TestCase
    public func testRefWithBracket(): Unit {
        // Not a footnote, [ needs to be escaped
        let doc = PARSER.parse("Test [^f[oo]\n\n[^f[oo]: /url\n")
        assertTrue(findRef(doc).isNone())
    }

    @TestCase
    public func testRefWithBackslash(): Unit {
        let doc = PARSER.parse("[^\\foo]\n\n[^\\foo]: note\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("\\foo", ref.getLabel())
        let def = findDef(doc).getOrThrow()
        assertEquals("\\foo", def.getLabel())
    }

    @TestCase
    public func testPreferInlineLink(): Unit {
        let doc = PARSER.parse("Test [^bar](/url)\n\n[^bar]: footnote\n")
        assertTrue(findRef(doc).isNone())
    }

    @TestCase
    public func testPreferReferenceLink(): Unit {
        // This is tricky because `[^*foo*][foo]` is a valid link already. If `[foo]` was not
        // defined, the first bracket would be a footnote.
        let doc = PARSER.parse("Test [^*foo*][foo]\n\n[^*foo*]: /url\n\n[foo]: /url")
        assertTrue(findRef(doc).isNone())
    }

    @TestCase
    public func testReferenceLinkWithoutDefinition(): Unit {
        // Similar to previous test but there's no definition
        let doc = PARSER.parse("Test [^*foo*][foo]\n\n[^*foo*]: def\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("*foo*", ref.getLabel())
        let paragraph = (doc.getFirstChild().getOrThrow() as Paragraph).getOrThrow()
        assertText("Test ", paragraph.getFirstChild())
        assertText("[foo]", paragraph.getLastChild())
    }

    @TestCase
    public func testFootnoteInLink(): Unit {
        // Expected to behave the same way as a link within a link, see
        // https://spec.commonmark.org/0.31.2/#example-518
        // i.e. the first (inner) link is parsed, which means the outer one becomes plain text, as
        // nesting links is not allowed.
        let doc = PARSER.parse("[link with footnote ref [^1]](https://example.com)\n\n[^1]: footnote\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("1", ref.getLabel())
        let paragraph = doc.getFirstChild().getOrThrow()
        assertText("[link with footnote ref ", paragraph.getFirstChild())
        assertText("](https://example.com)", paragraph.getLastChild())
    }

    @TestCase
    public func testFootnoteWithMarkerInLink(): Unit {
        let doc = PARSER.parse(
            "[link with footnote ref ![^1]](https://example.com)\n\n[^1]: footnote\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals("1", ref.getLabel())
        let paragraph = doc.getFirstChild().getOrThrow()
        assertText("[link with footnote ref !", paragraph.getFirstChild())
        assertText("](https://example.com)", paragraph.getLastChild())
    }

    @TestCase
    public func testInlineFootnote(): Unit {
        let extension = FootnotesExtension.builder().inlineFootnotes(true).build()
        let parser = Parser.builder().extensions(ArrayList<Extension>([extension])).build()

        let doc1 = parser.parse("Test ^[inline footnote]")
        assertText("Test ", doc1.getFirstChild().getOrThrow().getFirstChild())
        let fn1 = findInline(doc1).getOrThrow()
        assertText("inline footnote", fn1.getFirstChild())

        let doc2 = parser.parse("Test \\^[not inline footnote]")
        assertTrue(findInline(doc2).isNone())

        let doc3 = parser.parse("Test ^[not inline footnote")
        assertTrue(findInline(doc3).isNone())
        let t = doc3.getFirstChild().getOrThrow().getFirstChild()
        assertText("Test ^[not inline footnote", t)

        // This is a tricky one because the code span in the link text
        // includes the `]` (and doesn't need to be escaped). Therefore
        // inline footnote parsing has to do full link text parsing/inline parsing.
        // https://spec.commonmark.org/0.31.2/#link-text
        let doc4 = parser.parse("^[test `bla]`]")
        let fn4 = findInline(doc4).getOrThrow()
        assertText("test ", fn4.getFirstChild())
        let code = fn4.getFirstChild().getOrThrow().getNext().getOrThrow()
        assertEquals("bla]", (code as Code).getOrThrow().getLiteral())

        let doc5 = parser.parse("^[with a [link](url)]")
        let fn5 = findInline(doc5).getOrThrow()
        assertText("with a ", fn5.getFirstChild())
        let link = fn5.getFirstChild().getOrThrow().getNext().getOrThrow()
        assertEquals("url", (link as Link).getOrThrow().getDestination())
    }

    @TestCase
    public func testSourcePositions(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()

        let doc = parser.parse("Test [^foo]\n\n[^foo]: /url\n")
        let ref = findRef(doc).getOrThrow()
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 5, 5, 6)]), ref.getSourceSpans())

        let def = findDef(doc).getOrThrow()
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(2, 0, 13, 12)]), def.getSourceSpans())
    }
}
