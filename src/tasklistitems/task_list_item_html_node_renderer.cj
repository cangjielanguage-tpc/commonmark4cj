package commonmark4cj.tasklistitems

class TaskListItemMarkdownNodeRenderer <: NodeRenderer {
    private let context: MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    public init(context: MarkdownNodeRendererContext) {
        this.context = context
        this.writer = context.getWriter()
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([TaskListItemMarkerType])
    }

    public override func render(node: Node): Unit {
        if (let marker: TaskListItemMarker <- node) {
            let checkboxFill = if (marker.isChecked()) { "x" } else { " " }
            writer.raw("[" + checkboxFill + "] ")
            renderChildren(node)
        }
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }
}

class TaskListItemMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return TaskListItemMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>()
    }
}

class TaskListItemHtmlNodeRenderer <: NodeRenderer {
    private let context: HtmlNodeRendererContext
    private let html: HtmlWriter

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([TaskListItemMarkerType])
    }

    public override func render(node: Node): Unit {
        if (let marker: TaskListItemMarker <- node) {
            let attributes = Attributes()
            attributes.put("type", "checkbox")
            attributes.put("disabled", "")
            if (marker.isChecked()) {
                attributes.put("checked", "")
            }
            html.tag("input", context.extendAttributes(node, "input", attributes))
            // Add a space after the input tag (as the next text node has been trimmed)
            html.text(" ")
            renderChildren(node)
        }
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }
}
