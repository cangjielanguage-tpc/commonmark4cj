package commonmark4cj.yamlfrontmatter

let YamlFrontMatterBlockType: NodeType = "YamlFrontMatterBlock"
let YamlFrontMatterNodeType: NodeType = "YamlFrontMatterNode"
let YamlFrontMatterRawContentType: NodeType = "YamlFrontMatterRawContent"

/**
 * A block containing a YAML front matter block.
 */
public class YamlFrontMatterBlock <: CustomBlock {
    public override func getNodeType(): NodeType {
        return YamlFrontMatterBlockType
    }
}

/**
 * A node containing a single YAML front matter key/value pair.
 */
public class YamlFrontMatterNode <: CustomNode {
    private var key: String
    private var values: ArrayList<String>

    public init(key: String, values: ArrayList<String>) {
        this.key = key
        this.values = values
    }

    public func getKey(): String {
        return key
    }

    public func setKey(key: String): Unit {
        this.key = key
    }

    public func getValues(): ArrayList<String> {
        return values
    }

    public func setValues(values: ArrayList<String>): Unit {
        this.values = values
    }

    public override func getNodeType(): NodeType {
        return YamlFrontMatterNodeType
    }
}

/**
 * A node containing the whole front matter as raw content.
 */
public class YamlFrontMatterRawContent <: CustomNode {
    private var content: String

    public init(content: String) {
        this.content = content
    }

    public func getContent(): String {
        return content
    }

    public func setContent(content: String): Unit {
        this.content = content
    }

    public override func getNodeType(): NodeType {
        return YamlFrontMatterRawContentType
    }
}

public class YamlFrontMatterVisitor <: AbstractVisitor {
    private let data: LinkedHashMap<String, ArrayList<String>> = LinkedHashMap<String, ArrayList<String>>()
    private var rawContent: String = ""
    private var present: Bool = false

    public init() {}

    /**
     * Reads the YAML front matter metadata, if the Markdown document has the front matter and the
     * extension uses [YamlSubsetParser] (default).
     *
     * @return The data stored in YAML front matter or an empty map.
     */
    public static func readData(document: Node): Map<String, ArrayList<String>> {
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)
        return visitor.getData()
    }

    /**
     * Reads the raw content of the front matter, if the Markdown document has the front matter and
     * the extension uses [RawContentParser].
     *
     * @return Raw content of the front matter as string or empty string.
     */
    public static func readRawContent(document: Node): String {
        let visitor = YamlFrontMatterVisitor()
        document.accept(visitor)
        return visitor.getRawContent()
    }

    public override func visit(customNode: CustomNode): Unit {
        if (let yamlFrontMatterNode: YamlFrontMatterNode <- customNode) {
            data[yamlFrontMatterNode.getKey()] = yamlFrontMatterNode.getValues()
            present = true
        } else if (let raw: YamlFrontMatterRawContent <- customNode) {
            rawContent = raw.getContent()
            present = true
        } else {
            visitChildren(customNode)
        }
    }

    /**
     * @return the data stored in YAML front matter or an empty map
     */
    public func getData(): Map<String, ArrayList<String>> {
        return data
    }

    /**
     * @return the raw content of the front matter or an empty string
     */
    public func getRawContent(): String {
        return rawContent
    }

    public func isFrontMatterPresent(): Bool {
        return present
    }
}

public class YamlFrontMatterExtension <: ParserExtension & MarkdownRendererExtension {
    private let frontMatterParserFactory: FrontMatterParserFactory

    private init(frontMatterParserFactory: FrontMatterParserFactory) {
        this.frontMatterParserFactory = frontMatterParserFactory
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customBlockParserFactory(YamlFrontMatterBlockParserFactory(frontMatterParserFactory))
    }

    public static func create(): Extension {
        return createWithParser(YamlSubsetParserFactory())
    }

    public static func createWithParser(factory: FrontMatterParserFactory): Extension {
        return YamlFrontMatterExtension(factory)
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(YamlFrontMatterMarkdownNodeRendererFactory())
    }
}
