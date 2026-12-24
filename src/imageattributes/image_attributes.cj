package commonmark4cj.imageattributes

let ImageAttributesType: NodeType = "ImageAttributes"

/**
 * A node containing the attributes that should be applied to the preceding image.
 */
public class ImageAttributes <: CustomNode & Delimited {
    private let attributes: Attributes

    public init(attributes: Attributes) {
        this.attributes = attributes
        this.fastKind = 141
    }

    public override func getOpeningDelimiter(): ?String {
        return "{"
    }

    public override func getClosingDelimiter(): ?String {
        return "}"
    }

    public func getAttributes(): Attributes {
        return attributes
    }

    protected override func toStringAttributes(): String {
        let sb = StringBuilder()
        sb.append("{")
        var first = true
        for ((key, value) in attributes.entries()) {
            if (!first) {
                sb.append(", ")
            }
            first = false
            sb.append(key)
            sb.append("=")
            sb.append(value ?? "")
        }
        sb.append("}")
        return "imageAttributes=" + sb.toString()
    }

    public override func getNodeType(): NodeType {
        return ImageAttributesType
    }
}

class ImageAttributesDelimiterProcessor <: DelimiterProcessor {
    // Only allow a defined set of attributes to be used.
    private static let SUPPORTED_ATTRIBUTES: HashSet<String> = HashSet<String>(["width", "height"])

    public override func getOpeningCharacter(): Rune {
        return r'{'
    }

    public override func getClosingCharacter(): Rune {
        return r'}'
    }

    public override func getMinLength(): Int64 {
        return 1
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        if (openingRun.getLength() != 1) {
            return 0
        }

        // Check if the attributes can be applied - if the previous node is an Image, and if all the attributes are in
        // the set of SUPPORTED_ATTRIBUTES
        let opener = openingRun.getOpener()
        let previous = opener.getPrevious()
        if (previous.isNone()) {
            return 0
        }
        let previousNode = previous.getOrThrow()
        if (!(previousNode is Image)) {
            return 0
        }
        let nodeToStyle = (previousNode as Image).getOrThrow()

        let toUnlink = ArrayList<Node>()
        let content = StringBuilder()

        for (node in Nodes.between(opener, closingRun.getCloser())) {
            // Only Text nodes can be used for attributes
            if (let text: Text <- node) {
                content.append(text.getLiteral())
                toUnlink.add(node)
            } else {
                // This node type is not supported, so stop here (no need to check any further ones).
                return 0
            }
        }

        let attributes = Attributes()
        let attributesText = content.toString()
        for (attribute in splitOnWhiteSpace(attributesText)) {
            let parts = splitAttribute(attribute)
            if (parts.isNone()) {
                return 0
            }
            let (name, value) = parts.getOrThrow()
            if (SUPPORTED_ATTRIBUTES.contains(name.toLower())) {
                attributes.put(name, value)
            } else {
                // This attribute is not supported, so stop here (no need to check any further ones).
                return 0
            }
        }

        // Unlink the tmp nodes
        for (node in toUnlink) {
            node.unlink()
        }

        if (attributes.size() > 0) {
            let imageAttributes = ImageAttributes(attributes)

            // The new node is added as a child of the image node to which the attributes apply.
            nodeToStyle.appendChild(imageAttributes)
        }

        return 1
    }

    /**
     * Mirrors Java's `text.split("\\s+")`: only ASCII whitespace separates tokens, a leading
     * separator yields an empty first element, and trailing empty elements are dropped.
     */
    private func splitOnWhiteSpace(text: String): ArrayList<String> {
        let runes = text.toRuneArray()
        let result = ArrayList<String>()
        var current = StringBuilder()
        var hasSeparator = false
        var index = 0
        while (index < runes.size) {
            if (runes[index].isAsciiWhiteSpace()) {
                hasSeparator = true
                result.add(current.toString())
                current = StringBuilder()
                while (index < runes.size && runes[index].isAsciiWhiteSpace()) {
                    index++
                }
            } else {
                current.append(runes[index])
                index++
            }
        }
        // Java returns the input as a single element when no separator was found (including empty input).
        if (!hasSeparator) {
            result.add(text)
            return result
        }
        result.add(current.toString())
        // Java's String.split drops trailing empty elements.
        var count = result.size
        while (count > 0 && result[count - 1].isEmpty()) {
            count--
        }
        let trimmed = ArrayList<String>()
        for (i in 0..count) {
            trimmed.add(result[i])
        }
        return trimmed
    }

    /**
     * Mirrors Java's `attribute.split("=")` followed by the `parts.length > 1` check:
     * trailing empty segments are dropped, and only the first two remaining segments are used.
     */
    private func splitAttribute(attribute: String): ?(String, String) {
        let parts = ArrayList<String>()
        var rest = attribute
        var searching = true
        while (searching) {
            match (rest.indexOf("=")) {
                case Some(index) =>
                    parts.add(rest[..index])
                    rest = rest[index + 1..]
                case None =>
                    parts.add(rest)
                    searching = false
            }
        }
        // Java's String.split drops trailing empty segments.
        var partCount = parts.size
        while (partCount > 0 && parts[partCount - 1].isEmpty()) {
            partCount--
        }
        if (partCount < 2) {
            return None
        }
        return (parts[0], parts[1])
    }
}

public class ImageAttributesExtension <: ParserExtension & HtmlRendererExtension {
    private init() {}

    public static func create(): Extension {
        return ImageAttributesExtension()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customDelimiterProcessor(ImageAttributesDelimiterProcessor())
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.attributeProviderFactory({
            context => ImageAttributesAttributeProvider()
        })
    }
}
