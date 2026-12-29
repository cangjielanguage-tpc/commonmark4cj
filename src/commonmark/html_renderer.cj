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
    private let useFastCoreRenderer: Bool

    HtmlRenderer(builder: HtmlRendererBuilder) {
        this.softbreak = builder._softbreak
        this.escapeHtml = builder._escapeHtml
        this.percentEncodeUrls = builder._percentEncodeUrls
        this.omitSingleParagraphP = builder._omitSingleParagraphP
        this.sanitizeUrls = builder._sanitizeUrls
        this.urlSanitizer = builder._urlSanitizer
        this.attributeProviderFactories = ArrayList<AttributeProviderFactory>(builder.attributeProviderFactories)
        this.useFastCoreRenderer = builder.attributeProviderFactories.size == 0 && builder.nodeRendererFactories.size == 0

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
        let capacity = if (node.sourceSizeHint > 0) {
            node.sourceSizeHint * 4
        } else {
            4096
        }
        let writer = HtmlWriter(HtmlBuffer(capacity))
        renderToWriter(node, writer)
        output.append(writer.finishToString())
    }

    private func renderToWriter(node: Node, writer: HtmlWriter): Unit {
        if (useFastCoreRenderer) {
            FastHtmlNodeRenderer(this, writer).render(node)
            return
        }
        let context: HtmlRendererContextImpl = HtmlRendererContextImpl(writer, this)
        for (attributeProviderFactory in attributeProviderFactories) {
            context.attributeProviders.add(attributeProviderFactory(context))
        }
        context.prepareAttributeProviders()
        // The first node renderer for a node type "wins".
        // nodeRendererFactories 最后一项始终是 CoreHtmlNodeRenderer（内部追加），其余为用户/扩展渲染器。
        var overridesCore = false
        let customCount = nodeRendererFactories.size - 1
        for (i in nodeRendererFactories.size - 1..=0 : -1) {
            let nodeRendererFactory: HtmlNodeRendererFactory = nodeRendererFactories[i]
            let nodeRenderer: NodeRenderer = nodeRendererFactory(context)
            let types = nodeRenderer.getNodeTypes()
            if (i < customCount && containsCoreNodeType(types)) {
                overridesCore = true
            }
            context.nodeRendererMap.add(nodeRenderer, types)
        }
        if (!overridesCore) {
            // 扩展仅处理自定义节点（或仅提供属性提供器）时，核心节点仍走快速直接渲染，
            // 自定义节点与属性提供器按慢路径语义补充，输出与原通用路径一致。
            let fast = FastHtmlNodeRenderer(this, writer, context)
            context.fastRenderer = Some(fast)
            context.beforeRoot(node)
            fast.render(node)
            context.afterRoot(node)
            return
        }
        context.beforeRoot(node)
        context.render(node)
        context.afterRoot(node)
    }

    public override func render(node: Node): String {
        let capacity = if (node.sourceSizeHint > 0) {
            node.sourceSizeHint * 4
        } else {
            4096
        }
        let writer = HtmlWriter(HtmlBuffer(capacity))
        renderToWriter(node, writer)
        return writer.finishToString()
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

func containsCoreNodeType(types: HashSet<NodeType>): Bool {
    for (t in types) {
        if (t == DocumentType || t == HeadingType || t == ParagraphType || t == BlockQuoteType ||
            t == BulletListType || t == FencedCodeBlockType || t == HtmlBlockType ||
            t == ThematicBreakType || t == IndentedCodeBlockType || t == LinkType || t == ListItemType ||
            t == OrderedListType || t == ImageType || t == EmphasisType || t == StrongEmphasisType ||
            t == TextType || t == CodeType || t == HtmlInlineType || t == SoftLineBreakType ||
            t == HardLineBreakType) {
            return true
        }
    }
    return false
}

class AttributeProviderEntry {
    let provider: AttributeProvider
    let aware: ?AttributesAwareAttributeProvider

    init(provider: AttributeProvider, aware: ?AttributesAwareAttributeProvider) {
        this.provider = provider
        this.aware = aware
    }
}

class HtmlRendererContextImpl <: HtmlNodeRendererContext & AttributeProviderContext {
    let htmlWriter: HtmlWriter
    let attributeProviders: ArrayList<AttributeProvider>
    private let providerEntries: ArrayList<AttributeProviderEntry> = ArrayList<AttributeProviderEntry>()
    private let restrictedTagProviders: HashMap<String, ArrayList<AttributeProviderEntry>> = HashMap<String, ArrayList<AttributeProviderEntry>>()
    private let restrictedTagNames: HashSet<String> = HashSet<String>()
    private var hasUnrestrictedProvider: Bool = false
    let nodeRendererMap: NodeRendererMap = NodeRendererMap()
    let htmlRenderer: HtmlRenderer
    var fastRenderer: ?FastHtmlNodeRenderer = None

    init(htmlWriter: HtmlWriter, htmlRenderer: HtmlRenderer) {
        this.htmlWriter = htmlWriter
        this.htmlRenderer = htmlRenderer
        this.attributeProviders = ArrayList<AttributeProvider>(htmlRenderer.attributeProviderFactories.size)
    }

    func prepareAttributeProviders(): Unit {
        for (attributeProvider in attributeProviders) {
            if (let Some(aware) <- (attributeProvider as AttributesAwareAttributeProvider)) {
                let entry = AttributeProviderEntry(attributeProvider, Some(aware))
                providerEntries.add(entry)
                if (let Some(tags) <- aware.getApplicableTags()) {
                    for (tag in tags) {
                        restrictedTagNames.add(tag)
                        if (let Some(list) <- restrictedTagProviders.get(tag)) {
                            list.add(entry)
                        } else {
                            let list = ArrayList<AttributeProviderEntry>()
                            list.add(entry)
                            restrictedTagProviders.add(tag, list)
                        }
                    }
                } else {
                    hasUnrestrictedProvider = true
                }
            } else {
                providerEntries.add(AttributeProviderEntry(attributeProvider, None))
                hasUnrestrictedProvider = true
            }
        }
    }

    private func isRestrictedTag(tagName: String): Bool {
        return restrictedTagNames.contains(tagName)
    }

    public override func mayHaveAttributeProviders(tagName: String): Bool {
        return mayHaveProvidersForTag(tagName)
    }

    func mayHaveProvidersForTag(tagName: String): Bool {
        if (providerEntries.size == 0) {
            return false
        }
        if (hasUnrestrictedProvider) {
            return true
        }
        return isRestrictedTag(tagName)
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
        if (providerEntries.size == 0) {
            return attributes
        }
        if (!hasUnrestrictedProvider && !isRestrictedTag(tagName)) {
            return attributes
        }
        if (!hasApplicableProviders(node, tagName)) {
            return attributes
        }
        let attrs: Attributes = attributes.copy()
        setCustomAttributes(node, tagName, attrs)
        return attrs
    }

    // 供快速渲染器使用：传入的 attributes 均为新建对象，直接原地扩展以避免复制
    func applyAttributes(node: Node, tagName: String, attributes: Attributes): Attributes {
        if (providerEntries.size > 0) {
            setCustomAttributes(node, tagName, attributes)
        }
        return attributes
    }

    func hasApplicableProviders(node: Node, tagName: String): Bool {
        if (hasUnrestrictedProvider) {
            for (entry in providerEntries) {
                if (let Some(aware) <- entry.aware) {
                    if (aware.shouldExtendAttributes(node, tagName)) {
                        return true
                    }
                } else {
                    return true
                }
            }
            return false
        }
        if (let Some(list) <- restrictedTagProviders.get(tagName)) {
            for (entry in list) {
                if (let Some(aware) <- entry.aware) {
                    if (aware.shouldExtendAttributes(node, tagName)) {
                        return true
                    }
                } else {
                    return true
                }
            }
        }
        return false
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
        if (let Some(fr) <- fastRenderer) {
            if (node.isCustomRender) {
                nodeRendererMap.render(node)
            } else {
                node.dispatchFastRender(fr)
            }
        } else {
            nodeRendererMap.render(node)
        }
    }

    func renderCustom(node: Node): Unit {
        nodeRendererMap.render(node)
    }

    public func beforeRoot(node: Node): Unit {
        nodeRendererMap.beforeRoot(node)
    }

    public func afterRoot(node: Node): Unit {
        nodeRendererMap.afterRoot(node)
    }

    private func setCustomAttributes(node: Node, tagName: String, attrs: Attributes): Unit {
        if (hasUnrestrictedProvider) {
            for (entry in providerEntries) {
                applyProviderEntry(entry, node, tagName, attrs)
            }
            return
        }
        if (let Some(list) <- restrictedTagProviders.get(tagName)) {
            for (entry in list) {
                applyProviderEntry(entry, node, tagName, attrs)
            }
        }
    }

    private func applyProviderEntry(entry: AttributeProviderEntry, node: Node, tagName: String, attrs: Attributes): Unit {
        if (let Some(aware) <- entry.aware) {
            if (aware.shouldExtendAttributes(node, tagName)) {
                aware.setAttributes(node, tagName, attrs)
            }
        } else {
            let attributesMap = attrs.toMap()
            entry.provider.setAttributes(node, tagName, attributesMap)
            attrs.applyLegacyMap(attributesMap)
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
    public func isEmpty(): Bool {
        return values.size == 0
    }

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

    internal func copy(): Attributes {
        return Attributes(values)
    }

    internal func rawValues(): ArrayList<(String, ?String)> {
        return values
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

class HtmlBuffer {
    var data: Array<Byte>
    var size: Int64 = 0
    var lastByte: Byte = 0

    init(capacity: Int64) {
        var cap = capacity
        if (cap < 256) {
            cap = 256
        }
        this.data = Array<Byte>(cap, repeat: 0)
    }

    func grow(extra: Int64): Unit {
        var newCap = data.size + (data.size >> 1) + 64
        let need = size + extra
        while (newCap < need) {
            newCap = newCap + (newCap >> 1) + 64
        }
        let nd = Array<Byte>(newCap, repeat: 0)
        data.copyTo(nd, 0, 0, size)
        data = nd
    }

    @Frozen
    func appendByte(b: Byte): Unit {
        let sz = size
        if (sz >= data.size) {
            grow(sz + 1)
        }
        data[sz] = b
        size = sz + 1
        lastByte = b
    }

    @Frozen
    func appendAscii(s: String): Unit {
        let arr = unsafe { s.rawData() }
        let n = arr.size
        if (n == 0) {
            return
        }
        let sz = size
        if (sz + n > data.size) {
            grow(sz + n)
        }
        arr.copyTo(data, 0, sz, n)
        size = sz + n
        lastByte = arr[n - 1]
    }

    @Frozen
    func appendEscaped(s: String): Unit {
        let arr = unsafe { s.rawData() }
        let n = arr.size
        if (n == 0) {
            return
        }
        let sz = size
        if (n <= 256) {
            // 短字符串（绝大多数文本节点）单遍直接写入，避免先扫描再复制的第二遍扫描
            if (sz + n * 6 > data.size) {
                grow(n * 6)
            }
            let dst = writeEscapedAt(s, sz)
            size = dst
            if (dst > sz) {
                lastByte = data[dst - 1]
            }
            return
        }
        var extra: Int64 = 0
        var i: Int64 = 0
        while (i < n) {
            let b = arr[i]
            if (b == b'&') {
                extra += 4
            } else if (b == b'<') {
                extra += 3
            } else if (b == b'>') {
                extra += 3
            } else if (b == b'"') {
                extra += 5
            }
            i++
        }
        if (extra == 0) {
            if (sz + n > data.size) {
                grow(sz + n)
            }
            arr.copyTo(data, 0, sz, n)
            size = sz + n
            lastByte = arr[n - 1]
            return
        }
        var dst = sz
        if (dst + n + extra > data.size) {
            grow(n + extra)
        }
        var src: Int64 = 0
        i = 0
        while (i < n) {
            let b = arr[i]
            if (b == b'&' || b == b'<' || b == b'>' || b == b'"') {
                if (i > src) {
                    arr.copyTo(data, src, dst, i - src)
                    dst += i - src
                }
                if (b == b'&') {
                    data[dst] = b'&'
                    data[dst + 1] = b'a'
                    data[dst + 2] = b'm'
                    data[dst + 3] = b'p'
                    data[dst + 4] = b';'
                    dst += 5
                } else if (b == b'<') {
                    data[dst] = b'&'
                    data[dst + 1] = b'l'
                    data[dst + 2] = b't'
                    data[dst + 3] = b';'
                    dst += 4
                } else if (b == b'>') {
                    data[dst] = b'&'
                    data[dst + 1] = b'g'
                    data[dst + 2] = b't'
                    data[dst + 3] = b';'
                    dst += 4
                } else {
                    data[dst] = b'&'
                    data[dst + 1] = b'q'
                    data[dst + 2] = b'u'
                    data[dst + 3] = b'o'
                    data[dst + 4] = b't'
                    data[dst + 5] = b';'
                    dst += 6
                }
                src = i + 1
            }
            i++
        }
        if (src < n) {
            arr.copyTo(data, src, dst, n - src)
            dst += n - src
        }
        size = dst
        if (dst > 0) {
            lastByte = data[dst - 1]
        }
    }

    @Frozen
    func appendQuotedAttr(key: String, value: String): Unit {
        appendByte(b' ')
        appendEscaped(key)
        appendAscii("=\"")
        appendEscaped(value)
        appendByte(b'"')
    }

    @Frozen
    func appendAttrWithoutValue(key: String): Unit {
        appendByte(b' ')
        appendEscaped(key)
    }

    // 调用方已保证 data 容量足够（至少为最坏转义膨胀后的长度）
    @Frozen
    func writeEscapedAt(s: String, start: Int64): Int64 {
        let arr = unsafe { s.rawData() }
        let n = arr.size
        var i: Int64 = 0
        var src: Int64 = 0
        var dst = start
        while (i < n) {
            let b = arr[i]
            if (b == b'&' || b == b'<' || b == b'>' || b == b'"') {
                if (i > src) {
                    arr.copyTo(data, src, dst, i - src)
                    dst += i - src
                }
                if (b == b'&') {
                    data[dst] = b'&'
                    data[dst + 1] = b'a'
                    data[dst + 2] = b'm'
                    data[dst + 3] = b'p'
                    data[dst + 4] = b';'
                    dst += 5
                } else if (b == b'<') {
                    data[dst] = b'&'
                    data[dst + 1] = b'l'
                    data[dst + 2] = b't'
                    data[dst + 3] = b';'
                    dst += 4
                } else if (b == b'>') {
                    data[dst] = b'&'
                    data[dst + 1] = b'g'
                    data[dst + 2] = b't'
                    data[dst + 3] = b';'
                    dst += 4
                } else {
                    data[dst] = b'&'
                    data[dst + 1] = b'q'
                    data[dst + 2] = b'u'
                    data[dst + 3] = b'o'
                    data[dst + 4] = b't'
                    data[dst + 5] = b';'
                    dst += 6
                }
                src = i + 1
            }
            i++
        }
        if (src < n) {
            arr.copyTo(data, src, dst, n - src)
            dst += n - src
        }
        return dst
    }

    @Frozen
    func writeTagAttrs(name: String, attrs: ArrayList<(String, ?String)>, voidElement: Bool): Unit {
        var extra: Int64 = 2 + name.size
        if (voidElement) {
            extra += 2
        }
        for ((k, v) in attrs) {
            extra += 1 + k.size * 6
            if (let Some(value) <- v) {
                extra += 3 + value.size * 6
            }
        }
        let sz = size
        if (sz + extra > data.size) {
            grow(extra)
        }
        var dst = sz
        data[dst] = b'<'
        dst++
        let nameArr = unsafe { name.rawData() }
        let nameLen = nameArr.size
        if (nameLen > 0) {
            nameArr.copyTo(data, 0, dst, nameLen)
            dst += nameLen
        }
        for ((k, v) in attrs) {
            data[dst] = b' '
            dst++
            dst = writeEscapedAt(k, dst)
            if (let Some(value) <- v) {
                data[dst] = b'='
                data[dst + 1] = b'"'
                dst += 2
                dst = writeEscapedAt(value, dst)
                data[dst] = b'"'
                dst++
            }
        }
        if (voidElement) {
            data[dst] = b' '
            data[dst + 1] = b'/'
            dst += 2
        }
        data[dst] = b'>'
        dst++
        size = dst
        lastByte = b'>'
    }

    func finishString(): String {
        return unsafe { String.withRawData(data[0..size]) }
    }
}

public class HtmlWriter {
    private static let NO_ATTRIBUTES: HashMap<String, String> = EMPTY_MAP

    private let buffer: ?StringBuilder
    private let fastBuf: ?HtmlBuffer
    private var lastChar: Byte = 0 // 只关注[\x0\n]所以用Byte类型

    public init(out: StringBuilder) {
        this.buffer = Some(out)
        this.fastBuf = None
    }

    internal init(fastBuf: HtmlBuffer) {
        this.buffer = None
        this.fastBuf = Some(fastBuf)
    }

    internal func finishToString(): String {
        if (let Some(f) <- fastBuf) {
            return f.finishString()
        }
        if (let Some(b) <- buffer) {
            return b.toString()
        }
        return ""
    }

    @Frozen
    public func raw(s: String): Unit {
        if (let Some(f) <- fastBuf) {
            f.appendAscii(s)
            return
        }
        append(s)
    }

    public func text(text: String): Unit {
        if (let Some(f) <- fastBuf) {
            f.appendEscaped(text)
            return
        }
        append(Escaping.escapeHtml(text))
    }

    public func tag(name: String): Unit {
        if (let Some(f) <- fastBuf) {
            f.appendByte(b'<')
            f.appendAscii(name)
            f.appendByte(b'>')
            return
        }
        tag(name, NO_ATTRIBUTES)
    }

    public func tag(name: String, attrs: HashMap<String, String>): Unit {
        tag(name, attrs, false)
    }

    public func tag(name: String, attrs: ?HashMap<String, String>, voidElement: Bool): Unit {
        if (let Some(f) <- fastBuf) {
            f.appendByte(b'<')
            f.appendAscii(name)
            if (let Some(m) <- attrs) {
                if (m.size > 0) {
                    for ((k, v) in m) {
                        f.appendQuotedAttr(k, v)
                    }
                }
            }
            if (voidElement) {
                f.appendAscii(" /")
            }
            f.appendByte(b'>')
            return
        }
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
        if (let Some(f) <- fastBuf) {
            f.writeTagAttrs(name, attrs, voidElement)
            return
        }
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
        if (let Some(f) <- fastBuf) {
            f.writeTagAttrs(name, attrs.rawValues(), voidElement)
            return
        }
        append("<")
        append(name)
        let values = attrs.rawValues()
        if (values.size > 0) {
            for ((k, v) in values) {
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

    public func line(): Unit {
        if (let Some(f) <- fastBuf) {
            if (f.lastByte != 0 && f.lastByte != b'\n') {
                f.appendByte(b'\n')
            }
            return
        }
        if (lastChar != 0 && lastChar != b'\n') {
            append("\n")
        }
    }

    protected func append(s: String): Unit {
        if (let Some(b) <- buffer) {
            b.append(s)
        }
        let arr: Array<Byte> = unsafe { s.rawData() }
        if (arr.size != 0) {
            lastChar = arr[arr.size - 1]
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
     * 可选优化钩子：声明该提供器是否可能为指定节点/标签追加或修改属性。
     * 默认 true（保持原有对所有标签调用提供器的语义）；已知只处理特定节点类型的提供器可覆写为 false。
     */
    func shouldExtendAttributes(node: Node, tagName: String): Bool {
        return true
    }

    /**
     * 可选优化钩子：声明该提供器只会处理哪些 HTML 标签名。
     * 返回 None 表示任意标签均可能处理（默认，保持原有语义）；返回集合时渲染器可跳过其它标签。
     */
    func getApplicableTags(): ?Array<String> {
        return None
    }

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
            (context.shouldOmitSingleParagraphP() && paragraph.getParentFast().isSome() &&
                paragraph.getParentFast().getOrThrow() is Document && paragraph.getPrevious().isNone() &&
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
        let start: Int = orderedList.getMarkerStartNumber() ?? 1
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
        if (let Some(parent) <- paragraph.getParentFast()) {
            if (!(parent is Block)) {
                return false
            }
            match (parent.getParentFast()) {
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
     * 可选优化钩子：当前上下文是否存在可能为指定标签追加属性的提供器。
     * 默认返回 true 保持通用语义；内置实现可按注册的属性提供器做廉价判断。
     */
    func mayHaveAttributeProviders(tagName: String): Bool {
        return true
    }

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

/**
 * Fast path for the default HtmlRenderer configuration (no custom node renderers and no attribute
 * providers). Dispatches directly on the concrete node type to avoid interface method-table
 * lookups and per-tag Attributes allocations; output is identical to CoreHtmlNodeRenderer.
 */
public class FastHtmlNodeRenderer {
    private static let HEADING_OPEN: Array<String> = ["", "<h1>", "<h2>", "<h3>", "<h4>", "<h5>", "<h6>"]
    private static let HEADING_CLOSE: Array<String> = ["", "</h1>", "</h2>", "</h3>", "</h4>", "</h5>", "</h6>"]
    private static let HEADING_TAGS: Array<String> = ["", "h1", "h2", "h3", "h4", "h5", "h6"]
    private static let HEADING_BITS: Array<UInt64> = [0, 1, 2, 4, 8, 16, 32]
    private static let BIT_P: UInt64 = 1 << 6
    private static let BIT_BLOCKQUOTE: UInt64 = 1 << 7
    private static let BIT_UL: UInt64 = 1 << 8
    private static let BIT_OL: UInt64 = 1 << 9
    private static let BIT_LI: UInt64 = 1 << 10
    private static let BIT_PRE: UInt64 = 1 << 11
    private static let BIT_CODE: UInt64 = 1 << 12
    private static let BIT_HR: UInt64 = 1 << 13
    private static let BIT_A: UInt64 = 1 << 14
    private static let BIT_IMG: UInt64 = 1 << 15
    private static let BIT_EM: UInt64 = 1 << 16
    private static let BIT_STRONG: UInt64 = 1 << 17
    private static let BIT_BR: UInt64 = 1 << 18

    private let renderer: HtmlRenderer
    private let html: HtmlWriter
    private let context: HtmlRendererContextImpl
    private let hybrid: Bool
    private let useAttributes: Bool
    private let attrsMask: UInt64

    init(renderer: HtmlRenderer, html: HtmlWriter) {
        this.renderer = renderer
        this.html = html
        this.context = HtmlRendererContextImpl(html, renderer)
        this.hybrid = false
        this.useAttributes = false
        this.attrsMask = 0
    }

    init(renderer: HtmlRenderer, html: HtmlWriter, context: HtmlRendererContextImpl) {
        this.renderer = renderer
        this.html = html
        this.context = context
        this.hybrid = true
        this.useAttributes = context.attributeProviders.size > 0
        var mask: UInt64 = 0
        if (this.useAttributes) {
            if (context.mayHaveProvidersForTag("h1")) { mask |= 1 }
            if (context.mayHaveProvidersForTag("h2")) { mask |= 2 }
            if (context.mayHaveProvidersForTag("h3")) { mask |= 4 }
            if (context.mayHaveProvidersForTag("h4")) { mask |= 8 }
            if (context.mayHaveProvidersForTag("h5")) { mask |= 16 }
            if (context.mayHaveProvidersForTag("h6")) { mask |= 32 }
            if (context.mayHaveProvidersForTag("p")) { mask |= FastHtmlNodeRenderer.BIT_P }
            if (context.mayHaveProvidersForTag("blockquote")) { mask |= FastHtmlNodeRenderer.BIT_BLOCKQUOTE }
            if (context.mayHaveProvidersForTag("ul")) { mask |= FastHtmlNodeRenderer.BIT_UL }
            if (context.mayHaveProvidersForTag("ol")) { mask |= FastHtmlNodeRenderer.BIT_OL }
            if (context.mayHaveProvidersForTag("li")) { mask |= FastHtmlNodeRenderer.BIT_LI }
            if (context.mayHaveProvidersForTag("pre")) { mask |= FastHtmlNodeRenderer.BIT_PRE }
            if (context.mayHaveProvidersForTag("code")) { mask |= FastHtmlNodeRenderer.BIT_CODE }
            if (context.mayHaveProvidersForTag("hr")) { mask |= FastHtmlNodeRenderer.BIT_HR }
            if (context.mayHaveProvidersForTag("a")) { mask |= FastHtmlNodeRenderer.BIT_A }
            if (context.mayHaveProvidersForTag("img")) { mask |= FastHtmlNodeRenderer.BIT_IMG }
            if (context.mayHaveProvidersForTag("em")) { mask |= FastHtmlNodeRenderer.BIT_EM }
            if (context.mayHaveProvidersForTag("strong")) { mask |= FastHtmlNodeRenderer.BIT_STRONG }
            if (context.mayHaveProvidersForTag("br")) { mask |= FastHtmlNodeRenderer.BIT_BR }
        }
        this.attrsMask = mask
    }

    func render(root: Node): Unit {
        if (hybrid && root.isCustomRender) {
            context.renderCustom(root)
        } else {
            root.dispatchFastRender(this)
        }
    }

    func renderUnknown(node: Node): Unit {
        if (hybrid) {
            context.renderCustom(node)
        }
    }

    func visitChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            if (hybrid && v.isCustomRender) {
                context.renderCustom(v)
            } else {
                v.dispatchFastRender(this)
            }
        }
    }

    private func extendAttrs(node: Node, tagName: String, attrs: Attributes): Attributes {
        return context.applyAttributes(node, tagName, attrs)
    }

    private func uses(node: Node, tagName: String, bit: UInt64): Bool {
        return (attrsMask & bit) != 0 && context.hasApplicableProviders(node, tagName)
    }

    func visitHeading(heading: Heading): Unit {
        let level = heading.getLevel()
        html.line()
        if (level >= 1 && level <= 6) {
            if ((attrsMask & HEADING_BITS[level]) != 0 &&
                context.hasApplicableProviders(heading, HEADING_TAGS[level])) {
                let htag: String = HEADING_TAGS[level]
                html.tag(htag, extendAttrs(heading, htag, Attributes()))
                visitChildren(heading)
                html.raw(HEADING_CLOSE[level])
            } else {
                html.raw(HEADING_OPEN[level])
                visitChildren(heading)
                html.raw(HEADING_CLOSE[level])
            }
        } else {
            let htag: String = "h${level}"
            if (this.useAttributes && context.hasApplicableProviders(heading, htag)) {
                html.tag(htag, extendAttrs(heading, htag, Attributes()))
                visitChildren(heading)
                html.raw("</${htag}>")
            } else {
                html.raw("<h${level}>")
                visitChildren(heading)
                html.raw("</h${level}>")
            }
        }
        html.line()
    }

    func visitParagraph(paragraph: Paragraph): Unit {
        let omitP: Bool = isInTightList(paragraph) ||
            (renderer.omitSingleParagraphP && isOnlyParagraphOfDocument(paragraph))
        if (!omitP) {
            html.line()
            if (uses(paragraph, "p", BIT_P)) {
                html.tag("p", extendAttrs(paragraph, "p", Attributes()))
            } else {
                html.raw("<p>")
            }
        }
        visitChildren(paragraph)
        if (!omitP) {
            html.raw("</p>")
            html.line()
        }
    }

    private func isOnlyParagraphOfDocument(paragraph: Paragraph): Bool {
        if (let Some(parent) <- paragraph.getParentFast()) {
            if (!(parent is Document)) {
                return false
            }
        } else {
            return false
        }
        return paragraph.getPrevious().isNone() && paragraph.getNext().isNone()
    }

    func visitBlockQuote(blockQuote: BlockQuote): Unit {
        html.line()
        if (uses(blockQuote, "blockquote", BIT_BLOCKQUOTE)) {
            html.tag("blockquote", extendAttrs(blockQuote, "blockquote", Attributes()))
        } else {
            html.raw("<blockquote>")
        }
        html.line()
        visitChildren(blockQuote)
        html.line()
        html.raw("</blockquote>")
        html.line()
    }

    func visitBulletList(listBlock: BulletList): Unit {
        if (uses(listBlock, "ul", BIT_UL)) {
            renderListBlockWithAttrs(listBlock, "ul", extendAttrs(listBlock, "ul", Attributes()))
        } else {
            renderListBlock(listBlock, "ul")
        }
    }

    private func renderListBlockWithAttrs(listBlock: ListBlock, tagName: String, attrs: Attributes): Unit {
        html.line()
        html.tag(tagName, attrs)
        html.line()
        visitChildren(listBlock)
        html.line()
        html.raw("</${tagName}>")
        html.line()
    }

    func renderListBlock(listBlock: ListBlock, tagName: String): Unit {
        html.line()
        if (tagName == "ul") {
            html.raw("<ul>")
        } else {
            html.raw("<ol>")
        }
        html.line()
        visitChildren(listBlock)
        html.line()
        if (tagName == "ul") {
            html.raw("</ul>")
        } else {
            html.raw("</ol>")
        }
        html.line()
    }

    func visitFencedCodeBlock(block: FencedCodeBlock): Unit {
        let literal: String = block.getLiteral()
        let info: String = block.getInfo()
        html.line()
        if (uses(block, "pre", BIT_PRE) || uses(block, "code", BIT_CODE)) {
            let codeAttrs: Attributes = Attributes()
            if (info.size > 0) {
                let language: String = if (let Some(space) <- info.indexOf(" ")) {
                    info[..space]
                } else {
                    info
                }
                codeAttrs.put("class", "language-${language}")
            }
            html.tag("pre", extendAttrs(block, "pre", Attributes()))
            html.tag("code", extendAttrs(block, "code", codeAttrs))
        } else {
            html.raw("<pre>")
            if (info.size > 0) {
                let language: String = if (let Some(space) <- info.indexOf(" ")) {
                    info[..space]
                } else {
                    info
                }
                html.raw("<code class=\"language-")
                html.text(language)
                html.raw("\">")
            } else {
                html.raw("<code>")
            }
        }
        html.text(literal)
        html.raw("</code></pre>")
        html.line()
    }

    func visitHtmlBlock(block: HtmlBlock): Unit {
        html.line()
        if (renderer.escapeHtml) {
            if (uses(block, "p", BIT_P)) {
                html.tag("p", extendAttrs(block, "p", Attributes()))
            } else {
                html.raw("<p>")
            }
            html.text(block.getLiteral())
            html.raw("</p>")
        } else {
            html.raw(block.getLiteral())
        }
        html.line()
    }

    func visitThematicBreak(thematicBreak: ThematicBreak): Unit {
        html.line()
        if (uses(thematicBreak, "hr", BIT_HR)) {
            html.tag("hr", extendAttrs(thematicBreak, "hr", Attributes()), true)
        } else {
            html.raw("<hr />")
        }
        html.line()
    }

    func visitIndentedCodeBlock(block: IndentedCodeBlock): Unit {
        html.line()
        if (uses(block, "pre", BIT_PRE) || uses(block, "code", BIT_CODE)) {
            html.tag("pre", extendAttrs(block, "pre", Attributes()))
            html.tag("code", extendAttrs(block, "code", Attributes()))
        } else {
            html.raw("<pre><code>")
        }
        html.text(block.getLiteral())
        html.raw("</code></pre>")
        html.line()
    }

    func visitLink(link: Link): Unit {
        var url: String = link.getDestination()
        if (renderer.sanitizeUrls) {
            url = renderer.urlSanitizer.sanitizeLinkUrl(url)
        }
        if (renderer.percentEncodeUrls) {
            url = Escaping.percentEncodeUrl(url)
        }
        if (uses(link, "a", BIT_A)) {
            let attrs: Attributes = Attributes()
            if (renderer.sanitizeUrls) {
                attrs.put("rel", "nofollow")
            }
            attrs.put("href", url)
            if (let Some(title) <- link.getTitle()) {
                attrs.put("title", title)
            }
            html.tag("a", extendAttrs(link, "a", attrs))
        } else {
            html.raw("<a")
            if (renderer.sanitizeUrls) {
                html.raw(" rel=\"nofollow\"")
            }
            html.raw(" href=\"")
            html.text(url)
            html.raw("\"")
            if (let Some(title) <- link.getTitle()) {
                html.raw(" title=\"")
                html.text(title)
                html.raw("\"")
            }
            html.raw(">")
        }
        visitChildren(link)
        html.raw("</a>")
    }

    func visitListItem(listItem: ListItem): Unit {
        if (uses(listItem, "li", BIT_LI)) {
            html.tag("li", extendAttrs(listItem, "li", Attributes()))
        } else {
            html.raw("<li>")
        }
        visitChildren(listItem)
        html.raw("</li>")
        html.line()
    }

    func visitOrderedList(list: OrderedList): Unit {
        let start: Int = list.getMarkerStartNumber() ?? 1
        if (uses(list, "ol", BIT_OL)) {
            let attrs: Attributes = Attributes()
            if (start != 1) {
                attrs.put("start", start.toString())
            }
            renderListBlockWithAttrs(list, "ol", extendAttrs(list, "ol", attrs))
        } else {
            html.line()
            if (start != 1) {
                html.raw("<ol start=\"${start}\">")
            } else {
                html.raw("<ol>")
            }
            html.line()
            visitChildren(list)
            html.line()
            html.raw("</ol>")
            html.line()
        }
    }

    func visitImage(image: Image): Unit {
        var url: String = image.getDestination()
        if (renderer.sanitizeUrls) {
            url = renderer.urlSanitizer.sanitizeImageUrl(url)
        }
        if (renderer.percentEncodeUrls) {
            url = Escaping.percentEncodeUrl(url)
        }
        let altText: String = collectAltText(image)
        if (uses(image, "img", BIT_IMG)) {
            let attrs: Attributes = Attributes()
            attrs.put("src", url)
            attrs.put("alt", altText)
            if (let Some(title) <- image.getTitle()) {
                attrs.put("title", title)
            }
            html.tag("img", extendAttrs(image, "img", attrs), true)
        } else {
            html.raw("<img src=\"")
            html.text(url)
            html.raw("\" alt=\"")
            html.text(altText)
            html.raw("\"")
            if (let Some(title) <- image.getTitle()) {
                html.raw(" title=\"")
                html.text(title)
                html.raw("\"")
            }
            html.raw(" />")
        }
    }

    private func collectAltText(image: Image): String {
        let sb = StringBuilder()
        collectAltChildren(image, sb)
        return sb.toString()
    }

    private func collectAltChildren(parent: Node, sb: StringBuilder): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            match (v) {
                case t: Text => sb.append(t.getLiteral())
                case c: Code => sb.append(c.getLiteral())
                case _: SoftLineBreak => sb.append('\n')
                case _: HardLineBreak => sb.append('\n')
                case _ => collectAltChildren(v, sb)
            }
        }
    }

    func visitEmphasis(emphasis: Emphasis): Unit {
        if (uses(emphasis, "em", BIT_EM)) {
            html.tag("em", extendAttrs(emphasis, "em", Attributes()))
        } else {
            html.raw("<em>")
        }
        visitChildren(emphasis)
        html.raw("</em>")
    }

    func visitStrongEmphasis(strong: StrongEmphasis): Unit {
        if (uses(strong, "strong", BIT_STRONG)) {
            html.tag("strong", extendAttrs(strong, "strong", Attributes()))
        } else {
            html.raw("<strong>")
        }
        visitChildren(strong)
        html.raw("</strong>")
    }

    func visitText(text: Text): Unit {
        html.text(text.getLiteral())
    }

    func visitSoftLineBreak(): Unit {
        html.raw(renderer.softbreak)
    }

    func visitCode(code: Code): Unit {
        if (uses(code, "code", BIT_CODE)) {
            html.tag("code", extendAttrs(code, "code", Attributes()))
        } else {
            html.raw("<code>")
        }
        html.text(code.getLiteral())
        html.raw("</code>")
    }

    func visitHtmlInline(htmlInline: HtmlInline): Unit {
        if (renderer.escapeHtml) {
            html.text(htmlInline.getLiteral())
        } else {
            html.raw(htmlInline.getLiteral())
        }
    }

    func visitHardLineBreak(hardLineBreak: HardLineBreak): Unit {
        if (uses(hardLineBreak, "br", BIT_BR)) {
            html.tag("br", extendAttrs(hardLineBreak, "br", Attributes()), true)
        } else {
            html.raw("<br />")
        }
        html.line()
    }

    private func isInTightList(paragraph: Paragraph): Bool {
        if (let Some(parent) <- paragraph.getParentFast()) {
            if (!(parent is Block)) {
                return false
            }
            match (parent.getParentFast()) {
                case Some(list: ListBlock) => return list.isTight()
                case _ => ()
            }
        }
        return false
    }
}
