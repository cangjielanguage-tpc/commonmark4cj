package commonmark4cj.commonmark

public abstract class Block <: Node {
    public init() {
    }

    public open override func getParent(): ?Node {
        let parent: ?Node = super.getParent()
        return match (parent) {
            case Some(v: Block) => v
            case _ => None
        }
    }

    protected open func setParent(parent: Node): Unit {
        if (!(parent is Block)) {
            throw IllegalArgumentException("Parent of block must also be block (can not be inline)")
        }
        super.setParent(parent)
    }
}

public open class BlockQuote <: Block {
    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitBlockQuote(this)
    }

    public open func getNodeType(): NodeType {
        return BlockQuoteType
    }
}

public open class HtmlBlock <: Block {
    private var literal: String = EMPTY_STRING

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitHtmlBlock(this)
    }

    public func getLiteral(): String {
        return literal
    }

    public func setLiteral(literal: String): Unit {
        this.literal = literal
    }

    public open func getNodeType(): NodeType {
        return HtmlBlockType
    }
}

public abstract class CustomBlock <: Block {
    public init() {
        super()
        this.isCustomRender = true
    }

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }
}

public open class ThematicBreak <: Block {
    private var literal: ?String = None

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitThematicBreak(this)
    }

    /**
     * @return the source literal that represents this node, if available
     */
    public func getLiteral(): ?String {
        return literal
    }

    public func setLiteral(literal: ?String): Unit {
        this.literal = literal
    }

    public open func getNodeType(): NodeType {
        return ThematicBreakType
    }
}

public open class Document <: Block {
    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitChildren(this)
    }

    public open func getNodeType(): NodeType {
        return DocumentType
    }
}

public open class Paragraph <: Block {
    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitParagraph(this)
    }

    public open func getNodeType(): NodeType {
        return ParagraphType
    }
}

public open class IndentedCodeBlock <: Block {
    private var literal: String = EMPTY_STRING

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitIndentedCodeBlock(this)
    }

    public func getLiteral(): String {
        return literal
    }

    public func setLiteral(literal: String): Unit {
        this.literal = literal
    }

    public open func getNodeType(): NodeType {
        return IndentedCodeBlockType
    }
}

public open class FencedCodeBlock <: Block {
    private var fenceChar: Rune = NULL_CHAR
    private var fenceCharacter: ?String = None
    private var fenceLength: Int64 = 0
    private var openingFenceLength: ?Int64 = None
    private var closingFenceLength: ?Int64 = None
    private var fenceIndent: Int64 = 0

    private var info: String = EMPTY_STRING
    private var literal: String = EMPTY_STRING

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitFencedCodeBlock(this)
    }

    /**
     * @return the fence character that was used, e.g. ` or ~, if available, or None otherwise
     */
    public func getFenceCharacter(): ?String {
        if (let Some(value) <- fenceCharacter) {
            return value
        }
        if (fenceChar == r'`') {
            return Some("`")
        }
        if (fenceChar == r'~') {
            return Some("~")
        }
        if (fenceChar != NULL_CHAR) {
            return Some("${fenceChar}")
        }
        return None
    }

    public func setFenceCharacter(fenceCharacter: ?String): Unit {
        this.fenceCharacter = fenceCharacter
        if (let Some(value) <- fenceCharacter) {
            let runes = value.toRuneArray()
            this.fenceChar = if (runes.size > 0) {
                runes[0]
            } else {
                NULL_CHAR
            }
        } else {
            this.fenceChar = NULL_CHAR
        }
    }

    public func getFenceChar(): Rune {
        return fenceChar
    }

    public func setFenceChar(fenceChar: Rune): Unit {
        this.fenceChar = fenceChar
    }

    public func getFenceLength(): Int64 {
        return fenceLength
    }

    public func setFenceLength(fenceLength: Int64): Unit {
        this.fenceLength = fenceLength
    }

    /**
     * @return the length of the opening fence (how many of {@link #getFenceChar()} were used
     *     to start the code block) if available, or None otherwise
     */
    public func getOpeningFenceLength(): ?Int64 {
        return openingFenceLength
    }

    /**
     * Sets the length of the opening fence.
     *
     * @throws IllegalArgumentException if {@code openingFenceLength} is less than 3
     */
    public func setOpeningFenceLength(openingFenceLength: ?Int64): Unit {
        if (let Some(value) <- openingFenceLength) {
            if (value < 3) {
                throw IllegalArgumentException("openingFenceLength needs to be >= 3")
            }
        }
        validateFenceLengths(openingFenceLength, closingFenceLength)
        this.openingFenceLength = openingFenceLength
        this.fenceLength = openingFenceLength ?? 0
    }

    /**
     * @return the length of the closing fence (how many of {@link #getFenceChar()} were used
     *     to end the code block) if available, or None otherwise
     */
    public func getClosingFenceLength(): ?Int64 {
        return closingFenceLength
    }

    /**
     * Sets the length of the closing fence.
     *
     * @throws IllegalArgumentException if {@code closingFenceLength} is less than 3
     */
    public func setClosingFenceLength(closingFenceLength: ?Int64): Unit {
        if (let Some(value) <- closingFenceLength) {
            if (value < 3) {
                throw IllegalArgumentException("closingFenceLength needs to be >= 3")
            }
        }
        validateFenceLengths(openingFenceLength, closingFenceLength)
        this.closingFenceLength = closingFenceLength
    }

    /**
     * @throws IllegalArgumentException if the closing fence is shorter than the opening fence
     */
    private static func validateFenceLengths(openingFenceLength: ?Int64, closingFenceLength: ?Int64): Unit {
        if (let Some(opening) <- openingFenceLength) {
            if (let Some(closing) <- closingFenceLength) {
                if (closing < opening) {
                    throw IllegalArgumentException(
                        "fence lengths required to be: closingFenceLength >= openingFenceLength")
                }
            }
        }
    }

    public func getFenceIndent(): Int64 {
        return fenceIndent
    }

    public func setFenceIndent(fenceIndent: Int64): Unit {
        this.fenceIndent = fenceIndent
    }

    public func getInfo(): String {
        return info
    }

    public func setInfo(info: String): Unit {
        this.info = info
    }

    public func getLiteral(): String {
        return literal
    }

    public func setLiteral(literal: String): Unit {
        this.literal = literal
    }

    public open func getNodeType(): NodeType {
        return FencedCodeBlockType
    }
}

public open class ListItem <: Block {
    private var markerIndent: ?Int64 = None
    private var contentIndent: ?Int64 = None

    public init() {
        this.fastKind = 3
    }

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitListItem(this)
    }

    /**
     * @return the indent of the marker such as "-" or "1." in columns (spaces or tab stop of 4)
     *     if available, or None otherwise
     */
    public func getMarkerIndent(): ?Int64 {
        return markerIndent
    }

    public func setMarkerIndent(markerIndent: ?Int64): Unit {
        this.markerIndent = markerIndent
    }

    /**
     * @return the indent of the content in columns (spaces or tab stop of 4) if available, or None
     *     otherwise. The content indent is counted from the beginning of the line and includes the
     *     marker on the first line.
     */
    public func getContentIndent(): ?Int64 {
        return contentIndent
    }

    public func setContentIndent(contentIndent: ?Int64): Unit {
        this.contentIndent = contentIndent
    }

    public open func getNodeType(): NodeType {
        return ListItemType
    }
}

public open class Heading <: Block {
    private var level: Int64 = 0

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitHeading(this)
    }

    public func getLevel(): Int64 {
        return level
    }

    public func setLevel(level: Int64): Unit {
        this.level = level
    }

    public open func getNodeType(): NodeType {
        return HeadingType
    }
}

public abstract class ListBlock <: Block {
    private var tight: Bool = false

    public func isTight(): Bool {
        return tight
    }

    public func setTight(tight: Bool): Unit {
        this.tight = tight
    }
}

public open class BulletList <: ListBlock {
    private var marker: ?String = None

    public init() {
    }

    public init(bulletMarker: Rune) {
        this.marker = if (bulletMarker != NULL_CHAR) {
            Some("${bulletMarker}")
        } else {
            None
        }
    }

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitBulletList(this)
    }

    /**
     * @return the bullet list marker that was used, e.g. `-`, `*` or `+`, if available, or None otherwise
     */
    public func getMarker(): ?String {
        return marker
    }

    public func setMarker(marker: ?String): Unit {
        this.marker = marker
    }

    /**
     * @deprecated use {@link #getMarker()} instead
     */
    public func getBulletMarker(): Rune {
        if (let Some(value) <- marker) {
            let runes = value.toRuneArray()
            if (runes.size > 0) {
                return runes[0]
            }
        }
        return NULL_CHAR
    }

    /**
     * @deprecated use {@link #setMarker(?String)} instead
     */
    public func setBulletMarker(bulletMarker: Rune): Unit {
        this.marker = if (bulletMarker != NULL_CHAR) {
            Some("${bulletMarker}")
        } else {
            None
        }
    }

    public open func getNodeType(): NodeType {
        return BulletListType
    }
}

public open class OrderedList <: ListBlock {
    private var markerStartNumber: ?Int64 = None
    private var markerDelimiter: ?String = None

    public init() {
    }

    public init(startNumber: Int64, delimiter: Rune) {
        this.markerStartNumber = if (startNumber != 0) {
            Some(startNumber)
        } else {
            None
        }
        this.markerDelimiter = if (delimiter != NULL_CHAR) {
            Some("${delimiter}")
        } else {
            None
        }
    }

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    protected override func fastRender(renderer: FastHtmlNodeRenderer): Unit {
        renderer.visitOrderedList(this)
    }

    /**
     * @return the start number used in the marker, e.g. `1`, if available, or None otherwise
     */
    public func getMarkerStartNumber(): ?Int64 {
        return markerStartNumber
    }

    public func setMarkerStartNumber(markerStartNumber: ?Int64): Unit {
        this.markerStartNumber = markerStartNumber
    }

    /**
     * @return the delimiter used in the marker, e.g. `.` or `)`, if available, or None otherwise
     */
    public func getMarkerDelimiter(): ?String {
        return markerDelimiter
    }

    public func setMarkerDelimiter(markerDelimiter: ?String): Unit {
        this.markerDelimiter = markerDelimiter
    }

    /**
     * @deprecated use {@link #getMarkerStartNumber()} instead
     */
    public func getStartNumber(): Int64 {
        return markerStartNumber ?? 0
    }

    /**
     * @deprecated use {@link #setMarkerStartNumber(?Int64)} instead
     */
    public func setStartNumber(startNumber: Int64): Unit {
        this.markerStartNumber = if (startNumber != 0) {
            Some(startNumber)
        } else {
            None
        }
    }

    /**
     * @deprecated use {@link #getMarkerDelimiter()} instead
     */
    public func getDelimiter(): Rune {
        if (let Some(value) <- markerDelimiter) {
            let runes = value.toRuneArray()
            if (runes.size > 0) {
                return runes[0]
            }
        }
        return NULL_CHAR
    }

    /**
     * @deprecated use {@link #setMarkerDelimiter(?String)} instead
     */
    public func setDelimiter(delimiter: Rune): Unit {
        this.markerDelimiter = if (delimiter != NULL_CHAR) {
            Some("${delimiter}")
        } else {
            None
        }
    }

    public open func getNodeType(): NodeType {
        return OrderedListType
    }
}

public open class LinkReferenceDefinition <: Block & Definition {
    private var label: ?String = None
    private var destination: String = EMPTY_STRING
    private var title: ?String = None

    public init() {}

    public init(label: String, destination: String, title: ?String) {
        this.label = label
        this.destination = destination
        this.title = title
    }

    public func getLabel(): ?String {
        return label
    }

    public func setLabel(label: String): Unit {
        this.label = label
    }

    public func getDestination(): String {
        return destination
    }

    public func setDestination(destination: String): Unit {
        this.destination = destination
    }

    public func getTitle(): ?String {
        return title
    }

    public func setTitle(title: String): Unit {
        this.title = title
    }

    public open func accept(visitor: Visitor): Unit {
        visitor.visit(this)
    }

    public open func getNodeType(): NodeType {
        return LinkReferenceDefinitionType
    }
}
