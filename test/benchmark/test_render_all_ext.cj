// 3rd_party_lib:commonmark4cj/build/release/commonmark4cj
// 3rd_party_lib_ohos:commonmark4cj/build/aarch64-linux-ohos/commonmark4cj
// sources_file: all_plugins.md
//
// 性能用例：加载全部扩展渲染 all_plugins.md 的语法树（覆盖 table/strikethrough/ins/
// heading-anchor/image-attributes/task-list-items/yaml-front-matter/autolink/gfm-alerts/footnotes）
// 注意：cj/java 对比需以 release 模式构建库（cjpm build --release），本文件用 cjc -O2 编译

import commonmark4cj.commonmark.*
import commonmark4cj.alerts.*
import commonmark4cj.autolink.*
import commonmark4cj.footnotes.*
import commonmark4cj.headinganchor.*
import commonmark4cj.imageattributes.*
import commonmark4cj.ins.*
import commonmark4cj.strikethrough.*
import commonmark4cj.table.*
import commonmark4cj.tasklistitems.*
import commonmark4cj.yamlfrontmatter.*
import std.collection.*
import std.time.*
import std.fs.*

let BENCH_NUMS: Array<Int64> = [10, 100, 1000, 10000]

main(): Int64 {
    let content = String.fromUtf8(File.readFrom("all_plugins.md"))
    let extensions = allExtensions()
    let parser = Parser.builder().extensions(extensions).build()
    let renderer = HtmlRenderer.builder().extensions(extensions).build()
    let node = parser.parse(content)
    for (num in BENCH_NUMS) {
        renderAllPlugins(renderer, node, num)
    }
    return 0
}

func allExtensions(): ArrayList<Extension> {
    let extensions = ArrayList<Extension>()
    extensions.add(AlertsExtension.create())
    extensions.add(AutolinkExtension.create())
    extensions.add(FootnotesExtension.create())
    extensions.add(HeadingAnchorExtension.create())
    extensions.add(ImageAttributesExtension.create())
    extensions.add(InsExtension.create())
    extensions.add(StrikethroughExtension.create())
    extensions.add(TablesExtension.create())
    extensions.add(TaskListItemsExtension.create())
    extensions.add(YamlFrontMatterExtension.create())
    return extensions
}

func renderAllPlugins(renderer: HtmlRenderer, node: Node, num: Int64): Unit {
    let start = MonoTime.now()
    for (_ in 0..num) {
        renderer.render(node)
    }
    let end = (MonoTime.now() - start).toNanoseconds()
    println("[ PASSED ] CASE: TestSuiteAllExtRender_${num} (${end} ns, ${end / num} ns/op)\n")
}
