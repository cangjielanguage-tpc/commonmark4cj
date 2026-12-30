package commonmark4cj.commonmark

/**
 * Attempt to parse an autolink (URL or email in pointy brackets).
 */
public class AutolinkInlineParser <: InlineContentParser {
    private static let URI: Regex = Regex(#"^[a-zA-Z][a-zA-Z0-9.+-]{1,31}:[^<>\x00-\x20]*\z"#)

    private static let EMAIL: Regex = Regex(
        #"^([a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*+)\z"#)

    /**
     * Stop scanning at `<` as well, so that input consisting of many opener characters (e.g.
     * `<`.repeat(100000)) doesn't rescan the whole remaining input for every single one.
     */
    private static let ANGLE_BRACKETS: AsciiMatcher = AsciiMatcher.builder().c(b'<').c(b'>').build()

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
        scanner.next()
        let textStart: SourcePosition = scanner.position()
        if (scanner.find(ANGLE_BRACKETS) > 0) {
            if (scanner.peek() != b'>') {
                // Stopped at another '<', so this isn't an autolink.
                return None
            }
            let textSource: SourceLines = scanner.getSource(textStart, scanner.position())
            let content: String = textSource.getContent()
            scanner.next()

            var destination: ?String = None
            if (URI.matches(content)) {
                destination = content
            } else if (EMAIL.matches(content)) {
                destination = "mailto:" + content
            }

            if (let Some(destination) <- destination) {
                let link: Link = Link(destination, None)
                let text: Text = Text(content)
                text.setSourceSpans(textSource.getSourceSpans())
                link.appendChild(text)
                return Some(ParsedInlineImpl(link, scanner.position()))
            }
        }
        return None
    }
}

public class AutolinkInlineParserFactory <: InlineContentParserFactory {
    // @Override
    @Frozen
    public func getTriggerCharacters(): HashSet<Rune> {
        return HashSet(r'<')
    }

    // @Override
    @Frozen
    public func create(): InlineContentParser {
        return AutolinkInlineParser()
    }
}
