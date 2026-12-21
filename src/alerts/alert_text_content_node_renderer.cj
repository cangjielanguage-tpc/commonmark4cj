package commonmark4cj.alerts

class AlertTextContentNodeRenderer <: AlertNodeRenderer {
    private let context: TextContentNodeRendererContext
    private let textContent: TextContentWriter
    private let allowedTypes: HashMap<String, String>

    public init(context: TextContentNodeRendererContext, allowedTypes: HashMap<String, String>) {
        this.context = context
        this.textContent = context.getWriter()
        this.allowedTypes = allowedTypes
    }

    protected override func renderAlert(alert: Alert): Unit {
        let alertType = alert.getType()
        let defaultTitle = match (allowedTypes.get(alertType)) {
            case Some(title) => title
            case None => throw IllegalStateException("Unknown alert type: ${alertType}")
        }

        let first = alert.getFirstChild()
        if (let Some(f) <- first && f is AlertTitle) {
            renderChildren(f)
        } else {
            textContent.write(defaultTitle)
        }

        if (alert.hasBody()) {
            let strip = match (context.lineBreakRendering()) {
                case LineBreakRendering.STRIP => true
                case _ => false
            }
            if (strip) {
                textContent.write(": ")
            } else {
                textContent.block()
            }
            renderChildren(alert)
        }

        textContent.block()
    }

    protected override func renderNode(node: Node): Unit {
        context.render(node)
    }
}
