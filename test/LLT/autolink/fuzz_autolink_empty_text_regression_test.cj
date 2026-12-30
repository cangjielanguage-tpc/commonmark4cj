// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// Fuzz 回归用例：BUG-06（启用 Autolink 扩展时空 Text("") 节点未按上游后处理移除）

import commonmark4cj.commonmark.*
import commonmark4cj.autolink.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*

private func autolinkExts(): Array<Extension> {
    return [AutolinkExtension.create()]
}

private func countLinks(node: Node): Int {
    var n: Int = 0
    if (node is Link) {
        n += 1
    }
    var child = node.getFirstChild()
    while (let Some(c) <- child) {
        n += countLinks(c)
        child = c.getNext()
    }
    return n
}

@Test
public class FuzzAutolinkEmptyTextRegressionTest {
    @TestCase
    public func codeSpanFollowedByTrailingSpaceHasNoTrailingEmptyText(): Unit {
        let exts = autolinkExts()
        let parser = Parser.builder().extensions(exts).includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES).build()
        let renderer = HtmlRenderer.builder().extensions(exts).build()
        let doc = parser.parse("`e` ")
        @Expect("<p><code>e</code></p>\n", renderer.render(doc))

        let para = doc.getFirstChild().getOrThrow()
        let first = para.getFirstChild().getOrThrow()
        @Expect(true, first is Code)
        @Expect(true, first.getNext().isNone())
    }

    @TestCase
    public func emptyLinkFollowedByTrailingSpaceHasNoTrailingEmptyText(): Unit {
        let exts = autolinkExts()
        for (inc in [IncludeSourceSpans.BLOCKS, IncludeSourceSpans.BLOCKS_AND_INLINES]) {
            let parser = Parser.builder().extensions(exts).includeSourceSpans(inc).build()
            let renderer = HtmlRenderer.builder().extensions(exts).build()
            let doc = parser.parse("[]() ")
            @Expect("<p><a href=\"\"></a></p>\n", renderer.render(doc))

            let para = doc.getFirstChild().getOrThrow()
            let first = para.getFirstChild().getOrThrow()
            @Expect(true, first is Link)
            @Expect(true, first.getNext().isNone())
        }
    }

    @TestCase
    public func normalLinkificationAndTextNodesAreUnaffected(): Unit {
        let exts = autolinkExts()
        let parser = Parser.builder().extensions(exts).build()
        let renderer = HtmlRenderer.builder().extensions(exts).build()

        // 普通无链接文本不拆节点
        let doc1 = parser.parse("hello world")
        let para1 = doc1.getFirstChild().getOrThrow()
        let t1 = para1.getFirstChild().getOrThrow()
        @Expect(true, t1 is Text)
        @Expect(true, t1.getNext().isNone())
        @Expect(0, countLinks(doc1))

        // 正常裸 URL 自动链接仍然生效
        let doc2 = parser.parse("visit www.a.com now")
        @Expect(1, countLinks(doc2))
        @Expect("<p>visit <a href=\"http://www.a.com\">www.a.com</a> now</p>\n", renderer.render(doc2))
    }
}
