package commonmark4cj.commonmark

/**
 * Renders a tree of nodes to HTML.
 * <p>
 * Start with the {@link #builder} method to configure the renderer. Example:
 * <pre><code>
 * HtmlRenderer renderer = HtmlRenderer.builder().escapeHtml(true).build()
 * renderer.render(node)
 * </code></pre>
 */
public class HtmlRenderer <: Renderer {
    let softbreak: String
    let escapeHtml: Bool
    let percentEncodeUrls: Bool
    let omitSingleParagraphP: Bool
    let sanitizeUrls: Bool
    let urlSanitizer: UrlSanitizer
    let attributeProviderFactories: ArrayList<AttributeProviderFactory>
    let nodeRendererFactories: ArrayList<HtmlNodeRendererFactory>

    HtmlRenderer(builder: HtmlRendererBuilder) {
        this.softbreak = builder._softbreak
        this.escapeHtml = builder._escapeHtml
        this.percentEncodeUrls = builder._percentEncodeUrls
        this.omitSingleParagraphP = builder._omitSingleParagraphP
        this.sanitizeUrls = builder._sanitizeUrls
        this.urlSanitizer = builder._urlSanitizer
        this.attributeProviderFactories = ArrayList<AttributeProviderFactory>(builder.attributeProviderFactories)

        this.nodeRendererFactories = ArrayList<HtmlNodeRendererFactory>(builder.nodeRendererFactories.size + 1)
        this.nodeRendererFactories.add(all: builder.nodeRendererFactories)
        // Add as last. This means clients can override the rendering of core nodes if they want.
        this.nodeRendererFactories.add({context: HtmlNodeRendererContext => CoreHtmlNodeRenderer(context)})
    }

    /**
     * Create a new builder for configuring an {@link HtmlRenderer}.
     *
     * @return a builder
     */
    public static func builder(): HtmlRendererBuilder {
        return HtmlRendererBuilder()
    }

    public override func render(node: Node, output: StringBuilder): Unit {
        let context: HtmlRendererContextImpl = HtmlRendererContextImpl(HtmlWriter(output), this)
        for (attributeProviderFactory in attributeProviderFactories) {
            context.attributeProviders.add(attributeProviderFactory(context))
        }
        // The first node renderer for a node type "wins".
        for (i in nodeRendererFactories.size - 1..=0 : -1) {
            let nodeRendererFactory: HtmlNodeRendererFactory = nodeRendererFactories[i]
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
 * Builder for configuring an {@link HtmlRenderer}. See methods for default configuration.
 */
public class HtmlRendererBuilder {
    var _softbreak: String = "\n"
    var _escapeHtml: Bool = false
    var _percentEncodeUrls: Bool = false
    var _omitSingleParagraphP: Bool = false
    var _sanitizeUrls: Bool = false
    var _urlSanitizer: UrlSanitizer = DefaultUrlSanitizer()
    let attributeProviderFactories: ArrayList<AttributeProviderFactory> = ArrayList<AttributeProviderFactory>()
    let nodeRendererFactories: ArrayList<HtmlNodeRendererFactory> = ArrayList<HtmlNodeRendererFactory>()

    /**
     * @return the configured {@link HtmlRenderer}
     */
    public func build(): HtmlRenderer {
        return HtmlRenderer(this)
    }

    /**
     * The HTML to use for rendering a softbreak, defaults to {@code "\n"} (meaning the rendered result doesn't have
     * a line break).
     * <p>
     * HashSet it to {@code "<br>"} (or {@code "<br />"} to make them hard breaks.
     * <p>
     * HashSet it to {@code " "} to ignore line wrapping in the source.
     *
     * @param softbreak HTML for softbreak
     * @return {@code this}
     */
    public func softbreak(softbreak: String): HtmlRendererBuilder {
        this._softbreak = softbreak
        return this
    }

    /**
     * Whether {@link HtmlInline} and {@link HtmlBlock} should be escaped, defaults to {@code false}.
     * <p>
     * Note that {@link HtmlInline} is only a tag itself, not the text between an opening tag and a closing tag. So
     * markup in the text will be parsed as normal and is not affected by this option.
     *
     * @param escapeHtml true for escaping, false for preserving raw HTML
     * @return {@code this}
     */
    public func escapeHtml(escapeHtml: Bool): HtmlRendererBuilder {
        this._escapeHtml = escapeHtml
        return this
    }

    /**
     * Whether URLs of link or images should be percent-encoded, defaults to {@code false}.
     * <p>
     * If enabled, the following is done:
     * <ul>
     * <li>Existing percent-encoded parts are preserved (e.g. "%20" is kept as "%20")</li>
     * <li>Reserved characters such as "/" are preserved, except for "[" and "]" (see encodeURI in JS)</li>
     * <li>Unreserved characters such as "a" are preserved</li>
     * <li>Other characters such umlauts are percent-encoded</li>
     * </ul>
     *
     * @param percentEncodeUrls true to percent-encode, false for leaving as-is
     * @return {@code this}
     */
    public func percentEncodeUrls(percentEncodeUrls: Bool): HtmlRendererBuilder {
        this._percentEncodeUrls = percentEncodeUrls
        return this
    }

    /**
     * Whether documents that only contain a single paragraph should be rendered without the {@code <p>} tag,
     * defaults to {@code false}.
     *
     * @param omitSingleParagraphP true to omit the {@code <p>} tag for a single paragraph
     * @return {@code this}
     */
    public func omitSingleParagraphP(omitSingleParagraphP: Bool): HtmlRendererBuilder {
        this._omitSingleParagraphP = omitSingleParagraphP
        return this
    }

    /**
     * Whether URLs of link or images should be sanitized by whitelisting protocols, defaults to {@code false}.
     *
     * @param sanitizeUrls true to sanitize URLs
     * @return {@code this}
     */
    public func sanitizeUrls(sanitizeUrls: Bool): HtmlRendererBuilder {
        this._sanitizeUrls = sanitizeUrls
        return this
    }

    /**
     * The sanitizer to use for securing {@link Link} href and {@link Image} src if {@link #sanitizeUrls(boolean)}
     * is true. Defaults to {@link DefaultUrlSanitizer}.
     *
     * @param urlSanitizer the sanitizer to use
     * @return {@code this}
     */
    public func urlSanitizer(urlSanitizer: UrlSanitizer): HtmlRendererBuilder {
        this._urlSanitizer = urlSanitizer
        return this
    }

    /**
     * Add a factory for an attribute provider for adding/changing HTML attributes to the rendered tags.
     *
     * @param attributeProviderFactory the attribute provider factory to add
     * @return {@code this}
     */
    public func attributeProviderFactory(attributeProviderFactory: AttributeProviderFactory): HtmlRendererBuilder {
        this.attributeProviderFactories.add(attributeProviderFactory)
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
    public func nodeRendererFactory(nodeRendererFactory: HtmlNodeRendererFactory): HtmlRendererBuilder {
        this.nodeRendererFactories.add(nodeRendererFactory)
        return this
    }

    /**
     * @param extensions extensions to use on this HTML renderer
     * @return {@code this}
     */
    public func extensions(extensions: Iterable<Extension>): HtmlRendererBuilder {
        for (extension in extensions) {
            if (let htmlRendererExtension: HtmlRendererExtension <- extension) {
                htmlRendererExtension.ext(this)
            }
        }
        return this
    }
}

/**
 * Extension for {@link HtmlRenderer}.
 */
public interface HtmlRendererExtension <: Extension {
    func ext(rendererBuilder: HtmlRendererBuilder): Unit
}

class HtmlRendererContextImpl <: HtmlNodeRendererContext & AttributeProviderContext {
    let htmlWriter: HtmlWriter
    let attributeProviders: ArrayList<AttributeProvider>
    let nodeRendererMap: NodeRendererMap = NodeRendererMap()
    let htmlRenderer: HtmlRenderer

    init(htmlWriter: HtmlWriter, htmlRenderer: HtmlRenderer) {
        this.htmlWriter = htmlWriter
        this.htmlRenderer = htmlRenderer
        this.attributeProviders = ArrayList<AttributeProvider>(htmlRenderer.attributeProviderFactories.size)
    }

    public override func shouldEscapeHtml(): Bool {
        return htmlRenderer.escapeHtml
    }

    public override func shouldOmitSingleParagraphP(): Bool {
        return htmlRenderer.omitSingleParagraphP
    }

    public override func shouldSanitizeUrls(): Bool {
        return htmlRenderer.sanitizeUrls
    }

    public override func urlSanitizer(): UrlSanitizer {
        return htmlRenderer.urlSanitizer
    }

    public override func encodeUrl(url: String): String {
        if (htmlRenderer.percentEncodeUrls) {
            return Escaping.percentEncodeUrl(url)
        } else {
            return url
        }
    }

    public override func extendAttributes(
        node: Node,
        tagName: String,
        attributes: Attributes
    ): Attributes {
        let attrs: Attributes = Attributes(attributes.entries())
        setCustomAttributes(node, tagName, attrs)
        return attrs
    }

    public override func extendAttributes(
        node: Node,
        tagName: String,
        attributes: HashMap<String, String>
    ): HashMap<String, String> {
        return extendAttributes(node, tagName, Attributes.fromMap(attributes)).toMap()
    }

    public override func getWriter(): HtmlWriter {
        return htmlWriter
    }

    public override func getSoftbreak(): String {
        return htmlRenderer.softbreak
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

    private func setCustomAttributes(node: Node, tagName: String, attrs: Attributes): Unit {
        for (attributeProvider in attributeProviders) {
            if (let Some(aware) <- (attributeProvider as AttributesAwareAttributeProvider)) {
                aware.setAttributes(node, tagName, attrs)
            } else {
                let attributesMap = attrs.toMap()
                attributeProvider.setAttributes(node, tagName, attributesMap)
                attrs.applyLegacyMap(attributesMap)
            }
        }
    }
}

/**
 * Ordered HTML attributes. A {@code None} value means the attribute is rendered without a value
 * (e.g. {@code data-footnotes}). Insertion order is preserved, which keeps the rendered output stable.
 */
public class Attributes {
    private let values: ArrayList<(String, ?String)>

    public init() {
        this.values = ArrayList<(String, ?String)>()
    }

    public init(values: ArrayList<(String, ?String)>) {
        this.values = ArrayList<(String, ?String)>(values)
    }

    /**
     * Set an attribute. Replaces an existing value in place, otherwise appends at the end.
     */
    public func put(key: String, value: ?String): Unit {
        for (i in 0..values.size) {
            let (k, _) = values[i]
            if (k == key) {
                values[i] = (key, value)
                return
            }
        }
        values.add((key, value))
    }

    /**
     * Get the value of an attribute by key.
     *
     * Note that this mirrors Java's {@code Map#get}: {@code None} is returned both when the key is
     * absent and when the attribute is present without a value (see {@link #put}). Use
     * {@link #containsKey} to tell the two cases apart.
     */
    public func get(key: String): ?String {
        for ((k, v) in values) {
            if (k == key) {
                return v
            }
        }
        return None
    }

    /**
     * Whether the attribute exists, even if it has no value.
     */
    public func containsKey(key: String): Bool {
        for ((k, _) in values) {
            if (k == key) {
                return true
            }
        }
        return false
    }

    public func remove(key: String): Unit {
        for (i in 0..values.size) {
            let (k, _) = values[i]
            if (k == key) {
                values.remove(at: i)
                return
            }
        }
    }

    public func size(): Int64 {
        return values.size
    }

    /**
     * Get a snapshot of the attributes in insertion order.
     *
     * Returns a copy so that callers cannot modify the internal state of this instance.
     */
    public func entries(): ArrayList<(String, ?String)> {
        return ArrayList<(String, ?String)>(values)
    }

    /**
     * Create attributes from a map, preserving the map's iteration order.
     */
    public static func fromMap(map: HashMap<String, String>): Attributes {
        let attrs = Attributes()
        for ((key, value) in map) {
            attrs.put(key, value)
        }
        return attrs
    }

    /**
     * Convert to a map. Attributes without a value cannot be represented in a {@code HashMap}
     * and are skipped.
     */
    public func toMap(): HashMap<String, String> {
        let map = HashMap<String, String>()
        for ((key, value) in values) {
            if (let Some(text) <- value) {
                map.add(key, text)
            }
        }
        return map
    }

    /**
     * Merge back the modifications a map based (legacy/upstream style) attribute provider made to
     * the map returned by {@link #toMap}. Existing attributes are updated or removed in place;
     * attributes added by the provider are appended in lexicographic order so that the rendered
     * output stays deterministic (a {@code HashMap} has no insertion order).
     */
    public func applyLegacyMap(map: HashMap<String, String>): Unit {
        let snapshot = entries()
        for ((key, value) in snapshot) {
            match (map.get(key)) {
                case Some(newValue) =>
                    put(key, newValue)
                case None =>
                    if (value.isSome()) {
                        remove(key)
                    }
            }
        }
        let added = ArrayList<String>()
        for ((key, _) in map) {
            if (!containsKey(key)) {
                added.add(key)
            }
        }
        // Insertion sort: attribute counts are tiny and this avoids extra imports.
        for (i in 1..added.size) {
            var j = i
            while (j > 0 && added[j - 1] > added[j]) {
                let tmp = added[j]
                added[j] = added[j - 1]
                added[j - 1] = tmp
                j--
            }
        }
        for (key in added) {
            put(key, map.get(key).getOrThrow())
        }
    }
}

public class HtmlWriter {
    private static let NO_ATTRIBUTES: HashMap<String, String> = EMPTY_MAP

    private let buffer: StringBuilder
    private var lastChar: Byte = 0 // 只关注[\x0\n]所以用Byte类型
    public init(out: StringBuilder) {
        this.buffer = out
    }

    public func raw(s: String): Unit {
        append(s)
    }

    public func text(text: String): Unit {
        append(Escaping.escapeHtml(text))
    }

    public func tag(name: String): Unit {
        tag(name, NO_ATTRIBUTES)
    }

    public func tag(name: String, attrs: HashMap<String, String>): Unit {
        tag(name, attrs, false)
    }

    public func tag(name: String, attrs: ?HashMap<String, String>, voidElement: Bool): Unit {
        append("<")
        append(name)
        if (attrs.isSome() && attrs.getOrThrow().size > 0) {
            for ((k, v) in attrs.getOrThrow()) {
                append(" ")
                append(Escaping.escapeHtml(k))
                append("=\"")
                append(Escaping.escapeHtml(v))
                append("\"")
            }
        }
        if (voidElement) {
            append(" /")
        }
        append(">")
    }

    /**
     * Write a tag with ordered attributes. Attributes with a {@code None} value are rendered without a value
     * (e.g. {@code data-footnotes}).
     */
    public func tag(name: String, attrs: ArrayList<(String, ?String)>): Unit {
        tag(name, attrs, false)
    }

    /**
     * Write a tag with ordered attributes, optionally as a void element.
     */
    public func tag(name: String, attrs: ArrayList<(String, ?String)>, voidElement: Bool): Unit {
        append("<")
        append(name)
        if (attrs.size > 0) {
            for ((k, v) in attrs) {
                append(" ")
                append(Escaping.escapeHtml(k))
                match (v) {
                    case Some(value) =>
                        append("=\"")
                        append(Escaping.escapeHtml(value))
                        append("\"")
                    case None => ()
                }
            }
        }
        if (voidElement) {
            append(" /")
        }
        append(">")
    }

    /**
     * Write a tag with ordered attributes. Attributes with a {@code None} value are rendered without a value.
     */
    public func tag(name: String, attrs: Attributes): Unit {
        tag(name, attrs, false)
    }

    /**
     * Write a tag with ordered attributes, optionally as a void element.
     */
    public func tag(name: String, attrs: Attributes, voidElement: Bool): Unit {
        tag(name, attrs.entries(), voidElement)
    }

    public func line(): Unit {
        if (lastChar != 0 && lastChar != b'\n') {
            append("\n")
        }
    }

    protected func append(s: String): Unit {
        buffer.append(s)
        let length = s.size
        if (length != 0) {
            lastChar = s[length - 1]
        }
    }
}

/**
 * Extension point for adding/changing attributes on HTML tags for a node.
 * <p>
 * This mirrors the upstream commonmark-java signature: attributes are passed as a map.
 * Extensions that need ordered attributes or attributes without a value should implement
 * {@link AttributesAwareAttributeProvider} instead.
 */
public interface AttributeProvider {

    /**
     * HashSet the attributes for a HTML tag of the specified node by modifying the provided map.
     * <p>
     * This allows to change or even remove default attributes. With great power comes great responsibility.
     * <p>
     * The attribute key and values will be escaped (preserving character entities), so don't escape them here,
     * otherwise they will be double-escaped.
     * <p>
     * This method may be called multiple times for the same node, if the node is rendered using multiple nested
     * tags (e.g. code blocks).
     *
     * @param node the node to set attributes for
     * @param tagName the HTML tag name that these attributes are for (e.g. {@code h1}, {@code pre}, {@code code}).
     * @param attributes the attributes, with any default attributes already set
     */
    func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit
}

/**
 * Attribute provider that operates on ordered {@link Attributes} directly, which additionally
 * supports attributes without a value. The HTML renderer dispatches such providers to this
 * overload; the map based method must not be called directly.
 */
public interface AttributesAwareAttributeProvider <: AttributeProvider {
    func setAttributes(node: Node, tagName: String, attributes: Attributes): Unit

    /**
     * Map-based overload required by {@link AttributeProvider}.
     *
     * @throws IllegalStateException always; the HTML renderer dispatches to the
     *     {@link Attributes} overload and this method must not be called directly
     */
    func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit {
        throw IllegalStateException(
            "AttributesAwareAttributeProvider must be dispatched through the Attributes overload"
        )
    }
}

/**
 * The context for attribute providers.
 * <p>Note: There are currently no methods here, this is for future extensibility.</p>
 * <p><em>This interface is not intended to be implemented by clients.</em></p>
 */
public interface AttributeProviderContext {}

/**
 * Factory for instantiating new attribute providers when rendering is done.
 * Create a new attribute provider.
 *
 * @param context for this attribute provider
 * @return an AttributeProvider
 */
public type AttributeProviderFactory = (context: AttributeProviderContext) -> AttributeProvider

/**
 * The node renderer that renders all the core nodes (comes last in the order of node renderers).
 */
class CoreHtmlNodeRenderer <: AbstractVisitor & NodeRenderer {
    protected let context: HtmlNodeRendererContext
    private let html: HtmlWriter

    public init(context: HtmlNodeRendererContext) {
        this.context = context
        this.html = context.getWriter()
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

    public override func visit(heading: Heading): Unit {
        let htag: String = "h${heading.getLevel()}"
        html.line()
        html.tag(htag, getAttrs(heading, htag))
        visitChildren(heading)
        html.tag("/${htag}")
        html.line()
    }

    public override func visit(paragraph: Paragraph): Unit {
        let omitP: Bool = isInTightList(paragraph) ||
            (context.shouldOmitSingleParagraphP() && paragraph.getParent().isSome() &&
                paragraph.getParent().getOrThrow() is Document && paragraph.getPrevious().isNone() &&
                paragraph.getNext().isNone())
        if (!omitP) {
            html.line()
            html.tag("p", getAttrs(paragraph, "p"))
        }
        visitChildren(paragraph)
        if (!omitP) {
            html.tag("/p")
            html.line()
        }
    }

    public override func visit(blockQuote: BlockQuote): Unit {
        html.line()
        html.tag("blockquote", getAttrs(blockQuote, "blockquote"))
        html.line()
        visitChildren(blockQuote)
        html.line()
        html.tag("/blockquote")
        html.line()
    }

    public override func visit(bulletList: BulletList): Unit {
        renderListBlock(bulletList, "ul", getAttrs(bulletList, "ul"))
    }

    public override func visit(fencedCodeBlock: FencedCodeBlock): Unit {
        let literal: String = fencedCodeBlock.getLiteral()
        let attributes: Attributes = Attributes()
        let info: String = fencedCodeBlock.getInfo()
        if (info.size > 0) {
            let language: String = if (let Some(space) <- info.indexOf(" ")) {
                info[..space]
            } else {
                info
            }
            attributes.put("class", "language-${language}")
        }
        renderCodeBlock(literal, fencedCodeBlock, attributes)
    }

    public override func visit(htmlBlock: HtmlBlock): Unit {
        html.line()
        if (context.shouldEscapeHtml()) {
            html.tag("p", getAttrs(htmlBlock, "p"))
            html.text(htmlBlock.getLiteral())
            html.tag("/p")
        } else {
            html.raw(htmlBlock.getLiteral())
        }
        html.line()
    }

    public override func visit(thematicBreak: ThematicBreak): Unit {
        html.line()
        html.tag("hr", getAttrs(thematicBreak, "hr"), true)
        html.line()
    }

    public override func visit(indentedCodeBlock: IndentedCodeBlock): Unit {
        renderCodeBlock(indentedCodeBlock.getLiteral(), indentedCodeBlock, Attributes())
    }

    public override func visit(link: Link): Unit {
        let attrs: Attributes = Attributes()
        var url: String = link.getDestination()
        if (context.shouldSanitizeUrls()) {
            url = context.urlSanitizer().sanitizeLinkUrl(url)
            attrs.put("rel", "nofollow")
        }
        url = context.encodeUrl(url)
        attrs.put("href", url)
        if (let Some(v) <- link.getTitle()) {
            attrs.put("title", v)
        }
        html.tag("a", getAttrs(link, "a", attrs))
        visitChildren(link)
        html.tag("/a")
    }

    public override func visit(listItem: ListItem): Unit {
        html.tag("li", getAttrs(listItem, "li"))
        visitChildren(listItem)
        html.tag("/li")
        html.line()
    }

    public override func visit(orderedList: OrderedList): Unit {
        let start: Int = orderedList.getStartNumber()
        let attrs: Attributes = Attributes()
        if (start != 1) {
            attrs.put("start", start.toString())
        }
        renderListBlock(orderedList, "ol", getAttrs(orderedList, "ol", attrs))
    }

    public override func visit(image: Image): Unit {
        var url: String = image.getDestination()
        if (context.shouldSanitizeUrls()) {
            url = context.urlSanitizer().sanitizeImageUrl(url)
        }
        url = context.encodeUrl(url)

        let altTextVisitor: AltTextVisitor = AltTextVisitor()
        image.accept(altTextVisitor)
        let altText: String = altTextVisitor.getAltText()

        let attrs: Attributes = Attributes()
        attrs.put("src", url)
        attrs.put("alt", altText)
        if (let Some(v) <- image.getTitle()) {
            attrs.put("title", v)
        }

        html.tag("img", getAttrs(image, "img", attrs), true)
    }

    public override func visit(emphasis: Emphasis): Unit {
        html.tag("em", getAttrs(emphasis, "em"))
        visitChildren(emphasis)
        html.tag("/em")
    }

    public override func visit(strongEmphasis: StrongEmphasis): Unit {
        html.tag("strong", getAttrs(strongEmphasis, "strong"))
        visitChildren(strongEmphasis)
        html.tag("/strong")
    }

    public override func visit(text: Text): Unit {
        html.text(text.getLiteral())
    }

    public override func visit(code: Code): Unit {
        html.tag("code", getAttrs(code, "code"))
        html.text(code.getLiteral())
        html.tag("/code")
    }

    public override func visit(htmlInline: HtmlInline): Unit {
        if (context.shouldEscapeHtml()) {
            html.text(htmlInline.getLiteral())
        } else {
            html.raw(htmlInline.getLiteral())
        }
    }

    public override func visit(_: SoftLineBreak): Unit {
        html.raw(context.getSoftbreak())
    }

    public override func visit(hardLineBreak: HardLineBreak): Unit {
        html.tag("br", getAttrs(hardLineBreak, "br"), true)
        html.line()
    }

    protected override func visitChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }

    private func renderCodeBlock(literal: String, node: Node, attributes: Attributes): Unit {
        html.line()
        html.tag("pre", getAttrs(node, "pre"))
        html.tag("code", getAttrs(node, "code", attributes))
        html.text(literal)
        html.tag("/code")
        html.tag("/pre")
        html.line()
    }

    private func renderListBlock(listBlock: ListBlock, tagName: String, attributes: Attributes): Unit {
        html.line()
        html.tag(tagName, attributes)
        html.line()
        visitChildren(listBlock)
        html.line()
        html.tag("/${tagName}")
        html.line()
    }

    private func isInTightList(paragraph: Paragraph): Bool {
        if (let Some(parent) <- paragraph.getParent()) {
            match (parent.getParent()) {
                case Some(list: ListBlock) => return list.isTight()
                case _ => ()
            }
        }
        return false
    }

    private func getAttrs(node: Node, tagName: String): Attributes {
        return getAttrs(node, tagName, Attributes())
    }

    private func getAttrs(node: Node, tagName: String, defaultAttributes: Attributes): Attributes {
        return context.extendAttributes(node, tagName, defaultAttributes)
    }
}

class AltTextVisitor <: AbstractVisitor {
    private let sb: StringBuilder = StringBuilder()

    func getAltText(): String {
        return sb.toString()
    }

    public override func visit(text: Text): Unit {
        sb.append(text.getLiteral())
    }

    public override func visit(code: Code): Unit {
        sb.append(code.getLiteral())
    }

    public override func visit(_: SoftLineBreak): Unit {
        sb.append('\n')
    }

    public override func visit(_: HardLineBreak): Unit {
        sb.append('\n')
    }
}

public interface HtmlNodeRendererContext {

    /**
     * @param url to be encoded
     * @return an encoded URL (depending on the configuration)
     */
    func encodeUrl(url: String): String

    /**
     * Let extensions modify the HTML tag attributes.
     *
     * @param node the node for which the attributes are applied
     * @param tagName the HTML tag name that these attributes are for (e.g. {@code h1}, {@code pre}, {@code code}).
     * @param attributes the attributes that were calculated by the renderer
     * @return the extended attributes with added/updated/removed entries
     */
    func extendAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): HashMap<String, String>

    /**
     * Attributes aware variant of {@link #extendAttributes}; additionally supports ordered
     * attributes and attributes without a value.
     */
    func extendAttributes(node: Node, tagName: String, attributes: Attributes): Attributes

    /**
     * @return the HTML writer to use
     */
    func getWriter(): HtmlWriter

    /**
     * @return HTML that should be rendered for a soft line break
     */
    func getSoftbreak(): String

    /**
     * Render the specified node and its children using the configured renderers. This should be used to render child
     * nodes; be careful not to pass the node that is being rendered, that would result in an endless loop.
     *
     * @param node the node to render
     */
    func render(node: Node): Unit

    /**
     * @return whether HTML blocks and tags should be escaped or not
     */
    func shouldEscapeHtml(): Bool

    /**
     * @return whether documents that only contain a single paragraph should be rendered without the {@code <p>} tag
     */
    func shouldOmitSingleParagraphP(): Bool

    /**
     * @return true if the {@link UrlSanitizer} should be used.
     */
    func shouldSanitizeUrls(): Bool

    /**
     * @return Sanitizer to use for securing {@link Link} href and {@link Image} src if
     *     {@link #shouldSanitizeUrls()} is true.
     */
    func urlSanitizer(): UrlSanitizer
}

/**
 * Factory for instantiating new node renderers when rendering is done.
 * Create a new node renderer for the specified rendering context.
 *
 * @param context the context for rendering (normally passed on to the node renderer)
 * @return a node renderer
 */
public type HtmlNodeRendererFactory = (context: HtmlNodeRendererContext) -> NodeRenderer
