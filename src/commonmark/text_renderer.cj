package commonmark4cj.commonmark

/**
 * Controls how line breaks are rendered.
 */
public enum LineBreakRendering {
    /**
     * Strip all line breaks within blocks and between blocks, resulting in all the text in a single line.
     */
    | STRIP
    /**
     * Use single line breaks between blocks, not a blank line.
     */
    | COMPACT
    /**
     * Use a blank line between blocks, except for tight lists.
     */
    | SEPARATE_BLOCKS
}

public class TextContentRenderer <: Renderer {
    let lineBreakRendering: LineBreakRendering
    let nodeRendererFactories: ArrayList<TextContentNodeRendererFactory>

    init(builder: TextContentRendererBuilder) {
        this.lineBreakRendering = builder._lineBreakRendering

        this.nodeRendererFactories = ArrayList<TextContentNodeRendererFactory>(builder.nodeRendererFactories.size + 1)
        this.nodeRendererFactories.add(all: builder.nodeRendererFactories)
        // Add as last. This means clients can override the rendering of core nodes if they want.
        this
            .nodeRendererFactories
            .add({context: TextContentNodeRendererContext => CoreTextContentNodeRenderer(context)})
    }

    /**
     * Create a new builder for configuring an {@link TextContentRenderer}.
     *
     * @return a builder
     */
    public static func builder(): TextContentRendererBuilder {
        return TextContentRendererBuilder()
    }

    public override func render(node: Node, output: StringBuilder): Unit {
        let context: RendererContext = RendererContext(TextContentWriter(output, lineBreakRendering), this)
        // The first node renderer for a node type "wins".
        for (i in nodeRendererFactories.size - 1..=0 : -1) {
            let nodeRendererFactory: TextContentNodeRendererFactory = nodeRendererFactories[i]
            let nodeRenderer: NodeRenderer = nodeRendererFactory(context)
            context.nodeRendererMap.add(nodeRenderer)
        }
        context.beforeRoot(node)
        context.render(node)
        context.afterRoot(node)
    }

    public override func render(node: Node): String {
        let sb: StringBuilder = StringBuilder()
        render(node, sb)
        return sb.toString()
    }
}

/**
 * Builder for configuring an {@link TextContentRenderer}. See methods for default configuration.
 */
public class TextContentRendererBuilder {
    var _lineBreakRendering: LineBreakRendering = LineBreakRendering.COMPACT
    let nodeRendererFactories: ArrayList<TextContentNodeRendererFactory> = ArrayList<TextContentNodeRendererFactory>()

    /**
     * @return the configured {@link TextContentRenderer}
     */
    public func build(): TextContentRenderer {
        return TextContentRenderer(this)
    }

    /**
     * Configure how line breaks (newlines) are rendered, see {@link LineBreakRendering}.
     * The default is {@link LineBreakRendering#COMPACT}.
     *
     * @param lineBreakRendering the mode to use
     * @return {@code this}
     */
    public func lineBreakRendering(lineBreakRendering: LineBreakRendering): TextContentRendererBuilder {
        this._lineBreakRendering = lineBreakRendering
        return this
    }

    /**
     * Set the value of flag for stripping new lines.
     *
     * @param stripNewlines true for stripping new lines and render text as "single line",
     *                      false for keeping all line breaks
     * @return {@code this}
     */
    public func setStripNewlines(stripNewlines: Bool): TextContentRendererBuilder {
        this._lineBreakRendering = if (stripNewlines) {
            LineBreakRendering.STRIP
        } else {
            LineBreakRendering.COMPACT
        }
        return this
    }

    /**
     * Whether newlines should be stripped, i.e. text is rendered as a single line.
     *
     * @param stripNewlines true for stripping new lines and render text as "single line",
     *     false for keeping all line breaks
     */
    public func stripNewlines(stripNewlines: Bool): TextContentRendererBuilder {
        return setStripNewlines(stripNewlines)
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
    public func nodeRendererFactory(nodeRendererFactory: TextContentNodeRendererFactory): TextContentRendererBuilder {
        this.nodeRendererFactories.add(nodeRendererFactory)
        return this
    }

    /**
     * @param extensions extensions to use on this text content renderer
     * @return {@code this}
     */
    public func extensions(extensions: Iterable<Extension>): TextContentRendererBuilder {
        for (extension in extensions) {
            if (let textContentRendererExtension: TextContentRendererExtension <- extension) {
                textContentRendererExtension.ext(this)
            }
        }
        return this
    }
}

/**
 * Extension for {@link TextContentRenderer}.
 */
public interface TextContentRendererExtension <: Extension {
    func ext(rendererBuilder: TextContentRendererBuilder): Unit
}

class RendererContext <: TextContentNodeRendererContext {
    let textContentWriter: TextContentWriter
    let nodeRendererMap: NodeRendererMap = NodeRendererMap()
    let renderer: TextContentRenderer

    init(textContentWriter: TextContentWriter, renderer: TextContentRenderer) {
        this.textContentWriter = textContentWriter
        this.renderer = renderer
    }

    public override func stripNewlines(): Bool {
        match (renderer.lineBreakRendering) {
            case LineBreakRendering.STRIP => return true
            case LineBreakRendering.COMPACT => return false
            case LineBreakRendering.SEPARATE_BLOCKS => return false
        }
    }

    public override func lineBreakRendering(): LineBreakRendering {
        return renderer.lineBreakRendering
    }

    public override func getWriter(): TextContentWriter {
        return textContentWriter
    }

    public override func render(node: Node): Unit {
        nodeRendererMap.render(node)
    }

    public func beforeRoot(node: Node): Unit {
        nodeRendererMap.beforeRoot(node)
    }

    public func afterRoot(node: Node): Unit {
        nodeRendererMap.afterRoot(node)
    }
}

/**
 * The node renderer that renders all the core nodes (comes last in the order of node renderers).
 */
class CoreTextContentNodeRenderer <: AbstractVisitor & NodeRenderer {
    protected let context: TextContentNodeRendererContext
    private let textContent: TextContentWriter

    private var listHolder: ?ListHolder = None

    public init(context: TextContentNodeRendererContext) {
        this.context = context
        this.textContent = context.getWriter()
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>(
            [
                DocumentType,
                HeadingType,
                ParagraphType,
                BlockQuoteType,
                BulletListType,
                FencedCodeBlockType,
                HtmlBlockType,
                ThematicBreakType,
                IndentedCodeBlockType,
                LinkType,
                ListItemType,
                OrderedListType,
                ImageType,
                EmphasisType,
                StrongEmphasisType,
                TextType,
                CodeType,
                HtmlInlineType,
                SoftLineBreakType,
                HardLineBreakType
            ]
        )
    }

    public override func render(node: Node): Unit {
        node.accept(this)
    }

    public override func visit(document: Document): Unit {
        // No rendering itself
        visitChildren(document)
    }

    public override func visit(blockQuote: BlockQuote): Unit {
        // LEFT-POINTING DOUBLE ANGLE QUOTATION MARK
        textContent.write("«")
        visitChildren(blockQuote)
        textContent.resetBlock()
        // RIGHT-POINTING DOUBLE ANGLE QUOTATION MARK
        textContent.write("»")

        textContent.block()
    }

    public override func visit(bulletList: BulletList): Unit {
        textContent.pushTight(bulletList.isTight())
        listHolder = BulletListHolder(listHolder, bulletList)
        visitChildren(bulletList)
        textContent.popTight()
        textContent.block()
        listHolder = listHolder.getOrThrow().getParent()
    }

    public override func visit(code: Code): Unit {
        textContent.write("\"")
        textContent.write(code.getLiteral())
        textContent.write("\"")
    }

    public override func visit(fencedCodeBlock: FencedCodeBlock): Unit {
        let literal: String = stripTrailingNewline(fencedCodeBlock.getLiteral())
        if (stripNewlines()) {
            textContent.writeStripped(literal)
        } else {
            textContent.write(literal)
        }
        textContent.block()
    }

    public override func visit(hardLineBreak: HardLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        if (stripNewlines()) {
            textContent.whitespace()
        } else {
            textContent.line()
        }
    }

    public override func visit(heading: Heading): Unit {
        visitChildren(heading)
        if (stripNewlines()) {
            textContent.write(": ")
        } else {
            textContent.block()
        }
    }

    public override func visit(thematicBreak: ThematicBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        if (!stripNewlines()) {
            textContent.write("***")
        }
        textContent.block()
    }

    public override func visit(htmlInline: HtmlInline): Unit {
        writeText(htmlInline.getLiteral())
    }

    public override func visit(htmlBlock: HtmlBlock): Unit {
        writeText(htmlBlock.getLiteral())
    }

    public override func visit(image: Image): Unit {
        writeLink(image, image.getTitle(), image.getDestination())
    }

    public override func visit(indentedCodeBlock: IndentedCodeBlock): Unit {
        let literal: String = stripTrailingNewline(indentedCodeBlock.getLiteral())
        if (stripNewlines()) {
            textContent.writeStripped(literal)
        } else {
            textContent.write(literal)
        }
        textContent.block()
    }

    public override func visit(link: Link): Unit {
        writeLink(link, link.getTitle(), link.getDestination())
    }

    public override func visit(listItem: ListItem): Unit {
        match (listHolder) {
            case Some(orderedListHolder: OrderedListHolder) =>
                let marker: String = "${orderedListHolder.getCounter()}${orderedListHolder.getDelimiter()}"
                textContent.write(marker)
                textContent.write(" ")
                textContent.pushPrefix(repeat(" ", marker.size + 1))
                visitChildren(listItem)
                textContent.block()
                textContent.popPrefix()
                orderedListHolder.increaseCounter()

            case Some(bulletListHolder: BulletListHolder) =>
                if (!stripNewlines()) {
                    let marker: String = "${bulletListHolder.getMarker()}"
                    textContent.write(marker)
                    textContent.write(" ")
                    textContent.pushPrefix(repeat(" ", marker.size + 1))
                }
                visitChildren(listItem)
                textContent.block()
                if (!stripNewlines()) {
                    textContent.popPrefix()
                }

            case _ => ()
        }
    }

    public override func visit(orderedList: OrderedList): Unit {
        textContent.pushTight(orderedList.isTight())
        listHolder = OrderedListHolder(listHolder, orderedList)
        visitChildren(orderedList)
        textContent.popTight()
        textContent.block()
        listHolder = listHolder.getOrThrow().getParent()
    }

    public override func visit(paragraph: Paragraph): Unit {
        visitChildren(paragraph)
        textContent.block()
    }

    public override func visit(softLineBreak: SoftLineBreak): Unit { // cjlint-ignore !G.FUN.02 访问者接口签名要求
        if (stripNewlines()) {
            textContent.whitespace()
        } else {
            textContent.line()
        }
    }

    public override func visit(text: Text): Unit {
        writeText(text.getLiteral())
    }

    protected override func visitChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }

    private func writeText(text: String): Unit {
        if (stripNewlines()) {
            textContent.writeStripped(text)
        } else {
            textContent.write(text)
        }
    }

    private func stripNewlines(): Bool {
        match (context.lineBreakRendering()) {
            case LineBreakRendering.STRIP => return true
            case _ => return false
        }
    }

    private static func stripTrailingNewline(s: String): String {
        if (s.endsWith("\n")) {
            return s[0..s.size - 1]
        }
        return s
    }

    private static func repeat(s: String, count: Int64): String {
        let sb: StringBuilder = StringBuilder()
        for (_ in 0..count) {
            sb.append(s)
        }
        return sb.toString()
    }

    private func writeLink(node: Node, title: ?String, destination: ?String): Unit {
        let hasChild: Bool = node.getFirstChild().isSome()
        let hasTitle: Bool = title.isSome() && title != destination
        let hasDestination: Bool = destination.isSome() && destination.getOrThrow() != EMPTY_STRING

        if (hasChild) {
            textContent.write("\"")
            visitChildren(node)
            textContent.write("\"")
            if (hasTitle || hasDestination) {
                textContent.whitespace()
                textContent.write("(")
            }
        }

        if (hasTitle) {
            textContent.write(title.getOrThrow())
            if (hasDestination) {
                textContent.colon()
                textContent.whitespace()
            }
        }

        if (hasDestination) {
            textContent.write(destination.getOrThrow())
        }

        if (hasChild && (hasTitle || hasDestination)) {
            textContent.write(")")
        }
    }
}

public interface TextContentNodeRendererContext {
    /**
     * @return true for stripping new lines and render text as "single line",
     * false for keeping all line breaks.
     */
    func stripNewlines(): Bool

    /**
     * Controls how line breaks should be rendered, see {@link LineBreakRendering}.
     */
    func lineBreakRendering(): LineBreakRendering {
        return if (stripNewlines()) {
            LineBreakRendering.STRIP
        } else {
            LineBreakRendering.COMPACT
        }
    }

    /**
     * @return the writer to use
     */
    func getWriter(): TextContentWriter

    /**
     * Render the specified node and its children using the configured renderers. This should be used to render child
     * nodes; be careful not to pass the node that is being rendered, that would result in an endless loop.
     *
     * @param node the node to render
     */
    func render(node: Node): Unit
}

/**
 * Factory for instantiating new node renderers when rendering is done.
 * Create a new node renderer for the specified rendering context.
 *
 * @param context the context for rendering (normally passed on to the node renderer)
 * @return a node renderer
 */
public type TextContentNodeRendererFactory = (context: TextContentNodeRendererContext) -> NodeRenderer

public class TextContentWriter {
    let buffer: StringBuilder
    private let lineBreakRendering: LineBreakRendering

    private let prefixes: ArrayList<String> = ArrayList<String>()
    private var blockSeparator: ?String = None
    private let tight: ArrayList<Bool> = ArrayList<Bool>()
    private var lastChar: Byte = 0 // 只关注[\x0 :\n]所以用Byte类型

    public init(out: StringBuilder) {
        buffer = out
        this.lineBreakRendering = LineBreakRendering.COMPACT
    }

    public init(out: StringBuilder, lineBreakRendering: LineBreakRendering) {
        buffer = out
        this.lineBreakRendering = lineBreakRendering
    }

    public func whitespace(): Unit {
        if (lastChar != 0 && lastChar != b' ') {
            append(" ")
        }
    }

    public func colon(): Unit {
        if (lastChar != 0 && lastChar != b':') {
            append(":")
        }
    }

    public func line(): Unit {
        append("\n")
        writePrefixes()
    }

    /**
     * Enqueue a block separator. It is written before the next text is written.
     */
    public func block(): Unit {
        blockSeparator = match (lineBreakRendering) {
            case LineBreakRendering.STRIP => " "
            case LineBreakRendering.COMPACT => "\n"
            case LineBreakRendering.SEPARATE_BLOCKS =>
                if (isTight()) {
                    "\n"
                } else {
                    "\n\n"
                }
        }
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
        write(prefix)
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
     * Change whether blocks are tight or loose. Tight blocks are not separated by a blank line.
     */
    public func pushTight(tight: Bool): Unit {
        this.tight.add(tight)
    }

    /**
     * Remove the last "tight" setting.
     */
    public func popTight(): Unit {
        if (!tight.isEmpty()) {
            tight.remove(at: tight.size - 1)
        }
    }

    private func isTight(): Bool {
        return !tight.isEmpty() && tight[tight.size - 1]
    }

    /**
     * Discard an enqueued block separator.
     */
    public func resetBlock(): Unit {
        blockSeparator = None
    }

    public func writeStripped(str: String): Unit {
        write(Regex("[\\r\\n\\s]+").replaceAll(str, " "))
    }

    public func write(s: String): Unit {
        flushBlockSeparator()
        append(s)
    }

    /**
     * Write a character.
     *
     * @param c the character to write
     */
    public func write(c: Rune): Unit {
        write("${c}")
    }

    private func flushBlockSeparator(): Unit {
        if (let Some(separator) <- blockSeparator) {
            if (separator == "\n" || separator == "\n\n") {
                for (_ in 0..separator.size) {
                    append("\n")
                    writePrefixes()
                }
            } else {
                append(separator)
            }
            blockSeparator = None
        }
    }

    private func writePrefixes(): Unit {
        for (prefix in prefixes) {
            append(prefix)
        }
    }

    private func append(str: String): Unit {
        if (str.size > 0) {
            buffer.append(str)
            lastChar = str[str.size - 1]
        }
    }
}
