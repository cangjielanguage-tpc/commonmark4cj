// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.imageattributes.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class ImageAttributesTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([ImageAttributesExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func baseCase(): Unit {
        assertRendering("![text](/url.png){height=5}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"5\" /></p>\n")

        assertRendering("![text](/url.png){height=5 width=6}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"5\" width=\"6\" /></p>\n")

        assertRendering("![text](/url.png){height=99px   width=100px}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"99px\" width=\"100px\" /></p>\n")

        assertRendering("![text](/url.png){width=100 height=100}",
            "<p><img src=\"/url.png\" alt=\"text\" width=\"100\" height=\"100\" /></p>\n")

        assertRendering("![text](/url.png){height=4.8 width=3.14}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"4.8\" width=\"3.14\" /></p>\n")

        assertRendering("![text](/url.png){Width=18 HeIgHt=1001}",
            "<p><img src=\"/url.png\" alt=\"text\" Width=\"18\" HeIgHt=\"1001\" /></p>\n")

        assertRendering("![text](/url.png){height=green width=blue}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"green\" width=\"blue\" /></p>\n")
    }

    @TestCase
    public func doubleDelimiters(): Unit {
        assertRendering("![text](/url.png){{height=5}}",
            "<p><img src=\"/url.png\" alt=\"text\" />{{height=5}}</p>\n")
    }

    @TestCase
    public func mismatchingDelimitersAreIgnored(): Unit {
        assertRendering("![text](/url.png){", "<p><img src=\"/url.png\" alt=\"text\" />{</p>\n")
    }

    @TestCase
    public func unsupportedStyleNamesAreLeftUnchanged(): Unit {
        assertRendering("![text](/url.png){j=502 K=101 img=2 url=5}",
            "<p><img src=\"/url.png\" alt=\"text\" />{j=502 K=101 img=2 url=5}</p>\n")
        assertRendering("![foo](/url.png){height=3 invalid}\n",
            "<p><img src=\"/url.png\" alt=\"foo\" />{height=3 invalid}</p>\n")
        assertRendering("![foo](/url.png){height=3 *test*}\n",
            "<p><img src=\"/url.png\" alt=\"foo\" />{height=3 <em>test</em>}</p>\n")
    }

    @TestCase
    public func styleWithNoValueIsIgnored(): Unit {
        assertRendering("![text](/url.png){height}",
            "<p><img src=\"/url.png\" alt=\"text\" />{height}</p>\n")
    }

    @TestCase
    public func malformedAttributesFollowJavaSplit(): Unit {
        // Java drops trailing empty segments and uses the first two remaining ones.
        assertRendering("![text](/url.png){height=4=5}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"4\" /></p>\n")
        assertRendering("![text](/url.png){height=}",
            "<p><img src=\"/url.png\" alt=\"text\" />{height=}</p>\n")
        assertRendering("![text](/url.png){width==5}",
            "<p><img src=\"/url.png\" alt=\"text\" width=\"\" /></p>\n")
    }

    @TestCase
    public func attributeTextWithLeadingWhitespaceIsLeftUnchanged(): Unit {
        // Java's split("\\s+") keeps a leading empty element, which fails the two-segment check.
        assertRendering("![text](/url.png){ height=5}",
            "<p><img src=\"/url.png\" alt=\"text\" />{ height=5}</p>\n")
        assertRendering("![text](/url.png){  height=5}",
            "<p><img src=\"/url.png\" alt=\"text\" />{  height=5}</p>\n")
    }

    @TestCase
    public func attributeTextWithUnicodeWhitespaceUsesFirstValue(): Unit {
        // Java's \s is ASCII-only, so U+00A0 does not separate attributes; the value keeps it.
        assertRendering("![text](/url.png){height=5\u{00A0}width=6}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"5\u{00A0}width\" /></p>\n")
    }

    @TestCase
    public func repeatedStyleNameUsesFinalOne(): Unit {
        assertRendering("![text](/url.png){height=4 height=5 width=1 height=6}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"6\" width=\"1\" /></p>\n")
    }

    @TestCase
    public func styleValuesAreEscaped(): Unit {
        assertRendering("![text](/url.png){height=<img}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"&lt;img\" /></p>\n")
        assertRendering("![text](/url.png){height=\"\"img}",
            "<p><img src=\"/url.png\" alt=\"text\" height=\"&quot;&quot;img\" /></p>\n")
    }

    @TestCase
    public func imageAltTextWithSpaces(): Unit {
        assertRendering("![Android SDK Manager](/contrib/android-sdk-manager.png){height=502 width=101}",
            "<p><img src=\"/contrib/android-sdk-manager.png\" alt=\"Android SDK Manager\" height=\"502\"" +
            " width=\"101\" /></p>\n")
    }

    @TestCase
    public func imageAltTextWithSoftLineBreak(): Unit {
        assertRendering("![foo\nbar](/url){height=101 width=202}\n",
            "<p><img src=\"/url\" alt=\"foo\nbar\" height=\"101\" width=\"202\" /></p>\n")
    }

    @TestCase
    public func imageAltTextWithHardLineBreak(): Unit {
        assertRendering("![foo  \nbar](/url){height=506 width=1}\n",
            "<p><img src=\"/url\" alt=\"foo\nbar\" height=\"506\" width=\"1\" /></p>\n")
    }

    @TestCase
    public func imageAltTextWithEntities(): Unit {
        assertRendering("![foo &auml;](/url){height=99 width=100}\n",
            "<p><img src=\"/url\" alt=\"foo \u{00E4}\" height=\"99\" width=\"100\" /></p>\n")
    }

    @TestCase
    public func textNodesAreUnchanged(): Unit {
        assertRendering("x{height=3 width=4}\n", "<p>x{height=3 width=4}</p>\n")
        assertRendering("x {height=3 width=4}\n", "<p>x {height=3 width=4}</p>\n")
        assertRendering("\\documentclass[12pt]{article}\n", "<p>\\documentclass[12pt]{article}</p>\n")
        assertRendering("some *text*{height=3 width=4}\n", "<p>some <em>text</em>{height=3 width=4}</p>\n")
        assertRendering("{NN} text", "<p>{NN} text</p>\n")
        assertRendering("{}", "<p>{}</p>\n")
    }

    @TestCase
    public func sourceSpans(): Unit {
        let parser = Parser.builder()
            .extensions(EXTENSIONS)
            .includeSourceSpans(IncludeSourceSpans.BLOCKS_AND_INLINES)
            .build()

        // This doesn't result in image attributes, so source spans should be for the single (merged) text node.
        let document = parser.parse("x{height=3 width=4}\n")
        let block = document.getFirstChild()() as Paragraph
        let text = block().getFirstChild()
        let spans = text().getSourceSpans()
        assertEquals(1, spans.size)
        assertEquals(SourceSpan.of(0, 0, 0, 19), spans[0])
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}
