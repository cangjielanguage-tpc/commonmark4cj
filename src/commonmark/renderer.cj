package commonmark4cj.commonmark

public interface Renderer {
    /**
     * Render the tree of nodes to output.
     *
     * @param node the root node
     * @param output output for rendering
     */
    func render(node: Node, output: StringBuilder): Unit
    /**
     * Render the tree of nodes to string.
     *
     * @param node the root node
     * @return the rendered string
     */
    func render(node: Node): String
}

/**
 * A renderer for a set of node types.
 */
public interface NodeRenderer {

    /**
     * @return the types of nodes that this renderer handles
     */
    func getNodeTypes(): HashSet<NodeType>

    /**
     * Render the specified node.
     *
     * @param node the node to render, will be an instance of one of {@link #getNodeTypes()}
     */
    func render(node: Node): Unit

    /**
     * Called before the root node is rendered.
     *
     * @param node the root node
     */
    func beforeRoot(_: Node): Unit {}

    /**
     * Called after the root node is rendered.
     *
     * @param node the root node
     */
    func afterRoot(_: Node): Unit {}
}

class NodeRendererMap {
    private let nodeRenderers: ArrayList<NodeRenderer> = ArrayList<NodeRenderer>()
    private let renderers: HashMap<NodeType, NodeRenderer> = HashMap<NodeType, NodeRenderer>()

    public func add(nodeRenderer: NodeRenderer): Unit {
        add(nodeRenderer, nodeRenderer.getNodeTypes())
    }

    public func add(nodeRenderer: NodeRenderer, nodeTypes: HashSet<NodeType>): Unit {
        nodeRenderers.add(nodeRenderer)
        for (nodeType in nodeTypes) {
            // Overwrite existing renderer
            renderers.add(nodeType, nodeRenderer)
        }
    }

    public func render(node: Node): Unit {
        var nodeType = node.cachedNodeType
        if (nodeType.size == 0) {
            nodeType = node.getNodeType()
            node.cachedNodeType = nodeType
        }
        if (let Some(nodeRenderer) <- renderers.get(nodeType)) {
            nodeRenderer.render(node)
        }
    }

    public func beforeRoot(node: Node): Unit {
        for (nodeRenderer in nodeRenderers) {
            nodeRenderer.beforeRoot(node)
        }
    }

    public func afterRoot(node: Node): Unit {
        for (nodeRenderer in nodeRenderers) {
            nodeRenderer.afterRoot(node)
        }
    }
}
