package commonmark4cj.strikethrough

func renderChildren(parent: Node, render: (Node) -> Unit): Unit {
    var node: ?Node = parent.getFirstChild()
    while (let Some(v) <- node) {
        node = v.getNext()
        render(v)
    }
}

class StrikethroughHtmlNodeRenderer <: StrikethroughNodeRenderer {
    private let context: HtmlNodeRendererContext
    private let html: HtmlWriter
    private let extendDel: Bool

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
        this.extendDel = context.mayHaveAttributeProviders("del")
    }

    public override func render(node: Node): Unit {
        if (extendDel) {
            let attributes: Attributes = context.extendAttributes(node, "del", Attributes())
            if (attributes.isEmpty()) {
                html.raw("<del>")
            } else {
                html.tag("del", attributes)
            }
        } else {
            html.raw("<del>")
        }
        var child = node.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            context.render(v)
        }
        html.raw("</del>")
    }
}

class StrikethroughMarkdownNodeRenderer <: StrikethroughNodeRenderer {
    private let context: MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    public init(context: MarkdownNodeRendererContext) {
        this.context = context
        this.writer = context.getWriter()
    }

    public override func render(node: Node): Unit {
        let strikethrough: Strikethrough = (node as Strikethrough).getOrThrow()
        writer.raw(strikethrough.getOpeningDelimiter().getOrThrow())
        renderChildren(node, {v: Node => context.render(v)})
        writer.raw(strikethrough.getClosingDelimiter().getOrThrow())
    }
}

class StrikethroughMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return StrikethroughMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>([b'~'])
    }
}

class StrikethroughTextContentNodeRenderer <: StrikethroughNodeRenderer {
    private let context: TextContentNodeRendererContext
    private let textContent: TextContentWriter

    public init(context: TextContentNodeRendererContext) {
        this.context = context
        this.textContent = context.getWriter()
    }

    public override func render(node: Node): Unit {
        textContent.write("/")
        renderChildren(node, {v: Node => context.render(v)})
        textContent.write("/")
    }
}
