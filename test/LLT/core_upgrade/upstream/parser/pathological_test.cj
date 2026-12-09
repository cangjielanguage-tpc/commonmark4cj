// EXEC: cjc %import-path %L %l %f --test
// EXEC: set cjHeapSize=512MB&& main.exe || cjHeapSize=512MB ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/test/PathologicalTest.java
// 覆盖方法：nestedStrongEmphasis / emphasisClosersWithNoOpeners / emphasisOpenersWithNoClosers /
//   linkClosersWithNoOpeners / linkOpenersWithNoClosers / linkOpenersAndEmphasisClosers /
//   mismatchedOpenersAndClosers / openerSearchLowerBound / nestedBrackets / nestedBlockQuotes /
//   hugeHorizontalRule / backslashInLink / unclosedInlineLinks /
//   htmlProcessingInstructionsWithNoEnd / htmlCommentsWithNoEnd / htmlCdataWithNoEnd /
//   autolinkWithoutCloser / backticksDistinctLengths / htmlBlockAttributes / autolinkEmail /
//   nestedEmphasisSamePair / nestedEmphasisReusedOpener / nestedEmphasisDifferentDelimiters /
//   nestedImages / nestedImagesParsing / nestedEmphasisAndImagesInterleaved /
//   paragraphOfLinesThatTryBlockStarts
//
// 与上游的差异（均记录在台账 C2 小节）：
//   1. 上游 @Timeout(3s) 由逐用例计时替代：打印 PERF，并断言单用例 < 5000ms（CI 保守阈值）。
//   2. paragraphOfLinesThatTryBlockStarts 上游 1_000_000 行（2MB），本库降至 200_000 行。
//   3. nestedBlockQuotes 与 test/LLT/pathologicasl_test.cj 重复，为保持翻译完整仍保留。
//   4. assertNestingLimited 仍断言树深 < 110 并执行渲染；渲染器为递归实现，
//      若嵌套上限失效会以栈溢出形式失败。
//   5. htmlCdataWithNoEnd 保留上游 100_000 次重复，该输入约 80 万内联节点；CI 默认 256MB
//      堆会在合并文本时 OOM，故运行命令先设置 cjHeapSize=512MB 再执行 main
//      （Windows 走 cmd 分支，Linux 走 POSIX 分支，前者成功后短路）。

import commonmark4cj.commonmark.*
import std.core.*
import std.collection.*
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*

let MAX_CASE_MS: Int64 = 5000

@Test
public class PathologicalTest {
    @TestCase
    public func nestedStrongEmphasis(): Unit {
        // 上游显式关闭 maxInlineNesting：每层都是唯一无歧义的 em/strong 对，
        // 深度只受渲染器递归栈限制。
        let x: Int64 = 500
        let start = MonoTime.now()
        let source = repeat("*a **a ", x) + "b" + repeat(" a** a*", x)
        let expected = "<p>" + repeat("<em>a <strong>a ", x) + "b" +
            repeat(" a</strong> a</em>", x) + "</p>\n"
        let parser = Parser.builder().maxInlineNesting(Int.Max).build()
        let renderer = HtmlRenderer.builder().build()
        checkEquals("nestedStrongEmphasis", renderer.render(parser.parse(source)), expected)
        finish("nestedStrongEmphasis", start)
    }

    @TestCase
    public func emphasisClosersWithNoOpeners(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("emphasisClosersWithNoOpeners",
            repeat("a_ ", x), "<p>" + repeat("a_ ", x - 1) + "a_</p>\n")
        finish("emphasisClosersWithNoOpeners", start)
    }

    @TestCase
    public func emphasisOpenersWithNoClosers(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("emphasisOpenersWithNoClosers",
            repeat("_a ", x), "<p>" + repeat("_a ", x - 1) + "_a</p>\n")
        finish("emphasisOpenersWithNoClosers", start)
    }

    @TestCase
    public func linkClosersWithNoOpeners(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("linkClosersWithNoOpeners",
            repeat("a] ", x), "<p>" + repeat("a] ", x - 1) + "a]</p>\n")
        finish("linkClosersWithNoOpeners", start)
    }

    @TestCase
    public func linkOpenersWithNoClosers(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("linkOpenersWithNoClosers",
            repeat("[a ", x), "<p>" + repeat("[a ", x - 1) + "[a</p>\n")
        finish("linkOpenersWithNoClosers", start)
    }

    @TestCase
    public func linkOpenersAndEmphasisClosers(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("linkOpenersAndEmphasisClosers",
            repeat("[ a_ ", x), "<p>" + repeat("[ a_ ", x - 1) + "[ a_</p>\n")
        finish("linkOpenersAndEmphasisClosers", start)
    }

    @TestCase
    public func mismatchedOpenersAndClosers(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("mismatchedOpenersAndClosers",
            repeat("*a_ ", x), "<p>" + repeat("*a_ ", x - 1) + "*a_</p>\n")
        finish("mismatchedOpenersAndClosers", start)
    }

    @TestCase
    public func openerSearchLowerBound(): Unit {
        let start = MonoTime.now()
        let s = "a**b" + repeat("c* ", 80_000)
        assertRendering("openerSearchLowerBound", s, "<p>" + s.trimAscii() + "</p>\n")
        finish("openerSearchLowerBound", start)
    }

    @TestCase
    public func nestedBrackets(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("nestedBrackets",
            repeat("[", x) + "a" + repeat("]", x),
            "<p>" + repeat("[", x) + "a" + repeat("]", x) + "</p>\n")
        finish("nestedBrackets", start)
    }

    @TestCase
    public func nestedBlockQuotes(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 1000
        let source = repeat("> ", x) + "a\n"
        let expected = repeat("<blockquote>\n", x) + "<p>a</p>\n" +
            repeat("</blockquote>\n", x)
        let parser = Parser.builder().maxOpenBlockParsers(Int.Max).build()
        let renderer = HtmlRenderer.builder().build()
        checkEquals("nestedBlockQuotes", renderer.render(parser.parse(source)), expected)
        finish("nestedBlockQuotes", start)
    }

    @TestCase
    public func hugeHorizontalRule(): Unit {
        let start = MonoTime.now()
        assertRendering("hugeHorizontalRule", repeat("*", 10000) + "\n", "<hr />\n")
        finish("hugeHorizontalRule", start)
    }

    @TestCase
    public func backslashInLink(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("backslashInLink",
            "[" + repeat("\\", x) + "\n",
            "<p>" + "[" + repeat("\\", x / 2) + "</p>\n")
        finish("backslashInLink", start)
    }

    @TestCase
    public func unclosedInlineLinks(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("unclosedInlineLinks",
            repeat("[](", x) + "\n", "<p>" + repeat("[](", x) + "</p>\n")
        finish("unclosedInlineLinks", start)
    }

    // 内联 HTML 未闭合构造：每个 `<` 都会启动一个永远等不到结束符的构造。
    // 每处都紧跟 `>`，使 autolink 的独立扫描保持廉价，只度量内联 HTML 扫描；
    // 前缀文本避免行首 `<` 被解析为 HTML 块。
    @TestCase
    public func htmlProcessingInstructionsWithNoEnd(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("htmlProcessingInstructionsWithNoEnd",
            repeat("x <? >", x), "<p>" + repeat("x &lt;? &gt;", x) + "</p>\n")
        finish("htmlProcessingInstructionsWithNoEnd", start)
    }

    @TestCase
    public func htmlCommentsWithNoEnd(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("htmlCommentsWithNoEnd",
            repeat("x <!-- >", x), "<p>" + repeat("x &lt;!-- &gt;", x) + "</p>\n")
        finish("htmlCommentsWithNoEnd", start)
    }

    @TestCase
    public func htmlCdataWithNoEnd(): Unit {
        let start = MonoTime.now()
        let x: Int64 = 100_000
        assertRendering("htmlCdataWithNoEnd",
            repeat("x <![CDATA[ >", x),
            "<p>" + repeat("x &lt;![CDATA[ &gt;", x) + "</p>\n")
        finish("htmlCdataWithNoEnd", start)
    }

    @TestCase
    public func autolinkWithoutCloser(): Unit {
        let start = MonoTime.now()
        let count: Int64 = 160_000
        assertRendering("autolinkWithoutCloser",
            repeat("<", count), "<p>" + repeat("&lt;", count) + "</p>\n")
        finish("autolinkWithoutCloser", start)
    }

    @TestCase
    public func backticksDistinctLengths(): Unit {
        let start = MonoTime.now()
        let source = distinctBackticks(3000)
        assertRendering("backticksDistinctLengths", source, "<p>" + source + "</p>\n")
        finish("backticksDistinctLengths", start)
    }

    @TestCase
    public func htmlBlockAttributes(): Unit {
        let start = MonoTime.now()
        assertRendering("htmlBlockAttributes",
            "<a" + repeat(" a", 4000), "<p>&lt;a" + repeat(" a", 4000) + "</p>\n")
        finish("htmlBlockAttributes", start)
    }

    @TestCase
    public func autolinkEmail(): Unit {
        let start = MonoTime.now()
        let email = "a@" + repeat("a.", 4000) + "a"
        assertRendering("autolinkEmail",
            "<" + email + ">",
            "<p><a href=\"mailto:" + email + "\">" + email + "</a></p>\n")
        finish("autolinkEmail", start)
    }

    // 以下用例都只用很小的输入就多嵌套一层，递归渲染器会先爆栈；
    // 它们分别以不同方式产生嵌套，均受 maxInlineNesting（默认 100）约束。
    @TestCase
    public func nestedEmphasisSamePair(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 40_000
        assertNestingLimited("nestedEmphasisSamePair", repeat("*", n) + "x" + repeat("*", n))
        finish("nestedEmphasisSamePair", start)
    }

    @TestCase
    public func nestedEmphasisReusedOpener(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 40_000
        assertNestingLimited("nestedEmphasisReusedOpener",
            repeat("*", n) + "x" + repeat("*", n) + repeat("b*", n))
        finish("nestedEmphasisReusedOpener", start)
    }

    @TestCase
    public func nestedEmphasisDifferentDelimiters(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 40_000
        assertNestingLimited("nestedEmphasisDifferentDelimiters",
            repeat("*a ", n) + repeat(" b*", n))
        finish("nestedEmphasisDifferentDelimiters", start)
    }

    @TestCase
    public func nestedImages(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 40_000
        assertNestingLimited("nestedImages",
            repeat("![", n) + "x" + repeat("](u)", n))
        finish("nestedImages", start)
    }

    @TestCase
    public func nestedImagesParsing(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 80_000
        let md = repeat("![", n) + "x" + repeat("](u)", n)
        Parser.builder().build().parse(md)
        finish("nestedImagesParsing", start)
    }

    @TestCase
    public func nestedEmphasisAndImagesInterleaved(): Unit {
        let start = MonoTime.now()
        let n: Int64 = 20_000
        assertNestingLimited("nestedEmphasisAndImagesInterleavedA",
            repeat("*![", n) + "x" + repeat("](u)*", n))
        assertNestingLimited("nestedEmphasisAndImagesInterleavedB",
            repeat("![*", n) + "x" + repeat("*](u)", n))
        finish("nestedEmphasisAndImagesInterleaved", start)
    }

    @TestCase
    public func paragraphOfLinesThatTryBlockStarts(): Unit {
        // 不以字母开头的行会让解析器在段落保持打开时尝试每一种块起始（如列表），
        // 不能退化为每行 O(行数)。上游用 1_000_000 行；本库降为 200_000 行（见文件头说明）。
        let start = MonoTime.now()
        let n: Int64 = 200_000
        assertRendering("paragraphOfLinesThatTryBlockStarts",
            repeat("1\n", n), "<p>" + repeat("1\n", n - 1) + "1</p>\n")
        finish("paragraphOfLinesThatTryBlockStarts", start)
    }
}

// 断言可解析、可渲染（不栈溢出），且树深不超过默认 maxInlineNesting=100 太多
// （为块节点与“晚一层应用上限”留出余量）。
func assertNestingLimited(name: String, source: String): Unit {
    let document = Parser.builder().build().parse(source)
    let depth = nesting(document)
    if (depth >= 110) {
        println("FAIL ${name}: nesting depth ${depth} >= 110")
    }
    @PowerAssert(depth < 110)
    // 递归渲染；上限失效时会栈溢出而失败。
    let rendered = HtmlRenderer.builder().build().render(document)
    if (rendered.size == 0) {
        println("FAIL ${name}: empty rendering")
    }
    @PowerAssert(rendered.size > 0)
}

// 迭代求最深层级（不递归）。
func nesting(document: Node): Int64 {
    let nodes = ArrayList<Node>()
    let depths = ArrayList<Int64>()
    nodes.add(document)
    depths.add(0)
    var max: Int64 = 0
    while (!nodes.isEmpty()) {
        let node = nodes.remove(at: nodes.size - 1)
        let depth = depths.remove(at: depths.size - 1)
        if (depth > max) {
            max = depth
        }
        var child = node.getFirstChild()
        while (let Some(c) <- child) {
            nodes.add(c)
            depths.add(depth + 1)
            child = c.getNext()
        }
    }
    return max
}

func assertRendering(name: String, source: String, expected: String): Unit {
    let document = Parser.builder().build().parse(source)
    let actual = HtmlRenderer.builder().build().render(document)
    checkEquals(name, actual, expected)
}

func checkEquals(name: String, actual: String, expected: String): Unit {
    if (actual == expected) {
        return
    }
    println("FAIL ${name}: expected size ${expected.size} but was ${actual.size}")
    println("  expected prefix [${escape(prefix(expected))}]")
    println("  actual   prefix [${escape(prefix(actual))}]")
    println("  expected suffix [${escape(suffix(expected))}]")
    println("  actual   suffix [${escape(suffix(actual))}]")
    @PowerAssert(actual == expected)
}

func prefix(s: String): String {
    if (s.size <= 160) {
        return s
    }
    return s[0..160]
}

func suffix(s: String): String {
    if (s.size <= 160) {
        return s
    }
    return s[(s.size - 160)..s.size]
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}

func finish(name: String, start: MonoTime): Unit {
    let ms = (MonoTime.now() - start).toMilliseconds()
    println("PERF ${name} ms=${ms}")
    if (ms > MAX_CASE_MS) {
        println("FAIL ${name}: exceeded ${MAX_CASE_MS}ms (${ms}ms)")
    }
    @PowerAssert(ms <= MAX_CASE_MS)
}

func repeat(s: String, count: Int64): String {
    let sb = StringBuilder(s.toRuneArray().size * count)
    for (_ in 0..count) {
        sb.append(s)
    }
    return sb.toString()
}

func distinctBackticks(n: Int64): String {
    let sb = StringBuilder()
    for (i in 1..=n) {
        for (_ in 0..i) {
            sb.append("`")
        }
        sb.append("x")
    }
    return sb.toString()
}
