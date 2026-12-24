package commonmark4cj.alerts

class AlertBlockParser <: AbstractBlockParser {
    private let block: Alert
    private let titleLine: ?SourceLine

    init(alertType: String, titleLine: ?SourceLine) {
        this.block = Alert(alertType)
        this.titleLine = titleLine
    }

    public override func getBlock(): Block {
        return block
    }

    public override func isContainer(): Bool {
        return true
    }

    public override func canContain(_: Block): Bool {
        return true
    }

    public override func tryContinue(state: ParserState): Option<BlockContinue> {
        // Same continuation rule as a block quote: line must start with '>'
        // (with up to 3 leading spaces, optional space after '>')
        let line = state.getLine().getContent()
        let nextNonSpace = state.getNextNonSpaceIndex()
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT || nextNonSpace >= line.size || line[nextNonSpace] != b'>') {
            return BlockContinue.none()
        }

        var newColumn = state.getColumn() + state.getIndent() + 1
        if (Characters.isSpaceOrTab(line, nextNonSpace + 1)) {
            newColumn++
        }

        return BlockContinue.atColumn(newColumn)
    }

    public override func parseInlines(inlineParser: InlineParser): Unit {
        if (let Some(tl) <- titleLine) {
            if (tl.getContent().size == 0) {
                return
            }

            // Inline-parse the title in its own scope so delimiters are isolated
            // from the body text.
            let titleNode = AlertTitle()
            inlineParser.parse(SourceLines.of(tl), titleNode)

            // Set source spans on the title node from the source line
            if (let Some(sourceSpan) <- tl.getSourceSpan()) {
                titleNode.setSourceSpans(ArrayList<SourceSpan>([sourceSpan]))
            }

            // Body blocks were attached as children during block parsing. Prepend the title.
            block.prependChild(titleNode)
        }
    }
}

class AlertBlockParserFactory <: AbstractBlockParserFactory {
    private let allowedTypes: HashSet<String>
    private let customTitlesAllowed: Bool
    private let nestedAlertsAllowed: Bool

    init(allowedTypes: HashSet<String>, customTitlesAllowed: Bool, nestedAlertsAllowed: Bool) {
        this.allowedTypes = allowedTypes
        this.customTitlesAllowed = customTitlesAllowed
        this.nestedAlertsAllowed = nestedAlertsAllowed
    }

    public func getFastStartKind(): Int64 {
        return 12
    }

    public func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart> {
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            return BlockStart.none()
        }

        let line = state.getLine().getContent()
        let nextNonSpace = state.getNextNonSpaceIndex()
        if (nextNonSpace >= line.size) {
            return BlockStart.none()
        }
        let first = line[nextNonSpace]
        if (first == b'>') {
            var j = nextNonSpace + 1
            if (Characters.isSpaceOrTab(line, j)) {
                j++
            }
            if (j + 1 >= line.size || line[j] != b'[' || line[j + 1] != b'!') {
                return BlockStart.none()
            }
        } else if (first == b'[') {
            if (nextNonSpace + 1 >= line.size || line[nextNonSpace + 1] != b'!') {
                return BlockStart.none()
            }
        } else {
            return BlockStart.none()
        }

        if (!nestedAlertsAllowed && !isAtRoot(matchedBlockParser.getMatchedBlockParser().getBlock())) {
            return BlockStart.none()
        }

        // Case A: Fresh start. Line begins with '>'.
        if (nextNonSpace < line.size && line[nextNonSpace] == b'>') {
            return tryStartFresh(line, nextNonSpace, state)
        }

        // Case B: Promotion. We're already inside a BlockQuote whose body so far is
        // empty (only blank '>' lines), and the current line (already stripped of
        // its '>' prefix by BlockQuoteParser.tryContinue) is the marker. Replace the
        // active block quote with an alert.
        let matched = matchedBlockParser.getMatchedBlockParser().getBlock()
        if (matched is BlockQuote && matched.getFirstChild().isNone()) {
            return tryStartFresh(line, nextNonSpace, state)
        }

        return BlockStart.none()
    }

    private static func isAtRoot(matched: Block): Bool {
        if (matched is Document) {
            return true
        }

        // Case B: Promotion. The matched block is a top-level (Document-parented)
        // BlockQuote that's still empty.
        if (matched is BlockQuote && matched.getFirstChild().isNone()) {
            if (let Some(parent) <- matched.getParent()) {
                return parent is Document
            }
        }

        return false
    }

    private func tryStartFresh(line: String, nextNonSpace: Int64, state: ParserState): Option<BlockStart> {
        var afterGt: Int64
        if (nextNonSpace < line.size && line[nextNonSpace] == b'>') {
            afterGt = nextNonSpace + 1
            if (Characters.isSpaceOrTab(line, afterGt)) {
                afterGt++
            }
        } else {
            // Promotion path: the '>' has already been consumed by the active
            // block quote's tryContinue, so state.getIndex() points past it.
            afterGt = state.getIndex()
        }

        // Match [!TYPE] followed by the rest of the line.
        var i = afterGt
        if (i + 2 >= line.size || line[i] != b'[' || line[i + 1] != b'!') {
            return BlockStart.none()
        }
        i += 2
        let typeStart = i
        while (i < line.size && isAsciiLetter(line[i])) {
            i++
        }
        if (i == typeStart) {
            return BlockStart.none()
        }
        let typeRaw = line[typeStart..i]
        if (i >= line.size || line[i] != b']') {
            return BlockStart.none()
        }
        let afterBracket = i + 1

        if (!customTitlesAllowed) {
            var j = afterBracket
            while (j < line.size) {
                if (!isRegexWhitespace(line[j])) {
                    return BlockStart.none()
                }
                j++
            }
        }

        let alertType = typeRaw.toUpper()
        if (!allowedTypes.contains(alertType)) {
            return BlockStart.none()
        }

        var titleLine: ?SourceLine = None
        if (customTitlesAllowed) {
            let fullSourceLine = state.getLine()
            let fullContent = fullSourceLine.getContent()

            var absStart = afterBracket
            var absEnd = fullContent.size
            // Trim leading spaces/tabs
            while (absStart < absEnd && Characters.isSpaceOrTab(fullContent, absStart)) {
                absStart++
            }
            // Trim trailing spaces/tabs
            while (absEnd > absStart && Characters.isSpaceOrTab(fullContent, absEnd - 1)) {
                absEnd--
            }

            titleLine = fullSourceLine.substring(absStart, absEnd)
        }

        // Consume the rest of the first line.
        let parsers: Array<AbstractBlockParser> = [AlertBlockParser(alertType, titleLine)]
        var start: BlockStart = BlockStart.of(parsers).atIndex(line.size)

        // If we got here via the promotion path, replace the empty BlockQuote.
        let matched = state.getActiveBlockParser().getBlock()
        if (matched is BlockQuote && matched.getFirstChild().isNone() && (nextNonSpace >= line.size ||
            line[nextNonSpace] != b'>')) {
            start = start.replaceActiveBlockParser()
        }

        return Some(start)
    }

    private static func isAsciiLetter(b: Byte): Bool {
        return (b >= b'a' && b <= b'z') || (b >= b'A' && b <= b'Z')
    }

    private static func isRegexWhitespace(b: Byte): Bool {
        return b == b' ' || b == b'\t' || b == b'\n' || b == UInt8(0x0B) || b == UInt8(0x0C) || b == b'\r'
    }
}
