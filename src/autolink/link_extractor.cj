package commonmark4cj.autolink

/**
 * Text input decoded as runes together with the UTF-8 byte offset of each rune, so that the
 * scanners can work on characters while spans remain usable as Cangjie String/SourceSpan indices.
 */
class AutolinkInput {
    private let asciiBytes: ?Array<Byte>
    private let runes: ?Array<Rune>
    private let byteOffsets: ?Array<Int>
    let length: Int

    init(input: String) {
        let raw: Array<Byte> = unsafe { input.rawData() }
        let n = raw.size
        var isAscii = true
        for (i in 0..n) {
            if (raw[i] >= 0x80) {
                isAscii = false
                break
            }
        }
        if (isAscii) {
            this.asciiBytes = Some(raw)
            this.runes = None
            this.byteOffsets = None
            this.length = n
        } else {
            let rs = input.toRuneArray()
            this.asciiBytes = None
            this.runes = Some(rs)
            this.length = rs.size
            let offsets = Array<Int>(rs.size + 1, repeat: 0)
            var offset = 0
            for (i in 0..rs.size) {
                offsets[i] = offset
                offset += utf8Length(rs[i])
            }
            offsets[rs.size] = offset
            this.byteOffsets = Some(offsets)
        }
    }

    @Frozen
    func runeAt(index: Int): Rune {
        if (let Some(bytes) <- asciiBytes) {
            return Rune(UInt32(bytes[index]))
        }
        return runes.getOrThrow()[index]
    }

    func byteOffset(runeIndex: Int): Int {
        if (let Some(offsets) <- byteOffsets) {
            return offsets[runeIndex]
        }
        return runeIndex
    }
}

func utf8Length(rune: Rune): Int {
    if (rune <= Rune(0x7F)) {
        return 1
    }
    if (rune <= Rune(0x7FF)) {
        return 2
    }
    if (rune <= Rune(0xFFFF)) {
        return 3
    }
    return 4
}

/**
 * A matched link in rune indices, before conversion to byte offsets.
 */
class LinkMatch {
    let linkType: AutolinkType
    let beginIndex: Int
    let endIndex: Int

    init(linkType: AutolinkType, beginIndex: Int, endIndex: Int) {
        this.linkType = linkType
        this.beginIndex = beginIndex
        this.endIndex = endIndex
    }
}

/**
 * A span of the input, either plain text or a link. Indices are UTF-8 byte offsets.
 */
open class Span {
    private let beginIndex: Int
    private let endIndex: Int

    init(beginIndex: Int, endIndex: Int) {
        this.beginIndex = beginIndex
        this.endIndex = endIndex
    }

    func getBeginIndex(): Int {
        return beginIndex
    }

    func getEndIndex(): Int {
        return endIndex
    }
}

class LinkSpan <: Span {
    private let linkType: AutolinkType

    init(linkType: AutolinkType, beginIndex: Int, endIndex: Int) {
        super(beginIndex, endIndex)
        this.linkType = linkType
    }

    func getLinkType(): AutolinkType {
        return linkType
    }
}

interface Scanner {
    func scan(input: AutolinkInput, triggerIndex: Int, rewindIndex: Int): ?LinkMatch
}

class Scanners {
    static func isAlpha(c: Rune): Bool {
        return (c >= r'A' && c <= r'Z') || (c >= r'a' && c <= r'z')
    }

    static func isDigit(c: Rune): Bool {
        return c >= r'0' && c <= r'9'
    }

    static func isAlnum(c: Rune): Bool {
        return isAlpha(c) || isDigit(c)
    }

    static func isNonAscii(c: Rune): Bool {
        return c >= Rune(0x80)
    }

    /**
     * Based on the autolink-java library (0.12.0) Scanners#findUrlEnd.
     */
    static func findUrlEnd(input: AutolinkInput, beginIndex: Int): Int {
        var round = 0
        var square = 0
        var curly = 0
        var singleQuote = false
        var last = -1
        var i = beginIndex
        while (i < input.length) {
            let c = input.runeAt(i)
            if (isUrlTerminator(c)) {
                break
            }
            match (c) {
                case r'?' | r'!' | r'.' | r',' | r':' | r';' => ()
                case r'/' =>
                    // This may be part of an URL and at the end, but not if the previous character can't be the end
                    if (last == i - 1) {
                        last = i
                    }
                case r'(' => round++
                case r')' =>
                    round--
                    if (round >= 0) {
                        last = i
                    } else {
                        break
                    }
                case r'[' => square++
                case r']' =>
                    square--
                    if (square >= 0) {
                        last = i
                    } else {
                        break
                    }
                case r'{' => curly++
                case r'}' =>
                    curly--
                    if (curly >= 0) {
                        last = i
                    } else {
                        break
                    }
                case r'\'' =>
                    singleQuote = !singleQuote
                    if (!singleQuote) {
                        last = i
                    }
                case _ => last = i
            }
            i++
        }
        return last
    }

    /**
     * Characters that can never be part of a URL, including Unicode whitespace characters that
     * look like spaces.
     */
    private static func isUrlTerminator(c: Rune): Bool {
        if (c <= Rune(0x1F)) {
            return true
        }
        if (c == r' ' || c == r'"' || c == r'<' || c == r'>' || c == r'`') {
            return true
        }
        if (c >= Rune(0x7F) && c <= Rune(0x9F)) {
            return true
        }
        if (c == Rune(0xA0)) {
            return true
        }
        if (c >= Rune(0x2000) && c <= Rune(0x200A)) {
            return true
        }
        return c == Rune(0x2028) || c == Rune(0x2029) || c == Rune(0x202F) || c == Rune(0x205F) || c == Rune(0x3000)
    }
}

/**
 * Scan for URLs starting from the trigger character ":", requires "://".
 * Based on RFC 3986.
 */
class UrlScanner <: Scanner {
    public func scan(input: AutolinkInput, triggerIndex: Int, rewindIndex: Int): ?LinkMatch {
        let length = input.length
        let afterSlashSlash = triggerIndex + 3
        if (afterSlashSlash >= length || input.runeAt(triggerIndex + 1) != r'/' || input.runeAt(triggerIndex + 2) != r'/') {
            return None
        }

        let first = findFirst(input, triggerIndex - 1, rewindIndex)
        if (first == -1) {
            return None
        }

        let last = Scanners.findUrlEnd(input, afterSlashSlash)
        if (last == -1) {
            return None
        }

        return LinkMatch(AutolinkType.URL, first, last + 1)
    }

    // See "scheme" in RFC 3986
    private func findFirst(input: AutolinkInput, beginIndex: Int, rewindIndex: Int): Int {
        var first = -1
        var digit = -1
        var i = beginIndex
        while (i >= rewindIndex) {
            let c = input.runeAt(i)
            if (Scanners.isAlpha(c)) {
                first = i
            } else if (Scanners.isDigit(c)) {
                digit = i
            } else if (!schemeSpecial(c)) {
                break
            }
            i--
        }
        if (first > 0 && first - 1 == digit) {
            // We don't want to extract "abc://foo" out of "1abc://foo".
            // ".abc://foo" and others are ok though, as they feel more like separators.
            first = -1
        }
        return first
    }

    private func schemeSpecial(c: Rune): Bool {
        return c == r'+' || c == r'-' || c == r'.'
    }
}

/**
 * Scan for email addresses starting from the trigger character "@".
 * Based on RFC 6531, but also scans invalid IDN. Doesn't match IP address in domain part or
 * quoting in local part.
 */
class EmailScanner <: Scanner {
    private let domainMustHaveDot: Bool

    init(domainMustHaveDot: Bool) {
        this.domainMustHaveDot = domainMustHaveDot
    }

    public func scan(input: AutolinkInput, triggerIndex: Int, rewindIndex: Int): ?LinkMatch {
        let beforeAt = triggerIndex - 1
        let first = findFirst(input, beforeAt, rewindIndex)
        if (first == -1) {
            return None
        }

        let afterAt = triggerIndex + 1
        let last = findLast(input, afterAt)
        if (last == -1) {
            return None
        }

        return LinkMatch(AutolinkType.EMAIL, first, last + 1)
    }

    // See "Local-part" in RFC 5321, plus extensions in RFC 6531
    private func findFirst(input: AutolinkInput, beginIndex: Int, rewindIndex: Int): Int {
        var first = -1
        var atomBoundary = true
        var i = beginIndex
        while (i >= rewindIndex) {
            let c = input.runeAt(i)
            if (localAtomAllowed(c)) {
                first = i
                atomBoundary = false
            } else if (c == r'.') {
                if (atomBoundary) {
                    break
                }
                atomBoundary = true
            } else {
                break
            }
            i--
        }
        return first
    }

    // See "Domain" in RFC 5321, plus extension of "sub-domain" in RFC 6531
    private func findLast(input: AutolinkInput, beginIndex: Int): Int {
        var firstInSubDomain = true
        var canEndSubDomain = false
        var firstDot = -1
        var last = -1
        var i = beginIndex
        while (i < input.length) {
            let c = input.runeAt(i)
            if (firstInSubDomain) {
                if (subDomainAllowed(c)) {
                    last = i
                    firstInSubDomain = false
                    canEndSubDomain = true
                } else {
                    break
                }
            } else {
                if (c == r'.') {
                    if (!canEndSubDomain) {
                        break
                    }
                    firstInSubDomain = true
                    if (firstDot == -1) {
                        firstDot = i
                    }
                } else if (c == r'-') {
                    canEndSubDomain = false
                } else if (subDomainAllowed(c)) {
                    last = i
                    canEndSubDomain = true
                } else {
                    break
                }
            }
            i++
        }
        if (domainMustHaveDot && (firstDot == -1 || firstDot > last)) {
            return -1
        } else {
            return last
        }
    }

    // See "Atom" in RFC 5321, "atext" in RFC 5322
    private func localAtomAllowed(c: Rune): Bool {
        if (Scanners.isAlnum(c) || Scanners.isNonAscii(c)) {
            return true
        }
        match (c) {
            case r'!' | r'#' | r'$' | r'%' | r'&' | r'\'' | r'*' | r'+' | r'-' | r'/' | r'=' | r'?' | r'^' | r'_' | r'`'
                | r'{' | r'|' | r'}' | r'~' => return true
            case _ => return false
        }
    }

    // See "sub-domain" in RFC 5321. Extension in RFC 6531 is simplified, this can also match
    // invalid domains.
    private func subDomainAllowed(c: Rune): Bool {
        return Scanners.isAlnum(c) || Scanners.isNonAscii(c)
    }
}

/**
 * Scan for WWW addresses starting with "www." from the trigger character "w".
 * Requires "www." at the beginning and an additional dot in the domain.
 * Based on RFC 3986.
 */
class WwwScanner <: Scanner {
    public func scan(input: AutolinkInput, triggerIndex: Int, rewindIndex: Int): ?LinkMatch {
        let afterDot = triggerIndex + 4
        if (afterDot >= input.length || !isWww(input, triggerIndex)) {
            return None
        }

        let first = findFirst(input, triggerIndex, rewindIndex)
        if (first == -1) {
            return None
        }

        let last = findLast(input, afterDot)
        if (last == -1) {
            return None
        }

        return LinkMatch(AutolinkType.WWW, first, last + 1)
    }

    private func findFirst(input: AutolinkInput, beginIndex: Int, rewindIndex: Int): Int {
        if (beginIndex == rewindIndex) {
            return beginIndex
        }

        // Is the character before www. allowed?
        if (isAllowed(input.runeAt(beginIndex - 1))) {
            return beginIndex
        }

        return -1
    }

    private func findLast(input: AutolinkInput, beginIndex: Int): Int {
        let last = Scanners.findUrlEnd(input, beginIndex)
        if (last == -1) {
            return -1
        }

        // Make sure there is at least one dot after the first dot,
        // so www.something is not allowed, but www.something.co.uk is
        var pointer = last - 1
        while (pointer > beginIndex) {
            if (input.runeAt(pointer) == r'.') {
                return last
            }
            pointer--
        }

        return -1
    }

    private func isAllowed(c: Rune): Bool {
        return c != r'.' && !Scanners.isAlnum(c)
    }

    private func isWww(input: AutolinkInput, triggerIndex: Int): Bool {
        return input.runeAt(triggerIndex + 1) == r'w' && input.runeAt(triggerIndex + 2) == r'w' &&
            input.runeAt(triggerIndex + 3) == r'.'
    }
}

/**
 * Extracts links from input. Equivalent to org.nibor.autolink.LinkExtractor (0.12.0) as used by
 * the commonmark-java autolink extension.
 */
class LinkExtractor {
    private let urlScanner: ?Scanner
    private let wwwScanner: ?Scanner
    private let emailScanner: ?Scanner

    init(linkTypes: HashSet<AutolinkType>) {
        this.urlScanner = if (linkTypes.contains(AutolinkType.URL)) {
            Some<Scanner>(UrlScanner())
        } else {
            None
        }
        this.wwwScanner = if (linkTypes.contains(AutolinkType.WWW)) {
            Some<Scanner>(WwwScanner())
        } else {
            None
        }
        this.emailScanner = if (linkTypes.contains(AutolinkType.EMAIL)) {
            Some<Scanner>(EmailScanner(true))
        } else {
            None
        }
    }

    /**
     * Extract spans from the input text. A span is a substring of the input and represents either
     * a link or plain text outside a link. Indices are UTF-8 byte offsets.
     */
    func extractSpans(input: String): ArrayList<Span> {
        let autolinkInput = AutolinkInput(input)
        let matches = extractLinks(autolinkInput)
        let spans = ArrayList<Span>()
        let totalBytes = input.size
        var index = 0
        var matchIndex = 0
        while (index < totalBytes) {
            if (matchIndex < matches.size) {
                let linkMatch = matches[matchIndex]
                let beginByte = autolinkInput.byteOffset(linkMatch.beginIndex)
                let endByte = autolinkInput.byteOffset(linkMatch.endIndex)
                if (index < beginByte) {
                    spans.add(Span(index, beginByte))
                    index = beginByte
                } else {
                    spans.add(LinkSpan(linkMatch.linkType, beginByte, endByte))
                    index = endByte
                    matchIndex++
                }
            } else {
                spans.add(Span(index, totalBytes))
                index = totalBytes
            }
        }
        return spans
    }

    func mightContainLink(input: String): Bool {
        let arr: Array<Byte> = unsafe { input.rawData() }
        let n = arr.size
        let checkUrl = urlScanner.isSome()
        let checkEmail = emailScanner.isSome()
        let checkWww = wwwScanner.isSome()
        var i = 0
        while (i < n) {
            let b = arr[i]
            if (checkEmail && b == b'@') {
                return true
            }
            if (checkUrl && b == b':' && i + 2 < n && arr[i + 1] == b'/' && arr[i + 2] == b'/') {
                return true
            }
            if (checkWww && b == b'w' && i + 4 < n && arr[i + 1] == b'w' && arr[i + 2] == b'w' && arr[i + 3] == b'.') {
                return true
            }
            i++
        }
        return false
    }

    private func extractLinks(input: AutolinkInput): ArrayList<LinkMatch> {
        let matches = ArrayList<LinkMatch>()
        var index = 0
        var rewindIndex = 0
        while (index < input.length) {
            let c = input.runeAt(index)
            if (c == r':') {
                if (let Some(s) <- urlScanner) {
                    if (let Some(linkMatch) <- s.scan(input, index, rewindIndex)) {
                        matches.add(linkMatch)
                        index = linkMatch.endIndex
                        rewindIndex = index
                        continue
                    }
                }
            } else if (c == r'@') {
                if (let Some(s) <- emailScanner) {
                    if (let Some(linkMatch) <- s.scan(input, index, rewindIndex)) {
                        matches.add(linkMatch)
                        index = linkMatch.endIndex
                        rewindIndex = index
                        continue
                    }
                }
            } else if (c == r'w') {
                if (let Some(s) <- wwwScanner) {
                    if (let Some(linkMatch) <- s.scan(input, index, rewindIndex)) {
                        matches.add(linkMatch)
                        index = linkMatch.endIndex
                        rewindIndex = index
                        continue
                    }
                }
            }
            index++
        }
        return matches
    }
}
