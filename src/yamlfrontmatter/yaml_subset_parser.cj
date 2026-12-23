package commonmark4cj.yamlfrontmatter

/**
 * Parses the subset of YAML used by commonmark-java.
 */
public class YamlSubsetParser <: FrontMatterParser {
    static let REGEX_METADATA: Regex = Regex("^[ ]{0,3}([A-Za-z0-9._-]+):\\s*(.*)")
    static let REGEX_METADATA_LIST: Regex = Regex("^[ ]+-\\s*(.*)")
    static let REGEX_METADATA_LITERAL: Regex = Regex("^\\s*(.*)")

    private var inLiteral: Bool = false
    private var currentKey: ?String = None
    private var currentValues: ArrayList<StringBuilder> = ArrayList<StringBuilder>()

    public init() {}

    public func onNextLine(block: YamlFrontMatterBlock, line: SourceLine): Unit {
        if (let Some(matchData) <- matchGroups(REGEX_METADATA, line.getContent())) {
            if (let Some(_) <- currentKey) {
                block.appendChild(createNode())
            }

            inLiteral = false
            currentKey = matchData.matchString(1)
            currentValues = ArrayList<StringBuilder>()
            let value = matchData.matchString(2)
            if (value == "|") {
                inLiteral = true
            } else if (value != "") {
                currentValues.add(StringBuilder(parseString(value)))
            }
        } else if (inLiteral) {
            if (let Some(literalMatch) <- matchGroups(REGEX_METADATA_LITERAL, line.getContent())) {
                let literalValue = trimJava(literalMatch.matchString(1))
                if (currentValues.size == 1) {
                    currentValues[0].append("\n")
                    currentValues[0].append(literalValue)
                } else {
                    currentValues.add(StringBuilder(literalValue))
                }
            }
        } else {
            if (let Some(listMatch) <- matchGroups(REGEX_METADATA_LIST, line.getContent())) {
                currentValues.add(StringBuilder(parseString(listMatch.matchString(1))))
            }
        }
    }

    public func onEndingSeparator(block: YamlFrontMatterBlock, separator: SourceLine): SeparatorRole { // cjlint-ignore !G.FUN.02 接口方法签名要求
        if (let Some(_) <- currentKey) {
            block.appendChild(createNode())
        }
        return SeparatorRole.BLOCK_END
    }

    private func createNode(): YamlFrontMatterNode {
        let values = ArrayList<String>()
        for (value in currentValues) {
            values.add(value.toString())
        }
        return YamlFrontMatterNode(currentKey ?? "", values)
    }

    private static func parseString(value: String): String {
        // Limited parsing of YAML 1.2.2 flow scalar styles (spec section 7.3)
        // We assume input is well-formed and otherwise treat it as a plain string. In a real
        // parser, e.g. `'foo` would be invalid because it's missing a trailing `'`.
        if (value.startsWith("'") && value.endsWith("'")) {
            // Java's substring(1, length - 1) throws for a single quote character.
            if (value.size < 2) {
                throw IndexOutOfBoundsException("begin 1, end 0, length " + value.size.toString())
            }
            let inner = value[1..value.size - 1]
            return inner.replace("''", "'")
        } else if (value.startsWith("\"") && value.endsWith("\"")) {
            if (value.size < 2) {
                throw IndexOutOfBoundsException("begin 1, end 0, length " + value.size.toString())
            }
            let inner = value[1..value.size - 1]
            // Only support escaped `\` and `"`, nothing else.
            return inner.replace("\\\"", "\"").replace("\\\\", "\\")
        } else {
            return value
        }
    }

    /**
     * Mirrors Java's `String.trim()`: strips characters <= U+0020, not just ASCII whitespace.
     */
    private static func trimJava(value: String): String {
        let runes = value.toRuneArray()
        var start = 0
        var end = runes.size
        while (start < end && runes[start] <= r' ') {
            start++
        }
        while (end > start && runes[end - 1] <= r' ') {
            end--
        }
        if (start == 0 && end == runes.size) {
            return value
        }
        return String(runes[start..end])
    }

    private static func matchGroups(regex: Regex, line: String): ?MatchData {
        if (!regex.matches(line)) {
            return None
        }
        return regex.find(line, group: true)
    }
}

public class YamlSubsetParserFactory <: FrontMatterParserFactory {
    public func create(): FrontMatterParser {
        return YamlSubsetParser()
    }
}
