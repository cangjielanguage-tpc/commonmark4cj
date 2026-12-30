package commonmark4cj.commonmark

class InlineParserImpl <: InlineParser & InlineParserState {
    private var specialCharacters: BitSet
    private var delimiterProcessors: HashMap<Rune, DelimiterProcessor>
    private var emphasisProcessors: HashMap<Rune, EmphasisDelimiterProcessor> = HashMap<Rune, EmphasisDelimiterProcessor>()
    private var delimiterProcessorArr: Array<?DelimiterProcessor> = Array<?DelimiterProcessor>(128, repeat: None)
    private var emphasisProcessorArr: Array<?EmphasisDelimiterProcessor> = Array<?EmphasisDelimiterProcessor>(128, repeat: None)
    private let hasCustomOpenClose: Bool
    private var context: InlineParserContext
    private let inlineContentParserFactories: ArrayList<InlineContentParserFactory>
    private let linkProcessors: ArrayList<LinkProcessor>
    private let linkMarkers: BitSet
    private let delimiterOpenCloseProcessor: ?DelimiterOpenCloseProcessor

    /**
     * Maximum inline nesting depth; when not Int.Max, nesting depth is tracked on nodes/brackets.
     */
    private let maxInlineNesting: Int

    /** Whether {@link InlineParserImpl.maxInlineNesting} is in effect, i.e. nesting depth is tracked. */
    private let limitInlineNesting: Bool

    private let inlineParsers: HashMap<Rune, ArrayList<(InlineContentParserFactory, InlineContentParser)>> = HashMap()
    private var scanner: Scanner = unsafe { zeroValue() }
    private var includeSourceSpans: Bool = false
    private var trailingSpaces: Int = 0
    private var allCoreInlineParsers: Bool = false
    private var coreBackslash: ?BackslashInlineParser = None
    private var coreBackticks: ?BackticksInlineParser = None
    private var coreEntity: ?EntityInlineParser = None
    private var coreAutolink: ?AutolinkInlineParser = None
    private var coreHtml: ?HtmlInlineParser = None

    /**
     * Top delimiter (emphasis, strong emphasis or custom emphasis). (Brackets are on a separate stack, different
     * from the algorithm described in the spec.)
     */
    private var lastDelimiter: ?Delimiter = None

    /**
     * Top opening bracket (<code>[</code> or <code>![)</code>).
     */
    private var lastBracket: ?Bracket = None

    public init(context: InlineParserContext) {
        let ctx = (context as InlineParserContextImpl).getOrThrow()
        ctx.calc()
        let calc = ctx.ctxCalc.getOrThrow()
        this.context = context
        this.inlineContentParserFactories = calc.inlineContentParserFactories
        this.delimiterProcessors = calc.delimiterProcessors
        for ((ch, dp) in this.delimiterProcessors) {
            let code = Int64(UInt32(ch))
            if (code < 128) {
                this.delimiterProcessorArr[code] = Some(dp)
            }
            if (let Some(ep) <- (dp as EmphasisDelimiterProcessor)) {
                this.emphasisProcessors.add(ch, ep)
                if (code < 128) {
                    this.emphasisProcessorArr[code] = Some(ep)
                }
            }
        }
        this.hasCustomOpenClose = context.getDelimiterOpenCloseProcessor().isSome()
        this.linkProcessors = calc.linkProcessors
        this.linkMarkers = calc.linkMarkers
        this.specialCharacters = calc.specialCharacters
        this.delimiterOpenCloseProcessor = context.getDelimiterOpenCloseProcessor()
        this.maxInlineNesting = context.getMaxInlineNesting()
        this.limitInlineNesting = maxInlineNesting != Int.Max
    }

    @Frozen
    private func createInlineContentParsers(): Unit {
        if (inlineParsers.size == 0) {
            var coreOnly = true
            for (factory in inlineContentParserFactories) {
                if (!(factory is BackticksInlineParserFactory || factory is EntityInlineParserFactory ||
                    factory is AutolinkInlineParserFactory || factory is BackslashInlineParserFactory ||
                    factory is HtmlInlineParserFactory)) {
                    coreOnly = false
                }
                let parser = factory.create()
                match (parser) {
                    case p: BackslashInlineParser => coreBackslash = Some(p)
                    case p: BackticksInlineParser => coreBackticks = Some(p)
                    case p: EntityInlineParser => coreEntity = Some(p)
                    case p: AutolinkInlineParser => coreAutolink = Some(p)
                    case p: HtmlInlineParser => coreHtml = Some(p)
                    case _ => ()
                }
                for (c in factory.getTriggerCharacters()) {
                    let arr = inlineParsers.get(c) ??
                        {
                        =>
                        let arr = ArrayList<(InlineContentParserFactory, InlineContentParser)>()
                        inlineParsers.add(c, arr)
                        arr
                    }()
                    arr.add((factory, parser))
                }
            }
            allCoreInlineParsers = coreOnly
        } else if (allCoreInlineParsers) {
            if (let Some(p) <- coreBackticks) {
                p.resetState()
            }
            if (let Some(p) <- coreHtml) {
                p.resetState()
            }
        } else {
            for ((_, arr) in inlineParsers) {
                for (i in 0..arr.size) {
                    let (f, _) = arr[i]
                    arr[i] = (f, f.create())
                }
            }
        }
    }

    public func getScanner(): Scanner {
        return scanner
    }

    @Frozen
    public func parse(lines: SourceLines, block: Node): Unit {
        reset(lines)
        while (parseInlineInto(block)) {
        }

        processDelimiters(Option<Delimiter>.None)
        mergeChildTextNodes(block)
    }

    func reset(lines: SourceLines): Unit {
        this.scanner = Scanner.of(lines)
        this.includeSourceSpans = lines.hasSourceSpans()
        this.trailingSpaces = 0
        this.lastDelimiter = None
        this.lastBracket = None
        this.createInlineContentParsers()
    }

    private func text(sourceLines: SourceLines): Text {
        let text = Text(sourceLines.getContent())
        if (includeSourceSpans) {
            text.setSourceSpans(sourceLines.getSourceSpans())
        }
        return text
    }

    @Frozen
    private func textFromRange(start: SourcePosition, end: SourcePosition): Text {
        if (includeSourceSpans) {
            return text(scanner.getSource(start, end))
        }
        return Text(scanner.getSourceContent(start, end))
    }

    /**
     * Parse the next inline element in subject, advancing input index and appending the resulting
     * node(s) directly to the block. Returns false at end of input.
     */
    @Frozen
    private func parseInlineInto(block: Node): Bool {
        let b: Byte = scanner.peek()

        if (b == b'[') {
            block.appendChild(parseOpenBracket())
            return true
        }
        if (b == b']') {
            block.appendChild(parseCloseBracket())
            return true
        }
        if (b == b'\n') {
            block.appendChild(parseLineBreak())
            return true
        }
        if (b == b'\0') {
            return false
        }

        let hasLinkMarker = if (b < 128) {
            linkMarkers.get(b)
        } else {
            linkMarkers.get(scanner)
        }
        if (hasLinkMarker) {
            let savedLine = scanner.lineIndex
            let savedIndex = scanner.index
            if (parseLinkMarkerInto(block)) {
                return true
            }
            // Reset and try other things (e.g. inline parsers below)
            scanner.restore(savedLine, savedIndex)
        }

        // No inline parser, delimiter or other special handling.
        let isSpecial = if (b < 128) {
            specialCharacters.get(b)
        } else {
            specialCharacters.get(scanner)
        }
        if (!isSpecial) {
            block.appendChild(parseText())
            return true
        }
        let c: Rune = scanner.peekRune()
        let savedLine = scanner.lineIndex
        let savedIndex = scanner.index

        if (allCoreInlineParsers) {
            let parsed: ?ParsedInlineImpl = if (b == b'\\') {
                coreBackslash.getOrThrow().tryParseFast(this)
            } else if (b == b'`') {
                coreBackticks.getOrThrow().tryParseFast(this)
            } else if (b == b'&') {
                coreEntity.getOrThrow().tryParseFast(this)
            } else if (b == b'<') {
                let r = coreAutolink.getOrThrow().tryParseFast(this)
                if (r.isSome()) {
                    r
                } else {
                    scanner.restore(savedLine, savedIndex)
                    coreHtml.getOrThrow().tryParseFast(this)
                }
            } else {
                Option<ParsedInlineImpl>.None
            }
            if (let Some(parsedInlineImpl) <- parsed) {
                let node = parsedInlineImpl.getNode()
                let endPos = parsedInlineImpl.getPosition()
                scanner.restore(endPos.lineIndex, endPos.index)
                if (includeSourceSpans && node.getSourceSpans().isEmpty()) {
                    node.setSourceSpans(
                        scanner.getSource(SourcePosition(savedLine, savedIndex), scanner.position()).getSourceSpans())
                }
                block.appendChild(node)
                return true
            } else {
                scanner.restore(savedLine, savedIndex)
            }
        } else {
            let inlineParsers = this.inlineParsers.get(c)
            if (let Some(inlineParsers) <- inlineParsers) {
                for ((_, inlineParser) in inlineParsers) {
                    let parsedInline = inlineParser.tryParse(this)
                    if (let Some(parsedInlineImpl) <- (parsedInline as ParsedInlineImpl)) {
                        let node = parsedInlineImpl.getNode()
                        let endPos = parsedInlineImpl.getPosition()
                        scanner.restore(endPos.lineIndex, endPos.index)
                        if (includeSourceSpans && node.getSourceSpans().isEmpty()) {
                            node.setSourceSpans(
                                scanner.getSource(SourcePosition(savedLine, savedIndex), scanner.position()).getSourceSpans())
                        }
                        block.appendChild(node)
                        return true
                    } else {
                        scanner.restore(savedLine, savedIndex)
                    }
                }
            }
        }

        let code = Int64(UInt32(c))
        if (!hasCustomOpenClose) {
            let emphasis: ?EmphasisDelimiterProcessor = if (code < 128) {
                emphasisProcessorArr[code]
            } else {
                emphasisProcessors.get(c)
            }
            if (let Some(em) <- emphasis) {
                if (parseDelimitersIntoFast(block, em, c)) {
                    return true
                }
            } else {
                let delimiterProcessor: ?DelimiterProcessor = if (code < 128) {
                    delimiterProcessorArr[code]
                } else {
                    delimiterProcessors.get(c)
                }
                if (let Some(delimiterProcessor) <- delimiterProcessor) {
                    if (parseDelimitersInto(block, delimiterProcessor, c)) {
                        return true
                    }
                }
            }
        } else {
            let delimiterProcessor: ?DelimiterProcessor = if (code < 128) {
                delimiterProcessorArr[code]
            } else {
                delimiterProcessors.get(c)
            }
            if (let Some(delimiterProcessor) <- delimiterProcessor) {
                if (parseDelimitersInto(block, delimiterProcessor, c)) {
                    return true
                }
            }
        }

        // If we get here, even for a special/delimiter character, we will just treat it as text.
        block.appendChild(parseText())
        return true
    }

    /**
     * Attempt to parse delimiters like emphasis, strong emphasis or custom delimiters.
     */
    @Frozen
    private func parseDelimitersInto(block: Node, delimiterProcessor: DelimiterProcessor, delimiterChar: Rune): Bool {
        let res: DelimiterData = scanDelimiters(delimiterProcessor, delimiterChar) ?? return false

        let characters = res.characters

        // Add entry to stack for this opener
        let delimiter = Delimiter(characters, delimiterChar, res.canOpen, res.canClose, lastDelimiter)
        lastDelimiter = delimiter
        if (let Some(prev) <- delimiter.previous) {
            prev.next = lastDelimiter
        }

        for (t in characters) {
            block.appendChild(t)
        }
        return true
    }

    @Frozen
    private func parseDelimitersIntoFast(block: Node, processor: EmphasisDelimiterProcessor, delimiterChar: Rune): Bool {
        let res: DelimiterData = scanDelimitersFast(delimiterChar) ?? return false
        let characters = res.characters
        let delimiter = Delimiter(characters, delimiterChar, res.canOpen, res.canClose, lastDelimiter)
        lastDelimiter = delimiter
        if (let Some(prev) <- delimiter.previous) {
            prev.next = lastDelimiter
        }
        for (t in characters) {
            block.appendChild(t)
        }
        return true
    }

    @Frozen
    private func scanDelimitersFast(delimiterChar: Rune): ?DelimiterData {
        let before = scanner.peekPreviousCodePoint()
        let start = scanner.position()

        let delimiterCount = scanner.matchMultipleRune(delimiterChar)
        if (delimiterCount < 1) {
            scanner.setPosition(start)
            return None
        }

        let delimiters = ArrayList<Text>()
        scanner.setPosition(start)
        var positionBefore = start
        if (delimiterChar.isAscii()) {
            let db = UInt8(UInt32(delimiterChar))
            while (scanner.next(db)) {
                delimiters.add(textFromRange(positionBefore, scanner.position()))
                positionBefore = scanner.position()
            }
        } else {
            while (scanner.nextRune(delimiterChar)) {
                delimiters.add(textFromRange(positionBefore, scanner.position()))
                positionBefore = scanner.position()
            }
        }

        let after = scanner.peekCodePoint()
        let (canOpen, canClose) = defaultDelimiterOpenCloseCore(delimiterChar, before, after)
        return DelimiterData(delimiters, canOpen, canClose)
    }

    /**
     * Add open bracket to delimiter stack and add a text node to block's children.
     */
    private func parseOpenBracket(): Node {
        let start = scanner.position()
        scanner.next()
        let contentPosition = scanner.position()

        let node: Text = textFromRange(start, contentPosition)

        // Add entry to stack for this opener
        addBracket(Bracket.link(node, start, contentPosition, lastBracket, lastDelimiter))

        return node
    }

    /**
     * If next character is {@code [}, add a bracket to the stack.
     * Otherwise, return null.
     */
    @Frozen
    private func parseLinkMarkerInto(block: Node): Bool {
        var markerPosition = scanner.position()
        scanner.next()
        var bracketPosition = scanner.position()
        if (scanner.next('[')) {
            var contentPosition = scanner.position()
            var bangNode = textFromRange(markerPosition, bracketPosition)
            var bracketNode = textFromRange(bracketPosition, contentPosition)

            // Add entry to stack for this opener
            addBracket(
                Bracket.withMarker(bangNode, markerPosition, bracketNode, bracketPosition, contentPosition, lastBracket,
                    lastDelimiter))
            block.appendChild(bangNode)
            block.appendChild(bracketNode)
            return true
        } else {
            return false
        }
    }

    /*
     * Try to match close bracket against an opening in the delimiter stack. Return either a link or image, or a
     * plain [ character. If there is a matching delimiter, remove it from the delimiter stack.
     */
    private func parseCloseBracket(): Node {
        let beforeClose = scanner.position()
        scanner.next()
        let afterClose = scanner.position()

        // Get previous `[` or `![`
        // No matching opener, just return a literal.
        let opener: Bracket = lastBracket ?? return textFromRange(beforeClose, afterClose)

        if (!opener.allowed) {
            // Matching opener but it's not allowed, just return a literal.
            removeLastBracket()
            return textFromRange(beforeClose, afterClose)
        }
        var linkOrImage = parseLinkOrImage(opener, beforeClose)
        if (let Some(linkOrImage) <- linkOrImage) {
            return linkOrImage
        }
        scanner.setPosition(afterClose)

        // Nothing parsed, just parse the bracket as text and continue
        removeLastBracket()
        return textFromRange(beforeClose, afterClose)
    }

    private func parseLinkOrImage(opener: Bracket, beforeClose: SourcePosition): ?Node {
        var linkInfo = parseLinkInfo(opener, beforeClose) ?? return None
        var processorStartPosition = scanner.position()

        for (linkProcessor in linkProcessors) {
            let result: LinkResultImpl = match (linkProcessor.process(linkInfo, scanner, context)) {
                case Some(v: LinkResultImpl) => v
                case _ =>
                    // Reset position in case the processor used the scanner, and it didn't work out.
                    scanner.setPosition(processorStartPosition)
                    continue
            }

            var node = result.getNode()
            var position = result.getPosition()
            var includeMarker = result.isIncludeMarker()

            match (result.getType()) {
                case WRAP =>
                    scanner.setPosition(position)
                    return wrapBracket(opener, node, includeMarker)
                case REPLACE =>
                    scanner.setPosition(position)
                    return replaceBracket(opener, node, includeMarker)
            }
        }

        return None
    }

    private func parseLinkInfo(opener: Bracket, beforeClose: SourcePosition): ?LinkInfo {
        // Check to see if we have a link (or image, with a ! in front). The different types:
        // - Inline:       `[foo](/uri)` or with optional title `[foo](/uri "title")`
        // - Reference links
        //   - Full:      `[foo][bar]` (foo is the text and bar is the label that needs to match a reference)
        //   - Collapsed: `[foo][]`    (foo is both the text and label)
        //   - Shortcut:  `[foo]`      (foo is both the text and label)

        // Starting position is after the closing `]`
        let afterClose = scanner.position()

        // Maybe an inline link/image
        var destinationTitle = parseInlineDestinationTitle(scanner)
        if (let Some(destinationTitle) <- destinationTitle) {
            return LinkInfoImpl(opener.markerNode, opener.bracketNode, opener.contentPosition, beforeClose, None,
                destinationTitle.destination, destinationTitle.title, afterClose)
        }
        // Not an inline link/image, rewind back to after `]`.
        scanner.setPosition(afterClose)

        // Maybe a reference link/image like `[foo][bar]`, `[foo][]` or `[foo]`.
        // Note that even `[foo](` could be a valid link if foo is a reference, which is why we try this even if the `(`
        // failed to be parsed as an inline link/image before.

        // See if there's a link label like `[bar]` or `[]`
        let label = parseLinkLabel(scanner)
        if (label.isNone()) {
            // No label, rewind back
            scanner.setPosition(afterClose)
        }
        var textIsReference = label?.isEmpty() ?? true
        if (opener.bracketAfter && textIsReference && opener.markerNode == None) {
            // In case of shortcut or collapsed links, the text is used as the reference. But the reference is not allowed to
            // contain an unescaped bracket, so if that's the case we don't need to continue. This is an optimization.
            return None
        }

        return LinkInfoImpl(opener.markerNode, opener.bracketNode, opener.contentPosition, beforeClose, label, None,
            None, afterClose)
    }

    private func wrapBracket(opener: Bracket, wrapperNode: Node, includeMarker: Bool): ?Node {
        // Wrapping this content would nest it one level deeper. Images can contain images, so
        // without a limit "![".repeat(n) + "x" + "](u)".repeat(n) nests arbitrarily deep, same as
        // for delimiters. Bail out before changing anything; the caller then treats the brackets as
        // plain text.
        if (limitInlineNesting && opener.contentNestingDepth >= maxInlineNesting) {
            return None
        }

        // Add all nodes between the opening bracket and now (closing bracket) as child nodes of the link
        var n: ?Node = opener.bracketNode.getNext()
        while (let Some(n1) <- n) {
            n = n1.getNext()
            wrapperNode.appendChild(n1)
        }

        if (includeSourceSpans) {
            var startPosition = if (includeMarker && opener.markerPosition.isSome()) {
                opener.markerPosition
            } else {
                opener.bracketPosition
            }
            wrapperNode.setSourceSpans(
                scanner.getSource(startPosition.getOrThrow(), scanner.position()).getSourceSpans())
        }

        // Process delimiters such as emphasis inside link/image
        processDelimiters(opener.previousDelimiter)
        mergeChildTextNodes(wrapperNode)
        // We don't need the corresponding text node anymore, we turned it into a link/image node
        if (includeMarker && opener.markerNode.isSome()) {
            opener.markerNode?.unlink()
        }
        opener.bracketNode.unlink()
        removeLastBracket()

        // Record the depth after removing the bracket, so that it counts towards the content of the
        // enclosing bracket (if any) instead of this one. Note that processDelimiters above may have
        // nested the content further, which contentNestingDepth includes by now.
        recordNestingDepth(wrapperNode, opener.contentNestingDepth + 1)

        // Links within links are not allowed. We found this link, so there can be no other link around it.
        if (opener.markerNode.isNone()) {
            disallowPreviousLinks()
        }

        return wrapperNode
    }

    // Links within links are not allowed. We found a link, so there can be no other link around it.
    // Disallowed brackets will still get matched, but will not result in a link.
    private func disallowPreviousLinks(): Unit {
        var bracket = lastBracket
        while (let Some(_bracket) <- bracket) {
            if (_bracket.markerNode.isNone()) {
                _bracket.allowed = false
            }
            bracket = _bracket.previous
        }
    }

    private func replaceBracket(opener: Bracket, node: Node, includeMarker: Bool): Node {
        // Remove delimiters (but keep text nodes)
        while (lastDelimiter.isSome() && lastDelimiter != opener.previousDelimiter) {
            removeDelimiterKeepNode(lastDelimiter.getOrThrow())
        }

        if (includeSourceSpans) {
            var startPosition = if (includeMarker && opener.markerPosition.isSome()) {
                opener.markerPosition
            } else {
                opener.bracketPosition
            }
            node.setSourceSpans(scanner.getSource(startPosition.getOrThrow(), scanner.position()).getSourceSpans())
        }

        removeLastBracket()

        // Remove nodes that we added since the opener, because we're replacing them
        var n: ?Node = if (includeMarker && opener.markerNode.isSome()) {
            opener.markerNode ?? None
        } else {
            opener.bracketNode
        }
        while (let Some(_n) <- n) {
            var next = _n.getNext()
            _n.unlink()
            n = next
        }

        // Record the depth after removing the bracket, so that it counts towards the content of the
        // enclosing bracket (if any) instead of this one. The replacement node typically has no
        // children (e.g. a footnote reference), but a LinkProcessor is free to attach some, so
        // measure them.
        recordNestingDepth(node, nestingDepthOfSiblings(node.getFirstChild(), None) + 1)

        // Links within links are not allowed. We found this link, so there can be no other links
        // around it. Note that this makes any syntax like `[foo]` behave the same as built-in
        // links, which is probably a good default (it works for footnotes). It might be useful for
        // a `LinkProcessor` to be able to specify the behavior; something we could add to
        // `LinkResult` in the future if requested.
        if (opener.markerNode.isNone() || !includeMarker) {
            disallowPreviousLinks()
        }

        return node
    }

    private func addBracket(bracket: Bracket): Unit {
        if (let Some(lastBracket) <- lastBracket) {
            lastBracket.bracketAfter = true
        }
        lastBracket = bracket
    }

    private func removeLastBracket(): Unit {
        let bracket: ?Bracket = lastBracket
        lastBracket = lastBracket?.previous ?? None
        // Whatever was nested inside this bracket is now content of the enclosing bracket, either
        // as the child nodes of the link/image this bracket formed, or (if it didn't form one, for
        // example because the nesting limit was hit) as the nodes that were between the brackets.
        // Propagating the depth here on every pop is essential: without it a bracket that was
        // rejected by the nesting limit would leave its parent's depth at 0, and the limit could
        // be bypassed.
        if (let Some(popped) <- bracket && let Some(parent) <- lastBracket &&
            popped.contentNestingDepth > parent.contentNestingDepth) {
            parent.contentNestingDepth = popped.contentNestingDepth
        }
    }

    /**
     * Try to parse the destination and an optional title for an inline link/image.
     */
    private static func parseInlineDestinationTitle(scanner: Scanner): ?DestinationTitle {
        if (!scanner.next('(')) {
            return None
        }

        scanner.whitespace()
        let dest = parseLinkDestination(scanner) ?? return None

        var title: ?String = None
        let whitespace: Int = scanner.whitespace()
        // title needs a whitespace before
        if (whitespace >= 1) {
            title = parseLinkTitle(scanner)
            scanner.whitespace()
        }
        if (!scanner.next(')')) {
            // Don't have a closing `)`, so it's not a destination and title.
            // Note that something like `[foo](` could still be valid later, `(` will just be text.
            return None
        }
        return DestinationTitle(dest, title)
    }

    /**
     * Attempt to parse link destination, returning the string or null if no match.
     */
    private static func parseLinkDestination(scanner: Scanner): ?String {
        let delimiter: Byte = scanner.peek()
        let start: SourcePosition = scanner.position()
        if (!LinkScanner.scanLinkDestination(scanner)) {
            return None
        }

        var dest: String = if (delimiter == b'<') {
            // chop off surrounding <..>:
            let rawDestination = scanner.getSourceContent(start, scanner.position())
            rawDestination[1..rawDestination.size - 1]
        } else {
            scanner.getSourceContent(start, scanner.position())
        }

        return Escaping.unescapeString(dest)
    }

    /**
     * Attempt to parse link titleStr (sans quotes), returning the string or null if no match.
     */
    private static func parseLinkTitle(scanner: Scanner): ?String {
        let start = scanner.position()
        if (!LinkScanner.scanLinkTitle(scanner)) {
            return None
        }

        // chop off ', " or parens
        let rawTitle = scanner.getSourceContent(start, scanner.position())
        let title = rawTitle[1..rawTitle.size - 1]
        return Escaping.unescapeString(title)
    }

    /**
     * Attempt to parse a link label, returning number of characters parsed.
     */
    static func parseLinkLabel(scanner: Scanner): ?String {
        if (!scanner.next('[')) {
            return None
        }

        let start = scanner.position()
        if (!LinkScanner.scanLinkLabelContent(scanner)) {
            return None
        }
        let end = scanner.position()

        if (!scanner.next(']')) {
            return None
        }

        let content = scanner.getSourceContent(start, end)
        // spec: A link label can have at most 999 characters inside the square brackets.
        if (content.size > 999) {
            return None
        }

        return content
    }

    private func parseLineBreak(): Node {
        scanner.next()

        let hard = trailingSpaces >= 2
        trailingSpaces = 0
        if (hard) {
            return HardLineBreak()
        } else {
            return SoftLineBreak()
        }
    }

    /**
     * Parse the next character as plain text, and possibly more if the following characters are non-special.
     */
    private func parseText(): Node {
        let scanner = this.scanner
        let start = scanner.position()
        scanner.next()
        let c: Byte = scanner.skipText(specialCharacters)
        let endPosition = scanner.position()
        var content = scanner.getSourceContent(start, endPosition)

        if (c == b'\n') {
            // We parsed until the end of the line. Trim any trailing spaces and remember them (for hard line breaks).
            let bytes = unsafe { content.rawData() }
            var end = content.size
            while (end > 0 && bytes[end - 1] == b' ') {
                end--
            }
            trailingSpaces = content.size - end
            if (end != content.size) {
                content = content[..end]
            }
        } else if (c == Scanner.END) {
            // For the last line, both tabs and spaces are trimmed for some reason (checked with commonmark.js).
            let bytes = unsafe { content.rawData() }
            var end = content.size
            while (end > 0 && (bytes[end - 1] == b' ' || bytes[end - 1] == b'\t')) {
                end--
            }
            if (end != content.size) {
                content = content[..end]
            }
        }

        let text = Text(content)
        if (includeSourceSpans) {
            text.setSourceSpans(scanner.getSource(start, endPosition).getSourceSpans())
        }
        return text
    }

    /**
     * Scan a sequence of characters with code delimiterChar, and return information about the number of delimiters
     * and whether they are positioned such that they can open and/or close emphasis or strong emphasis.
     *
     * @return information about delimiter run, or {@code null}
     */
    private func scanDelimiters(delimiterProcessor: DelimiterProcessor, delimiterChar: Rune): ?DelimiterData {
        let before = scanner.peekPreviousCodePoint()
        let start = scanner.position()

        // Quick check to see if we have enough delimiters.
        let delimiterCount = scanner.matchMultipleRune(delimiterChar)
        if (delimiterCount < delimiterProcessor.getMinLength()) {
            scanner.setPosition(start)
            return None
        }

        // We do have enough, extract a text node for each delimiter character.
        let delimiters = ArrayList<Text>()
        scanner.setPosition(start)
        var positionBefore = start
        while (scanner.nextRune(delimiterChar)) {
            delimiters.add(textFromRange(positionBefore, scanner.position()))
            positionBefore = scanner.position()
        }
        // let delimiterNodeOld = text(scanner.getSource(start, positionBefore))

        let after = scanner.peekCodePoint()

        let canOpen: Bool
        let canClose: Bool
        if (let Some(processor) <- delimiterOpenCloseProcessor) {
            let openCloseContext = DelimiterOpenCloseContext(
                delimiterChar,
                delimiterCount,
                before,
                after,
                delimiterProcessor
            )
            let result = processor(openCloseContext) ?? openCloseContext.defaultResult()
            canOpen = result.canOpen()
            canClose = result.canClose()
        } else {
            (canOpen, canClose) = defaultDelimiterOpenClose(
                delimiterChar,
                before,
                after,
                delimiterProcessor,
                Characters.isPunctuationCodePoint,
                Characters.isWhitespaceCodePoint
            )
        }

        return DelimiterData(delimiters, canOpen, canClose)
    }

    private func processDelimiters(stackBottom: ?Delimiter): Unit {
        if (lastDelimiter.isNone()) {
            return
        }
        // Keep track of the bottom of each kind of opener to have a lower bound on search. The key
        // also distinguishes by the length of the closer run modulo 3 and whether it can open,
        // because those influence whether a particular opener is rejected by the "multiple of 3"
        // rule (see EmphasisDelimiterProcessor). Without that distinction a single rejected opener
        // would have to be rescanned by every following closer, which is quadratic.
        if (openersBottomArr.size == 0) {
            openersBottomArr = Array<?Delimiter>(768, repeat: None)
            openersBottomGen = Array<Int64>(768, repeat: 0)
        }
        openersBottomCurGen++
        let curGen = openersBottomCurGen
        var openersBottom: ?HashMap<DelimiterSearchKey, Delimiter> = None

        // find first closer above stackBottom:
        var closerOption: ?Delimiter = lastDelimiter
        while (let Some(v) <- closerOption && v.previous != stackBottom) {
            closerOption = v.previous
        }
        // move forward, looking for closers, and handling each
        while (let Some(closer) <- closerOption) {
            let delimiterChar: Rune = closer.delimiterChar

            let code = Int64(UInt32(delimiterChar))
            var delimiterProcessor: ?DelimiterProcessor = if (code < 128) {
                delimiterProcessorArr[code]
            } else {
                delimiterProcessors.get(delimiterChar)
            }
            let emphasisProcessor: ?EmphasisDelimiterProcessor = if (!hasCustomOpenClose) {
                if (code < 128) {
                    emphasisProcessorArr[code]
                } else {
                    emphasisProcessors.get(delimiterChar)
                }
            } else {
                Option<EmphasisDelimiterProcessor>.None
            }
            if (!closer.canClose() || delimiterProcessor.isNone()) {
                closerOption = closer.next
                continue
            }

            let caseNumber = closer.getOriginalLength() % 3 + (if (closer.canOpen()) {
                3
            } else {
                0
            })
            let arrIndex = if (code < 128) {
                code * 6 + caseNumber
            } else {
                -1
            }
            let openerBottom: ?Delimiter = if (arrIndex >= 0) {
                if (openersBottomGen[arrIndex] == curGen) {
                    openersBottomArr[arrIndex]
                } else {
                    None
                }
            } else if (let Some(map) <- openersBottom) {
                map.get(DelimiterSearchKey(delimiterChar, caseNumber))
            } else {
                None
            }

            let openingDelimiterChar: Rune = if (emphasisProcessor.isSome()) {
                delimiterChar
            } else {
                delimiterProcessor.getOrThrow().getOpeningCharacter()
            }

            // Found delimiter closer. Now look back for first matching opener.
            var usedDelims: Int64 = 0
            var openerFound: Bool = false
            var createdNode: ?Node = None
            var matchDepth: Int = 0
            // The depth of the content is monotonically non-decreasing as opener moves further
            // back (the range it would wrap only grows), so instead of rescanning that ever-growing
            // range from scratch for every candidate we extend a running maximum, scanning each
            // newly-exposed segment once.
            var scanBoundary: Text = closer.getCloser()
            var contentDepth: Int = 0
            var openerOption: ?Delimiter = closer.previous
            while (let Some(opener) <- openerOption && stackBottom != opener &&
                    (openerBottom.isNone() || openerBottom.getOrThrow() != opener)) {
                if (limitInlineNesting) {
                    let segmentDepth = nestingDepthOfSiblings(opener.getOpener().getNext(), scanBoundary)
                    if (segmentDepth > contentDepth) {
                        contentDepth = segmentDepth
                    }
                    scanBoundary = opener.getOpener()
                    if (contentDepth >= maxInlineNesting) {
                        // Because the depth only grows as we move further back, no opener can
                        // match anymore.
                        break
                    }
                }
                if (opener.canOpen() && opener.delimiterChar == openingDelimiterChar) {
                    if (let Some(ep) <- emphasisProcessor) {
                        usedDelims = ep.processFast(opener, closer, includeSourceSpans)
                    } else {
                        usedDelims = delimiterProcessor.getOrThrow().process(opener, closer)
                    }
                    if (usedDelims > 0) {
                        openerFound = true
                        matchDepth = contentDepth + 1
                        // The node process() just created is inserted right after the opener's
                        // innermost remaining character; grab it now, before the character removal
                        // below unlinks that very character.
                        createdNode = opener.getOpener().getNext()
                        break
                    }
                }
                openerOption = opener.previous
            }

            if (!openerFound) {
                // Set lower bound for future searches for openers.
                if (let Some(previous) <- closer.previous) {
                    if (arrIndex >= 0) {
                        openersBottomArr[arrIndex] = Some<Delimiter>(previous)
                        openersBottomGen[arrIndex] = curGen
                    } else if (let Some(map) <- openersBottom) {
                        map.add(DelimiterSearchKey(delimiterChar, caseNumber), previous)
                    } else {
                        let map = HashMap<DelimiterSearchKey, Delimiter>()
                        map.add(DelimiterSearchKey(delimiterChar, caseNumber), previous)
                        openersBottom = Some<HashMap<DelimiterSearchKey, Delimiter>>(map)
                    }
                }
                if (!closer.canOpen()) {
                    // We can remove a closer that can't be an opener,
                    // once we've seen there's no matching opener:
                    removeDelimiterKeepNode(closer)
                }
                closerOption = closer.next
                continue
            }

            let opener = openerOption.getOrThrow()

            // Remove number of used delimiters nodes.
            for (_ in 0..usedDelims) {
                let delimiter = opener.characters.remove(at: opener.characters.size - 1)
                delimiter.unlink()
            }
            for (_ in 0..usedDelims) {
                let delimiter = closer.characters.remove(at: 0)
                delimiter.unlink()
            }

            removeDelimitersBetween(opener, closer)

            if (let Some(node) <- createdNode) {
                recordNestingDepth(node, matchDepth)
            }

            // No delimiter characters left to process, so we can remove delimiter and the now empty node.
            if (opener.getLength() == 0) {
                removeDelimiterAndNodes(opener)
            }

            if (closer.getLength() == 0) {
                let next = closer.next
                removeDelimiterAndNodes(closer)
                closerOption = next
            }
        }

        // remove all delimiters
        while (lastDelimiter.isSome() && lastDelimiter != stackBottom) {
            removeDelimiterKeepNode(lastDelimiter.getOrThrow())
        }
    }

    /**
     * Remember how deeply nested a node we just created is, so that anything wrapping it later sees
     * the depth it contributes: an enclosing delimiter pair looks it up via
     * {@link #nestingDepthOfSiblings}, an enclosing bracket via the running maximum on
     * {@link Bracket#contentNestingDepth}.
     */
    private func recordNestingDepth(node: Node, depth: Int): Unit {
        if (!limitInlineNesting) {
            return
        }
        node.nestingDepth = depth
        if (let Some(bracket) <- lastBracket) {
            if (depth > bracket.contentNestingDepth) {
                bracket.contentNestingDepth = depth
            }
        }
    }

    // The deepest recorded nesting depth among the siblings starting at first, up to (excluding)
    // end. Only these direct siblings are inspected; each recorded depth already accounts for its
    // own subtree.
    private func nestingDepthOfSiblings(first: ?Node, end: ?Node): Int {
        var depth: Int = 0
        var node = first
        while (let Some(n) <- node) {
            if (let Some(e) <- end) {
                if (n == e) {
                    break
                }
            }
            if (n.nestingDepth > depth) {
                depth = n.nestingDepth
            }
            node = n.getNext()
        }
        return depth
    }

    private func removeDelimitersBetween(opener: Delimiter, closer: Delimiter): Unit {
        var delimiter: ?Delimiter = closer.previous
        while (let Some(v) <- delimiter && v != opener) { /*cjlint-ignore !G.EXP.03 */
            delimiter = v.previous
            removeDelimiterKeepNode(v)
        }
    }

    /**
     * Remove the delimiter and the corresponding text node. For used delimiters, e.g. `*` in `*foo*`.
     */
    private func removeDelimiterAndNodes(delim: Delimiter): Unit {
        removeDelimiter(delim)
    }

    /**
     * Remove the delimiter but keep the corresponding node as text. For unused delimiters such as `_` in `foo_bar`.
     */
    private func removeDelimiterKeepNode(delim: Delimiter): Unit {
        removeDelimiter(delim)
    }

    private func removeDelimiter(delim: Delimiter): Unit {
        if (let Some(prev) <- delim.previous) {
            prev.next = delim.next
        }
        if (let Some(next) <- delim.next) {
            next.previous = delim.previous
        } else {
            // top of stack
            lastDelimiter = delim.previous
        }
    }

    private var mergeParents: ArrayList<Node> = ArrayList<Node>()

    // openersBottom 的 ASCII 快速路径：用 (字符码 * 6 + caseNumber) 索引，配合 generation 标记避免每次清零。
    private var openersBottomArr: Array<?Delimiter> = Array<?Delimiter>(0, repeat: None)
    private var openersBottomGen: Array<Int64> = Array<Int64>(0, repeat: 0)
    private var openersBottomCurGen: Int64 = 0

    private func mergeChildTextNodes(node: Node): Unit {
        // No children, no need for merging
        let firstOpt = node.getFirstChild()
        if (firstOpt.isNone()) {
            return
        }
        let first = firstOpt.getOrThrow()
        if (!first.getFirstChild().isSome() && node.getLastChild().getOrThrow() == first) {
            return
        }

        // Merge adjacent text nodes among the children of `node` and, iteratively, of all its
        // descendants. An explicit stack is used rather than recursion so that deeply nested
        // inline content (e.g. thousands of nested images or emphasis) cannot overflow the call
        // stack, and so that each node is visited a constant number of times.
        let parents = mergeParents
        if (!parents.isEmpty()) {
            parents.clear()
        }
        parents.add(node)
        while (!parents.isEmpty()) {
            mergeTextNodesInclusive(parents.remove(at: parents.size - 1), parents)
        }
    }

    private func mergeTextNodesInclusive(parent: Node, parents: ArrayList<Node>): Unit {
        var first: ?Text = None
        var last: ?Text = None
        var length: Int64 = 0

        var nodeOption: ?Node = parent.getFirstChild()
        let toNode: ?Node = parent.getLastChild()
        while (let Some(node) <- nodeOption) {
            if (node.getFastKind() == 1) {
                if (let Some(text: Text) <- nodeOption) {
                    if (first.isNone()) {
                        first = text
                    }
                    length += text.getLiteral().size
                    last = text
                }
            } else {
                mergeIfNeeded(first, last, length)
                first = Option<Text>.None
                last = Option<Text>.None
                length = 0

                // Defer this child's own children to the outer loop instead of recursing.
                if (node.getFirstChild().isSome()) {
                    parents.add(node)
                }
            }
            if (toNode == node) {
                break
            }
            nodeOption = node.getNext()
        }

        mergeIfNeeded(first, last, length)
    }

    private func mergeIfNeeded(first: ?Text, last: ?Text, textLength: Int64): Unit {
        if (let Some(first) <- first && let Some(last) <- last && first != last) { /*cjlint-ignore !G.EXP.03 */
            var sb: StringBuilder = StringBuilder(textLength)
            sb.append(first.getLiteral())
            var sourceSpans: ?SourceSpans = None
            if (includeSourceSpans) {
                sourceSpans = SourceSpans()
                sourceSpans?.addAll(first.getSourceSpans())
            }
            var node: ?Node = first.getNext()
            let stop: ?Node = last.getNext()
            while (node != stop) {
                if (let Some(v: Text) <- node) {
                    sb.append(v.getLiteral())
                    sourceSpans?.addAll(v.getSourceSpans())
                    var unlink: Node = v
                    node = v.getNext()
                    unlink.unlink()
                }
            }
            let literal: String = sb.toString()
            first.setLiteral(literal)
            if (let Some(sourceSpans) <- sourceSpans) {
                first.setSourceSpans(sourceSpans.getSourceSpans())
            }
        }
    }
}

class DelimiterData {
    let characters: ArrayList<Text>
    let canClose: Bool
    let canOpen: Bool

    init(characters: ArrayList<Text>, canOpen: Bool, canClose: Bool) {
        this.characters = characters
        this.canOpen = canOpen
        this.canClose = canClose
    }
}

/**
 * Key for the opener lower bound in {@link InlineParserImpl.processDelimiters}: a delimiter kind,
 * plus the closer run length modulo 3 and whether the closer can open (the factors that decide
 * whether the "multiple of 3" rule rejects a matching opener).
 */
private class DelimiterSearchKey <: Hashable & Equatable<DelimiterSearchKey> {
    private let delimiterChar: Rune
    private let caseNumber: Int64

    init(delimiterChar: Rune, caseNumber: Int64) {
        this.delimiterChar = delimiterChar
        this.caseNumber = caseNumber
    }

    public func hashCode(): Int {
        return delimiterChar.hashCode() * 31 + caseNumber.hashCode()
    }

    public operator func ==(other: DelimiterSearchKey): Bool {
        return delimiterChar == other.delimiterChar && caseNumber == other.caseNumber
    }

    public operator func !=(other: DelimiterSearchKey): Bool {
        return !(this == other)
    }
}

/**
 * A destination and optional title for a link or image.
 */
class DestinationTitle {
    let destination: String
    let title: ?String

    public DestinationTitle(destination: String, title: ?String) {
        this.destination = destination
        this.title = title
    }
}
