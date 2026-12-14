package commonmark4cj.yamlfrontmatter

class YamlFrontMatterMarkdownNodeRenderer <: YamlFrontMatterNodeRenderer {
    private let writer: MarkdownWriter

    public init(context: MarkdownNodeRendererContext) {
        this.writer = context.getWriter()
    }

    public override func render(node: Node): Unit {
        renderBoundary()
        var child: ?Node = node.getFirstChild()
        while (let Some(v) <- child) {
            if (let yamlNode: YamlFrontMatterNode <- v) {
                renderNode(yamlNode)
            } else if (let rawContent: YamlFrontMatterRawContent <- v) {
                renderContent(rawContent)
            }
            child = v.getNext()
        }
        renderBoundary()
        writer.line()
    }

    private func renderBoundary(): Unit {
        writer.raw("---")
        writer.line()
    }

    private func renderNode(node: YamlFrontMatterNode): Unit {
        let values = node.getValues()
        if (values.isEmpty()) {
            renderEmptyValue(node.getKey())
        } else if (values.size == 1) {
            let value = values[0]
            if (value.contains("\n")) {
                let lines = value.split("\n")
                var lineCount = lines.size
                while (lineCount > 0 && lines[lineCount - 1].isEmpty()) {
                    lineCount--
                }
                renderMultiLineValue(node.getKey(), lines[..lineCount])
            } else {
                renderSingleValue(node.getKey(), value)
            }
        } else {
            renderListValue(node.getKey(), values)
        }
    }

    private func renderEmptyValue(key: String): Unit {
        writer.raw(key + ":")
        writer.line()
    }

    private func renderSingleValue(key: String, value: String): Unit {
        writer.raw(key + ": " + escapeValue(value))
        writer.line()
    }

    private func renderMultiLineValue(key: String, lines: Array<String>): Unit {
        writer.raw(key + ": |")
        writer.line()
        for (line in lines) {
            writer.raw("  " + line)
            writer.line()
        }
    }

    private func renderListValue(key: String, values: ArrayList<String>): Unit {
        writer.raw(key + ":")
        writer.line()
        for (value in values) {
            writer.raw("  - " + escapeValue(value))
            writer.line()
        }
    }

    private func escapeValue(value: String): String {
        if (needsQuoting(value)) {
            return "'" + value.replace("'", "''") + "'"
        }
        return value
    }

    private func needsQuoting(value: String): Bool {
        // Deliberately not escaping values which are balanced flow-style arrays/mappings.
        // This preserves the round-trip behaviour where these are parsed as a plain string.
        if (isFlowCollection(value)) {
            return false
        }

        return value.isEmpty() ||
            // Key/value separator
            value.contains(": ") ||
            // Comment indicator
            value.contains(" #") ||
            // List indicator
            value.startsWith("-") ||
            value.contains("'") ||
            value.contains("\"") ||
            // Unbalanced flow-style list
            value.startsWith("[") ||
            // Unbalanced flow-style mapping
            value.startsWith("{")
    }

    private func isFlowCollection(value: String): Bool {
        return (value.startsWith("[") && value.endsWith("]")) ||
            (value.startsWith("{") && value.endsWith("}"))
    }

    private func renderContent(content: YamlFrontMatterRawContent): Unit {
        let body = content.getContent()
        writer.raw(body)
        if (!body.endsWith("\n")) {
            writer.raw("\n")
        }
    }
}

class YamlFrontMatterMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return YamlFrontMatterMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>()
    }
}

abstract class YamlFrontMatterNodeRenderer <: NodeRenderer {
    public func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([YamlFrontMatterBlockType])
    }
}
