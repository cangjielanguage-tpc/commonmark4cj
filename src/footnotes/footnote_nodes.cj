package commonmark4cj.footnotes

let FootnoteDefinitionType: NodeType = "FootnoteDefinition"
let FootnoteReferenceType: NodeType = "FootnoteReference"
let InlineFootnoteType: NodeType = "InlineFootnote"

/**
 * A footnote definition, e.g.:
 *
 * ```
 * [^foo]: This is the footnote text
 * ```
 *
 * The [getLabel] label is the text in brackets after `^`, so `foo` in the example. The contents
 * of the footnote are child nodes of the definition.
 *
 * Footnote definitions are parsed even if there's no corresponding [FootnoteReference].
 */
public class FootnoteDefinition <: CustomBlock {
    private let label: String

    public init(label: String) {
        this.label = label
        this.fastKind = 101
    }

    public func getLabel(): String {
        return label
    }

    public override func getNodeType(): NodeType {
        return FootnoteDefinitionType
    }
}

/**
 * A footnote reference, e.g. `[^foo]` in `Some text with a footnote[^foo]`.
 *
 * The [getLabel] label is the text within brackets after `^`, so `foo` in the example. It needs
 * to match the label of a corresponding [FootnoteDefinition] for the footnote to be parsed.
 */
public class FootnoteReference <: CustomNode {
    private let label: String

    public init(label: String) {
        this.label = label
        this.fastKind = 102
    }

    public func getLabel(): String {
        return label
    }

    public override func getNodeType(): NodeType {
        return FootnoteReferenceType
    }
}

/**
 * An inline footnote, e.g. `^[this is an inline footnote]`.
 */
public class InlineFootnote <: CustomNode {
    public init() {
        this.fastKind = 103
    }

    public override func getNodeType(): NodeType {
        return InlineFootnoteType
    }
}

/**
 * Adapter exposing a [FootnoteDefinition] to the core non-generic definition table.
 */
class FootnoteDefinitionEntry <: Definition {
    private let definition: FootnoteDefinition

    init(definition: FootnoteDefinition) {
        this.definition = definition
    }

    public func getNodeType(): NodeType {
        return FootnoteDefinitionType
    }

    public func getLabel(): ?String {
        return definition.getLabel()
    }
}
