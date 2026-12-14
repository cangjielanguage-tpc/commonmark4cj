// DEPENDENCE: ../../../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main
//
// 覆盖 P1-1：AttributeProvider 上游 Map 契约与 Attributes 增强接口的兼容层
//   - 旧式 Map provider：增/删/改属性
//   - AttributesAware provider：无值属性与顺序
//   - 两类 provider 串联

import commonmark4cj.commonmark.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

class LegacyMapAttributeProvider <: AttributeProvider {
    public func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit {
        if (node is Heading) {
            attributes.add("z-key", "2")
            attributes.add("a-key", "1")
        } else if (node is Image) {
            attributes.remove("alt")
            attributes.add("class", "border")
        }
    }
}

class AwareAttributeProvider <: AttributesAwareAttributeProvider {
    public func setAttributes(node: Node, tagName: String, attributes: Attributes): Unit {
        if (node is Heading) {
            attributes.put("data-flag", None)
            attributes.put("class", "title")
        }
    }
}

class MixedLegacyProvider <: AttributeProvider {
    public func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit {
        if (node is Heading) {
            attributes.add("data-legacy", "yes")
        }
    }
}

@Test
public class AttributeProviderCompatTest {
    private func parse(markdown: String): Node {
        return Parser.builder().build().parse(markdown)
    }

    /**
     * @throws Exception if {@code haystack} does not contain {@code needle}
     */
    private func assertContains(haystack: String, needle: String): Unit {
        if (!haystack.contains(needle)) {
            throw Exception("expected '${haystack}' to contain '${needle}'")
        }
    }

    /**
     * @throws Exception if the rendered image still contains an alt attribute
     */
    @TestCase
    public func legacyMapProviderIsSupported(): Unit {
        let factory: AttributeProviderFactory = {
            context: AttributeProviderContext => LegacyMapAttributeProvider()
        }
        let renderer: HtmlRenderer = HtmlRenderer.builder().attributeProviderFactory(factory).build()

        // 新增属性按字典序追加，保证输出确定
        let heading: String = renderer.render(parse("# Title"))
        assertContains(heading, "<h1 a-key=\"1\" z-key=\"2\">")

        // 删除默认 alt，新增 class
        let image: String = renderer.render(parse("![alt](image.png)"))
        if (image.contains("alt=")) {
            throw Exception("expected alt to be removed but was: ${image}")
        }
        assertContains(image, "class=\"border\"")
    }

    @TestCase
    public func attributesAwareProviderSupportsValuelessAttributes(): Unit {
        let factory: AttributeProviderFactory = {
            context: AttributeProviderContext => AwareAttributeProvider()
        }
        let renderer: HtmlRenderer = HtmlRenderer.builder().attributeProviderFactory(factory).build()

        let rendered: String = renderer.render(parse("# Title"))
        assertContains(rendered, "<h1 data-flag class=\"title\">")
    }

    @TestCase
    public func legacyAndAwareProvidersAreChained(): Unit {
        let legacy: AttributeProviderFactory = {
            context: AttributeProviderContext => MixedLegacyProvider()
        }
        let aware: AttributeProviderFactory = {
            context: AttributeProviderContext => AwareAttributeProvider()
        }
        let renderer: HtmlRenderer = HtmlRenderer.builder()
            .attributeProviderFactory(legacy)
            .attributeProviderFactory(aware)
            .build()

        let rendered: String = renderer.render(parse("# Title"))
        assertContains(rendered, "data-legacy=\"yes\"")
        assertContains(rendered, "data-flag")
    }
}
