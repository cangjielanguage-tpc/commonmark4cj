package commonmark4cj.tasklistitems

func renderChildren(parent: Node, render: (Node) -> Unit): Unit {
    var node: ?Node = parent.getFirstChild()
    while (let Some(v) <- node) {
        node = v.getNext()
        render(v)
    }
}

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
            let checkboxFill = if (marker.isChecked()) {
                "x"
            } else {
                " "
            }
            writer.raw("[" + checkboxFill + "] ")
            renderChildren(node, {v: Node => context.render(v)})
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
    private let extendInput: Bool

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
        this.extendInput = context.mayHaveAttributeProviders("input")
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
            if (extendInput) {
                html.tag("input", context.extendAttributes(node, "input", attributes))
            } else {
                html.tag("input", attributes)
            }
            // Add a space after the input tag (as the next text node has been trimmed)
            html.text(" ")
            var child = node.getFirstChild()
            while (let Some(v) <- child) {
                child = v.getNext()
                context.render(v)
            }
        }
    }
}
