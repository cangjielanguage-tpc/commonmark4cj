package commonmark4cj.tasklistitems

let TaskListItemMarkerType: NodeType = "TaskListItemMarker"

/**
 * A task list item marker, rendered as a checkbox.
 */
public class TaskListItemMarker <: CustomNode {
    private let checked: Bool

    public init(checked: Bool) {
        this.checked = checked
        this.fastKind = 151
    }

    public func isChecked(): Bool {
        return checked
    }

    public override func getNodeType(): NodeType {
        return TaskListItemMarkerType
    }
}

public class TaskListItemsExtension <: ParserExtension & HtmlRendererExtension & MarkdownRendererExtension {
    private init() {}

    public static func create(): Extension {
        return TaskListItemsExtension()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.postProcessor(TaskListItemPostProcessor())
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => TaskListItemHtmlNodeRenderer(context)
        })
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(TaskListItemMarkdownNodeRendererFactory())
    }
}
