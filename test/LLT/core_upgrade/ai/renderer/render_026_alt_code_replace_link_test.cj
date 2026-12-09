// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：C1-0.26
//   1) 图片 alt 文本包含 code span 内容
//      上游：commonmark-java 0.26.0 CHANGELOG / CoreHtmlNodeRenderer.AltTextVisitor#visit(Code)
//   2) LinkProcessor.replaceWith 与 wrapTextIn 一样阻止外层链接解析（防嵌套链接）
//      上游：commonmark-java 0.26.0 CHANGELOG / InlineParserImpl#replaceBracket (disallowPreviousLinks)
// 说明：上游没有为这两项单独提供核心测试方法（嵌套链接场景在 footnotes 扩展测试中），
//       故此处为 AI 生成针对性用例，输入与期望值按上游语义构造。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class Render026AltCodeReplaceLinkTest {
    @TestCase
    public func imageAltIncludesCodeSpan(): Unit {
        @PowerAssert(
            "<p><img src=\"/url\" alt=\"foo bar baz\" /></p>\n" == render("![foo `bar` baz](/url)")
        )
        @PowerAssert("<p><img src=\"/url\" alt=\"bar\" /></p>\n" == render("![`bar`](/url)"))
    }

    @TestCase
    public func imageAltEscapesSpecialCharacters(): Unit {
        // Code span 内容作为 alt 属性值仍要经过 HTML 转义
        @PowerAssert(
            "<p><img src=\"/url\" alt=\"a &lt;&gt;&amp; b\" /></p>\n" == render("![a `<>&` b](/url)")
        )
    }

    // 模拟 footnotes 扩展：把 [^label] 替换为 REF:label 节点。
    // 内层替换型链接解析后，外层 [ ... ](url) 必须退化为纯文本（不得生成嵌套 <a>）。
    @TestCase
    public func replaceWithDisallowsOuterLink(): Unit {
        let rendered = renderWithProcessor("[link with ref [^1]](/url)")
        @PowerAssert("<p>[link with ref REF:1](/url)</p>\n" == rendered)
    }

    @TestCase
    public func replaceWithWithMarkerDisallowsOuterLink(): Unit {
        // 带 marker（!）的替换型链接（includeMarker=false）同样阻止外层链接
        let rendered = renderWithProcessor("[link with ref ![^1]](/url)")
        @PowerAssert("<p>[link with ref !REF:1](/url)</p>\n" == rendered)
    }

    @TestCase
    public func replaceWithWorksWithoutOuterLink(): Unit {
        let rendered = renderWithProcessor("Test [^1]")
        @PowerAssert("<p>Test REF:1</p>\n" == rendered)
    }

    func render(source: String): String {
        return HtmlRenderer.builder().build().render(Parser.builder().build().parse(source))
    }

    func renderWithProcessor(source: String): String {
        let parser = Parser.builder().linkProcessor(RefProcessor()).build()
        return HtmlRenderer.builder().build().render(parser.parse(source))
    }
}

class RefProcessor <: LinkProcessor {
    public func process(linkInfo: LinkInfo, scanner: Scanner, context: InlineParserContext): ?LinkResult {
        // 只处理快捷/折叠引用形式，不处理行内链接
        if (linkInfo.destination().isSome()) {
            return LinkResult.none()
        }
        let text = linkInfo.text(scanner)
        if (!text.startsWith("^")) {
            return LinkResult.none()
        }
        let label = text[1..]
        return LinkResult.replaceWith(Text("REF:" + label), linkInfo.afterTextBracket())
    }
}
