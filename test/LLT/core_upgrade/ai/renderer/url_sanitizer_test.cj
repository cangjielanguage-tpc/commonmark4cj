// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：C5（UrlSanitizer / omitSingleParagraphP 边界）
//   C5-sanitizer-whitespace：仅空白、空字符串
//   C5-sanitizer-case：协议大小写、未知协议、无协议
//   C5-sanitizer-html-escape：清洗后仍按 HTML 属性转义
//   C5-omit-p：单段落与多块混合文档

import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class UrlSanitizerTest {
    @TestCase
    public func whitespaceAndEmpty(): Unit {
        let sanitizer = DefaultUrlSanitizer()
        @PowerAssert("" == sanitizer.sanitizeLinkUrl(""))
        @PowerAssert("" == sanitizer.sanitizeLinkUrl("   "))
        @PowerAssert("" == sanitizer.sanitizeLinkUrl("\n\t"))
        @PowerAssert("http://a" == sanitizer.sanitizeLinkUrl("  http://a")) /*cjlint-ignore !G.OTH.03 */
        @PowerAssert("" == sanitizer.sanitizeLinkUrl("java script:x"))
    }

    @TestCase
    public func protocolCase(): Unit {
        let sanitizer = DefaultUrlSanitizer()
        @PowerAssert("" == sanitizer.sanitizeLinkUrl("JAVASCRIPT:alert(1)"))
        @PowerAssert("" == sanitizer.sanitizeLinkUrl("Ftp://example.com"))
        @PowerAssert("HTTPS://example.com" == sanitizer.sanitizeLinkUrl("HTTPS://example.com"))
        @PowerAssert("relative/path" == sanitizer.sanitizeLinkUrl("relative/path"))
    }

    @TestCase
    public func customProtocolCaseSensitivity(): Unit {
        // 与上游 `new HashSet<>(protocols)` 一致：自定义协议按原样存储，
        // 而 URL 协议在查找前会转小写。因此传小写协议可命中（URL 里大写协议也可），
        // 传大写协议则永远不命中。
        let lower = DefaultUrlSanitizer(ArrayList<String>(["custom"]))
        @PowerAssert("custom://x" == lower.sanitizeLinkUrl("custom://x"))
        @PowerAssert("CUSTOM://x" == lower.sanitizeLinkUrl("CUSTOM://x"))
        let upper = DefaultUrlSanitizer(ArrayList<String>(["CUSTOM"]))
        @PowerAssert("" == upper.sanitizeLinkUrl("custom://x"))
        @PowerAssert("" == upper.sanitizeLinkUrl("CUSTOM://x"))
    }

    @TestCase
    public func htmlEscapingAfterSanitize(): Unit {
        let paragraph = Paragraph()
        let link = Link("https://example.com/?a=1&b=2", None) /*cjlint-ignore !G.OTH.03 */
        paragraph.appendChild(link)
        let renderer = HtmlRenderer.builder().sanitizeUrls(true).build()
        @PowerAssert(
            "<p><a rel=\"nofollow\" href=\"https://example.com/?a=1&amp;b=2\"></a></p>\n" == /*cjlint-ignore !G.OTH.03 */
                renderer.render(paragraph)
        )
    }

    @TestCase
    public func omitParagraphMixedBlocks(): Unit {
        let renderer = HtmlRenderer.builder().omitSingleParagraphP(true).build()
        @PowerAssert(
            "<h1>h</h1>\n<p>p</p>\n" == renderer.render(Parser.builder().build().parse("# h\n\np"))
        )
        @PowerAssert("p" == renderer.render(Parser.builder().build().parse("p")))
    }
}
