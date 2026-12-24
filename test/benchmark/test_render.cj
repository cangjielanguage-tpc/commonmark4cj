// 3rd_party_lib:commonmark4cj/build/release/commonmark4cj
// 3rd_party_lib_ohos:commonmark4cj/build/aarch64-linux-ohos/commonmark4cj
// sources_file: spec.txt
//
// 性能用例：全量渲染 CommonMark spec.txt 的语法树
// 参考：cj_test/cj_bench/commonmark4cj/test_render.cj
// 注意：cj/java 对比需以 release 模式构建库（cjpm build --release），本文件用 cjc -O2 编译

import commonmark4cj.commonmark.*
import std.time.*
import std.fs.*

let BENCH_NUMS: Array<Int64> = [10, 100, 1000, 10000]

main(): Int64 {
    let spec = String.fromUtf8(File.readFrom("spec.txt"))
    let parser = Parser.builder().build()
    let renderer = HtmlRenderer.builder().build()
    let specNode = parser.parse(spec)
    for (num in BENCH_NUMS) {
        renderWholeSpec(renderer, specNode, num)
    }
    return 0
}

func renderWholeSpec(renderer: HtmlRenderer, specNode: Node, num: Int64): Unit {
    let start = MonoTime.now()
    for (_ in 0..num) {
        renderer.render(specNode)
    }
    let end = (MonoTime.now() - start).toNanoseconds()
    println("[ PASSED ] CASE: TestSuitecommonMarkRender_${num} (${end} ns, ${end / num} ns/op)\n")
}
