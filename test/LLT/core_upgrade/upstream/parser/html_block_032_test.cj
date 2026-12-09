// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：
// - spec 0.31.2 #171：HTML block type 1 的 <textarea> 在空行后继续到闭合标签
// - commonmark-java 0.32.0：HTML declaration 允许小写字母（#469）
// - commonmark-java 0.33.0 HtmlBlockParser：type 6 增加 <search> 标签
// AI 补充：type 6/7 仍由空行结束，type 1 不受空行影响。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class HtmlBlock032Test {

    @TestCase
    public func textareaBlankLines(): Unit {
        @Expect("<textarea>\n\n*foo*\n\n_bar_\n\n</textarea>\n",
            render("<textarea>\n\n*foo*\n\n_bar_\n\n</textarea>\n"))
    }

    @TestCase
    public func scriptBlankLines(): Unit {
        @Expect("<script>\n\nvar a = 1;\n\n</script>\n",
            render("<script>\n\nvar a = 1;\n\n</script>\n"))
    }

    @TestCase
    public func styleBlankLines(): Unit {
        @Expect("<style>\n\np {}\n\n</style>\n",
            render("<style>\n\np {}\n\n</style>\n"))
    }

    @TestCase
    public func preBlankLines(): Unit {
        @Expect("<pre>\n\ntext\n\n</pre>\n",
            render("<pre>\n\ntext\n\n</pre>\n"))
    }

    @TestCase
    public func lowercaseDeclaration(): Unit {
        @Expect("<!doctype html>\n", render("<!doctype html>\n"))
    }

    @TestCase
    public func mixedCaseDeclaration(): Unit {
        @Expect("<!DoCtYpE html>\n", render("<!DoCtYpE html>\n"))
    }

    @TestCase
    public func searchTag(): Unit {
        @Expect("<search>\nfoo\n</search>\n", render("<search>\nfoo\n</search>\n"))
    }

    @TestCase
    public func type6EndedByBlankLine(): Unit {
        @Expect("<div>\nfoo\n<p>bar</p>\n", render("<div>\nfoo\n\nbar\n"))
    }

    @TestCase
    public func type7EndedByBlankLine(): Unit {
        @Expect("<custom-tag>\nfoo\n<p>bar</p>\n", render("<custom-tag>\nfoo\n\nbar\n"))
    }
}

func render(source: String): String {
    let parser: Parser = Parser.builder().build()
    let renderer: HtmlRenderer = HtmlRenderer.builder().build()
    return renderer.render(parser.parse(source))
}
