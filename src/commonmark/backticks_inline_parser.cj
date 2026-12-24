package commonmark4cj.commonmark

/**
 * Attempt to parse backticks, returning either a backtick code span or a literal sequence of backticks.
 */
public class BackticksInlineParser <: InlineContentParser {
    /**
     * Keep track of the positions of backtick runs that were scanned, to avoid repeatedly scanning
     * the same content. Without this, input like distinct lengths of backtick runs is quadratic.
     */
    private let backtickPositions: HashMap<Int, SourcePosition> = HashMap<Int, SourcePosition>()

    /**
     * Whether a scan already ran to the end of the input without finding a closing backtick run.
     * Once that happens, a run can only be an opener if a run of the same length was seen before it.
     */
    private var scannedToEnd: Bool = false

    internal func resetState(): Unit {
        if (backtickPositions.size > 0) {
            backtickPositions.clear()
        }
        scannedToEnd = false
    }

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
        let start: SourcePosition = scanner.position()
        let openingTicks: Int = scanner.matchMultiple(b'`')
        let afterOpening: SourcePosition = scanner.position()

        if (scannedToEnd) {
            let potentialCloser: ?SourcePosition = backtickPositions.get(openingTicks)
            if (potentialCloser.isNone() || comparePositions(potentialCloser.getOrThrow(), start) <= 0) {
                // No run of this length after this position, so this can't be a code span.
                let text: Text = Text(scanner.getSourceContent(start, afterOpening))
                return Some(ParsedInlineImpl(text, afterOpening))
            }
        }

        while (scanner.find(b'`') > 0) {
            let beforeClosing: SourcePosition = scanner.position()
            let count: Int = scanner.matchMultiple(b'`')
            if (!scannedToEnd) {
                backtickPositions.add(count, beforeClosing)
            }
            if (count == openingTicks) {
                var content: String = scanner.getSourceContent(afterOpening, beforeClosing)
                content = content.replace('\n', ' ')

                // spec: If the resulting string both begins and ends with a space character, but does not consist
                // entirely of space characters, a single space character is removed from the front and back.
                if (content.size >= 3 && content[0] == b' ' && content[content.size - 1] == b' ' &&
                    Characters.hasNonSpace(content)) {
                    content = content[1..content.size - 1]
                }

                let node: Code = Code(content)
                return Some(ParsedInlineImpl(node, scanner.position()))
            }
        }

        scannedToEnd = true

        // If we got here, we didn't find a matching closing backtick sequence.
        let text: Text = Text(scanner.getSourceContent(start, afterOpening))
        return Some(ParsedInlineImpl(text, afterOpening))
    }

    private func comparePositions(a: SourcePosition, b: SourcePosition): Int {
        let lineDiff: Int = a.lineIndex - b.lineIndex
        if (lineDiff != 0) {
            return lineDiff
        }
        return a.index - b.index
    }
}

public class BackticksInlineParserFactory <: InlineContentParserFactory {
    // @Override
    @Frozen
    public func getTriggerCharacters(): HashSet<Rune> {
        return HashSet(r'`')
    }

    // @Override
    @Frozen
    public func create(): InlineContentParser {
        return BackticksInlineParser()
    }
}
