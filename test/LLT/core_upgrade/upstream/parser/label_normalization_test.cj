// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0 SpecCoreTest 中链接引用标签规范化相关示例
// （spec 0.31.2 #205/#206/#214/#539/#540/#541/#555/#561/#577/#583/#586/#591）。
// AI 补充：大小写折叠、空白折叠、重复定义、图片引用、负例。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class LabelNormalizationTest {

    @TestCase
    public func asciiCaseInsensitive(): Unit {
        @Expect("<p><a href=\"/url\">Foo</a></p>\n", render("[FOO]: /url\n\n[Foo]\n"))
    }

    @TestCase
    public func greekCaseInsensitive(): Unit {
        @Expect("<p><a href=\"/%CF%86%CE%BF%CF%85\">αγω</a></p>\n", render("[ΑΓΩ]: /φου\n\n[αγω]\n"))
    }

    @TestCase
    public func sharpSFullFold(): Unit {
        @Expect("<p><a href=\"/url\">SS</a></p>\n", render("[ẞ]: /url\n\n[SS]\n"))
    }

    @TestCase
    public func multilineLabelWhitespace(): Unit {
        @Expect("<p><a href=\"/url\">Baz</a></p>\n", render("[Foo\n  bar]: /url\n\n[Baz][Foo bar]\n"))
    }

    @TestCase
    public func collapsedReference(): Unit {
        @Expect("<p><a href=\"/url\">Foo</a></p>\n", render("[foo]: /url\n\n[Foo][]\n"))
    }

    @TestCase
    public func shortcutReference(): Unit {
        @Expect("<p><a href=\"/url\">Foo</a></p>\n", render("[foo]: /url\n\n[Foo]\n"))
    }

    @TestCase
    public func imageReferenceAscii(): Unit {
        @Expect("<p><img src=\"/url\" alt=\"alt\" /></p>\n", render("[foo]: /url\n\n![alt][FOO]\n"))
    }

    @TestCase
    public func imageShortcutCase(): Unit {
        @Expect("<p><img src=\"/url\" alt=\"Foo\" /></p>\n", render("[foo]: /url\n\n![Foo]\n"))
    }

    @TestCase
    public func exactCaseStillWorks(): Unit {
        @Expect("<p><a href=\"/url\">bar</a></p>\n", render("[bar]: /url\n\n[bar]\n"))
    }

    @TestCase
    public func unrelatedLabelNotLinked(): Unit {
        @Expect("<p>[bar]</p>\n", render("[foo]: /url\n\n[bar]\n"))
    }

    @TestCase
    public func duplicateCaseVariantFirstWins(): Unit {
        @Expect("<p><a href=\"/first\">Foo</a></p>\n", render("[foo]: /first\n[FOO]: /second\n\n[Foo]\n"))
    }

    @TestCase
    public func labelWithTab(): Unit {
        @Expect("<p><a href=\"/url\">FOO BAR</a></p>\n", render("[foo\tbar]: /url\n\n[FOO BAR]\n"))
    }

    @TestCase
    public func labelWithMultipleSpaces(): Unit {
        @Expect("<p><a href=\"/url\">Foo bar</a></p>\n", render("[foo   bar]: /url\n\n[Foo bar]\n"))
    }

    @TestCase
    public func titlePreserved(): Unit {
        @Expect("<p><a href=\"/url\" title=\"title\">foo</a></p>\n", render("[Foo]: /url \"title\"\n\n[foo]\n"))
    }

    @TestCase
    public func normalizeUppercase(): Unit {
        @Expect("FOO BAR", Escaping.normalizeLabelContent("Foo Bar"))
    }

    @TestCase
    public func normalizeWhitespace(): Unit {
        @Expect("FOO BAR", Escaping.normalizeLabelContent("  Foo \n\t  Bar  "))
    }

    @TestCase
    public func normalizeSharpS(): Unit {
        @Expect("SS", Escaping.normalizeLabelContent("ẞ"))
    }

    @TestCase
    public func normalizeGreek(): Unit {
        @Expect("ΑΓΩ", Escaping.normalizeLabelContent("αγω"))
    }
}

func render(source: String): String {
    let parser: Parser = Parser.builder().build()
    let renderer: HtmlRenderer = HtmlRenderer.builder().percentEncodeUrls(true).build()
    return renderer.render(parser.parse(source))
}
