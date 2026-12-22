// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.tasklistitems.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class TaskListItemsTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([TaskListItemsExtension.create()])
    private static let HTML_CHECKED: String = "<input type=\"checkbox\" disabled=\"\" checked=\"\">"
    private static let HTML_UNCHECKED: String = "<input type=\"checkbox\" disabled=\"\">"
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func baseCase(): Unit {
        assertRendering("- [x] this is *done*\n",
            "<ul>\n<li>" + HTML_CHECKED + " this is <em>done</em></li>\n</ul>\n")

        assertRendering("- [ ] do this\n", "<ul>\n<li>" + HTML_UNCHECKED + " do this</li>\n</ul>\n")

        assertRendering("- [x] foo\n" +
                        "  - [ ] bar\n" +
                        "  - [x] baz\n" +
                        "- [ ] bim",
                "<ul>\n" +
                "<li>" + HTML_CHECKED + " foo\n" +
                "<ul>\n" +
                "<li>" + HTML_UNCHECKED + " bar</li>\n" +
                "<li>" + HTML_CHECKED + " baz</li>\n" +
                "</ul>\n" +
                "</li>\n" +
                "<li>" + HTML_UNCHECKED + " bim</li>\n" +
                "</ul>\n")

        assertRendering("*   [ ]   do this\n*   [ ]   and this",
                "<ul>\n<li>" + HTML_UNCHECKED + " do this</li>\n<li>" + HTML_UNCHECKED +
                " and this</li>\n</ul>\n")

        assertRendering("+ [x] one\n" +
                        "  - [ ] two\n" +
                        "    * [x] three\n",
                "<ul>\n" +
                "<li>" + HTML_CHECKED + " one\n" +
                "<ul>\n" +
                "<li>" + HTML_UNCHECKED + " two\n" +
                "<ul>\n" +
                "<li>" + HTML_CHECKED + " three</li>\n" +
                "</ul>\n" +
                "</li>\n" +
                "</ul>\n" +
                "</li>\n" +
                "</ul>\n")

        assertRendering("TODO list\n" +
                        "---------\n" +
                        "- [ ] first task\n" +
                        "- [x] second task\n" +
                        "- [ ] third task\n\n" +
                        "Let me know when you are finished",
                "<h2>TODO list</h2>\n" +
                "<ul>\n" +
                "<li>" + HTML_UNCHECKED + " first task</li>\n" +
                "<li>" + HTML_CHECKED + " second task</li>\n" +
                "<li>" + HTML_UNCHECKED + " third task</li>\n" +
                "</ul>\n" +
                "<p>Let me know when you are finished</p>\n")
    }

    @TestCase
    public func notListItem(): Unit {
        assertRendering("[x] this is not a task\n", "<p>[x] this is not a task</p>\n")
        assertRendering(" [ ] this is not a task either\n", "<p>[ ] this is not a task either</p>\n")
    }

    @TestCase
    public func notValidTaskFormat(): Unit {
        assertRendering("- [x]no space\n", "<ul>\n<li>[x]no space</li>\n</ul>\n")
        assertRendering("- [O] is not a _task_\n", "<ul>\n<li>[O] is not a <em>task</em></li>\n</ul>\n")
        assertRendering("* [] neither is this\n", "<ul>\n<li>[] neither is this</li>\n</ul>\n")
        assertRendering("* [  ] nor this\n" +
                        "* [XX] nor this\n",
                "<ul>\n<li>[  ] nor this</li>\n<li>[XX] nor this</li>\n</ul>\n")
        assertRendering("+ [x]] is not a task\n", "<ul>\n<li>[x]] is not a task</li>\n</ul>\n")
        assertRendering("- [x isn't\n", "<ul>\n<li>[x isn't</li>\n</ul>\n")
        assertRendering("- [[x is not\n", "<ul>\n<li>[[x is not</li>\n</ul>\n")
        assertRendering("- x] nope\n", "<ul>\n<li>x] nope</li>\n</ul>\n")
        assertRendering("- x]] no way\n", "<ul>\n<li>x]] no way</li>\n</ul>\n")
        assertRendering("+ (x) sorry no\n", "<ul>\n<li>(x) sorry no</li>\n</ul>\n")
        assertRendering("+ {x} sorry not sorry\n", "<ul>\n<li>{x} sorry not sorry</li>\n</ul>\n")
        assertRendering("+ [[x]] nooo\n", "<ul>\n<li>[[x]] nooo</li>\n</ul>\n")
        assertRendering("+ text before [x] is not a task\n", "<ul>\n<li>text before [x] is not a task</li>\n</ul>\n")
        assertRendering("* [x]  \n* [ ]  \n", "<ul>\n<li>[x]</li>\n<li>[ ]</li>\n</ul>\n")
        // Java's `(.*)` cannot match line terminators, so entity-decoded newlines are not task markers.
        assertRendering("- [x] foo&#10;bar\n", "<ul>\n<li>[x] foo\nbar</li>\n</ul>\n")
        // A newline consumed as marker whitespace is still fine (matches Java's `\s+`).
        assertRendering("- [x]&#10;foo\n",
            "<ul>\n<li>" + HTML_CHECKED + " foo</li>\n</ul>\n")
    }

    @TestCase
    public func asciiWhitespaceMarkers(): Unit {
        // Java's `[xX\s]` accepts any ASCII whitespace as the mark, so a tab means unchecked.
        assertRendering("- [\t] tab marker\n",
            "<ul>\n<li>" + HTML_UNCHECKED + " tab marker</li>\n</ul>\n")
        assertRendering("- [&#9;] entity tab marker\n",
            "<ul>\n<li>" + HTML_UNCHECKED + " entity tab marker</li>\n</ul>\n")
    }

    private func assertRendering(source: String, expectedHtml: String): Unit {
        assertEquals(expectedHtml, RENDERER.render(PARSER.parse(source)))
    }
}

@Test
public class TaskListItemMarkdownRendererTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([TaskListItemsExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()
    private static let RENDERER: MarkdownRenderer = MarkdownRenderer.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func testCheckedRoundTrip(): Unit {
        assertRoundTrip("- [x] I am checked\n")
    }

    @TestCase
    public func testUncheckedRoundTrip(): Unit {
        assertRoundTrip("- [ ] I am unchecked\n")
    }

    @TestCase
    public func testMixedRoundTrip(): Unit {
        assertRoundTrip("- [x] I am checked\n- [ ] I am unchecked\n")
    }

    @TestCase
    public func testNestedRoundTrip(): Unit {
        assertRoundTrip("- [ ] I am unchecked\n  - [x] I am a checked child\n")
    }

    @TestCase
    public func testFormattingRoundTrip(): Unit {
        assertRoundTrip("- [x] I am **boldly** checked\n- [ ] I am *italicly* unchecked\n")
    }

    @TestCase
    public func testNonTaskListItemRoundTrip(): Unit {
        assertRoundTrip("- [x] I am checked\n- [ ] I am unchecked\n- I am not a task item\n")
    }

    @TestCase
    public func testOrderedListRoundTrip(): Unit {
        assertRoundTrip("1. [x] I am checked\n2. [ ] I am unchecked\n")
    }

    @TestCase
    public func testProgrammaticallyBuilt(): Unit {
        let doc = Document()
        let list = BulletList(r'-')
        let item = ListItem()
        let taskMarker = TaskListItemMarker(false)
        let para = Paragraph()
        let text = Text("I am a task")
        para.appendChild(text)
        item.appendChild(taskMarker)
        item.appendChild(para)
        list.appendChild(item)
        doc.appendChild(list)

        assertEquals("- [ ] I am a task\n", RENDERER.render(doc))
    }

    private func assertRoundTrip(input: String): Unit {
        assertEquals(input, RENDERER.render(PARSER.parse(input)))
    }
}
