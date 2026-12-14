package commonmark4cj.yamlfrontmatter

/**
 * Stores the whole front matter content as a single string.
 */
public class RawContentParser <: FrontMatterParser {
    private let content: StringBuilder = StringBuilder()

    public init() {}

    public func onNextLine(block: YamlFrontMatterBlock, line: SourceLine): Unit {
        content.append(line.getContent())
        content.append("\n")
    }

    public func onEndingSeparator(block: YamlFrontMatterBlock, separator: SourceLine): SeparatorRole {
        block.appendChild(YamlFrontMatterRawContent(content.toString()))
        return SeparatorRole.BLOCK_END
    }
}

public class RawContentParserFactory <: FrontMatterParserFactory {
    public func create(): FrontMatterParser {
        return RawContentParser()
    }
}
