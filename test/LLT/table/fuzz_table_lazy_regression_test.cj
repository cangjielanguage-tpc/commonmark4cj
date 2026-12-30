// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// Fuzz 回归用例：BUG-02（表格遇 pipe-only 行未关闭，因懒续行读取了缓存的 canLazyFlag）

import commonmark4cj.commonmark.*
import commonmark4cj.table.*
import std.unittest.*
import std.unittest.testmacro.*

private func renderWithTable(input: String): String {
    let exts: Array<Extension> = [TablesExtension.create()]
    let parser = Parser.builder().extensions(exts).build()
    let renderer = HtmlRenderer.builder().extensions(exts).build()
    return renderer.render(parser.parse(input))
}

@Test
public class FuzzTableLazyRegressionTest {
    @TestCase
    public func tableClosesOnPipeOnlyBodyLine(): Unit {
        let expected = "<table>\n<thead>\n<tr>\n<th>a</th>\n</tr>\n</thead>\n</table>\n<p>|</p>\n"
        @Expect(expected, renderWithTable("| a |\n| - |\n|\n"))
    }

    @TestCase
    public func minimalPipeOnlyLineClosesTable(): Unit {
        // 最小复现 b'|\n-|\n|'：行 1 '-|' 开启分隔行，行 2 仅 '|' 必须结束表格并成为段落
        let expected = "<table>\n<thead>\n<tr></tr>\n</thead>\n</table>\n<p>|</p>\n"
        @Expect(expected, renderWithTable("|\n-|\n|"))
    }
}
