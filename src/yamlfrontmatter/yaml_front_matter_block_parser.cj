package commonmark4cj.yamlfrontmatter

class YamlFrontMatterBlockParserFactory <: AbstractBlockParserFactory {
    private let frontMatterParserFactory: FrontMatterParserFactory

    init(frontMatterParserFactory: FrontMatterParserFactory) {
        this.frontMatterParserFactory = frontMatterParserFactory
    }

    public func getFastStartKind(): Int64 {
        return 11
    }

    public func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart> {
        let line = state.getLine().getContent()
        if (line.size < 3 || line[0] != b'-' || line[1] != b'-' || line[2] != b'-') {
            return BlockStart.none()
        }
        let parentParser = matchedBlockParser.getMatchedBlockParser()

        if ((parentParser.getBlock() is Document) && parentParser.getBlock().getFirstChild().isNone() &&
            REGEX_BEGIN.matches(line)) {
            let parsers: Array<AbstractBlockParser> = [YamlFrontMatterBlockParser(frontMatterParserFactory.create())]
            return BlockStart.of(parsers).atIndex(state.getNextNonSpaceIndex())
        }

        return BlockStart.none()
    }

    static let REGEX_BEGIN: Regex = Regex("^-{3}(\\s.*)?$")
}

class YamlFrontMatterBlockParser <: AbstractBlockParser {
    static let REGEX_END: Regex = Regex("^(-{3}|\\.{3})(\\s.*)?$")

    private let block: YamlFrontMatterBlock = YamlFrontMatterBlock()
    private let frontMatterParser: FrontMatterParser

    init(frontMatterParser: FrontMatterParser) {
        this.frontMatterParser = frontMatterParser
    }

    public override func getBlock(): Block {
        return block
    }

    public override func tryContinue(state: ParserState): Option<BlockContinue> {
        let line = state.getLine()

        if (REGEX_END.matches(line.getContent())) {
            match (frontMatterParser.onEndingSeparator(block, line)) {
                case SeparatorRole.BLOCK_END => return BlockContinue.finished()
                case SeparatorRole.CONTENT => return BlockContinue.atIndex(state.getIndex())
            }
        }

        frontMatterParser.onNextLine(block, line)
        return BlockContinue.atIndex(state.getIndex())
    }
}
