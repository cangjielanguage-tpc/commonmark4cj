// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：C4（文本渲染器 0.33 对齐）
//   C4-hardbreak：硬换行不污染后续行（0.27.1）
//   C4-nested-prefix：深层嵌套列表前缀按 marker 宽度累积（0.27.1 同一行嵌套列表）
//   C4-strip：STRIP 模式下列表/标题/块的输出
//   C4-block-prefix：SEPARATE_BLOCKS 下块分隔符后的前缀重写
//   C4-writer：TextContentWriter 连续 line()、STRIP block() 语义

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class TextContentNodeRendererTest {
    @TestCase
    public func hardBreakDoesNotLeak(): Unit {
        let source = "foo  \nbar\nbaz\n"
        @PowerAssert("foo\nbar\nbaz" == render(source, LineBreakRendering.COMPACT))
        @PowerAssert("foo bar baz" == render(source, LineBreakRendering.STRIP))
    }

    @TestCase
    public func deepNestedListPrefixes(): Unit {
        let source = "- a\n  - b\n    - c\n"
        @PowerAssert("- a\n  - b\n    - c" == render(source, LineBreakRendering.COMPACT))
    }

    @TestCase
    public func wideOrderedMarkerPrefix(): Unit {
        let source = "10. a\n    1. b\n"
        @PowerAssert("10. a\n    1. b" == render(source, LineBreakRendering.COMPACT))
    }

    @TestCase
    public func looseBlockQuoteSeparateBlocks(): Unit {
        let source = "> a\n>\n> b\n"
        @PowerAssert("«a\nb»" == render(source, LineBreakRendering.COMPACT))
        @PowerAssert("«a\n\nb»" == render(source, LineBreakRendering.SEPARATE_BLOCKS))
    }

    @TestCase
    public func stripModeMarkers(): Unit {
        // 无序列表标记在 STRIP 下省略，有序列表标记保留
        @PowerAssert("1. a b" == render("1. a\n   - b\n", LineBreakRendering.STRIP))
        @PowerAssert("a b" == render("- a\n- b\n", LineBreakRendering.STRIP))
    }

    @TestCase
    public func headingInBlockQuote(): Unit {
        @PowerAssert("«H\nfoo»" == render("> # H\n> foo\n", LineBreakRendering.COMPACT))
    }

    @TestCase
    public func writerLineAlwaysWrites(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write("a")
        writer.line()
        writer.line()
        writer.write("b")
        @PowerAssert("a\n\nb" == sb.toString())
    }

    @TestCase
    public func writerStripBlock(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb, LineBreakRendering.STRIP)
        writer.write("a")
        writer.block()
        writer.write("b")
        @PowerAssert("a b" == sb.toString())
    }

    func render(source: String, lineBreakRendering: LineBreakRendering): String {
        let renderer = TextContentRenderer.builder().lineBreakRendering(lineBreakRendering).build()
        return renderer.render(Parser.builder().build().parse(source))
    }
}
