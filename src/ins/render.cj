package commonmark4cj.ins

func renderChildren(parent: Node, render: (Node) -> Unit): Unit {
    var node: ?Node = parent.getFirstChild()
    while (let Some(v) <- node) {
        node = v.getNext()
        render(v)
    }
}

class InsHtmlNodeRenderer <: InsNodeRenderer {
    private let context: HtmlNodeRendererContext
    private let html: HtmlWriter

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
    }

    public override func render(node: Node): Unit {
        let attributes: Attributes = context.extendAttributes(node, "ins", Attributes())
        html.tag("ins", attributes)
        renderChildren(node, {v: Node => context.render(v)})
        html.tag("/ins")
    }
}

class InsMarkdownNodeRenderer <: InsNodeRenderer {
    private let context: MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    public init(context: MarkdownNodeRendererContext) {
        this.context = context
        this.writer = context.getWriter()
    }

    public override func render(node: Node): Unit {
        writer.raw("++")
        renderChildren(node, {v: Node => context.render(v)})
        writer.raw("++")
    }
}

class InsMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return InsMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>([b'+'])
    }
}

class InsTextContentNodeRenderer <: InsNodeRenderer {
    private let context: TextContentNodeRendererContext

    public init(context: TextContentNodeRendererContext) {
        this.context = context
    }

    public override func render(node: Node): Unit {
        renderChildren(node, {v: Node => context.render(v)})
    }
}
