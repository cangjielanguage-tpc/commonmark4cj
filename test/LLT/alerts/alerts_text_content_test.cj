// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-gfm-alerts/src/test/java/org/commonmark/ext/gfm/alerts/AlertsTextContentRendererTest.java

import commonmark4cj.alerts.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class AlertsTextContentRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([AlertsExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()

    private static let COMPACT_RENDERER: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS).build()
    private static let SEPARATE_RENDERER: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS)
        .lineBreakRendering(LineBreakRendering.SEPARATE_BLOCKS)
        .build()
    private static let STRIPPED_RENDERER: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS)
        .lineBreakRendering(LineBreakRendering.STRIP)
        .build()

    private static let EXTENSIONS_CUSTOM_TITLES: Iterable<Extension> = ArrayList<Extension>([
        AlertsExtension.builder()
            .allowCustomTitles(true)
            .allowNestedAlerts(true)
            .build()
    ])
    private static let PARSER_CUSTOM_TITLES: Parser = Parser.builder().extensions(EXTENSIONS_CUSTOM_TITLES).build()

    private static let COMPACT_RENDERER_CUSTOM: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES).build()
    private static let SEPARATE_RENDERER_CUSTOM: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES)
        .lineBreakRendering(LineBreakRendering.SEPARATE_BLOCKS)
        .build()
    private static let STRIPPED_RENDERER_CUSTOM: TextContentRenderer = TextContentRenderer.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES)
        .lineBreakRendering(LineBreakRendering.STRIP)
        .build()

    @TestCase
    public func alertNoBody(): Unit {
        let source = "> [!NOTE]"
        assertCompact(source, "Note")
        assertSeparate(source, "Note")
        assertStripped(source, "Note")
    }

    @TestCase
    public func alertWithBody(): Unit {
        let source = "> [!NOTE]\n> Body text"
        assertCompact(source, "Note\nBody text")
        assertSeparate(source, "Note\n\nBody text")
        assertStripped(source, "Note: Body text")
    }

    @TestCase
    public func alertWithMultilineBody(): Unit {
        let source = "> [!WARNING]\n> First line\n> Second line"
        assertCompact(source, "Warning\nFirst line\nSecond line")
        assertSeparate(source, "Warning\n\nFirst line\nSecond line")
        assertStripped(source, "Warning: First line Second line")
    }

    @TestCase
    public func alertWithParagraphBody(): Unit {
        let source = "> [!IMPORTANT]\n>\n> First paragraph\n>\n> Second paragraph"
        assertCompact(source, "Important\nFirst paragraph\nSecond paragraph")
        assertSeparate(source, "Important\n\nFirst paragraph\n\nSecond paragraph")
        assertStripped(source, "Important: First paragraph Second paragraph")
    }

    @TestCase
    public func multipleAlerts(): Unit {
        let source = "> [!NOTE]\n> First\n\n> [!TIP]\n> Second"
        assertCompact(source, "Note\nFirst\nTip\nSecond")
        assertSeparate(source, "Note\n\nFirst\n\nTip\n\nSecond")
        assertStripped(source, "Note: First Tip: Second")
    }

    @TestCase
    public func alertWithInlineFormatting(): Unit {
        let source = "> [!NOTE]\n> This has *emphasis* and **strong**"
        assertCompact(source, "Note\nThis has emphasis and strong")
        assertSeparate(source, "Note\n\nThis has emphasis and strong")
        assertStripped(source, "Note: This has emphasis and strong")
    }

    // Custom titles

    @TestCase
    public func alertWithCustomTitle(): Unit {
        let source = "> [!NOTE] Custom title\n> This has *emphasis* and **strong**"
        assertCompactCustomTitles(source, "Custom title\nThis has emphasis and strong")
        assertSeparateCustomTitles(source, "Custom title\n\nThis has emphasis and strong")
        assertStrippedCustomTitles(source, "Custom title: This has emphasis and strong")
    }

    @TestCase
    public func alertWithCustomTitleNoBody(): Unit {
        let source = "> [!NOTE] Custom _title_"
        assertCompactCustomTitles(source, "Custom title")
        assertSeparateCustomTitles(source, "Custom title")
        assertStrippedCustomTitles(source, "Custom title")
    }

    // Nested alerts

    @TestCase
    public func alertWithinList(): Unit {
        let source = "- > [!WARNING]\n  > This has _emphasis_ and `code`"
        assertCompactCustomTitles(source, "- Warning\n  This has emphasis and \"code\"")
        assertSeparateCustomTitles(source, "- Warning\n  This has emphasis and \"code\"")
        assertStrippedCustomTitles(source, "Warning: This has emphasis and \"code\"")
    }

    @TestCase
    public func alertWithinBlockQuote(): Unit {
        let source = ">\n> > [!WARNING]\n> > This has _emphasis_ and **strong**"
        assertCompactCustomTitles(source, "«Warning\nThis has emphasis and strong»")
        assertSeparateCustomTitles(source, "«Warning\n\nThis has emphasis and strong»")
        assertStrippedCustomTitles(source, "«Warning: This has emphasis and strong»")
    }

    @TestCase
    public func alertWithinAlert(): Unit {
        let source = "> [!NOTE] Custom title\n> Body text\n> > [!WARNING]\n> > Nested body text"
        assertCompactCustomTitles(source, "Custom title\nBody text\nWarning\nNested body text")
        assertSeparateCustomTitles(
            source, "Custom title\n\nBody text\n\nWarning\n\nNested body text")
        assertStrippedCustomTitles(source, "Custom title: Body text Warning: Nested body text")
    }

    // Helpers

    private func assertCompact(source: String, expected: String): Unit {
        let doc = PARSER.parse(source)
        assertEquals(expected, COMPACT_RENDERER.render(doc))
    }

    private func assertSeparate(source: String, expected: String): Unit {
        let doc = PARSER.parse(source)
        assertEquals(expected, SEPARATE_RENDERER.render(doc))
    }

    private func assertStripped(source: String, expected: String): Unit {
        let doc = PARSER.parse(source)
        assertEquals(expected, STRIPPED_RENDERER.render(doc))
    }

    private func assertCompactCustomTitles(source: String, expected: String): Unit {
        let doc = PARSER_CUSTOM_TITLES.parse(source)
        assertEquals(expected, COMPACT_RENDERER_CUSTOM.render(doc))
    }

    private func assertSeparateCustomTitles(source: String, expected: String): Unit {
        let doc = PARSER_CUSTOM_TITLES.parse(source)
        assertEquals(expected, SEPARATE_RENDERER_CUSTOM.render(doc))
    }

    private func assertStrippedCustomTitles(source: String, expected: String): Unit {
        let doc = PARSER_CUSTOM_TITLES.parse(source)
        assertEquals(expected, STRIPPED_RENDERER_CUSTOM.render(doc))
    }
}
