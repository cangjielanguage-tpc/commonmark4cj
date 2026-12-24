package commonmark4cj.commonmark

/**
 * Parse a backslash-escaped special character, adding either the escaped  character, a hard line break
 * (if the backslash is followed by a newline), or a literal backslash to the block's children.
 */
public class BackslashInlineParser <: InlineContentParser {
    // @Override
    public func tryParse(inlineParserState: InlineParserState): ParsedInline {
        if (let Some(v) <- tryParseFastImpl(inlineParserState.getScanner())) {
            return v
        }
        return ParsedInline.none()
    }

    func tryParseFast(ip: InlineParserImpl): ?ParsedInlineImpl {
        return tryParseFastImpl(ip.getScanner())
    }

    private func tryParseFastImpl(scanner: Scanner): ?ParsedInlineImpl {
        // Backslash
        scanner.next()

        let next = scanner.peek()
        if (next == b'\n') {
            scanner.next()
            return Some(ParsedInlineImpl(HardLineBreak(), scanner.position()))
        } else if (next != b'\0' && isEscapable(next)) {
            scanner.next()
            return Some(ParsedInlineImpl(Text(Rune(next).toString()), scanner.position()))
        } else {
            return Some(ParsedInlineImpl(Text("\\"), scanner.position()))
        }
    }
}

public class BackslashInlineParserFactory <: InlineContentParserFactory {
    // @Override
    @Frozen
    public func getTriggerCharacters(): HashSet<Rune> {
        return HashSet(r'\\')
    }

    // @Override
    @Frozen
    public func create(): InlineContentParser {
        return BackslashInlineParser()
    }
}
