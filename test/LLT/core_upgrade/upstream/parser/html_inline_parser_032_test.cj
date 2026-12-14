// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/HtmlInlineParserTest.java
// 覆盖方法：comment / cdata / processingInstruction（0.32 连续 ??）/ afterFailedAttempt /
//   unterminatedConstructDoesNotAffectLaterParagraph / declaration（0.32 小写、无空白）

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class HtmlInlineParser032Test {

    @TestCase
    public func comment(): Unit {
        assertRendering("comment1", "inline <!---->", "<p>inline <!----></p>\n")
        assertRendering("comment2", "inline <!-- -> -->", "<p>inline <!-- -> --></p>\n")
        assertRendering("comment3", "inline <!-- -- -->", "<p>inline <!-- -- --></p>\n")
        assertRendering("comment4", "inline <!-- --->", "<p>inline <!-- ---></p>\n")
        assertRendering("comment5", "inline <!-- ---->", "<p>inline <!-- ----></p>\n")
        assertRendering("comment6", "inline <!-->-->", "<p>inline <!-->--&gt;</p>\n")
        assertRendering("comment7", "inline <!--->-->", "<p>inline <!--->--&gt;</p>\n")
    }

    @TestCase
    public func cdata(): Unit {
        assertRendering("cdata1", "inline <![CDATA[]]>", "<p>inline <![CDATA[]]></p>\n")
        assertRendering("cdata2", "inline <![CDATA[ ] ]] ]]>", "<p>inline <![CDATA[ ] ]] ]]></p>\n")
    }

    @TestCase
    public func processingInstruction(): Unit {
        assertRendering("pi1", "inline <??>", "<p>inline <??></p>\n")
        assertRendering("pi2", "inline <?a??>", "<p>inline <?a??></p>\n")
        assertRendering("pi3", "inline <?? <?php ?>", "<p>inline <?? <?php ?></p>\n")
    }

    @TestCase
    public func afterFailedAttempt(): Unit {
        assertRendering("afterFailed1", "inline <!- <!-- a -->", "<p>inline &lt;!- <!-- a --></p>\n")
        assertRendering("afterFailed2", "inline <![x]]> <![CDATA[a]]>",
            "<p>inline &lt;![x]]&gt; <![CDATA[a]]></p>\n")
        assertRendering("afterFailed3", "inline <!1> <!bar baz>", "<p>inline &lt;!1&gt; <!bar baz></p>\n")
    }

    @TestCase
    public func unterminatedConstructDoesNotAffectLaterParagraph(): Unit {
        assertRendering("unterminated1", "x <?a\n\nx <?b?>", "<p>x &lt;?a</p>\n<p>x <?b?></p>\n")
        assertRendering("unterminated2", "x <!--a\n\nx <!--b-->", "<p>x &lt;!--a</p>\n<p>x <!--b--></p>\n")
        assertRendering("unterminated3", "x <![CDATA[a\n\nx <![CDATA[b]]>",
            "<p>x &lt;![CDATA[a</p>\n<p>x <![CDATA[b]]></p>\n")
        assertRendering("unterminated4", "x <!A a\n\nx <!A b>", "<p>x &lt;!A a</p>\n<p>x <!A b></p>\n")
    }

    @TestCase
    public func declaration(): Unit {
        assertRendering("declaration1", "inline <!FOO>", "<p>inline <!FOO></p>\n")
        assertRendering("declaration2", "inline <!FOO >", "<p>inline <!FOO ></p>\n")
        assertRendering("declaration3", "inline <!FOO 'bar'>", "<p>inline <!FOO 'bar'></p>\n")
        // 0.32：小写声明与无空白声明合法
        assertRendering("declaration4", "inline <!foo bar>", "<p>inline <!foo bar></p>\n")
        assertRendering("declaration5", "inline <!foo>", "<p>inline <!foo></p>\n")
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
