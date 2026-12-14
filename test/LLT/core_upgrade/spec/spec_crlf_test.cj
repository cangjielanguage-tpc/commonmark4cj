// RESOURCES: spec.txt
// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// CommonMark spec 0.31.2 全量示例 CRLF 回归。
// 将每个示例的源文档换行统一替换为 \r\n 后解析渲染，
// 与规范（LF 基准）期望 HTML 精确比对，验证 CRLF 与 LF 行为一致。
//
// 对齐上游 commonmark-java 0.33.0：
//   commonmark/src/test/java/org/commonmark/test/SpecCrLfCoreTest.java

import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*

let EXAMPLE_FENCE: String = "````````````````````````````````"

@Test
public class SpecCrlfTest {
    @TestCase
    public func allSpecExamplesWithCrLf(): Unit {
        let spec: String = String.fromUtf8(File.readFrom("spec.txt"))
        let parser: Parser = Parser.builder().build()
        let renderer: HtmlRenderer = HtmlRenderer.builder().percentEncodeUrls(true).build()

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
                    let crlfSource: String = sourceText.replace("\n", "\r\n")
                    let expected: String = html.toString()
                    let actual: String = renderer.render(parser.parse(crlfSource))
                    if (actual == expected) {
                        passed++
                    } else {
                        failed++
                        unexpected.add(exampleNumber)
                        println("SPEC CRLF FAIL #${exampleNumber} [${section}]")
                        println("  source  : ${preview(sourceText)}")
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

        println("SPEC CRLF TOTAL=${total} PASSED=${passed} FAILED=${failed} UNEXPECTED=${unexpected.size}")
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
