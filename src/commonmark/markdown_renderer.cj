package commonmark4cj.commonmark

/**
 * Renders nodes to Markdown (CommonMark syntax); use {@link #builder()} to create a renderer.
 *
 * <p>Note that it doesn't currently preserve the exact syntax of the original input Markdown (if any):
 * <ul>
 *   <li>Headings are output as ATX headings if possible (multi-line headings need Setext headings)
 *   <li>Links are always rendered as inline links (no support for reference links yet)
 *   <li>Escaping might be over-eager
 *   <li>Leading whitespace in paragraphs is not preserved
 * </ul>
 *
 * However, it should produce Markdown that is semantically equivalent to the input.
 */
public class MarkdownRenderer <: Renderer {
    let _lineSeparator: String
    let nodeRendererFactories: ArrayList<MarkdownNodeRendererFactory>

    init(builder: MarkdownRendererBuilder) {
        this._lineSeparator = builder._lineSeparator
        this.nodeRendererFactories = ArrayList<MarkdownNodeRendererFactory>(builder.nodeRendererFactories.size + 1)
        this.nodeRendererFactories.add(all: builder.nodeRendererFactories)
        // Add as last. This means clients can override the rendering of core nodes if they want.
        this.nodeRendererFactories.add(CoreMarkdownNodeRendererFactory())
    }

    /**
     * Create a new builder for configuring a {@link MarkdownRenderer}.
     *
     * @return a builder
     */
    public static func builder(): MarkdownRendererBuilder {
        return MarkdownRendererBuilder()
    }

    public override func render(node: Node, output: StringBuilder): Unit {
        let context: MarkdownRendererContext = MarkdownRendererContext(MarkdownWriter(output, _lineSeparator),
            nodeRendererFactories)
        context.render(node)
    }

    public override func render(node: Node): String {
        let sb: StringBuilder = StringBuilder()
        render(node, sb)
        return sb.toString()
    }
}

/**
 * Builder for configuring a {@link MarkdownRenderer}. See methods for default configuration.
 */
public class MarkdownRendererBuilder {
    var _lineSeparator: String = "\n"
    let nodeRendererFactories: ArrayList<MarkdownNodeRendererFactory> = ArrayList<MarkdownNodeRendererFactory>()

    /**
     * @return the configured {@link MarkdownRenderer}
     */
    public func build(): MarkdownRenderer {
        return MarkdownRenderer(this)
    }

    /**
     * Set the line separator (line terminator) that the writer should use. The default is a
     * newline ({@code \n}) on all systems.
     *
     * @param lineSeparator the line separator
     * @return {@code this}
     */
    public func lineSeparator(lineSeparator: String): MarkdownRendererBuilder {
        this._lineSeparator = lineSeparator
        return this
    }

    /**
     * Add a factory for instantiating a node renderer (done when rendering). This allows to override the rendering
     * of node types or define rendering for custom node types.
     * <p>
     * If multiple node renderers for the same node type are created, the one from the factory that was added first
     * "wins". (This is how the rendering for core node types can be overridden; the default rendering comes last.)
     *
     * @param nodeRendererFactory the factory for creating a node renderer
     * @return {@code this}
     */
    public func nodeRendererFactory(nodeRendererFactory: MarkdownNodeRendererFactory): MarkdownRendererBuilder {
        this.nodeRendererFactories.add(nodeRendererFactory)
        return this
    }

    /**
     * @param extensions extensions to use on this renderer
     * @return {@code this}
     */
    public func extensions(extensions: Iterable<Extension>): MarkdownRendererBuilder {
        for (extension in extensions) {
            if (let markdownRendererExtension: MarkdownRendererExtension <- extension) {
                markdownRendererExtension.ext(this)
            }
        }
        return this
    }
}

/**
 * Extension for {@link MarkdownRenderer} for rendering custom nodes.
 */
public interface MarkdownRendererExtension <: Extension {
    /**
     * Extend Markdown rendering, usually by registering custom node renderers using
     * {@link MarkdownRendererBuilder#nodeRendererFactory}.
     *
     * @param rendererBuilder the renderer builder to extend
     */
    func ext(rendererBuilder: MarkdownRendererBuilder): Unit
}

/**
 * Factory for instantiating new node renderers for rendering custom nodes.
 */
public interface MarkdownNodeRendererFactory {
    /**
     * Create a new node renderer for the specified rendering context.
     *
     * @param context the context for rendering (normally passed on to the node renderer)
     * @return a node renderer
     */
    func create(context: MarkdownNodeRendererContext): NodeRenderer

    /**
     * @return the additional special characters that this factory would like to have escaped in
     *     normal text; currently only ASCII characters are allowed
     */
    func getSpecialCharacters(): Set<Byte>
}

/**
 * Context that is passed to custom node renderers, see {@link MarkdownNodeRendererFactory#create}.
 */
public interface MarkdownNodeRendererContext {
    /**
     * @return the writer to use
     */
    func getWriter(): MarkdownWriter

    /**
     * Render the specified node and its children using the configured renderers. This should be
     * used to render child nodes.
     *
     * @param node the node to render
     */
    func render(node: Node): Unit

    /**
     * @return additional special characters that need to be escaped if they occur in normal text;
     *     currently only ASCII characters are allowed
     */
    func getSpecialCharacters(): Set<Byte>
}

class MarkdownRendererContext <: MarkdownNodeRendererContext {
    private let writer: MarkdownWriter
    private let nodeRendererMap: NodeRendererMap = NodeRendererMap()
    private let additionalTextEscapes: Set<Byte>

    init(writer: MarkdownWriter, factories: ArrayList<MarkdownNodeRendererFactory>) {
        this.writer = writer
        let escapes: HashSet<Byte> = HashSet<Byte>()
        for (factory in factories) {
            for (ch in factory.getSpecialCharacters()) {
                escapes.add(ch)
            }
        }
        this.additionalTextEscapes = escapes
        for (factory in factories) {
            nodeRendererMap.add(factory.create(this))
        }
    }

    public func getWriter(): MarkdownWriter {
        return writer
    }

    public func render(node: Node): Unit {
        nodeRendererMap.render(node)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return additionalTextEscapes
    }
}

class CoreMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return CoreMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>()
    }
}

/**
 * Writer for Markdown (CommonMark) text.
 */
public class MarkdownWriter {
    private let buffer: StringBuilder
    private let lineSeparator: String

    private var blockSeparator: Int64 = 0
    // Last written UTF-8 byte; only ASCII marker comparisons (e.g. '*') rely on it.
    private var lastChar: Byte = 0
    private var atLineStart: Bool = true

    // Stacks of settings that affect various rendering behaviors. The common pattern here is that
    // callers use "push" to change a setting, render some nodes, and then "pop" the setting off the
    // stack again to restore previous state.
    private let prefixes: ArrayList<String> = ArrayList<String>()
    private let tight: ArrayList<Bool> = ArrayList<Bool>()
    private let rawEscapes: ArrayList<CharMatcher> = ArrayList<CharMatcher>()

    public init(out: StringBuilder) {
        this(out, "\n")
    }

    public init(out: StringBuilder, lineSeparator: String) {
        this.buffer = out
        this.lineSeparator = lineSeparator
    }

    /**
     * Write the supplied string (raw/unescaped except if {@link #pushRawEscape} was used).
     */
    public func raw(s: String): Unit {
        flushBlockSeparator()
        write(s, None)
    }

    /**
     * Write the supplied character (raw/unescaped except if {@link #pushRawEscape} was used).
     */
    public func raw(c: Rune): Unit {
        raw("${c}")
    }

    /**
     * Write the supplied string with escaping.
     *
     * @param s the string to write
     * @param escape which characters to escape
     */
    public func text(s: String, escape: ?CharMatcher): Unit {
        if (s.isEmpty()) {
            return
        }
        flushBlockSeparator()
        write(s, escape)
    }

    /**
     * Write a line separator (line terminator).
     */
    public func line(): Unit {
        writeString(lineSeparator)
        writePrefixes()
        atLineStart = true
    }

    /**
     * Enqueue a block separator to be written before the next text is written. Block separators are
     * not written straight away because if there are no more blocks to write we don't want a
     * separator (at the end of the document).
     */
    public func block(): Unit {
        // Remember whether this should be a tight or loose separator now because tight could get
        // changed in between this and the next flush.
        blockSeparator = if (isTight()) {
            1
        } else {
            2
        }
        atLineStart = true
    }

    /**
     * Push a prefix onto the top of the stack. All prefixes are written at the beginning of each
     * line, until the prefix is popped again.
     *
     * @param prefix the raw prefix string
     */
    public func pushPrefix(prefix: String): Unit {
        prefixes.add(prefix)
    }

    /**
     * Write a prefix.
     *
     * @param prefix the raw prefix string to write
     */
    public func writePrefix(prefix: String): Unit {
        let tmp: Bool = atLineStart
        raw(prefix)
        atLineStart = tmp
    }

    /**
     * Remove the last prefix from the top of the stack.
     */
    public func popPrefix(): Unit {
        if (!prefixes.isEmpty()) {
            prefixes.remove(at: prefixes.size - 1)
        }
    }

    /**
     * Change whether blocks are tight or loose. Loose is the default where blocks are separated by
     * a blank line. Tight is where blocks are not separated by a blank line.
     */
    public func pushTight(tight: Bool): Unit {
        this.tight.add(tight)
    }

    /**
     * Remove the last "tight" setting from the top of the stack.
     */
    public func popTight(): Unit {
        if (!tight.isEmpty()) {
            tight.remove(at: tight.size - 1)
        }
    }

    /**
     * Escape the characters matching the supplied matcher, in all text (text and raw).
     *
     * @param rawEscape the characters to escape in raw text
     */
    public func pushRawEscape(rawEscape: CharMatcher): Unit {
        rawEscapes.add(rawEscape)
    }

    /**
     * Remove the last raw escape from the top of the stack.
     */
    public func popRawEscape(): Unit {
        if (!rawEscapes.isEmpty()) {
            rawEscapes.remove(at: rawEscapes.size - 1)
        }
    }

    /**
     * Get the last written character as its last UTF-8 byte, or 0 if nothing was written yet.
     *
     * This is intentionally a {@code Byte} (upstream returns {@code char}) because the only use is
     * comparing against single-byte ASCII markers such as {@code '*'} when choosing an emphasis
     * delimiter. Multi-byte characters end with a byte &gt;= 0x80, so they never compare equal to
     * an ASCII marker; do not use this as a general "last character" accessor.
     */
    public func getLastChar(): Byte {
        return lastChar
    }

    /**
     * @return whether we're at the line start (not counting any prefixes), i.e. after a
     *     {@link #line} or {@link #block}.
     */
    public func isAtLineStart(): Bool {
        return atLineStart
    }

    private func write(s: String, escape: ?CharMatcher): Unit {
        if (rawEscapes.isEmpty() && escape.isNone()) {
            // Normal fast path
            buffer.append(s)
        } else {
            append(s, escape)
        }

        let length: Int64 = s.size
        if (length != 0) {
            lastChar = s[length - 1]
        }
        atLineStart = false
    }

    private func writeString(s: String): Unit {
        buffer.append(s)
        let length: Int64 = s.size
        if (length != 0) {
            lastChar = s[length - 1]
        }
        atLineStart = false
    }

    private func writePrefixes(): Unit {
        for (prefix in prefixes) {
            writeString(prefix)
        }
    }

    /**
     * If a block separator has been enqueued with {@link #block()} but not yet written, write it now.
     */
    private func flushBlockSeparator(): Unit {
        if (blockSeparator != 0) {
            writeString(lineSeparator)
            writePrefixes()
            if (blockSeparator > 1) {
                writeString(lineSeparator)
                writePrefixes()
            }
            blockSeparator = 0
        }
    }

    private func append(s: String, escape: ?CharMatcher): Unit {
        // Append unescaped spans in bulk
        let end: Int64 = s.size
        var start: Int64 = 0
        for (i in 0..end) {
            let c: Byte = s[i]
            if (needsEscaping(c, escape)) {
                if (start < i) {
                    buffer.append(s[start..i])
                }
                appendEscaped(s, i)
                start = i + 1
            }
        }
        if (start < end) {
            buffer.append(s[start..end])
        }
    }

    private func appendEscaped(s: String, index: Int64): Unit {
        if (s[index] == b'\n') {
            // Can't escape this with \, use numeric character reference
            buffer.append("&#10;")
        } else {
            buffer.append("\\")
            buffer.append(s[index..index + 1])
        }
    }

    private func isTight(): Bool {
        return !tight.isEmpty() && tight[tight.size - 1]
    }

    private func needsEscaping(c: Byte, escape: ?CharMatcher): Bool {
        return (escape.isSome() && escape.getOrThrow().matches(c)) || rawNeedsEscaping(c)
    }

    private func rawNeedsEscaping(c: Byte): Bool {
        for (rawEscape in rawEscapes) {
            if (rawEscape.matches(c)) {
                return true
            }
        }
        return false
    }
}

/**
 * The node renderer that renders all the core nodes (comes last in the order of node renderers).
 *
 * <p>Note that while sometimes it would be easier to record what kind of syntax was used on parsing
 * (e.g. ATX vs Setext heading), this renderer is intended to also work for documents that were
 * created by directly creating {@link Node Nodes} instead.
 */
class CoreMarkdownNodeRenderer <: AbstractVisitor & NodeRenderer {
    private let textEscape: AsciiMatcher
    private let textEscapeInHeading: CharMatcher
    private let linkDestinationNeedsAngleBrackets: CharMatcher = AsciiMatcher.builder().c(b' ').c(b'(').c(b')').c(b'<')
        .c(b'>').c(b'\n').c(b'\\').build()
    private let linkDestinationEscape: CharMatcher = AsciiMatcher.builder().c(b'<').c(b'>').c(b'\n').c(b'\\').c(b'&')
        .build()
    private let linkTitleEscapeInQuotes: CharMatcher = AsciiMatcher.builder().c(b'"').c(b'\n').c(b'\\').c(b'&').build()

    protected let context: MarkdownNodeRendererContext
    private let writer: MarkdownWriter

    /**
     * If we're currently within a BulletList or OrderedList, this keeps the context of that list.
     * It has a parent field so that it can represent a stack (for nested lists).
     */
    private var listHolder: ?MarkdownListHolder = None

    public init(context: MarkdownNodeRendererContext) {
        this.context = context
        this.writer = context.getWriter()

        this.textEscape = AsciiMatcher.builder().anyOf("[]<>`*_&\n\\").anyOf(context.getSpecialCharacters()).build()
        this.textEscapeInHeading = AsciiMatcher.builder(textEscape).anyOf("#").build()
    }

    public func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>(
            [
                BlockQuoteType,
                BulletListType,
                CodeType,
                DocumentType,
                EmphasisType,
                FencedCodeBlockType,
                HardLineBreakType,
                HeadingType,
                HtmlBlockType,
                HtmlInlineType,
                ImageType,
                IndentedCodeBlockType,
                LinkType,
                ListItemType,
                OrderedListType,
                ParagraphType,
                SoftLineBreakType,
                StrongEmphasisType,
                TextType,
                ThematicBreakType
            ]
        )
    }

    public func render(node: Node): Unit {
        node.accept(this)
    }

    public override func visit(document: Document): Unit {
        // No rendering itself
        visitChildren(document)
        writer.line()
    }

    public override func visit(thematicBreak: ThematicBreak): Unit {
        // Preserve the source literal if available; otherwise use ___ as it doesn't introduce
        // ambiguity with * or - list item markers.
        let literal: String = thematicBreak.getLiteral() ?? "___"
        writer.raw(literal)
        writer.block()
    }

    public override func visit(heading: Heading): Unit {
        if (heading.getLevel() <= 2) {
            let lineBreakVisitor: MarkdownLineBreakVisitor = MarkdownLineBreakVisitor()
            heading.accept(lineBreakVisitor)
            let isMultipleLines: Bool = lineBreakVisitor.hasLineBreak()

            if (isMultipleLines) {
                // Setext headings: Can have multiple lines, but only level 1 or 2
                visitChildren(heading)
                writer.line()
                if (heading.getLevel() == 1) {
                    writer.raw("===")
                } else {
                    writer.raw("---")
                }
                writer.block()
                return
            }
        }

        // ATX headings: Can't have multiple lines, but up to level 6.
        for (_ in 0..heading.getLevel()) {
            writer.raw("#")
        }
        writer.raw(" ")
        visitChildren(heading)

        writer.block()
    }

    public override func visit(indentedCodeBlock: IndentedCodeBlock): Unit {
        let literal: String = indentedCodeBlock.getLiteral()
        // We need to respect line prefixes which is why we need to write it line by line (e.g. an
        // indented code block within a block quote)
        writer.writePrefix("    ")
        writer.pushPrefix("    ")
        let lines: ArrayList<String> = getLines(literal)
        for (i in 0..lines.size) {
            writer.raw(lines[i])
            if (i != lines.size - 1) {
                writer.line()
            }
        }
        writer.popPrefix()
        writer.block()
    }

    public override func visit(codeBlock: FencedCodeBlock): Unit {
        let literal: String = codeBlock.getLiteral()
        let fenceChar: String = match (codeBlock.getFenceCharacter()) {
            case Some(character) =>
                if (character.isEmpty()) {
                    "`"
                } else {
                    character
                }
            case None => "`"
        }
        var openingFenceLength: Int64
        match (codeBlock.getOpeningFenceLength()) {
            case Some(length) =>
                // If we have a known fence length, use it
                openingFenceLength = length
            case None =>
                let legacyFenceLength: Int64 = codeBlock.getFenceLength()
                if (legacyFenceLength > 0) {
                    openingFenceLength = legacyFenceLength
                } else {
                    // Calculate the fence length pessimistically, e.g. if the code block itself
                    // contains a line with ```, we need to use a fence of length 4.
                    let fenceCharsInLiteral: Int64 = findMaxRunLength(fenceChar, literal)
                    openingFenceLength = if (fenceCharsInLiteral + 1 > 3) {
                        fenceCharsInLiteral + 1
                    } else {
                        3
                    }
                }
        }
        let closingFenceLength: Int64 = codeBlock.getClosingFenceLength() ?? openingFenceLength

        let openingFence: String = repeat(fenceChar, openingFenceLength)
        let closingFence: String = repeat(fenceChar, closingFenceLength)
        let indent: Int64 = codeBlock.getFenceIndent()

        if (indent > 0) {
            let indentPrefix: String = repeat(" ", indent)
            writer.writePrefix(indentPrefix)
            writer.pushPrefix(indentPrefix)
        }

        writer.raw(openingFence)
        if (!codeBlock.getInfo().isEmpty()) {
            writer.raw(codeBlock.getInfo())
        }
        writer.line()
        if (!literal.isEmpty()) {
            for (line in getLines(literal)) {
                writer.raw(line)
                writer.line()
            }
        }
        writer.raw(closingFence)
        if (indent > 0) {
            writer.popPrefix()
        }
        writer.block()
    }

    public override func visit(htmlBlock: HtmlBlock): Unit {
        let lines: ArrayList<String> = getLines(htmlBlock.getLiteral())
        for (i in 0..lines.size) {
            writer.raw(lines[i])
            if (i != lines.size - 1) {
                writer.line()
            }
        }
        writer.block()
    }

    public override func visit(paragraph: Paragraph): Unit {
        visitChildren(paragraph)
        writer.block()
    }

    public override func visit(blockQuote: BlockQuote): Unit {
        writer.writePrefix("> ")
        writer.pushPrefix("> ")
        visitChildren(blockQuote)
        writer.popPrefix()
        writer.block()
    }

    public override func visit(bulletList: BulletList): Unit {
        writer.pushTight(bulletList.isTight())
        listHolder = MarkdownBulletListHolder(listHolder, bulletList)
        visitChildren(bulletList)
        listHolder = listHolder.getOrThrow().getParent()
        writer.popTight()
        writer.block()
    }

    public override func visit(orderedList: OrderedList): Unit {
        writer.pushTight(orderedList.isTight())
        listHolder = MarkdownOrderedListHolder(listHolder, orderedList)
        visitChildren(orderedList)
        listHolder = listHolder.getOrThrow().getParent()
        writer.popTight()
        writer.block()
    }

    /**
     * @throws IllegalStateException if this list item has no recognized list holder
     */
    public override func visit(listItem: ListItem): Unit {
        let markerIndent: Int64 = listItem.getMarkerIndent() ?? 0
        var marker: String
        match (listHolder) {
            case Some(bulletListHolder: MarkdownBulletListHolder) => marker = repeat(" ", markerIndent) +
                bulletListHolder.getMarker()
            case Some(orderedListHolder: MarkdownOrderedListHolder) =>
                marker = repeat(" ", markerIndent) + "${orderedListHolder.getNumber()}" +
                    "${orderedListHolder.getDelimiter()}"
                orderedListHolder.increaseNumber()
            case _ => throw IllegalStateException("Unknown list holder type")
        }
        let spaces: String = match (listItem.getContentIndent()) {
            case Some(contentIndent) => repeat(" ", if (contentIndent - marker.size >= 1) {
                contentIndent - marker.size
            } else {
                1
            })
            case None => " "
        }
        writer.writePrefix(marker)
        writer.writePrefix(spaces)
        writer.pushPrefix(repeat(" ", marker.size + spaces.size))

        if (listItem.getFirstChild().isNone()) {
            // Empty list item
            writer.block()
        } else {
            visitChildren(listItem)
        }

        writer.popPrefix()
    }

    public override func visit(code: Code): Unit {
        let literal: String = code.getLiteral()
        // If the literal includes backticks, we can surround them by using one more backtick.
        let backticks: Int64 = findMaxRunLength("`", literal)
        for (_ in 0..backticks + 1) {
            writer.raw("`")
        }
        // If the literal starts or ends with a backtick, surround it with a single space.
        // If it starts and ends with a space (but is not only spaces), add an additional space
        // (otherwise they would get removed on parsing).
        let addSpace: Bool = literal.startsWith("`") || literal.endsWith("`") || (literal.startsWith(" ") &&
            literal.endsWith(" ") && Characters.hasNonSpace(literal))
        if (addSpace) {
            writer.raw(" ")
        }
        writer.raw(literal)
        if (addSpace) {
            writer.raw(" ")
        }
        for (_ in 0..backticks + 1) {
            writer.raw("`")
        }
    }

    public override func visit(emphasis: Emphasis): Unit {
        let delimiter: String = if (let Some(d) <- emphasis.getOpeningDelimiter()) {
            d
        } else {
            // When emphasis is nested, a different delimiter needs to be used
            if (writer.getLastChar() == b'*') {
                "_"
            } else {
                "*"
            }
        }
        writer.raw(delimiter)
        visitChildren(emphasis)
        writer.raw(delimiter)
    }

    public override func visit(strongEmphasis: StrongEmphasis): Unit {
        writer.raw("**")
        visitChildren(strongEmphasis)
        writer.raw("**")
    }

    public override func visit(link: Link): Unit {
        writeLinkLike(link.getTitle(), link.getDestination(), link, "[")
    }

    public override func visit(image: Image): Unit {
        writeLinkLike(image.getTitle(), image.getDestination(), image, "![")
    }

    public override func visit(htmlInline: HtmlInline): Unit {
        writer.raw(htmlInline.getLiteral())
    }

    public override func visit(hardLineBreak: HardLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        writer.raw("  ")
        writer.line()
    }

    public override func visit(softLineBreak: SoftLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        writer.line()
    }

    public override func visit(text: Text): Unit {
        // Text is tricky. In Markdown special characters can be escaped so that they're parsed as
        // plain text. Currently, whether a character was escaped or not is not recorded in the
        // Node, so here we don't know. When in doubt, we escape. For special characters only
        // occurring at the beginning of a line, we only escape them then.
        var literal: String = text.getLiteral()
        if (writer.isAtLineStart() && !literal.isEmpty()) {
            let c: Byte = literal[0]
            match (c) {
                case b'-' =>
                    // Would be ambiguous with a bullet list marker, escape
                    writer.raw("\\-")
                    literal = literal[1..]
                case b'#' =>
                    // Would be ambiguous with an ATX heading, escape
                    writer.raw("\\#")
                    literal = literal[1..]
                case b'=' =>
                    // Would be ambiguous with a Setext heading, escape unless it's the first line
                    if (text.getPrevious().isSome()) {
                        writer.raw("\\=")
                        literal = literal[1..]
                    }
                case b'0' | b'1' | b'2' | b'3' | b'4' | b'5' | b'6' | b'7' | b'8' | b'9' =>
                    // Check for ordered list marker
                    var digits: Int64 = 0
                    while (digits < literal.size && digits < 9 && isAsciiDigit(literal[digits])) {
                        digits++
                    }
                    if (digits > 0 && digits < literal.size) {
                        let delimiter: Byte = literal[digits]
                        if (delimiter == b'.' || delimiter == b')') {
                            writer.raw(literal[0..digits])
                            writer.raw(if (delimiter == b'.') {
                                "\\."
                            } else {
                                "\\)"
                            })
                            literal = literal[digits + 1..]
                        }
                    }
                case b'\t' =>
                    writer.raw("&#9;")
                    literal = literal[1..]
                case b' ' =>
                    writer.raw("&#32;")
                    literal = literal[1..]
                case _ => ()
            }
        }

        let escape: CharMatcher = if (let Some(parent) <- text.getParent() && parent is Heading) {
            textEscapeInHeading
        } else {
            textEscape
        }

        var nextIsLink: Bool = false
        if (literal.endsWith("!")) {
            if (let Some(next) <- text.getNext() && next is Link) {
                nextIsLink = true
            }
        }
        if (nextIsLink) {
            // If we wrote the `!` unescaped, it would turn the link into an image instead.
            writer.text(literal[0..literal.size - 1], Some(escape))
            writer.raw("\\!")
        } else {
            writer.text(literal, Some(escape))
        }
    }

    protected override func visitChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            let next: ?Node = v.getNext()
            context.render(v)
            node = next
        }
    }

    private func writeLinkLike(title: ?String, destination: String, node: Node, opener: String): Unit {
        writer.raw(opener)
        visitChildren(node)
        writer.raw("]")
        writer.raw("(")
        if (contains(destination, linkDestinationNeedsAngleBrackets)) {
            writer.raw("<")
            writer.text(destination, Some(linkDestinationEscape))
            writer.raw(">")
        } else {
            writer.text(destination, Some(linkDestinationEscape))
        }
        if (let Some(v) <- title) {
            writer.raw(" ")
            writer.raw("\"")
            writer.text(v, Some(linkTitleEscapeInQuotes))
            writer.raw("\"")
        }
        writer.raw(")")
    }
}

private abstract class MarkdownListHolder {
    private let parent: ?MarkdownListHolder

    public init(parent: ?MarkdownListHolder) {
        this.parent = parent
    }

    public func getParent(): ?MarkdownListHolder {
        return parent
    }
}

private class MarkdownBulletListHolder <: MarkdownListHolder {
    private let marker: String

    public init(parent: ?MarkdownListHolder, bulletList: BulletList) {
        super(parent)
        let bulletMarker: Rune = bulletList.getBulletMarker()
        this.marker = if (bulletMarker == NULL_CHAR) {
            "-"
        } else {
            "${bulletMarker}"
        }
    }

    public func getMarker(): String {
        return marker
    }
}

private class MarkdownOrderedListHolder <: MarkdownListHolder {
    private let delimiter: String
    private var number: Int64

    public init(parent: ?MarkdownListHolder, orderedList: OrderedList) {
        super(parent)
        let listDelimiter: Rune = orderedList.getDelimiter()
        this.delimiter = if (listDelimiter == NULL_CHAR) {
            "."
        } else {
            "${listDelimiter}"
        }
        this.number = orderedList.getStartNumber()
    }

    public func getDelimiter(): String {
        return delimiter
    }

    public func getNumber(): Int64 {
        return number
    }

    public func increaseNumber(): Unit {
        number++
    }
}

/**
 * Visits nodes to check if there are any soft or hard line breaks.
 */
private class MarkdownLineBreakVisitor <: AbstractVisitor {
    private var lineBreak: Bool = false

    public func hasLineBreak(): Bool {
        return lineBreak
    }

    public override func visit(softLineBreak: SoftLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        lineBreak = true
    }

    public override func visit(hardLineBreak: HardLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        lineBreak = true
    }
}

private func isAsciiDigit(b: Byte): Bool {
    return b >= b'0' && b <= b'9'
}

private func repeat(s: String, count: Int64): String {
    let sb: StringBuilder = StringBuilder()
    for (_ in 0..count) {
        sb.append(s)
    }
    return sb.toString()
}

private func findMaxRunLength(needle: String, s: String): Int64 {
    if (needle.isEmpty()) {
        return 0
    }
    let needleByte: Byte = needle[0]
    var maxRunLength: Int64 = 0
    var runLength: Int64 = 0
    for (i in 0..s.size) {
        if (s[i] == needleByte) {
            runLength++
            if (runLength > maxRunLength) {
                maxRunLength = runLength
            }
        } else {
            runLength = 0
        }
    }
    return maxRunLength
}

private func contains(s: String, charMatcher: CharMatcher): Bool {
    for (i in 0..s.size) {
        if (charMatcher.matches(s[i])) {
            return true
        }
    }
    return false
}

private func getLines(literal: String): ArrayList<String> {
    // Split on line terminators but keep trailing empty strings, then drop the last one because
    // "\n" is used as a line terminator (not a separator).
    let parts: ArrayList<String> = ArrayList<String>()
    var start: Int64 = 0
    for (i in 0..literal.size) {
        if (literal[i] == b'\n') {
            parts.add(literal[start..i])
            start = i + 1
        }
    }
    parts.add(literal[start..])
    if (parts[parts.size - 1].isEmpty()) {
        parts.remove(at: parts.size - 1)
    }
    return parts
}
