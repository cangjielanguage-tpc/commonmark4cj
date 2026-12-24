package commonmark4cj.alerts

abstract class AlertNodeRenderer <: NodeRenderer {
    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([AlertType])
    }

    public override func render(node: Node): Unit {
        if (node.getFastKind() == 121) {
            if (let alert: Alert <- node) {
                renderAlert(alert)
            }
        }
    }

    protected open func renderAlert(alert: Alert): Unit

    /**
     * Renders the children of a parent node, excluding [AlertTitle] nodes. [AlertTitle]
     * is rendered separately from other content.
     */
    protected func renderChildren(parent: Node): Unit {
        var node = parent.getFirstChild()
        while (let Some(v) <- node) {
            let next = v.getNext()
            // AlertTitle is rendered separately from other nodes.
            if (v.getFastKind() != 122) {
                renderNode(v)
            }
            node = next
        }
    }

    /**
     * Renders a single node. Subclasses must implement this to delegate to their context's render
     * method.
     */
    protected open func renderNode(node: Node): Unit
}
