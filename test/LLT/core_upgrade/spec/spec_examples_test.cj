// RESOURCES: spec.txt
// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// CommonMark spec 0.31.2 全量示例回归。
// 逐条解析 spec.txt 中的 652 个示例，以 HtmlRenderer(percentEncodeUrls=true) 渲染后
// 与规范期望 HTML 精确比对。允许清单中的示例为已知偏差（见 allowlistNumbers），
// 其数量只能随 C1-C6 修复递减，不允许新增。
//
// 对齐上游 commonmark-java 0.33.0：
//   commonmark/src/test/java/org/commonmark/test/SpecCoreTest.java
//   commonmark-test-util/src/main/java/org/commonmark/testutil/example/ExampleReader.java

import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*

let EXAMPLE_FENCE: String = "````````````````````````````````"

// 已知偏差示例编号（全局序号，从 1 开始）。每一项都必须对应台账中的修复项；
// 修复完成后从本清单删除，C6 时要求清单为空或全部有文档说明。
let allowlistNumbers: Array<Int64> = []

@Test
public class SpecExamplesTest {
    @TestCase
    public func allSpecExamples(): Unit {
        let spec: String = String.fromUtf8(File.readFrom("spec.txt"))
        let allowlist = HashSet<Int64>()
        for (n in allowlistNumbers) {
            allowlist.add(n)
        }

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
        var allowlisted: Int64 = 0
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
                    let actual: String = renderer.render(parser.parse(sourceText))
                    if (actual == expected) {
                        passed++
                    } else {
                        failed++
                        if (allowlist.contains(exampleNumber)) {
                            allowlisted++
                        } else {
                            unexpected.add(exampleNumber)
                            println("SPEC FAIL #${exampleNumber} [${section}]")
                            println("  source  : ${preview(sourceText)}")
                            println("  expected: ${preview(expected)}")
                            println("  actual  : ${preview(actual)}")
                            @PowerAssert(actual == expected)
                        }
                    }
                } else {
                    html.append(line.replace("→", "\t"))
                    html.append('\n')
                }
            }
        }

        println("SPEC TOTAL=${total} PASSED=${passed} FAILED=${failed} ALLOWLISTED=${allowlisted} UNEXPECTED=${unexpected.size}")
        @PowerAssert(total == 652)
        @PowerAssert(unexpected.isEmpty())
    }
}

func preview(s: String): String {
    let maxRunes: Int64 = 120
    let runes = s.toRuneArray()
    let sb = StringBuilder()
    let limit: Int64 = if (runes.size > maxRunes) { maxRunes } else { runes.size }
    for (i in 0..limit) {
        let r = runes[i]
        if (r == r'\n') {
            sb.append("\\n")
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
