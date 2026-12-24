package commonmark4cj.alerts

let AlertType: NodeType = "Alert"
let AlertTitleType: NodeType = "AlertTitle"

/**
 * Alert block for highlighting important information using `[!TYPE]` syntax.
 *
 * @see AlertTitle
 */
public class Alert <: CustomBlock {
    private let alertType: String

    public init(alertType: String) {
        this.alertType = alertType
        this.fastKind = 121
    }

    public func getType(): String {
        return alertType
    }

    /**
     * @return Whether this alert has any body content (not including the title).
     */
    public func hasBody(): Bool {
        match (getFirstChild()) {
            case Some(first) =>
                if (first is AlertTitle) {
                    // Body exists if there's a sibling after AlertTitle
                    return first.getNext().isSome()
                } else {
                    // Body exists if there are any children
                    return true
                }
            case None => return false
        }
    }

    public override func getNodeType(): NodeType {
        return AlertType
    }
}

/**
 * Inline content container for the optional custom title of an [Alert].
 *
 * When present, an [AlertTitle] is always the first child of an [Alert].
 */
public class AlertTitle <: CustomNode {
    public init() {
        this.fastKind = 122
    }

    public override func getNodeType(): NodeType {
        return AlertTitleType
    }
}
