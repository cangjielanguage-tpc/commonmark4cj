// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 下游兼容专项回归：核心 Node/Block 的扩展点与行为（扩展方法命名、getParent 可重写、
// 宽松 appendChild/prependChild、混合快速渲染下直接继承 Node 的自定义渲染器）。
import commonmark4cj.commonmark.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

extend Node {
    func isBlockNode(): Bool {
        this is Block
    }
}

class CustomParagraph <: Paragraph {
    public override func getParent(): ?Node {
        parent
    }
}

class DirectNode <: Node {
    public override func accept(_: Visitor): Unit {}

    public override func getNodeType(): NodeType {
        return "DirectNode"
    }
}

class DirectNodeRenderer <: NodeRenderer {
    private let context: HtmlNodeRendererContext

    public init(context: HtmlNodeRendererContext) {
        this.context = context
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>(["DirectNode"])
    }

    public override func render(_: Node): Unit {
        context.getWriter().raw("[direct]")
    }
}

@Test
public class DownstreamCompatTest {
    @TestCase
    public func nodeExtensionMemberIsBlockNodeCompiles(): Unit {
        let text: Node = Text("x")
        let block: Node = Paragraph()
        @Expect(false, text.isBlockNode())
        @Expect(true, block.isBlockNode())
    }

    @TestCase
    public func blockGetParentOverrideDispatchesThroughNode(): Unit {
        let inlineParent = Text("x")
        let custom = CustomParagraph()
        inlineParent.appendChild(custom)
        let asNode: Node = custom
        @Expect(true, asNode.getParent().isSome())
        @Expect(true, asNode.getParent().getOrThrow() == inlineParent)
    }

    @TestCase
    public func appendAndPrependBlockUnderInlineRemainLenient(): Unit {
        let inlineParent = Text("x")
        let block = Paragraph()
        inlineParent.appendChild(block)
        @Expect(true, inlineParent.getFirstChild().getOrThrow() == block)
        @Expect(true, inlineParent.getLastChild().getOrThrow() == block)
        // 基线 Block.getParent() 对非 Block 父节点返回 None
        @Expect(false, block.getParent().isSome())

        let inlineParent2 = Text("y")
        let block2 = Paragraph()
        inlineParent2.prependChild(block2)
        @Expect(true, inlineParent2.getFirstChild().getOrThrow() == block2)
        @Expect(false, block2.getParent().isSome())
    }

    @TestCase
    public func customRendererForDirectNodeSubclassWorksInHybridPath(): Unit {
        let factory: HtmlNodeRendererFactory = {
            context: HtmlNodeRendererContext => DirectNodeRenderer(context)
        }
        let renderer = HtmlRenderer.builder().nodeRendererFactory(factory).build()
        let doc = Document()
        doc.appendChild(DirectNode())
        @Expect("[direct]", renderer.render(doc))
    }
}
