// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// Fuzz 回归用例：BUG-05（NUL 替换为 U+FFFD 后按字节膨胀导致块 span 长度及同行列/inputIndex 偏移）

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.io.*
import std.collection.*

private func parseWithSpans(input: String, useReader: Bool, include: IncludeSourceSpans): Node {
    let parser = Parser.builder().includeSourceSpans(include).build()
    if (useReader) {
        let buffer = ByteBuffer()
        buffer.write(input.toArray())
        buffer.seek(SeekPosition.Begin(0))
        return parser.parseReader(buffer)
    }
    return parser.parse(input)
}

private func collectParagraphs(node: Node, out: ArrayList<Paragraph>): Unit {
    if (node is Paragraph) {
        out.add((node as Paragraph).getOrThrow())
    }
    var child = node.getFirstChild()
    while (let Some(c) <- child) {
        collectParagraphs(c, out)
        child = c.getNext()
    }
}

private func findEmphasis(node: Node): Node {
    return findEmphasisIfPresent(node).getOrThrow()
}

private func findEmphasisIfPresent(node: Node): ?Node {
    if (node is Emphasis) {
        return node
    }
    var child = node.getFirstChild()
    while (let Some(c) <- child) {
        if (let Some(found) <- findEmphasisIfPresent(c)) {
            return found
        }
        child = c.getNext()
    }
    return None
}

@Test
public class FuzzBatch2NulSpanRegressionTest {
    @TestCase
    public func minimalNulSpanLengthUsesOriginalByteCount(): Unit {
        for (useReader in [false, true]) {
            let doc = parseWithSpans("\u{0000}", useReader, IncludeSourceSpans.BLOCKS)
            let paras = ArrayList<Paragraph>()
            collectParagraphs(doc, paras)
            @Expect(1, paras.size)
            let spans = paras[0].getSourceSpans()
            @Expect(1, spans.size)
            let s = spans[0]
            @Expect(0, s.getLineIndex())
            @Expect(0, s.getColumnIndex())
            @Expect(0, s.getInputIndex())
            @Expect(1, s.getLength())
        }
    }

    @TestCase
    public func inlineOffsetAfterNulMatchesOriginalInputPosition(): Unit {
        for (useReader in [false, true]) {
            let input = "a\u{0000}b *c*\n"
            let doc = parseWithSpans(input, useReader, IncludeSourceSpans.BLOCKS_AND_INLINES)
            let renderer = HtmlRenderer.builder().build()
            @Expect("<p>a\u{FFFD}b <em>c</em></p>\n", renderer.render(doc))

            let paras = ArrayList<Paragraph>()
            collectParagraphs(doc, paras)
            @Expect(1, paras.size)
            let ps = paras[0].getSourceSpans()[0]
            @Expect(0, ps.getColumnIndex())
            @Expect(0, ps.getInputIndex())
            @Expect(7, ps.getLength())

            let em = findEmphasis(doc).getSourceSpans()[0]
            @Expect(0, em.getLineIndex())
            @Expect(4, em.getColumnIndex())
            @Expect(4, em.getInputIndex())
            @Expect(3, em.getLength())
        }
    }

    @TestCase
    public func adjacentLineSpanRangesDoNotOverlapWithMultipleNuls(): Unit {
        for (useReader in [false, true]) {
            // 原始行 0 "foo\0bar" 为 7 字节，行 1 为空行（换行 1 字节），行 2 "qux\0z\0" 为 6 字节、起始 inputIndex=9
            let doc = parseWithSpans("foo\u{0000}bar\n\nqux\u{0000}z\u{0000}\n", useReader, IncludeSourceSpans.BLOCKS)
            let paras = ArrayList<Paragraph>()
            collectParagraphs(doc, paras)
            @Expect(2, paras.size)

            let s1 = paras[0].getSourceSpans()[0]
            @Expect(0, s1.getLineIndex())
            @Expect(0, s1.getInputIndex())
            @Expect(7, s1.getLength())

            let s2 = paras[1].getSourceSpans()[0]
            @Expect(2, s2.getLineIndex())
            @Expect(0, s2.getColumnIndex())
            @Expect(9, s2.getInputIndex())
            @Expect(6, s2.getLength())

            @Expect(true, s1.getInputIndex() + s1.getLength() <= s2.getInputIndex())
        }
    }
}
