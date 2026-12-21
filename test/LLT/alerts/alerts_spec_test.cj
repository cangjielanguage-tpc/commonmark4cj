// RESOURCES: alerts-spec.txt
// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-gfm-alerts/src/test/java/org/commonmark/ext/gfm/alerts/AlertsSpecTest.java
// 读取 alerts-spec.txt 中的 example alert 用例，使用 softbreak("<br>\n") 与 GitHub 渲染对比。

import commonmark4cj.alerts.*
import commonmark4cj.commonmark.*
import std.collection.*
import std.core.*
import std.fs.*
import std.unittest.*
import std.unittest.testmacro.*

let ALERTS_EXAMPLE_FENCE: String = "````````````````````````````````"

@Test
public class AlertsSpecTest {
    @TestCase
    public func allAlertSpecExamples(): Unit {
        let spec: String = String.fromUtf8(File.readFrom("alerts-spec.txt"))
        let extensions: Iterable<Extension> = ArrayList<Extension>([AlertsExtension.create()])
        let parser: Parser = Parser.builder().extensions(extensions).build()
        let renderer: HtmlRenderer = HtmlRenderer.builder()
            .extensions(extensions)
            .softbreak("<br>\n")
            .build()

        var state: Int64 = 0 // 0=示例外, 1=源文档, 2=期望 HTML
        var section: String = ""
        var exampleNumber: Int64 = 0
        var source = StringBuilder()
        var html = StringBuilder()
        var total: Int64 = 0
        var passed: Int64 = 0

        for (line in spec.lines()) {
            if (state == 0) {
                if (line.startsWith("#")) {
                    section = line.replace("#", "").trimAscii()
                }
                if (line.startsWith(ALERTS_EXAMPLE_FENCE + " example")) {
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
                if (line == ALERTS_EXAMPLE_FENCE) {
                    state = 0
                    total++
                    let sourceText: String = source.toString()
                    let expected: String = html.toString()
                    let actual: String = renderer.render(parser.parse(sourceText))
                    if (actual == expected) {
                        passed++
                    } else {
                        println("ALERTS SPEC FAIL #${exampleNumber} [${section}]")
                        println("  source  : ${previewText(sourceText)}")
                        println("  expected: ${previewText(expected)}")
                        println("  actual  : ${previewText(actual)}")
                        @PowerAssert(actual == expected)
                    }
                } else {
                    html.append(line.replace("→", "\t"))
                    html.append('\n')
                }
            }
        }

        println("ALERTS SPEC TOTAL=${total} PASSED=${passed}")
        @PowerAssert(total == 33)
        @PowerAssert(passed == total)
    }
}

func previewText(s: String): String {
    let maxRunes: Int64 = 160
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
