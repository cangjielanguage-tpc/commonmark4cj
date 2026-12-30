// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// Fuzz 批次回归用例：FZ-01（trailingSpaces 未重置）、BUG-03（autolink 误接受换行）、BUG-04（懒续行块 span 起点）

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*

private func renderDefault(input: String): String {
    let parser = Parser.builder().build()
    let renderer = HtmlRenderer.builder().build()
    return renderer.render(parser.parse(input))
}

private func findFirstOfKind(node: Node, kind: String): ?Node {
    if (kind == "Paragraph" && node is Paragraph) {
        return node
    }
    var child = node.getFirstChild()
    while (let Some(c) <- child) {
        if (let Some(found) <- findFirstOfKind(c, kind)) {
            return found
        }
        child = c.getNext()
    }
    return None
}

@Test
public class FuzzBatch1CoreRegressionTest {
    @TestCase
    public func fz01ResetsTrailingSpacesAfterHardBreak(): Unit {
        // '[' 开启链接解析后直接产出文本 '['，下一行再遇换行时不应沿用上一行的 2 个尾部空格
        @Expect("<p>a<br />\n[\nc</p>\n", renderDefault("a  \n[\nc"))

        // 开 SourceSpans 后节点序列同样应为 SoftLineBreak 而非第二个 HardLineBreak
        let parser = Parser.builder().includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES).build()
        let doc = parser.parse("a  \n[\nc")
        let para = findFirstOfKind(doc, "Paragraph").getOrThrow()
        let t1 = para.getFirstChild().getOrThrow()
        let br1 = t1.getNext().getOrThrow()
        let t2 = br1.getNext().getOrThrow()
        let br2 = t2.getNext().getOrThrow()
        let t3 = br2.getNext().getOrThrow()
        @Expect(true, t1 is Text)
        @Expect(true, br1 is HardLineBreak)
        @Expect(true, t2 is Text)
        @Expect(true, br2 is SoftLineBreak)
        @Expect(true, t3 is Text)
        @Expect(true, t3.getNext().isNone())
    }

    @TestCase
    public func bug03AutolinkRejectsTrailingNewlineInAngleBrackets(): Unit {
        // 第二行 4 空格缩进的 '>' 不能开启 blockquote，以懒续行拼成含 '\n' 的内容，必须拒绝 autolink
        @Expect("<p>&lt;ab:c\n&gt;</p>\n", renderDefault("<ab:c\n    >"))
        @Expect("<p>&lt;a@b.co\n&gt;</p>\n", renderDefault("<a@b.co\n    >"))

        // 正向对照：正常 URI 与 email 尖括号自动链接不受影响
        @Expect("<p><a href=\"ab:c\">ab:c</a></p>\n", renderDefault("<ab:c>"))
        @Expect("<p><a href=\"mailto:a@b.co\">a@b.co</a></p>\n", renderDefault("<a@b.co>"))
    }

    @TestCase
    public func bug04LazyContinuationParagraphSourceSpanStartsAtLineStart(): Unit {
        let parser = Parser.builder().includeSourceSpans(IncludeSourceSpans.BLOCKS).build()

        // 行 0 "- a" 的 Paragraph span 为 (col 2, input 2, len 1)；懒续行 " b" 应从 col 0、input 4 起、len 2
        let doc1 = parser.parse("- a\n b")
        let spans1 = findFirstOfKind(doc1, "Paragraph").getOrThrow().getSourceSpans()
        @Expect(2, spans1.size)
        let s1 = spans1[1]
        @Expect(1, s1.getLineIndex())
        @Expect(0, s1.getColumnIndex())
        @Expect(4, s1.getInputIndex())
        @Expect(2, s1.getLength())

        // 列表内容缩进为 2 时的懒续行 lastIndex=2（与上游 Java 对齐：col 2, input 6, len 2）
        let doc2 = parser.parse("- a\n   b")
        let spans2 = findFirstOfKind(doc2, "Paragraph").getOrThrow().getSourceSpans()
        @Expect(2, spans2.size)
        let s2 = spans2[1]
        @Expect(1, s2.getLineIndex())
        @Expect(2, s2.getColumnIndex())
        @Expect(6, s2.getInputIndex())
        @Expect(2, s2.getLength())

        // 引用块内懒续行 "> a\n  b"：Paragraph 第二行 span 为 col 0, input 4, len 3（与上游 Java 一致）
        let doc3 = parser.parse("> a\n  b")
        let spans3 = findFirstOfKind(doc3, "Paragraph").getOrThrow().getSourceSpans()
        @Expect(2, spans3.size)
        let s3 = spans3[1]
        @Expect(1, s3.getLineIndex())
        @Expect(0, s3.getColumnIndex())
        @Expect(4, s3.getInputIndex())
        @Expect(3, s3.getLength())
    }
}
