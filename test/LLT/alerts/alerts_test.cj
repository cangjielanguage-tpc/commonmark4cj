// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-ext-gfm-alerts/src/test/java/org/commonmark/ext/gfm/alerts/AlertsTest.java

import commonmark4cj.alerts.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class AlertsTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([AlertsExtension.create()])
    private static let PARSER: Parser = Parser.builder()
        .extensions(EXTENSIONS)
        .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
        .build()
    private static let HTML_RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    private static let EXTENSIONS_CUSTOM_TITLES: Iterable<Extension> = ArrayList<Extension>([
        AlertsExtension.builder().allowCustomTitles(true).build()
    ])
    private static let PARSER_CUSTOM_TITLES: Parser = Parser.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES)
        .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
        .build()
    private static let HTML_RENDERER_CUSTOM_TITLES: HtmlRenderer = HtmlRenderer.builder()
        .extensions(EXTENSIONS_CUSTOM_TITLES)
        .build()

    private func render(source: String): String {
        return HTML_RENDERER.render(PARSER.parse(source))
    }

    private func assertRendering(source: String, expected: String): Unit {
        assertEquals(expected, render(source))
    }

    private func assertRenderingCustomTitles(source: String, expected: String): Unit {
        assertEquals(expected, HTML_RENDERER_CUSTOM_TITLES.render(PARSER_CUSTOM_TITLES.parse(source)))
    }

    private func mapOf(entries: Array<(String, String)>): HashMap<String, String> {
        let map = HashMap<String, String>()
        for ((key, value) in entries) {
            map.add(key, value)
        }
        return map
    }

    // Custom types

    @TestCase
    public func customType(): Unit {
        let extension = AlertsExtension.builder().addCustomType("INFO", "Information").build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        assertEquals(
            "<div class=\"markdown-alert markdown-alert-info\" data-alert-type=\"info\">\n" +
            "<p class=\"markdown-alert-title\">Information</p>\n" +
            "<p>Custom alert</p>\n" +
            "</div>\n",
            renderer.render(parser.parse("> [!INFO]\n> Custom alert")))
    }

    @TestCase
    public func multipleCustomTypes(): Unit {
        let extension = AlertsExtension.builder()
            .addCustomType("INFO", "Information")
            .addCustomType("SUCCESS", "Success!")
            .addCustomType("DANGER", "Danger!")
            .build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        let s = "> [!INFO]\n> Info content\n\n> [!SUCCESS]\n> Success content\n\n" +
            "> [!DANGER]\n> Danger content\n"
        assertEquals(
            "<div class=\"markdown-alert markdown-alert-info\" data-alert-type=\"info\">\n" +
            "<p class=\"markdown-alert-title\">Information</p>\n" +
            "<p>Info content</p>\n" +
            "</div>\n" +
            "<div class=\"markdown-alert markdown-alert-success\" data-alert-type=\"success\">\n" +
            "<p class=\"markdown-alert-title\">Success!</p>\n" +
            "<p>Success content</p>\n" +
            "</div>\n" +
            "<div class=\"markdown-alert markdown-alert-danger\" data-alert-type=\"danger\">\n" +
            "<p class=\"markdown-alert-title\">Danger!</p>\n" +
            "<p>Danger content</p>\n" +
            "</div>\n",
            renderer.render(parser.parse(s)))
    }

    @TestCase
    public func standardTypesWithCustomConfigured(): Unit {
        let extension = AlertsExtension.builder().addCustomType("INFO", "Information").build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        let s = "> [!NOTE]\n> Standard type\n"
        assertEquals(
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "<p>Standard type</p>\n" +
            "</div>\n",
            renderer.render(parser.parse(s)))
    }

    @TestCase
    public func overrideStandardTypeTitle(): Unit {
        let extension = AlertsExtension.builder().addCustomType("NOTE", "Nota").build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        let s = "> [!NOTE]\n> Localized title\n"
        assertEquals(
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Nota</p>\n" +
            "<p>Localized title</p>\n" +
            "</div>\n",
            renderer.render(parser.parse(s)))
    }

    // Custom type validation

    @TestCase
    public func customTypeMustBeUppercase(): Unit {
        try {
            AlertsExtension.builder().addCustomType("info", "Information").build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    @TestCase
    public func customTypeMustNotBeEmpty(): Unit {
        try {
            AlertsExtension.builder().addCustomType("", "Title").build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    @TestCase
    public func customTypeTitleMustNotBeEmpty(): Unit {
        try {
            AlertsExtension.builder().addCustomType("INFO", "").build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    // Overwriting types

    @TestCase
    public func overwriteStandardTypes(): Unit {
        let extension = AlertsExtension.builder()
            .setAllowedTypes(mapOf([("IMPORTANT", "Important")]))
            .addCustomType("BUG", "Known Bug")
            .build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        assertEquals(
            "<blockquote>\n<p>[!NOTE]\nRegular block quote</p>\n</blockquote>\n",
            renderer.render(parser.parse("> [!NOTE]\n> Regular block quote\n")))
        assertEquals(
            "<blockquote>\n<p>[!TIP]\nRegular block quote</p>\n</blockquote>\n",
            renderer.render(parser.parse("> [!TIP]\n> Regular block quote\n")))
        assertEquals(
            "<div class=\"markdown-alert markdown-alert-important\" data-alert-type=\"important\">\n" +
            "<p class=\"markdown-alert-title\">Important</p>\n" +
            "<p>Alert</p>\n" +
            "</div>\n",
            renderer.render(parser.parse("> [!IMPORTANT]\n> Alert\n")))
        assertEquals(
            "<div class=\"markdown-alert markdown-alert-bug\" data-alert-type=\"bug\">\n" +
            "<p class=\"markdown-alert-title\">Known Bug</p>\n" +
            "<p>Alert</p>\n" +
            "</div>\n",
            renderer.render(parser.parse("> [!BUG]\n> Alert\n")))
    }

    // Overwriting types validation

    @TestCase
    public func overwriteTypesMustBeUppercase(): Unit {
        try {
            AlertsExtension.builder().setAllowedTypes(mapOf([("info", "Info")])).build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    @TestCase
    public func overwriteTypesMustNotBeEmpty(): Unit {
        try {
            AlertsExtension.builder().setAllowedTypes(mapOf([("", "Info")])).build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    @TestCase
    public func overwriteTypesTitleMustNotBeEmpty(): Unit {
        try {
            AlertsExtension.builder().setAllowedTypes(mapOf([("INFO", "")])).build()
            throw Exception("expected IllegalArgumentException")
        } catch (e: IllegalArgumentException) {
            ()
        }
    }

    // Custom titles

    @TestCase
    public func customTitle(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\n> Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title</p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleNoSpace(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE]Custom title\n> Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title</p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleExtraSpace(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE]            Custom title  \n>    Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title</p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleNoHardLineBreak(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\\\n>    Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title\\</p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleWithComment(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title <!-- Comment -->  \n>    Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title <!-- Comment --></p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleWithInlineFormatting(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title <ins>with **formatting**</ins>_\n> Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom <em>title <ins>with <strong>formatting</strong></ins></em></p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleWithLinkAndCode(): Unit {
        assertRenderingCustomTitles(
            "> [!IMPORTANT] See [docs](https://example.com) or `run()`\n> Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-important\" data-alert-type=\"important\">\n" +
            "<p class=\"markdown-alert-title\">See <a href=\"https://example.com\">docs</a> or <code>run()</code></p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleLeadingEmptyLines(): Unit {
        assertRenderingCustomTitles(
            ">\n>  \n> [!NOTE] Custom **title**\n> Note with a custom title\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom <strong>title</strong></p>\n" +
            "<p>Note with a custom title</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleNoOverlappingInlines(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title with **opening `delimiters\n> Note` with** closing delimiters_\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom _title with **opening `delimiters</p>\n" +
            "<p>Note` with** closing delimiters_</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleIgnoresBlockContent(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] ## Custom title looks like an ATX heading\n>But it's not\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">## Custom title looks like an ATX heading</p>\n" +
            "<p>But it's not</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleNoBody(): Unit {
        // Alerts with no body are allowed.
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title_\n>  \n>\n>\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom <em>title</em></p>\n" +
            "</div>\n")
    }

    @TestCase
    public func customTitleNoBodyNoSpace(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom _title_\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom <em>title</em></p>\n" +
            "</div>\n")
    }

    @TestCase
    public func onlyTrailingWhitespaceIsNotCustomTitle(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE]   \n> Body text\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "<p>Body text</p>\n" +
            "</div>\n")
    }

    // Lazy continuation

    @TestCase
    public func noLazyContinuationAfterMarker(): Unit {
        assertRendering(
            "> [!NOTE]\nBody text\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "</div>\n" +
            "<p>Body text</p>\n")
    }

    @TestCase
    public func noLazyContinuationAfterTitle(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE] Custom title\nBody text\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Custom title</p>\n" +
            "</div>\n" +
            "<p>Body text</p>\n")
    }

    // Alert markers take precedence over link reference definitions

    @TestCase
    public func alertTakesPrecedence(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE]: https://example.com\n> Body text\n\n[!NOTE]\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">: https://example.com</p>\n" +
            "<p>Body text</p>\n" +
            "</div>\n" +
            "<p>[!NOTE]</p>\n")
    }

    @TestCase
    public func alertTakesPrecedenceBefore(): Unit {
        assertRenderingCustomTitles(
            "> [!NOTE]\n> Body text\n\n[!NOTE]: https://example.com\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "<p>Body text</p>\n" +
            "</div>\n")
    }

    @TestCase
    public func alertTakesPrecedenceAfter(): Unit {
        assertRenderingCustomTitles(
            "[!NOTE]: https://example.com\n\n> [!NOTE]\n> Body text\n",
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "<p>Body text</p>\n" +
            "</div>\n")
    }

    // Nested alerts

    @TestCase
    public func noNestedAlertsByDefault(): Unit {
        assertRendering(
            "> [!TIP]\n> Body\n\n- > [!TIP]\n   > Nested body\n",
            "<div class=\"markdown-alert markdown-alert-tip\" data-alert-type=\"tip\">\n" +
            "<p class=\"markdown-alert-title\">Tip</p>\n" +
            "<p>Body</p>\n" +
            "</div>\n" +
            "<ul>\n<li>\n<blockquote>\n<p>[!TIP]\nNested body</p>\n</blockquote>\n</li>\n</ul>\n")
    }

    @TestCase
    public func noNestedAlertsByDefaultLeadingEmptyLines(): Unit {
        assertRendering(
            ">\n>  \n> [!TIP]\n> Body\n\n- > [!TIP]\n   > Nested body\n",
            "<div class=\"markdown-alert markdown-alert-tip\" data-alert-type=\"tip\">\n" +
            "<p class=\"markdown-alert-title\">Tip</p>\n" +
            "<p>Body</p>\n" +
            "</div>\n" +
            "<ul>\n<li>\n<blockquote>\n<p>[!TIP]\nNested body</p>\n</blockquote>\n</li>\n</ul>\n")
    }

    @TestCase
    public func nestedAlerts(): Unit {
        let extension = AlertsExtension.builder().allowNestedAlerts(true).build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()

        let source = "> [!TIP]\n> Tip body\n> > [!IMPORTANT]\n> > Important body\n\n" +
            "- > [!NOTE]\n  > Nested body\n  >\n  > 1. Ordered list body\n  >\n" +
            "  >    > [!CAUTION]\n  >    >\n  >    > Deeply nested body\n"
        let expected = "<div class=\"markdown-alert markdown-alert-tip\" data-alert-type=\"tip\">\n" +
            "<p class=\"markdown-alert-title\">Tip</p>\n" +
            "<p>Tip body</p>\n" +
            "<div class=\"markdown-alert markdown-alert-important\" data-alert-type=\"important\">\n" +
            "<p class=\"markdown-alert-title\">Important</p>\n" +
            "<p>Important body</p>\n" +
            "</div>\n" +
            "</div>\n" +
            "<ul>\n<li>\n" +
            "<div class=\"markdown-alert markdown-alert-note\" data-alert-type=\"note\">\n" +
            "<p class=\"markdown-alert-title\">Note</p>\n" +
            "<p>Nested body</p>\n" +
            "<ol>\n<li>\n" +
            "<p>Ordered list body</p>\n" +
            "<div class=\"markdown-alert markdown-alert-caution\" data-alert-type=\"caution\">\n" +
            "<p class=\"markdown-alert-title\">Caution</p>\n" +
            "<p>Deeply nested body</p>\n" +
            "</div>\n" +
            "</li>\n</ol>\n" +
            "</div>\n" +
            "</li>\n</ul>\n"
        assertEquals(expected, renderer.render(parser.parse(source)))
    }

    // AST

    @TestCase
    public func alertParsedAsAlertNode(): Unit {
        let document = PARSER.parse("> [!NOTE]\n> This is a note\n")
        let firstChild = document.getFirstChild().getOrThrow()
        assertTrue(firstChild is Alert)
        let alert = (firstChild as Alert).getOrThrow()
        assertEquals("NOTE", alert.getType())
    }

    @TestCase
    public func customTypeParsedAsAlertNode(): Unit {
        let extension = AlertsExtension.builder().addCustomType("INFO", "Information").build()
        let extensions: Iterable<Extension> = ArrayList<Extension>([extension])
        let parser = Parser.builder().extensions(extensions).build()

        let document = parser.parse("> [!INFO]\n> Custom alert")
        let alert = (document.getFirstChild().getOrThrow() as Alert).getOrThrow()
        assertEquals("INFO", alert.getType())
    }

    // Source positions

    @TestCase
    public func titleSourcePositionPreserved(): Unit {
        let source = "> [!NOTE] Custom title\n> Body text\n"
        let document = PARSER_CUSTOM_TITLES.parse(source)
        let alert = (document.getFirstChild().getOrThrow() as Alert).getOrThrow()
        let title = (alert.getFirstChild().getOrThrow() as AlertTitle).getOrThrow()

        // "Custom title" is at column 10, length 12 in line 0
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 10, 10, 12)]), title.getSourceSpans())
    }

    @TestCase
    public func titleSourcePositionPreservedBetweenBlocks(): Unit {
        let source = "- List\n\n> [!NOTE] Custom title\n> Body text\n\nPlain paragraph\n"
        let document = PARSER_CUSTOM_TITLES.parse(source)
        let alert = (document.getFirstChild().getOrThrow().getNext().getOrThrow() as Alert).getOrThrow()
        let title = (alert.getFirstChild().getOrThrow() as AlertTitle).getOrThrow()

        // "Custom title" is at column 10, length 12 in line 2
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(2, 10, 18, 12)]), title.getSourceSpans())
    }

    @TestCase
    public func titleSourcePositionWithLeadingAndTrailingSpaces(): Unit {
        let source = "> [!NOTE]    Custom title   \n> Body text\n"
        let document = PARSER_CUSTOM_TITLES.parse(source)
        let alert = (document.getFirstChild().getOrThrow() as Alert).getOrThrow()
        let title = (alert.getFirstChild().getOrThrow() as AlertTitle).getOrThrow()

        // Both leading and trailing spaces are trimmed
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 13, 13, 12)]), title.getSourceSpans())
    }

    @TestCase
    public func titleWithInlineFormattingSourcePosition(): Unit {
        let source = "> [!NOTE] Custom _title_\n> Body text\n"
        let document = PARSER_CUSTOM_TITLES.parse(source)
        let alert = (document.getFirstChild().getOrThrow() as Alert).getOrThrow()
        let title = (alert.getFirstChild().getOrThrow() as AlertTitle).getOrThrow()

        // "Custom _title_" is at column 10, length 14
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 10, 10, 14)]), title.getSourceSpans())

        // First child: "Custom " text node
        let firstText = title.getFirstChild().getOrThrow()
        assertTrue(firstText is Text)
        let textNode = (firstText as Text).getOrThrow()
        assertEquals("Custom ", textNode.getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 10, 10, 7)]), firstText.getSourceSpans())

        // Second child: emphasis node containing "title"
        let emphasis = firstText.getNext().getOrThrow()
        assertTrue(emphasis is Emphasis)
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 17, 17, 7)]), emphasis.getSourceSpans())

        // Text inside emphasis: "title"
        let titleText = emphasis.getFirstChild().getOrThrow()
        assertTrue(titleText is Text)
        let titleTextNode = (titleText as Text).getOrThrow()
        assertEquals("title", titleTextNode.getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 18, 18, 5)]), titleText.getSourceSpans())
    }

    @TestCase
    public func titleWithNestedInlineFormattingSourcePosition(): Unit {
        let source = "> [!NOTE] Text with **bold _and italic_**\n> Body text\n"
        let document = PARSER_CUSTOM_TITLES.parse(source)
        let alert = (document.getFirstChild().getOrThrow() as Alert).getOrThrow()
        let title = (alert.getFirstChild().getOrThrow() as AlertTitle).getOrThrow()

        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 10, 10, 31)]), title.getSourceSpans())

        // First child: "Text with " text node
        let firstText = title.getFirstChild().getOrThrow()
        assertTrue(firstText is Text)
        let textNode = (firstText as Text).getOrThrow()
        assertEquals("Text with ", textNode.getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 10, 10, 10)]), firstText.getSourceSpans())

        // Second child: strong emphasis node
        let strong = firstText.getNext().getOrThrow()
        assertTrue(strong is StrongEmphasis)
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 20, 20, 21)]), strong.getSourceSpans())

        // Inside strong: "bold " text
        let boldText = strong.getFirstChild().getOrThrow()
        assertTrue(boldText is Text)
        let boldTextNode = (boldText as Text).getOrThrow()
        assertEquals("bold ", boldTextNode.getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 22, 22, 5)]), boldText.getSourceSpans())

        // Inside strong: emphasis node with "and italic"
        let emphasis = boldText.getNext().getOrThrow()
        assertTrue(emphasis is Emphasis)
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 27, 27, 12)]), emphasis.getSourceSpans())

        // Text inside emphasis: "and italic"
        let italicText = emphasis.getFirstChild().getOrThrow()
        assertTrue(italicText is Text)
        let italicTextNode = (italicText as Text).getOrThrow()
        assertEquals("and italic", italicTextNode.getLiteral())
        assertEquals(ArrayList<SourceSpan>([SourceSpan.of(0, 28, 28, 10)]), italicText.getSourceSpans())
    }
}
