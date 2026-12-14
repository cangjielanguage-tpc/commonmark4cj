// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/SpecialInputTest.java
// 覆盖方法：surrogateCharacterReferenceShouldBeReplaced
// 说明：本库字符串为 UTF-8，上游 UTF-16 代理对（如 emoji）在期望值中以对应字符表达。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class SurrogateCharacterReference033Test {

    @TestCase
    public func surrogateCharacterReferenceShouldBeReplaced(): Unit {
        assertRendering("hexD800", "&#xD800;", "<p>\u{FFFD}</p>\n")
        assertRendering("decimal55296", "&#55296;", "<p>\u{FFFD}</p>\n")
        assertRendering("hexDFFF", "&#xDFFF;", "<p>\u{FFFD}</p>\n")
        assertRendering("inline", "before&#xD800;after", "<p>before\u{FFFD}after</p>\n")
        // 代理区之外不受影响（0x1F600 即 U+1F600 GRINNING FACE）
        assertRendering("emoji", "&#x1F600;", "<p>😀</p>\n")
        assertRendering("maxCodePoint", "&#x10FFFF;", "<p>\u{10FFFF}</p>\n")
    }

    // AI：0 与越界值仍为 U+FFFD；代理区边界内外各取一点。
    @TestCase
    public func aiOtherInvalidCodePoints(): Unit {
        assertRendering("zero", "&#0;", "<p>\u{FFFD}</p>\n")
        assertRendering("tooLarge", "&#x110000;", "<p>\u{FFFD}</p>\n")
        assertRendering("surrogateStartMinusOne", "&#xD7FF;", "<p>\u{D7FF}</p>\n")
        assertRendering("surrogateEndPlusOne", "&#xE000;", "<p>\u{E000}</p>\n")
    }
}

func assertRendering(name: String, source: String, expected: String): Unit {
    let actual = HtmlRenderer.builder().build().render(Parser.builder().build().parse(source))
    if (actual != expected) {
        println("FAIL ${name}: expected [${escape(expected)}] but was [${escape(actual)}]")
    }
    @Expect(expected, actual)
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}
