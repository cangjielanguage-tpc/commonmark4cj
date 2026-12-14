package commonmark4cj.yamlfrontmatter

import std.collection.*
import commonmark4cj.commonmark.*

/**
 * Parses the content of the front matter block between `---` separators. The implementations should
 * add at least 1 child node to [YamlFrontMatterBlock] to store the result of the parsing.
 */
public interface FrontMatterParser {
    func onNextLine(block: YamlFrontMatterBlock, line: SourceLine): Unit

    /**
     * Notifies about finding the line with the ending separator (`---` or `...`, without initial
     * whitespace). Advanced parsers may be able to determine that the separator is a part of the
     * single-/double-quoted multiline string and return [SeparatorRole.CONTENT] to include it
     * in the front matter content. In this case, front matter parsing continues until finding
     * another separator. To end the parsing, return [SeparatorRole.BLOCK_END].
     *
     * @param block Main block node
     * @param separator `---` or `...`
     * @return Separator role: block end or the part of the front matter content
     */
    func onEndingSeparator(block: YamlFrontMatterBlock, separator: SourceLine): SeparatorRole
}

public interface FrontMatterParserFactory {
    func create(): FrontMatterParser
}

public enum SeparatorRole {
    | BLOCK_END
    | CONTENT
}
