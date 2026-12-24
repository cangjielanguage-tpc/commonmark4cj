package commonmark4cj.commonmark

/**
 * Attempt to parse inline HTML.
 */
public class HtmlInlineParser <: InlineContentParser {
    private static let asciiLetter: AsciiMatcher = AsciiMatcher.builder().range(b'A', b'Z').range(b'a', b'z').build()

    // spec: A tag name consists of an ASCII letter followed by zero or more ASCII letters, digits, or hyphens (-).
    private static let tagNameStart: AsciiMatcher = asciiLetter
    private static let tagNameContinue: AsciiMatcher = tagNameStart.newBuilder().range(b'0', b'9').c(b'-').build()

    // spec: An attribute name consists of an ASCII letter, _, or :, followed by zero or more ASCII letters, digits,
    // _, ., :, or -. (Note: This is the XML specification restricted to ASCII. HTML5 is laxer.)
    private static let attributeStart: AsciiMatcher = asciiLetter.newBuilder().c(b'_').c(b':').build()
    private static let attributeContinue: AsciiMatcher = attributeStart
        .newBuilder()
        .range(b'0', b'9')
        .c(b'.')
        .c(b'-')
        .build()
    // spec: An unquoted attribute value is a nonempty string of characters not including whitespace, ", ', =, <, >, or `.
    private static let attributeValueEnd: AsciiMatcher = AsciiMatcher
        .builder()
        .c(b' ')
        .c(b'\t')
        .c(b'\n')
        .c(r'\u{000B}')
        .c(b'\f')
        .c(b'\r')
        .c(b'"')
        .c(b'\'')
        .c(b'=')
        .c(b'<')
        .c(b'>')
        .c(b'`')
        .build()

    // A scan that ran to the end of the input without finding the terminator it was looking for
    // proves that no later scan in the same inline snippet can find it either (inline parsing only
    // moves forward). Remembering that stops each `<` from scanning the rest of the input again,
    // which would be quadratic for input like `<!--` repeated many times. A parser is created for
    // each inline snippet, so these don't need to be reset.
    private var noProcessingInstructionEnd: Bool = false
    private var noCommentEnd: Bool = false
    private var noCdataEnd: Bool = false
    private var noDeclarationEnd: Bool = false

    internal func resetState(): Unit {
        noProcessingInstructionEnd = false
        noCommentEnd = false
        noCdataEnd = false
        noDeclarationEnd = false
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
        // Skip over `<`
        scanner.next()

        var c = scanner.peek()
        if (tagNameStart.matches(c)) {
            if (tryOpenTag(scanner)) {
                return htmlInline(start, scanner)
            }
        } else if (c == b'/') {
            if (tryClosingTag(scanner)) {
                return htmlInline(start, scanner)
            }
        } else if (c == b'?') {
            if (tryProcessingInstruction(scanner)) {
                return htmlInline(start, scanner)
            }
        } else if (c == b'!') {
            // comment, declaration or CDATA
            scanner.next()
            c = scanner.peek()
            if (c == b'-') {
                if (tryComment(scanner)) {
                    return htmlInline(start, scanner)
                }
            } else if (c == b'[') {
                if (tryCdata(scanner)) {
                    return htmlInline(start, scanner)
                }
            } else if (asciiLetter.matches(c)) {
                if (tryDeclaration(scanner)) {
                    return htmlInline(start, scanner)
                }
            }
        }

        return None
    }

    private static func htmlInline(start: SourcePosition, scanner: Scanner): ?ParsedInlineImpl {
        let text: String = scanner.getSourceContent(start, scanner.position())
        let node: HtmlInline = HtmlInline(text)
        return Some(ParsedInlineImpl(node, scanner.position()))
    }

    private static func tryOpenTag(scanner: Scanner): Bool {
        // spec: An open tag consists of a < character, a tag name, zero or more attributes, optional whitespace,
        // an optional / character, and a > character.
        scanner.next()
        scanner.matches(tagNameContinue)
        var whitespace: Bool = scanner.whitespace() >= 1
        // spec: An attribute consists of whitespace, an attribute name, and an optional attribute value specification.
        while (whitespace && scanner.matches(attributeStart) >= 1) { /*cjlint-ignore !G.EXP.03 */
            scanner.matches(attributeContinue)
            // spec: An attribute value specification consists of optional whitespace, a = character,
            // optional whitespace, and an attribute value.
            whitespace = scanner.whitespace() >= 1
            if (scanner.next('=')) {
                scanner.whitespace()
                let valueStart = scanner.peek()
                if (valueStart == b'\'') {
                    scanner.next()
                    if (scanner.find(b'\'') < 0) {
                        return false
                    }
                    scanner.next()
                } else if (valueStart == b'"') {
                    scanner.next()
                    if (scanner.find(b'"') < 0) {
                        return false
                    }
                    scanner.next()
                } else {
                    if (scanner.find(attributeValueEnd) <= 0) {
                        return false
                    }
                }

                // Whitespace is required between attributes
                whitespace = scanner.whitespace() >= 1
            }
        }

        scanner.next(b'/')
        return scanner.next(b'>')
    }

    private static func tryClosingTag(scanner: Scanner): Bool {
        // spec: A closing tag consists of the string </, a tag name, optional whitespace, and the character >.
        scanner.next()
        if (scanner.matches(tagNameStart) >= 1) {
            scanner.matches(tagNameContinue)
            scanner.whitespace()
            return scanner.next('>')
        }
        return false
    }

    private func tryProcessingInstruction(scanner: Scanner): Bool {
        // spec: A processing instruction consists of the string <?, a string of characters not including the string ?>,
        // and the string ?>.
        if (noProcessingInstructionEnd) {
            return false
        }
        scanner.next()
        // find() returns 0 when the next character is already '?', so this must be >= 0 to allow
        // consecutive question marks such as "??>" (0.32).
        while (scanner.find(b'?') >= 0) {
            scanner.next()
            if (scanner.next(b'>')) {
                return true
            }
        }
        noProcessingInstructionEnd = true
        return false
    }

    private func tryComment(scanner: Scanner): Bool {
        // spec: An [HTML comment](@) consists of `<!-->`, `<!--->`, or  `<!--`, a string of
        // characters not including the string `-->`, and `-->` (see the
        // [HTML spec](html/spec/whatwg/org/multipage/parsing.html#markup-declaration-open-state)).

        if (noCommentEnd) {
            // Both `<!-->` and `<!--->` contain `-->` themselves, so this can't skip a valid short
            // comment either.
            return false
        }

        // Skip first `-`
        scanner.next()
        if (!scanner.next(b'-')) {
            return false
        }

        if (scanner.next(b'>') || scanner.next("->")) { /*cjlint-ignore !G.EXP.03 */
            return true
        }

        while (scanner.find(b'-') >= 0) {
            if (scanner.next("-->")) {
                return true
            } else {
                scanner.next()
            }
        }

        // The loop above only ends when the scan reached the end of the input.
        noCommentEnd = true
        return false
    }

    private func tryCdata(scanner: Scanner): Bool {
        // spec: A CDATA section consists of the string <![CDATA[, a string of characters not including the string ]]>,
        // and the string ]]>.

        if (noCdataEnd) {
            return false
        }

        // Skip `[`
        scanner.next()

        if (scanner.next("CDATA[")) {
            while (scanner.find(b']') >= 0) {
                if (scanner.next("]]>")) {
                    return true
                } else {
                    scanner.next()
                }
            }
            // The loop above only ends when the scan reached the end of the input.
            noCdataEnd = true
        }

        return false
    }

    private func tryDeclaration(scanner: Scanner): Bool {
        // spec: A declaration consists of the string <!, an ASCII letter, zero or more characters not including
        // the character >, and the character >.
        if (noDeclarationEnd) {
            return false
        }
        scanner.matches(asciiLetter)
        if (scanner.find(b'>') >= 0) {
            scanner.next()
            return true
        }
        // `find` only returns a negative value when it reached the end of the input.
        noDeclarationEnd = true
        return false
    }
}

public class HtmlInlineParserFactory <: InlineContentParserFactory {

    // @Override
    @Frozen
    public func getTriggerCharacters(): HashSet<Rune> {
        return HashSet(r'<')
    }

    // @Override
    public func create(): InlineContentParser {
        return HtmlInlineParser()
    }
}
