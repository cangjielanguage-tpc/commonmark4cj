// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/HtmlRendererTest.java
//     - rawUrlsShouldNotFilterDangerousProtocols
//     - sanitizedUrlsShouldSetRelNoFollow
//     - sanitizedUrlsShouldAllowSafeProtocols
//     - sanitizedUrlsShouldFilterDangerousProtocols
//     - omitSingleParagraphP
//     - attributeEscaping
//
// 覆盖项：C5（UrlSanitizer / DefaultUrlSanitizer / sanitizeUrls / omitSingleParagraphP）

import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class HtmlRenderer033Test {
    @TestCase
    public func rawUrlsShouldNotFilterDangerousProtocols(): Unit {
        let paragraph = Paragraph()
        let link = Link("javascript:alert(5);", None)
        paragraph.appendChild(link)
        @Expect(
            "<p><a href=\"javascript:alert(5);\"></a></p>\n",
            HtmlRenderer.builder().sanitizeUrls(false).build().render(paragraph)
        )
    }

    @TestCase
    public func sanitizedUrlsShouldSetRelNoFollow(): Unit {
        checkSanitizedLink("/exampleUrl", "<p><a rel=\"nofollow\" href=\"/exampleUrl\"></a></p>\n")
        checkSanitizedLink(
            "https://google.com", /*cjlint-ignore !G.OTH.03 */
            "<p><a rel=\"nofollow\" href=\"https://google.com\"></a></p>\n" /*cjlint-ignore !G.OTH.03 */
        )
    }

    @TestCase
    public func sanitizedUrlsShouldAllowSafeProtocols(): Unit {
        checkSanitizedLink("http://google.com", "<p><a rel=\"nofollow\" href=\"http://google.com\"></a></p>\n") /*cjlint-ignore !G.OTH.03 */
        checkSanitizedLink("mailto:foo@bar.example.com", /*cjlint-ignore !G.OTH.03 */
            "<p><a rel=\"nofollow\" href=\"mailto:foo@bar.example.com\"></a></p>\n") /*cjlint-ignore !G.OTH.03 */

        let image = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAUAAAAFCAYAAACNbyblAAAAAXNSR0IArs4c6QAAAARnQU1BAACxjwv8YQUAAAAJcEhZcwAAFiUAABYlAUlSJPAAAAAQSURBVBhXY/iPBVBf8P9/AG8TY51nJdgkAAAAAElFTkSuQmCC"
        checkSanitizedLink(image, "<p><a rel=\"nofollow\" href=\"${image}\"></a></p>\n")
    }

    @TestCase
    public func sanitizedUrlsShouldFilterDangerousProtocols(): Unit {
        checkSanitizedLink("javascript:alert(5);", "<p><a rel=\"nofollow\" href=\"\"></a></p>\n")
        checkSanitizedLink("ftp://google.com", "<p><a rel=\"nofollow\" href=\"\"></a></p>\n")
    }

    @TestCase
    public func omitSingleParagraphP(): Unit {
        let renderer = HtmlRenderer.builder().omitSingleParagraphP(true).build()
        @Expect(
            "hi <em>there</em>",
            renderer.render(Parser.builder().build().parse("hi *there*"))
        )
    }

    @TestCase
    public func attributeEscaping(): Unit {
        let paragraph = Paragraph()
        let link = Link("&colon;", None)
        paragraph.appendChild(link)
        @Expect(
            "<p><a href=\"&amp;colon;\"></a></p>\n",
            HtmlRenderer.builder().build().render(paragraph)
        )
    }

    @TestCase
    public func defaultSanitizerEdgeCases(): Unit {
        let sanitizer = DefaultUrlSanitizer()
        @Expect("/relative/path", sanitizer.sanitizeLinkUrl("/relative/path"))
        @Expect("#anchor", sanitizer.sanitizeLinkUrl("#anchor"))
        @Expect("?query=1", sanitizer.sanitizeLinkUrl("?query=1"))
        @Expect("//example.com/a", sanitizer.sanitizeLinkUrl("//example.com/a"))
        @Expect("https://example.com", sanitizer.sanitizeLinkUrl("  https://example.com  ")) /*cjlint-ignore !G.OTH.03 */
        @Expect("HTTPS://example.com", sanitizer.sanitizeLinkUrl("HTTPS://example.com"))
        @Expect("example.com", sanitizer.sanitizeLinkUrl("example.com"))
        @Expect("data:image/png;base64,x", sanitizer.sanitizeImageUrl("data:image/png;base64,x"))
    }

    @TestCase
    public func customSanitizer(): Unit {
        let sanitizer = PrefixUrlSanitizer("https")
        let renderer = HtmlRenderer.builder().sanitizeUrls(true).urlSanitizer(sanitizer).build()
        let paragraph = Paragraph()
        let link = Link("https://example.com", None) /*cjlint-ignore !G.OTH.03 */
        paragraph.appendChild(link)
        @Expect(
            "<p><a rel=\"nofollow\" href=\"https://example.com\"></a></p>\n", /*cjlint-ignore !G.OTH.03 */
            renderer.render(paragraph)
        )
    }

    @TestCase
    public func sanitizeImageUrl(): Unit {
        let paragraph = Paragraph()
        let image = Image("javascript:alert(1)", None)
        paragraph.appendChild(image)
        @Expect(
            "<p><img src=\"\" alt=\"\" /></p>\n",
            HtmlRenderer.builder().sanitizeUrls(true).build().render(paragraph)
        )
    }

    @TestCase
    public func omitSingleParagraphPOnlyForSingleParagraph(): Unit {
        let renderer = HtmlRenderer.builder().omitSingleParagraphP(true).build()
        @Expect(
            "<p>a</p>\n<p>b</p>\n",
            renderer.render(Parser.builder().build().parse("a\n\nb"))
        )
        @Expect(
            "<blockquote>\n<p>a</p>\n</blockquote>\n",
            renderer.render(Parser.builder().build().parse("> a"))
        )
    }
}

class PrefixUrlSanitizer <: UrlSanitizer {
    private let allowedPrefix: String

    init(allowedPrefix: String) {
        this.allowedPrefix = allowedPrefix
    }

    public func sanitizeLinkUrl(url: String): String {
        if (url.startsWith(allowedPrefix + ":")) {
            return url
        }
        return ""
    }

    public func sanitizeImageUrl(url: String): String {
        return sanitizeLinkUrl(url)
    }
}

func checkSanitizedLink(destination: String, expected: String): Unit {
    let paragraph = Paragraph()
    let link = Link(destination, None)
    paragraph.appendChild(link)
    let renderer = HtmlRenderer.builder().sanitizeUrls(true).urlSanitizer(DefaultUrlSanitizer()).build()
    @Expect(expected, renderer.render(paragraph))
}
