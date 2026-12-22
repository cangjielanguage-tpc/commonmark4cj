// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark-integration-test/src/test/java/org/commonmark/integration/GitHubExtensionsTest.java
//
// 差异说明：上游 `GitHubExtensions.create()` 返回不可修改列表（`clear()` 抛
// UnsupportedOperationException）；本库按项目惯例返回新建的 `ArrayList<Extension>`，
// 调用方修改返回列表不会影响后续调用结果。

import commonmark4cj.github.*
import commonmark4cj.autolink.*
import commonmark4cj.footnotes.*
import commonmark4cj.alerts.*
import commonmark4cj.strikethrough.*
import commonmark4cj.table.*
import commonmark4cj.tasklistitems.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class GitHubExtensionsTest {
    private static let FEATURES: Array<String> = [
        "<th>column</th>",
        "<del>old</del>",
        "type=\"checkbox\"",
        "<a href=\"https://example.com\">",
        "markdown-alert-note",
        "class=\"footnote-ref\""
    ]

    private func render(markdown: String, extensions: Iterable<Extension>): String {
        let parser = Parser.builder().extensions(extensions).build()
        let renderer = HtmlRenderer.builder().extensions(extensions).build()
        return renderer.render(parser.parse(markdown))
    }

    @TestCase
    func rendersTheSixBundledFeaturesTogether(): Unit {
        let markdown = """
| column |
| ------ |
| ~~old~~ |

- [x] See https://example.com

> [!NOTE]
> See the note[^one].

[^one]: A footnote."""
        let manual: Iterable<Extension> = ArrayList<Extension>([
            AutolinkExtension.create(),
            FootnotesExtension.create(),
            AlertsExtension.create(),
            StrikethroughExtension.create(),
            TablesExtension.create(),
            TaskListItemsExtension.create()
        ])
        let preset = GitHubExtensions.create()
        @PowerAssert(preset.size == 6)
        let html = render(markdown, preset)
        @PowerAssert(render(markdown, manual) == html)
        for (feature in FEATURES) {
            @PowerAssert(html.contains(feature))
        }
    }

    @TestCase
    func preservesCoreRenderingForOtherExtensions(): Unit {
        let markdown = """
---
title: example
---

# Heading

++insert++ ![text](/img.png){width=6}"""
        let empty: Iterable<Extension> = ArrayList<Extension>()
        @PowerAssert(render(markdown, empty) == render(markdown, GitHubExtensions.create()))
    }

    @TestCase
    func createReturnsFreshList(): Unit {
        let first = GitHubExtensions.create()
        @PowerAssert(first.size == 6)
        first.clear()
        @PowerAssert(first.size == 0)
        @PowerAssert(GitHubExtensions.create().size == 6)
    }
}
