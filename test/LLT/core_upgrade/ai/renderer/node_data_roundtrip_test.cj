// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：C3（节点数据补全）
//   C3-thematic-literal：ThematicBreak literal 的解析与回环（含首尾空白）
//   C3-fence-lengths：FencedCodeBlock opening/closing fence length 的 AST 读写、校验与回环
//   C3-list-indent：ListItem markerIndent/contentIndent 的 AST 读写与 tab 缩进回环
// 说明：上游 MarkdownRendererTest 未覆盖 AST 显式围栏长度、非法围栏长度校验、
//       列表项 tab 缩进等边界，故此处为 AI 生成针对性用例。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class NodeDataRoundtripTest {
    @TestCase
    public func thematicBreakLiteralPreservesSurroundingWhitespace(): Unit {
        assertRoundTrip("  ---  \n")
        assertRoundTrip(">   _ _ _   \n")
    }

    @TestCase
    public func thematicBreakLiteralInsideList(): Unit {
        assertRoundTrip("* ***\n")
        assertRoundTrip("- - - - -\n")
    }

    @TestCase
    public func astFenceLengthsAreRendered(): Unit {
        let doc = Document()
        let codeBlock = FencedCodeBlock()
        codeBlock.setLiteral("a\n")
        codeBlock.setFenceChar(r'~')
        codeBlock.setOpeningFenceLength(3)
        codeBlock.setClosingFenceLength(5)
        doc.appendChild(codeBlock)
        @Expect("~~~\na\n~~~~~\n", render(doc))

        // Without a known closing length, the opening length is reused
        let doc2 = Document()
        let codeBlock2 = FencedCodeBlock()
        codeBlock2.setLiteral("a\n")
        codeBlock2.setOpeningFenceLength(4)
        doc2.appendChild(codeBlock2)
        @Expect("````\na\n````\n", render(doc2))
    }

    @TestCase
    public func fenceLengthValidation(): Unit {
        let codeBlock = FencedCodeBlock()
        expectIllegalArgument({ =>
            codeBlock.setOpeningFenceLength(2)
        })
        expectIllegalArgument({ =>
            codeBlock.setClosingFenceLength(2)
        })
        codeBlock.setOpeningFenceLength(5)
        expectIllegalArgument({ =>
            codeBlock.setClosingFenceLength(4)
        })
        let codeBlock2 = FencedCodeBlock()
        codeBlock2.setClosingFenceLength(4)
        expectIllegalArgument({ =>
            codeBlock2.setOpeningFenceLength(6)
        })
    }

    @TestCase
    public func unclosedFenceUsesOpeningLength(): Unit {
        // 未闭合围栏：渲染器必须补出与开启围栏等长的闭合围栏
        @Expect("```\ntest\n```\n", render(parse("```\ntest\n")))
        @Expect("~~~~~\ntest\n~~~~~\n", render(parse("~~~~~\ntest\n")))
    }

    @TestCase
    public func infoStringStartingWithOtherFenceChar(): Unit {
        assertRoundTrip("```~\ntest\n```\n")
        assertRoundTrip("~~~`\ntest\n~~~\n")
    }

    @TestCase
    public func astListItemIndentIsRendered(): Unit {
        let doc = Document()
        let list = BulletList(r'-')
        let item = ListItem()
        item.setMarkerIndent(2)
        item.setContentIndent(5)
        let paragraph = Paragraph()
        paragraph.appendChild(Text("x"))
        item.appendChild(paragraph)
        list.appendChild(item)
        doc.appendChild(list)
        @Expect("  -  x\n", render(doc))
    }

    @TestCase
    public func tabContentIndentRoundTripsSemantically(): Unit {
        let rendered = render(parse("- \tfoo\n"))
        @Expect("-   foo\n", rendered)
        @Expect("foo", paragraphText(parse(rendered)))
    }
}

func paragraphText(document: Node): String {
    let textNode = document.getFirstChild().getOrThrow().getFirstChild().getOrThrow().getFirstChild().getOrThrow()
        .getFirstChild().getOrThrow()
    @PowerAssert(textNode is Text)
    return (textNode as Text).getOrThrow().getLiteral()
}

func expectIllegalArgument(block: () -> Unit): Unit {
    @AssertThrows[IllegalArgumentException](block())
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
