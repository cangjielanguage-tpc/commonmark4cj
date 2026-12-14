package commonmark4cj.strikethrough

class StrikethroughHtmlNodeRenderer <: StrikethroughNodeRenderer {
    private let context: HtmlNodeRendererContext
    private let html: HtmlWriter

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
    }

    public override func render(node: Node): Unit {
        let attributes: Attributes = context.extendAttributes(node, "del", Attributes())
        html.tag("del", attributes)
        renderChildren(node)
        html.tag("/del")
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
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
        renderChildren(node)
        writer.raw(strikethrough.getClosingDelimiter().getOrThrow())
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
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
        renderChildren(node)
        textContent.write("/")
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }
}
