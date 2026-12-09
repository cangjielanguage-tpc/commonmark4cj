// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译 + AI 回归：commonmark-java 0.30.1 修复 #459
//   commonmark/src/test/java/org/commonmark/test/SpecialInputTest.java
//   方法：codeSpansAfterUnclosedBackticks
// 背景：0.30.0 引入“未闭合反引号串后的代码跨度解析错误”，0.30.1 修复。
// 本库在 C2 为反引号扫描加入 backtickPositions/scannedToEnd 记忆化，
// 该用例用于守护“先扫描到输入末尾、再遇到后续代码跨度”的路径。

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class BackticksAfterUnclosed0301Test {
    // 上游原用例。
    @TestCase
    public func codeSpansAfterUnclosedBackticks(): Unit {
        @PowerAssert("<p>`` <code>a</code> <code>c</code></p>\n" == render("`` `a` `c`"))
        @PowerAssert(
            "<p>`` <code>a</code> <code>c</code> <code>e</code></p>\n" == render("`` `a` `c` `e`")
        )
    }

    // AI：一个未闭合的长反引号串之后连续出现多个合法代码跨度。
    @TestCase
    public func aiMultipleSpansAfterUnclosedRun(): Unit {
        @PowerAssert(
            "<p>```` <code>a</code> ``` <code>b</code> <code>c</code></p>\n" ==
                render("```` `a` ``` `b` `c`")
        )
    }

    // AI：未闭合串与合法代码跨度交错，且长度各不同。
    @TestCase
    public func aiUnclosedLongerRunsInterleaved(): Unit {
        @PowerAssert(
            "<p>``` <code>a</code> `` <code>b</code> ```` <code>c</code></p>\n" ==
                render("``` `a` `` `b` ```` `c`")
        )
    }

    func render(source: String): String {
        let parser = Parser.builder().build()
        let renderer = HtmlRenderer.builder().build()
        return renderer.render(parser.parse(source))
    }
}
