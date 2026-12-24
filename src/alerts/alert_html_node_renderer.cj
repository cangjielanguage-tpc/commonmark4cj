package commonmark4cj.alerts

class AlertHtmlNodeRenderer <: AlertNodeRenderer {
    private let htmlWriter: HtmlWriter
    private let context: HtmlNodeRendererContext
    private let allowedTypes: HashMap<String, String>
    private let extendDiv: Bool
    private let extendP: Bool

    public init(context: HtmlNodeRendererContext, allowedTypes: HashMap<String, String>) {
        this.htmlWriter = context.getWriter()
        this.context = context
        this.allowedTypes = allowedTypes
        this.extendDiv = context.mayHaveAttributeProviders("div")
        this.extendP = context.mayHaveAttributeProviders("p")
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

        if (extendDiv) {
            htmlWriter.tag("div", context.extendAttributes(alert, "div", attributes))
        } else {
            htmlWriter.tag("div", attributes)
        }
        htmlWriter.line()

        // Render alert title
        let titleAttributes = Attributes()
        titleAttributes.put("class", "markdown-alert-title")
        if (extendP) {
            htmlWriter.tag("p", context.extendAttributes(alert, "p", titleAttributes))
        } else {
            htmlWriter.tag("p", titleAttributes)
        }
        let first = alert.getFirstChild()
        if (let Some(f) <- first && f.getFastKind() == 122) {
            renderChildren(f)
        } else {
            htmlWriter.text(defaultTitle)
        }
        htmlWriter.tag("/p")
        htmlWriter.line()

        // Render children (the alert content)
        renderChildren(alert)

        htmlWriter.raw("</div>")
        htmlWriter.line()
    }

    protected override func renderNode(node: Node): Unit {
        context.render(node)
    }
}
