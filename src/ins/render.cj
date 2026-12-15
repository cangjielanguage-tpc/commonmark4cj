package commonmark4cj.ins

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
        renderChildren(node)
        html.tag("/ins")
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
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
        renderChildren(node)
        writer.raw("++")
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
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
        renderChildren(node)
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }
}
