// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/renderer/markdown/MarkdownRendererTest.java
//     - testThematicBreaks
//     - testFencedCodeBlocks
//     - testFencedCodeBlocksFromAst
//     - testBulletListItems
//     - testOrderedListItems
//     - testOrderedListItemsWithStartNumberLongerThanLaterNumber
//   commonmark/src/test/java/org/commonmark/test/ThematicBreakParserTest.java
//     - testLiteral
//   commonmark/src/test/java/org/commonmark/test/SourceSpansTest.java
//     - thematicBreak
//
// 覆盖项：C3（ThematicBreak literal、ListItem marker/content indent、
//   FencedCodeBlock opening/closing fence length）

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class MarkdownRendererNodeDataTest {
    @TestCase
    public func thematicBreaks(): Unit {
        assertRoundTrip("___\n")
        assertRoundTrip("___\n\nfoo\n")
        // List item with hr -> hr needs to not use the same as the marker
        assertRoundTrip("* ___\n")
        assertRoundTrip("- ___\n")

        // Preserve the literal
        assertRoundTrip("----\n")
        assertRoundTrip("*****\n")

        // Apply fallback for null literal
        let node = ThematicBreak()
        @Expect("___", render(node))
    }

    @TestCase
    public func fencedCodeBlocks(): Unit {
        assertRoundTrip("```\ntest\n```\n")
        assertRoundTrip("~~~~\ntest\n~~~~\n")
        assertRoundTrip("```info\ntest\n```\n")
        assertRoundTrip(" ```\n test\n ```\n")
        assertRoundTrip("```\n```\n")

        // Preserve the length
        assertRoundTrip("````\ntest\n````\n")
        assertRoundTrip("~~~\ntest\n~~~~~~\n")
    }

    @TestCase
    public func fencedCodeBlocksFromAst(): Unit {
        let doc = Document()
        let codeBlock = FencedCodeBlock()
        codeBlock.setLiteral("hi code")
        doc.appendChild(codeBlock)

        @Expect("```\nhi code\n```\n", render(doc))

        codeBlock.setLiteral("hi`\n```\n``test")
        @Expect("````\nhi`\n```\n``test\n````\n", render(doc))
    }

    @TestCase
    public func bulletListItems(): Unit {
        assertRoundTrip("* foo\n")
        assertRoundTrip("- foo\n")
        assertRoundTrip("+ foo\n")
        assertRoundTrip("* foo\n  bar\n")
        assertRoundTrip("* ```\n  code\n  ```\n")
        assertRoundTrip("* foo\n\n* bar\n")
        assertRoundTrip("* foo\n  \n  bar\n")

        // Tight list
        assertRoundTrip("* foo\n* bar\n")
        // Tight list where the second item contains a loose list
        assertRoundTrip("- Foo\n  - Bar\n  \n  - Baz\n")

        // Preserve content indent so that "two" stays an indented code block
        assertRoundTrip(" -    one\n\n     two\n")

        // Empty list
        assertRoundTrip("- \n\nFoo\n")
    }

    @TestCase
    public func orderedListItems(): Unit {
        assertRoundTrip("1. foo\n")
        assertRoundTrip("2. foo\n\n3. bar\n")

        // Tight list
        assertRoundTrip("1. foo\n2. bar\n")
        // Tight list where the second item contains a loose list
        assertRoundTrip("1. Foo\n   1. Bar\n   \n   2. Baz\n")

        assertRoundTrip(" 1.  one\n\n    two\n")
    }

    @TestCase
    public func orderedListStartNumberLongerThanLaterNumber(): Unit {
        let source = "10001.\n20.\n"
        @Expect("10001. \n10002. \n", render(parse(source)))
    }

    @TestCase
    public func thematicBreakLiteral(): Unit {
        checkThematicBreakLiteral("***", "***")
        checkThematicBreakLiteral("-- -", "-- -")
        checkThematicBreakLiteral("  __  __  __  ", "  __  __  __  ")
        checkThematicBreakLiteral("***", "> ***")
    }

    @TestCase
    public func thematicBreakSourceSpans(): Unit {
        checkThematicBreakSpan("---\n", SourceSpan.of(0, 0, 0, 3))
        checkThematicBreakSpan("  ---\n", SourceSpan.of(0, 0, 0, 5))
        checkThematicBreakSpan("> ---\n", SourceSpan.of(0, 2, 2, 3))
    }
}

func checkThematicBreakLiteral(expected: String, input: String): Unit {
    let document = Parser.builder().build().parse(input)
    let node = findThematicBreak(document)
    @PowerAssert(node.isSome())
    @Expect(expected, node.getOrThrow().getLiteral() ?? "<none>")
}

func checkThematicBreakSpan(input: String, expected: SourceSpan): Unit {
    let parser = Parser.builder().includeSourceSpans(IncludeSourceSpans.BLOCKS).build()
    let document = parser.parse(input)
    let node = findThematicBreak(document)
    @PowerAssert(node.isSome())
    let spans = node.getOrThrow().getSourceSpans()
    @PowerAssert(spans.size == 1)
    @PowerAssert(spans[0] == expected)
}

func findThematicBreak(node: Node): ?ThematicBreak {
    var child = node.getFirstChild()
    while (let Some(v) <- child) {
        if (v is ThematicBreak) {
            return (v as ThematicBreak).getOrThrow()
        }
        let found = findThematicBreak(v)
        if (found.isSome()) {
            return found
        }
        child = v.getNext()
    }
    return None
}

func parse(source: String): Node {
    return Parser.builder().build().parse(source)
}

func render(node: Node): String {
    return MarkdownRenderer.builder().build().render(node)
}

func assertRoundTrip(input: String): Unit {
    @Expect(input, render(parse(input)))
}
