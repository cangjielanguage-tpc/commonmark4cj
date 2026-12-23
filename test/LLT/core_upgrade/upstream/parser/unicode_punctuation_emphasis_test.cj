// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0 / spec 0.31.2 #354
// Unicode punctuation（P* 与 S*）参与强调边界判定。
// AI 补充：货币符号、数学符号、箭头、emoji、CJK 标点与字母的对照。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class UnicodePunctuationEmphasisTest {

    @TestCase
    public func asciiDollar(): Unit {
        @Expect("<p>*$*alpha.</p>\n", render("*$*alpha.\n"))
    }

    @TestCase
    public func currencyPound(): Unit {
        @Expect("<p>*£*bravo.</p>\n", render("*£*bravo.\n"))
    }

    @TestCase
    public func currencyEuro(): Unit {
        @Expect("<p>*€*charlie.</p>\n", render("*€*charlie.\n"))
    }

    @TestCase
    public func snowmanSymbol(): Unit {
        @Expect("<p>*☃*delta.</p>\n", render("*☃*delta.\n"))
    }

    @TestCase
    public func copyrightSymbol(): Unit {
        @Expect("<p>*©*echo.</p>\n", render("*©*echo.\n"))
    }

    @TestCase
    public func arrowSymbol(): Unit {
        @Expect("<p>*→*foxtrot.</p>\n", render("*→*foxtrot.\n"))
    }

    @TestCase
    public func emojiSymbol(): Unit {
        @Expect("<p>*😀*golf.</p>\n", render("*😀*golf.\n"))
    }

    @TestCase
    public func emDash(): Unit {
        @Expect("<p>*—*hotel.</p>\n", render("*—*hotel.\n"))
    }

    @TestCase
    public func cjkPunctuation(): Unit {
        @Expect("<p>*、*india.</p>\n", render("*、*india.\n"))
    }

    @TestCase
    public func asciiLetter(): Unit {
        @Expect("<p><em>a</em>bravo.</p>\n", render("*a*bravo.\n"))
    }

    @TestCase
    public func greekLetter(): Unit {
        @Expect("<p><em>α</em>bravo.</p>\n", render("*α*bravo.\n"))
    }

    @TestCase
    public func cjkLetter(): Unit {
        @Expect("<p><em>中</em>bravo.</p>\n", render("*中*bravo.\n"))
    }

    @TestCase
    public func poundIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'£'))
    }

    @TestCase
    public func euroIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'€'))
    }

    @TestCase
    public func snowmanIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'☃'))
    }

    @TestCase
    public func emojiIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'😀'))
    }

    @TestCase
    public func emDashIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'—'))
    }

    @TestCase
    public func latinLetterNotPunctuation(): Unit {
        @PowerAssert(!Characters.isPunctuationCodePoint(r'a'))
    }

    @TestCase
    public func greekLetterNotPunctuation(): Unit {
        @PowerAssert(!Characters.isPunctuationCodePoint(r'α'))
    }

    @TestCase
    public func cjkLetterNotPunctuation(): Unit {
        @PowerAssert(!Characters.isPunctuationCodePoint(r'中'))
    }

    @TestCase
    public func fullwidthSpaceNotPunctuation(): Unit {
        @PowerAssert(!Characters.isPunctuationCodePoint(r'　'))
    }

    @TestCase
    public func digitNotPunctuation(): Unit {
        @PowerAssert(!Characters.isPunctuationCodePoint(r'9'))
    }

    @TestCase
    public func asciiSlash(): Unit {
        @Expect("<p>*/*alpha.</p>\n", render("*/*alpha.\n"))
        @Expect("<p>a*/foo*</p>\n", render("a*/foo*\n"))
        @Expect("<p>foo*/bar/*baz</p>\n", render("foo*/bar/*baz\n"))
    }

    @TestCase
    public func asciiSlashIsPunctuation(): Unit {
        @PowerAssert(Characters.isPunctuationCodePoint(r'/'))
    }
}

func render(source: String): String {
    let parser: Parser = Parser.builder().build()
    let renderer: HtmlRenderer = HtmlRenderer.builder().build()
    return renderer.render(parser.parse(source))
}
