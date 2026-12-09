// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游对齐：commonmark-java 0.33.0 / spec 0.31.2 #unicode-whitespace-character
// Unicode whitespace 的定义是 Zs（Space Separator）+ tab/LF/FF/CR，
// 不包含 U+000B（VT）、U+0085（NEL）、U+2028（LS）、U+2029（PS）。
// 这些码点不应参与强调边界的“空白”判定。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class UnicodeWhitespaceEmphasisTest {

    @TestCase
    public func asciiWhitespace(): Unit {
        @PowerAssert(Characters.isWhitespaceCodePoint(r' '))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\t'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\n'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\f'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\r'))
    }

    @TestCase
    public func spaceSeparators(): Unit {
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{A0}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{1680}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{2000}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{200A}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{202F}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{205F}'))
        @PowerAssert(Characters.isWhitespaceCodePoint(r'\u{3000}'))
    }

    @TestCase
    public func nonWhitespace(): Unit {
        @PowerAssert(!Characters.isWhitespaceCodePoint(r'\u{000B}'))
        @PowerAssert(!Characters.isWhitespaceCodePoint(r'\u{0085}'))
        @PowerAssert(!Characters.isWhitespaceCodePoint(r'\u{2028}'))
        @PowerAssert(!Characters.isWhitespaceCodePoint(r'\u{2029}'))
        @PowerAssert(!Characters.isWhitespaceCodePoint(r'a'))
    }

    @TestCase
    public func verticalTabDoesNotBlockEmphasis(): Unit {
        @Expect("<p><em>\u{000B}foo</em></p>\n", render("*\u{000B}foo*\n"))
    }

    @TestCase
    public func nextLineDoesNotBlockEmphasis(): Unit {
        @Expect("<p><em>\u{0085}foo</em></p>\n", render("*\u{0085}foo*\n"))
    }

    @TestCase
    public func lineSeparatorDoesNotBlockEmphasis(): Unit {
        @Expect("<p><em>\u{2028}foo</em></p>\n", render("*\u{2028}foo*\n"))
    }

    @TestCase
    public func paragraphSeparatorDoesNotBlockEmphasis(): Unit {
        @Expect("<p><em>\u{2029}foo</em></p>\n", render("*\u{2029}foo*\n"))
    }

    @TestCase
    public func nbspStillBlocksEmphasis(): Unit {
        @Expect("<p>*\u{A0}foo*</p>\n", render("*\u{A0}foo*\n"))
    }

    @TestCase
    public func ideographicSpaceStillBlocksEmphasis(): Unit {
        @Expect("<p>*\u{3000}foo*</p>\n", render("*\u{3000}foo*\n"))
    }
}

func render(source: String): String {
    let parser: Parser = Parser.builder().build()
    let renderer: HtmlRenderer = HtmlRenderer.builder().build()
    return renderer.render(parser.parse(source))
}
