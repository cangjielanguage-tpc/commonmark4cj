// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-gfm-alerts/src/test/java/org/commonmark/ext/gfm/alerts/AlertsMarkdownRendererTest.java

import commonmark4cj.alerts.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class AlertsMarkdownRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([AlertsExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    private static let EXTENSIONS_CUSTOM_TITLES: Iterable<Extension> = ArrayList<Extension>([
        AlertsExtension.builder().allowCustomTitles(true).build()
    ])
    private static let PARSER_CUSTOM_TITLES: Parser = Parser.builder().extensions(EXTENSIONS_CUSTOM_TITLES).build()
    private static let RENDERER_CUSTOM_TITLES: MarkdownRenderer = MarkdownRenderer.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES).build()

    @TestCase
    public func alertRoundTrip(): Unit {
        assertRoundTrip("> [!WARNING]\n> Be careful\n")
    }

    @TestCase
    public func allStandardTypesRoundTrip(): Unit {
        assertRoundTrip("> [!NOTE]\n> Note\n")
        assertRoundTrip("> [!TIP]\n> Tip\n")
        assertRoundTrip("> [!IMPORTANT]\n> Important\n")
        assertRoundTrip("> [!WARNING]\n> Warning\n")
        assertRoundTrip("> [!CAUTION]\n> Caution\n")
    }

    @TestCase
    public func lowercaseTypeRendersAsUppercase(): Unit {
        // Lowercase input gets normalized to uppercase type
        let rendered = RENDERER.render(PARSER.parse("> [!note]\n> Content\n"))
        assertEquals("> [!NOTE]\n> Content\n", rendered)
    }

    @TestCase
    public func leadingAndTrailingLinesAreRemoved(): Unit {
        let rendered = RENDERER.render(PARSER.parse(">\n>  \n>[!NOTE]\n> Content\n>\n>   \n"))
        assertEquals("> [!NOTE]\n> Content\n", rendered)
    }

    @TestCase
    public func alertWithMultipleParagraphs(): Unit {
        let input = "> [!NOTE]\n> First paragraph\n>\n> Second paragraph\n"
        // MarkdownWriter always writes the prefix including trailing space
        let expected = "> [!NOTE]\n> First paragraph\n> \n> Second paragraph\n"
        let rendered = RENDERER.render(PARSER.parse(input))
        assertEquals(expected, rendered)
    }

    @TestCase
    public func customTypeRoundTrip(): Unit {
        let extension = AlertsExtension.builder().addCustomType("INFO", "Information").build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = MarkdownRenderer.builder().extensions(extensions).build()
        let input = "> [!INFO]\n> Custom type\n"

        assertRoundTrip(input, parser, renderer)
    }

    @TestCase
    public func alertWithList(): Unit {
        let input = "> [!NOTE]\n> Items:\n> \n> - First\n> - Second\n"
        assertRoundTrip(input)
    }

    @TestCase
    public func alertNoBody(): Unit {
        let input = "> [!NOTE]\n"
        assertRoundTrip(input)
    }

    @TestCase
    public func alertNoBodyOtherBlocks(): Unit {
        let input = "- List\n\n> [!NOTE]\n\n- List\n"
        assertRoundTrip(input)
    }

    // Custom titles

    @TestCase
    public func customTitleRoundTrip(): Unit {
        assertRoundTripCustomTitles("> [!WARNING] Custom title\n> Be careful\n")
    }

    @TestCase
    public func customTitleWithFormattingRoundTrip(): Unit {
        assertRoundTripCustomTitles(
            "> [!WARNING] Custom _title **with `formatting`**_\n> Be careful\n")
    }

    @TestCase
    public func customTitleWithMultipleBlocks(): Unit {
        let input = "> [!NOTE]Title\n> First paragraph\n>\n> Second paragraph\n>\n> - > Nested blocks\n"
        // MarkdownWriter always writes the prefix including trailing space
        let expected = "> [!NOTE] Title\n> First paragraph\n> \n> Second paragraph\n> \n> - > Nested blocks\n"
        let rendered = RENDERER_CUSTOM_TITLES.render(PARSER_CUSTOM_TITLES.parse(input))
        assertEquals(expected, rendered)
    }

    @TestCase
    public func customTitleNoBody(): Unit {
        let input = "> [!WARNING] Custom title\n"
        assertRoundTripCustomTitles(input)
    }

    @TestCase
    public func customTitleNoBodyOtherBlocks(): Unit {
        let input = "1. Ordered list\n\n> [!WARNING] Custom title\n\n1. Ordered list\n"
        assertRoundTripCustomTitles(input)
    }

    // Helpers

    private func assertRoundTrip(input: String, parser: Parser, renderer: MarkdownRenderer): Unit {
        let rendered = renderer.render(parser.parse(input))
        assertEquals(input, rendered)
    }

    private func assertRoundTrip(input: String): Unit {
        assertRoundTrip(input, PARSER, RENDERER)
    }

    private func assertRoundTripCustomTitles(input: String): Unit {
        assertRoundTrip(input, PARSER_CUSTOM_TITLES, RENDERER_CUSTOM_TITLES)
    }
}
