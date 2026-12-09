// RESOURCES: spec.txt
// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// CommonMark spec 0.31.2 全量示例 MarkdownRenderer 往返回归。
// 对每个示例执行 parse -> MarkdownRenderer -> parse -> HtmlRenderer，
// 与规范期望 HTML 精确比对，验证 MarkdownRenderer 输出语义无损。
//
// 对齐上游 commonmark-java 0.33.0：
//   commonmark/src/test/java/org/commonmark/test/SpecMarkdownRendererTest.java

import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*

let EXAMPLE_FENCE: String = "````````````````````````````````"

@Test
public class SpecMarkdownRoundTripTest {
    @TestCase
    public func allSpecExamplesRoundTrip(): Unit {
        let spec: String = String.fromUtf8(File.readFrom("spec.txt"))
        let parser: Parser = Parser.builder().build()
        let markdownRenderer: MarkdownRenderer = MarkdownRenderer.builder().build()
        let htmlRenderer: HtmlRenderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

        var state: Int64 = 0 // 0=示例外, 1=源文档, 2=期望 HTML
        var section: String = ""
        var exampleNumber: Int64 = 0
        var source = StringBuilder()
        var html = StringBuilder()

        var total: Int64 = 0
        var passed: Int64 = 0
        var failed: Int64 = 0
        let unexpected = ArrayList<Int64>()

        for (line in spec.lines()) {
            if (state == 0) {
                if (line.startsWith("#")) {
                    section = line.replace("#", "").trimAscii()
                }
                if (line.startsWith(EXAMPLE_FENCE + " example")) {
                    state = 1
                    exampleNumber++
                    source = StringBuilder()
                    html = StringBuilder()
                }
            } else if (state == 1) {
                if (line == ".") {
                    state = 2
                } else {
                    source.append(line.replace("→", "\t"))
                    source.append('\n')
                }
            } else {
                if (line == EXAMPLE_FENCE) {
                    state = 0
                    total++
                    let sourceText: String = source.toString()
                    let expected: String = html.toString()
                    let markdown: String = markdownRenderer.render(parser.parse(sourceText))
                    let actual: String = htmlRenderer.render(parser.parse(markdown))
                    if (actual == expected) {
                        passed++
                    } else {
                        failed++
                        unexpected.add(exampleNumber)
                        println("SPEC ROUNDTRIP FAIL #${exampleNumber} [${section}]")
                        println("  source  : ${preview(sourceText)}")
                        println("  markdown: ${preview(markdown)}")
                        println("  expected: ${preview(expected)}")
                        println("  actual  : ${preview(actual)}")
                        @PowerAssert(actual == expected)
                    }
                } else {
                    html.append(line.replace("→", "\t"))
                    html.append('\n')
                }
            }
        }

        println("SPEC ROUNDTRIP TOTAL=${total} PASSED=${passed} FAILED=${failed} UNEXPECTED=${unexpected.size}")
        @PowerAssert(total == 652)
        @PowerAssert(unexpected.isEmpty())
    }
}

func preview(s: String): String {
    let maxRunes: Int64 = 160
    let runes = s.toRuneArray()
    let sb = StringBuilder()
    let limit: Int64 = if (runes.size > maxRunes) { maxRunes } else { runes.size }
    for (i in 0..limit) {
        let r = runes[i]
        if (r == r'\n') {
            sb.append("\\n")
        } else if (r == r'\r') {
            sb.append("\\r")
        } else if (r == r'\t') {
            sb.append("→")
        } else {
            sb.append(r)
        }
    }
    if (runes.size > maxRunes) {
        sb.append("...")
    }
    return sb.toString()
}
