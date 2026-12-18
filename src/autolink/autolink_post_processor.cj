package commonmark4cj.autolink

/**
 * Turns plain URLs and email addresses in text nodes into Link nodes.
 */
class AutolinkPostProcessor <: PostProcessor {
    private let linkExtractor: LinkExtractor

    init(linkTypes: HashSet<AutolinkType>) {
        if (linkTypes.isEmpty()) {
            throw IllegalArgumentException("linkTypes must not be empty")
        }
        this.linkExtractor = LinkExtractor(linkTypes)
    }

    public func process(node: Node): Node {
        let visitor = AutolinkVisitor(this)
        node.accept(visitor)
        return node
    }

    func linkify(originalTextNode: Text): Unit {
        let literal = originalTextNode.getLiteral()

        var lastNode: Node = originalTextNode
        let sourceSpans = originalTextNode.getSourceSpans()
        let sourceSpan: ?SourceSpan = if (sourceSpans.size == 1) {
            Some(sourceSpans[0])
        } else {
            None
        }

        let spans = linkExtractor.extractSpans(literal)
        var index = 0
        while (index < spans.size) {
            let span = spans[index]
            let isLinkSpan = span is LinkSpan

            if (refEq(lastNode, originalTextNode) && index == spans.size - 1 && !isLinkSpan) {
                // Didn't find any links, don't bother changing existing node.
                return
            }

            let textNode = createTextNode(literal, span, sourceSpan)
            if (let linkSpan: LinkSpan <- span) {
                let destination = getDestination(linkSpan, textNode.getLiteral())

                let linkNode = Link(destination, None)
                linkNode.appendChild(textNode)
                linkNode.setSourceSpans(textNode.getSourceSpans())
                lastNode = insertNode(linkNode, lastNode)
            } else {
                lastNode = insertNode(textNode, lastNode)
            }
            index++
        }

        // Original node no longer needed
        originalTextNode.unlink()
    }

    private func createTextNode(literal: String, span: Span, sourceSpan: ?SourceSpan): Text {
        let beginIndex = span.getBeginIndex()
        let endIndex = span.getEndIndex()
        let text = literal[beginIndex..endIndex]
        let textNode = Text(text)
        if (let Some(ss) <- sourceSpan) {
            textNode.addSourceSpan(ss.subSpan(beginIndex, endIndex))
        }
        return textNode
    }

    private func getDestination(linkSpan: LinkSpan, linkText: String): String {
        match (linkSpan.getLinkType()) {
            case AutolinkType.EMAIL =>
                return "mailto:" + linkText
            case AutolinkType.WWW =>
                // Use http instead of https (see GFM extended www autolink spec)
                return "http://" + linkText
            case _ => return linkText
        }
    }

    private func insertNode(node: Node, insertAfterNode: Node): Node {
        insertAfterNode.insertAfter(node)
        return node
    }
}

private class AutolinkVisitor <: AbstractVisitor {
    private let postProcessor: AutolinkPostProcessor
    private var inLink: Int = 0

    init(postProcessor: AutolinkPostProcessor) {
        this.postProcessor = postProcessor
    }

    public override func visit(link: Link): Unit {
        inLink++
        visitChildren(link)
        inLink--
    }

    public override func visit(text: Text): Unit {
        if (inLink == 0) {
            postProcessor.linkify(text)
        }
    }
}
