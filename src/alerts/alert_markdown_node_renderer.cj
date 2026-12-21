package commonmark4cj.alerts

class AlertMarkdownNodeRenderer <: AlertNodeRenderer {
    private let writer: MarkdownWriter
    private let context: MarkdownNodeRendererContext

    public init(context: MarkdownNodeRendererContext) {
        this.writer = context.getWriter()
        this.context = context
    }

    protected override func renderAlert(alert: Alert): Unit {
        // First line: > [!TYPE]
        writer.writePrefix("> ")
        writer.pushPrefix("> ")
        writer.raw("[!${alert.getType()}]")

        // Custom title if present, also on the first line.
        let first = alert.getFirstChild()
        if (let Some(f) <- first && f is AlertTitle) {
            writer.raw(" ")
            renderChildren(f)
        }

        if (alert.hasBody()) {
            writer.line()
            renderChildren(alert)
        }

        writer.popPrefix()
        writer.block()
    }

    protected override func renderNode(node: Node): Unit {
        context.render(node)
    }
}

class AlertMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return AlertMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>()
    }
}
