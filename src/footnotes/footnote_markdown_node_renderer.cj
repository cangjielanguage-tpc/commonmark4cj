package commonmark4cj.footnotes

class FootnoteMarkdownNodeRenderer <: NodeRenderer {
    private let writer: MarkdownWriter
    private let context: MarkdownNodeRendererContext

    public init(context: MarkdownNodeRendererContext) {
        this.writer = context.getWriter()
        this.context = context
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([FootnoteReferenceType, InlineFootnoteType, FootnoteDefinitionType])
    }

    public override func render(node: Node): Unit {
        if (let reference: FootnoteReference <- node) {
            renderReference(reference)
        } else if (let inlineFootnote: InlineFootnote <- node) {
            renderInline(inlineFootnote)
        } else if (let definition: FootnoteDefinition <- node) {
            renderDefinition(definition)
        }
    }

    private func renderReference(reference: FootnoteReference): Unit {
        writer.raw("[^")
        // The label is parsed as-is without escaping, so we can render it back as-is
        writer.raw(reference.getLabel())
        writer.raw("]")
    }

    private func renderInline(inlineFootnote: InlineFootnote): Unit {
        writer.raw("^[")
        renderChildren(inlineFootnote, {v: Node => context.render(v)})
        writer.raw("]")
    }

    private func renderDefinition(definition: FootnoteDefinition): Unit {
        writer.raw("[^")
        writer.raw(definition.getLabel())
        writer.raw("]: ")

        writer.pushPrefix("    ")
        renderChildren(definition, {v: Node => context.render(v)})
        writer.popPrefix()
    }
}

class FootnoteMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return FootnoteMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>()
    }
}
