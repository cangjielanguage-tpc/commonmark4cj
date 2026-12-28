package commonmark4cj.strikethrough

let StrikethroughType: NodeType = "Strikethrough"

public abstract class StrikethroughNodeRenderer <: NodeRenderer {
    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([StrikethroughType])
    }
}

/**
 * A strikethrough node containing text and other inline nodes nodes as children.
 */
public class Strikethrough <: CustomNode & Delimited {
    // private static let DELIMITER: String = "~~"

    public Strikethrough(let delimiter: String) {
        this.fastKind = 131
    }

    public override func getOpeningDelimiter(): ?String {
        return delimiter
    }

    public override func getClosingDelimiter(): ?String {
        return delimiter
    }

    public override func getNodeType(): NodeType {
        return StrikethroughType
    }
}

class StrikethroughDelimiterProcessor <: DelimiterProcessor {
    let requireTwoTildes: Bool
    public init() {
        this(false)
    }
    public init(requireTwoTildes: Bool) {
        this.requireTwoTildes = requireTwoTildes
    }

    public override func getOpeningCharacter(): Rune {
        return r'~'
    }

    public override func getClosingCharacter(): Rune {
        return r'~'
    }

    public override func getMinLength(): Int64 {
        return if (requireTwoTildes) {
            2
        } else {
            1
        }
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        if (openingRun.getLength() == closingRun.getLength() && openingRun.getLength() <= 2) {
            // GitHub only accepts either one or two delimiters, but not a mix or more than that.

            let opener = openingRun.getOpener()

            // Wrap nodes between delimiters in strikethrough.
            let delimiter = if (openingRun.getLength() == 1) {
                opener.getLiteral()
            } else {
                opener.getLiteral() + opener.getLiteral()
            }
            let strikethrough = Strikethrough(delimiter)

            if (!opener.getSourceSpans().isEmpty()) {
                let sourceSpans = SourceSpans()
                sourceSpans.addAllFromTexts(openingRun.getOpeners(openingRun.getLength()))

                for (node in Nodes.between(opener, closingRun.getCloser())) {
                    strikethrough.appendChild(node)
                    sourceSpans.addAll(node.getSourceSpans())
                }

                sourceSpans.addAllFromTexts(closingRun.getClosers(closingRun.getLength()))
                strikethrough.setSourceSpans(sourceSpans.getSourceSpans())
            } else {
                for (node in Nodes.between(opener, closingRun.getCloser())) {
                    strikethrough.appendChild(node)
                }
            }

            opener.insertAfter(strikethrough)

            return openingRun.getLength()
        } else {
            return 0
        }
    }
}

public class StrikethroughExtension <: ParserExtension & HtmlRendererExtension & TextContentRendererExtension & MarkdownRendererExtension {
    private let requireTwoTildes: Bool

    init(requireTwoTildes: Bool) {
        this.requireTwoTildes = requireTwoTildes
    }

    /**
     * @return the extension with default options
     */
    public static func create(): Extension {
        return builder().build()
    }

    /**
     * @return a builder to configure the behavior of the extension
     */
    public static func builder(): StrikethroughExtensionBuilder {
        return StrikethroughExtensionBuilder()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customDelimiterProcessor(StrikethroughDelimiterProcessor(requireTwoTildes))
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => StrikethroughHtmlNodeRenderer(context)
        })
    }

    public override func ext(rendererBuilder: TextContentRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => StrikethroughTextContentNodeRenderer(context)
        })
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(StrikethroughMarkdownNodeRendererFactory())
    }
}

public class StrikethroughExtensionBuilder {
    private var requireTwoTildesValue: Bool = false

    /**
     * @param requireTwoTildes Whether two tilde characters (`~~`) are required for
     *     strikethrough or whether one is also enough. Default is `false`; both a single
     *     tilde and two tildes can be used for strikethrough.
     * @return `this`
     */
    public func requireTwoTildes(requireTwoTildes: Bool): StrikethroughExtensionBuilder {
        this.requireTwoTildesValue = requireTwoTildes
        return this
    }

    /**
     * @return a configured extension
     */
    public func build(): Extension {
        return StrikethroughExtension(this.requireTwoTildesValue)
    }
}
