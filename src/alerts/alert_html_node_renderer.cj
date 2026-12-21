package commonmark4cj.alerts

class AlertHtmlNodeRenderer <: AlertNodeRenderer {
    private let htmlWriter: HtmlWriter
    private let context: HtmlNodeRendererContext
    private let allowedTypes: HashMap<String, String>

    public init(context: HtmlNodeRendererContext, allowedTypes: HashMap<String, String>) {
        this.htmlWriter = context.getWriter()
        this.context = context
        this.allowedTypes = allowedTypes
    }

    protected override func renderAlert(alert: Alert): Unit {
        let alertType = alert.getType()
        let defaultTitle = match (allowedTypes.get(alertType)) {
            case Some(title) => title
            case None => throw IllegalStateException("Unknown alert type: ${alertType}")
        }
        let cssClass = alertType.toLower()

        htmlWriter.line()
        let attributes = Attributes()
        attributes.put("class", "markdown-alert markdown-alert-${cssClass}")
        attributes.put("data-alert-type", cssClass)

        htmlWriter.tag("div", context.extendAttributes(alert, "div", attributes))
        htmlWriter.line()

        // Render alert title
        let titleAttributes = Attributes()
        titleAttributes.put("class", "markdown-alert-title")
        htmlWriter.tag("p", context.extendAttributes(alert, "p", titleAttributes))
        let first = alert.getFirstChild()
        if (let Some(f) <- first && f is AlertTitle) {
            renderChildren(f)
        } else {
            htmlWriter.text(defaultTitle)
        }
        htmlWriter.tag("/p")
        htmlWriter.line()

        // Render children (the alert content)
        renderChildren(alert)

        htmlWriter.tag("/div")
        htmlWriter.line()
    }

    protected override func renderNode(node: Node): Unit {
        context.render(node)
    }
}
