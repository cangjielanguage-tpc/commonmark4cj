// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// C2 病态输入线性化门禁（由 C0 的 21 项诊断基准演化而来）。
//
// 断言策略（对齐路线图“阈值取保守值，优先断言算法级行为”）：
//   1. 同一构造取 small 与 big 两档输入（big 的输入字节数约为 small 的 4 倍），
//      线性实现耗时应约 4 倍；每档取两次运行的最小值以抑制 CI 上的 GC/JIT 抖动，
//      再断言 big <= 12 * small + 50ms（CI 实测线性构造约 10 倍；二次实现约 16 倍，会失败）。
//   2. 单档绝对上限 5000ms（上游 PathologicalTest 的 @Timeout 为 3s，这里再放宽）。
//   3. 嵌套类输入额外断言树深 < 110（默认 maxInlineNesting=100 + 余量），
//      并执行渲染（递归渲染器在上限失效时会栈溢出）。
//
// 输出格式：GATE <name> small=<n> big=<n> smallMs=<ms> bigMs=<ms>
// 对应的精确输出断言见 test/LLT/core_upgrade/upstream/parser/pathological_test.cj。

import commonmark4cj.commonmark.*
import std.core.*
import std.collection.*
import std.time.*
import std.unittest.*
import std.unittest.testmacro.*

let MAX_SINGLE_MS: Int64 = 5000
let MAX_RATIO: Int64 = 12
let RATIO_SLACK_MS: Int64 = 50

@Test
public class PathologicalBaselineTest {
    @TestCase
    public func openerSearchLowerBound(): Unit {
        gateLinear("openerSearchLowerBound", openerSource, 5_000, 20_000, true)
    }

    @TestCase
    public func emphasisClosersWithNoOpeners(): Unit {
        gateLinear("emphasisClosersWithNoOpeners", emphasisClosersSource, 10_000, 40_000, true)
    }

    @TestCase
    public func mismatchedOpenersAndClosers(): Unit {
        gateLinear("mismatchedOpenersAndClosers", mismatchedSource, 5_000, 20_000, true)
    }

    @TestCase
    public func nestedBrackets(): Unit {
        gateLinear("nestedBrackets", bracketsSource, 25_000, 100_000, true)
    }

    @TestCase
    public func backticksDistinctLengths(): Unit {
        gateLinear("backticksDistinctLengths", backticksSource, 1_500, 3_000, true)
    }

    @TestCase
    public func htmlProcessingInstructionsWithNoEnd(): Unit {
        gateLinear("htmlProcessingInstructionsWithNoEnd", piSource, 25_000, 100_000, true)
    }

    @TestCase
    public func autolinkWithoutCloser(): Unit {
        gateLinear("autolinkWithoutCloser", autolinkSource, 40_000, 160_000, true)
    }

    @TestCase
    public func paragraphOfLinesThatTryBlockStarts(): Unit {
        gateLinear("paragraphOfLinesThatTryBlockStarts", paragraphSource, 50_000, 200_000, true)
    }

    @TestCase
    public func nestedImages(): Unit {
        gateNestedImages()
    }
}

// 参数化输入构造 + 双档耗时门禁。measure 返回 (耗时毫秒, 渲染输出长度；未渲染为 -1)。
func gateLinear(name: String, sourceBuilder: (Int64) -> String, small: Int64, big: Int64,
    doRender: Bool): Unit {
    let smallResult = measureBest(sourceBuilder(small), doRender, 2)
    let bigResult = measureBest(sourceBuilder(big), doRender, 2)
    let smallMs = smallResult[0]
    let bigMs = bigResult[0]
    report(name, small, big, smallMs, bigMs)
    if (doRender) {
        @PowerAssert(bigResult[1] > 0)
    }
    @PowerAssert(bigMs <= MAX_SINGLE_MS)
    let allowed = MAX_RATIO * smallMs + RATIO_SLACK_MS
    @PowerAssert(bigMs <= allowed)
}

// 深层图片括号：解析线性 + 嵌套深度有界 + 可渲染。
func gateNestedImages(): Unit {
    let smallMs = measureBest(imagesSource(20_000), false, 2)[0]
    let bigMd = imagesSource(80_000)
    let bigResult = measureBest(bigMd, false, 2)
    let bigMs = bigResult[0]
    report("nestedImagesParsing", 20_000, 80_000, smallMs, bigMs)
    @PowerAssert(bigMs <= MAX_SINGLE_MS)
    let allowed = MAX_RATIO * smallMs + RATIO_SLACK_MS
    @PowerAssert(bigMs <= allowed)

    let document = Parser.builder().build().parse(bigMd)
    let depth = nesting(document)
    @PowerAssert(depth < 110)
    let rendered = HtmlRenderer.builder().build().render(document)
    @PowerAssert(rendered.size > 0)
}

func measure(source: String, doRender: Bool): (Int64, Int64) {
    let start = MonoTime.now()
    let document = Parser.builder().build().parse(source)
    var renderedSize: Int64 = -1
    if (doRender) {
        renderedSize = HtmlRenderer.builder().build().render(document).size
    }
    return ((MonoTime.now() - start).toMilliseconds(), renderedSize)
}

// 多次测量取最小值，降低 CI 上 GC/JIT 抖动对线性比值判定的影响。
func measureBest(source: String, doRender: Bool, times: Int64): (Int64, Int64) {
    var best: (Int64, Int64) = measure(source, doRender)
    for (_ in 1..times) {
        let current = measure(source, doRender)
        if (current[0] < best[0]) {
            best = current
        }
    }
    return best
}

func report(name: String, small: Int64, big: Int64, smallMs: Int64, bigMs: Int64): Unit {
    println("GATE ${name} small=${small} big=${big} smallMs=${smallMs} bigMs=${bigMs}")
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

func openerSource(n: Int64): String {
    return "a**b" + rep("c* ", n)
}

func emphasisClosersSource(n: Int64): String {
    return rep("a_ ", n)
}

func mismatchedSource(n: Int64): String {
    return rep("*a_ ", n)
}

func bracketsSource(n: Int64): String {
    return rep("[", n) + "a" + rep("]", n)
}

func backticksSource(n: Int64): String {
    let sb = StringBuilder()
    for (i in 1..=n) {
        for (_ in 0..i) {
            sb.append("`")
        }
        sb.append("x")
    }
    return sb.toString()
}

func piSource(n: Int64): String {
    return rep("x <? >", n)
}

func autolinkSource(n: Int64): String {
    return rep("<", n)
}

func paragraphSource(n: Int64): String {
    return rep("1\n", n)
}

func imagesSource(n: Int64): String {
    return rep("![", n) + "x" + rep("](u)", n)
}

func rep(s: String, count: Int64): String {
    let sb = StringBuilder(s.toRuneArray().size * count)
    for (_ in 0..count) {
        sb.append(s)
    }
    return sb.toString()
}
