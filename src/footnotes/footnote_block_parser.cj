package commonmark4cj.footnotes

/** Parser for a single [FootnoteDefinition] block. */
class FootnoteBlockParser <: AbstractBlockParser {
    private let block: FootnoteDefinition

    init(label: String) {
        this.block = FootnoteDefinition(label)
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

    public override func tryContinue(parserState: ParserState): Option<BlockContinue> {
        if (parserState.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            // It looks like content needs to be indented by 4 so that it's part of a footnote
            // (instead of starting a new block).
            return BlockContinue.atColumn(Parsing.CODE_BLOCK_INDENT)
        } else if (parserState.isBlank()) {
            // A blank line doesn't finish a footnote yet. If there's another line with indent >= 4
            // after it, that should result in another paragraph in this footnote definition.
            return BlockContinue.atIndex(parserState.getIndex())
        } else {
            // We're not continuing to give other block parsers a chance to interrupt this
            // definition. But if no other block parser applied (including another
            // FootnotesBlockParser), we will accept the line via lazy continuation (same as a
            // block quote).
            return BlockContinue.none()
        }
    }

    public override func getDefinitions(): ArrayList<Definition> {
        return ArrayList<Definition>([FootnoteDefinitionEntry(block)])
    }
}

class FootnoteBlockParserFactory <: AbstractBlockParserFactory {
    public func getFastStartKind(): Int64 {
        return 14
    }

    public func tryStart(state: ParserState, _: MatchedBlockParser): Option<BlockStart> {
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            return BlockStart.none()
        }
        var index = state.getNextNonSpaceIndex()
        let content = state.getLine().getContent()
        if (index >= content.size || content[index] != b'[' || index + 1 >= content.size) {
            return BlockStart.none()
        }
        index++
        if (content[index] != b'^' || index + 1 >= content.size) {
            return BlockStart.none()
        }
        // Now at first label character (if any)
        index++
        let labelStart = index

        while (index < content.size) {
            let c = content[index]
            if (c == b']') {
                if (index > labelStart && index + 1 < content.size && content[index + 1] == b':') {
                    let label = content[labelStart..index]
                    // After the colon, any number of spaces is skipped (not part of the content)
                    let afterSpaces = Characters.skipSpaceTab(content, index + 2, content.size)
                    return BlockStart.of(FootnoteBlockParser(label)).atIndex(afterSpaces)
                } else {
                    return BlockStart.none()
                }
            } else if (c == b' ' || c == b'\r' || c == b'\n' || c == b'\0' || c == b'\t') {
                return BlockStart.none()
            }
            index++
        }

        return BlockStart.none()
    }
}
