package commonmark4cj.ins

let InsType: NodeType = "Ins"

public abstract class InsNodeRenderer <: NodeRenderer {
    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([InsType])
    }
}

/**
 * An ins node containing text and other inline nodes as children.
 */
public class Ins <: CustomNode & Delimited {
    public init() {
        this.fastKind = 132
    }

    public override func getOpeningDelimiter(): ?String {
        return "++"
    }

    public override func getClosingDelimiter(): ?String {
        return "++"
    }

    public override func getNodeType(): NodeType {
        return InsType
    }
}

class InsDelimiterProcessor <: DelimiterProcessor {
    public override func getOpeningCharacter(): Rune {
        return r'+'
    }

    public override func getClosingCharacter(): Rune {
        return r'+'
    }

    public override func getMinLength(): Int64 {
        return 2
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        if (openingRun.getLength() >= 2 && closingRun.getLength() >= 2) {
            // Use exactly two delimiters even if we have more, and don't care about internal openers/closers.
            let opener = openingRun.getOpener()

            // Wrap nodes between delimiters in ins.
            let ins = Ins()

            if (!opener.getSourceSpans().isEmpty()) {
                let sourceSpans = SourceSpans()
                sourceSpans.addAllFromTexts(openingRun.getOpeners(2))

                for (node in Nodes.between(opener, closingRun.getCloser())) {
                    ins.appendChild(node)
                    sourceSpans.addAll(node.getSourceSpans())
                }

                sourceSpans.addAllFromTexts(closingRun.getClosers(2))
                ins.setSourceSpans(sourceSpans.getSourceSpans())
            } else {
                for (node in Nodes.between(opener, closingRun.getCloser())) {
                    ins.appendChild(node)
                }
            }

            opener.insertAfter(ins)

            return 2
        } else {
            return 0
        }
    }
}

public class InsExtension <: ParserExtension & HtmlRendererExtension & TextContentRendererExtension & MarkdownRendererExtension {
    private init() {}

    public static func create(): Extension {
        return InsExtension()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customDelimiterProcessor(InsDelimiterProcessor())
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => InsHtmlNodeRenderer(context)
        })
    }

    public override func ext(rendererBuilder: TextContentRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => InsTextContentNodeRenderer(context)
        })
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(InsMarkdownNodeRendererFactory())
    }
}
