// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0（修复引入于 0.32.0）
//   commonmark/src/test/java/org/commonmark/renderer/markdown/MarkdownRendererTest.java
//     - testLinkDestinationPreservesLiteralAmpersands
//     - testImageDestinationPreservesLiteralAmpersands
//     - testLinkTitlePreservesLiteralAmpersands
//     - testImageTitlePreservesLiteralAmpersands
//
// 覆盖项：C5（MarkdownRenderer 保留链接/图片中的字面 &）

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class MarkdownRendererAmpersand032Test {
    @TestCase
    public func destinations(): Unit {
        let values = [
            "/url?value=&copy;",
            "/my uri?value=&copy;",
            "/url?value=&#65;",
            "/url?value=&#x41;",
            "/url?a=1&b=2"
        ]
        for (destination in values) {
            let link = Link(destination, None)
            link.appendChild(Text("link"))
            let reparsed = parseLink(render(link))
            @PowerAssert(reparsed.isSome())
            @Expect(destination, reparsed.getOrThrow().getDestination())

            let image = Image(destination, None)
            image.appendChild(Text("image"))
            let reparsedImage = parseImage(render(image))
            @PowerAssert(reparsedImage.isSome())
            @Expect(destination, reparsedImage.getOrThrow().getDestination())
        }
    }

    @TestCase
    public func titles(): Unit {
        let values = [
            "literal &copy;",
            "literal &#65;",
            "literal &#x41;",
            "bread & butter"
        ]
        for (title in values) {
            let link = Link("/url", Some(title))
            link.appendChild(Text("link"))
            let reparsed = parseLink(render(link))
            @PowerAssert(reparsed.isSome())
            @Expect(title, reparsed.getOrThrow().getTitle() ?? "<none>")

            let image = Image("/url", Some(title))
            image.appendChild(Text("image"))
            let reparsedImage = parseImage(render(image))
            @PowerAssert(reparsedImage.isSome())
            @Expect(title, reparsedImage.getOrThrow().getTitle() ?? "<none>")
        }
    }
}

func parseLink(markdown: String): ?Link {
    let first = Parser.builder().build().parse(markdown).getFirstChild()
    return match (first) {
        case Some(paragraph) => match (paragraph.getFirstChild()) {
            case Some(link) => if (link is Link) {
                (link as Link).getOrThrow()
            } else {
                None
            }
            case None => None
        }
        case None => None
    }
}

func parseImage(markdown: String): ?Image {
    let first = Parser.builder().build().parse(markdown).getFirstChild()
    return match (first) {
        case Some(paragraph) => match (paragraph.getFirstChild()) {
            case Some(image) => if (image is Image) {
                (image as Image).getOrThrow()
            } else {
                None
            }
            case None => None
        }
        case None => None
    }
}

func render(node: Node): String {
    return MarkdownRenderer.builder().build().render(node)
}
