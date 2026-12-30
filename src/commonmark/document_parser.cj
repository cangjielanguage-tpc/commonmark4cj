package commonmark4cj.commonmark

class DocumentParser <: ParserState {
    private static var CORE_FACTORY_TYPES: HashSet<NodeType> = HashSet<NodeType>(
        [
            BlockQuoteType,
            HeadingType,
            FencedCodeBlockType,
            HtmlBlockType,
            ThematicBreakType,
            ListBlockType,
            IndentedCodeBlockType
        ]
    )

    private static var NODES_TO_CORE_FACTORIES: HashMap<NodeType, BlockParserFactory> = HashMap<NodeType, BlockParserFactory>(
        [
            (BlockQuoteType, BlockQuoteParserFactory()),
            (HeadingType, HeadingParserFactory()),
            (FencedCodeBlockType, FencedCodeBlockParserFactory()),
            (HtmlBlockType, HtmlBlockParserFactory()),
            (ThematicBreakType, ThematicBreakParserFactory()),
            (ListBlockType, ListBlockParserFactory()),
            (IndentedCodeBlockType, IndentedCodeBlockParserFactory())
        ]
    )

    var line: SourceLine = SourceLine.of("", None)
    var lineContent: String = ""
    var lineBytes: Array<Byte> = Array<Byte>(0, repeat: 0)
    var lineSize: Int = 0
    /**
     * Line index (0-based)
     */
    private var lineIndex = -1

    /**
     * current index (offset) in input line (0-based)
     */
    var index: Int64 = 0

    /**
     * current column of input line (tab causes column to go to next 4-space tab stop) (0-based)
     */
    var column: Int64 = 0

    /**
     * if the current column is within a tab character (partially consumed tab)
     */
    var columnIsInTab: Bool = false

    private var needReplaceNull: Bool = true
    private var nulLineInfos: ?HashMap<Int, NulLineInfo> = None
    var nextNonSpace: Int64 = 0
    var nextNonSpaceColumn: Int64 = 0
    var indent: Int64 = 0
    var blank: Bool = false

    // 快速块解析路径：核心块解析器将 continue 结果写入这些字段，避免分配对象和接口分派
    var contMatched: Bool = false
    var contFinalize: Bool = false
    var contNewIndex: Int64 = -1
    var contNewColumn: Int64 = -1
    private var blockParserFactoryKinds: Array<Int64> = Array<Int64>(0, repeat: 0)
    private var hasCustomBlockFactories: Bool = false

    private var blockParserFactories: ArrayList<BlockParserFactory>
    private var inlineParserFactory: InlineParserFactory
    private var delimiterProcessors: ArrayList<DelimiterProcessor>
    private var documentBlockParser: DocumentBlockParser
    // private var definitions: HashMap<String, LinkReferenceDefinition> = HashMap<String, LinkReferenceDefinition>()
    private var definitions = Definitions()

    var activeOp: OpenBlockParser
    private var openBlockParsers: ArrayList<OpenBlockParser> = ArrayList()
    // LinkedHashSet to have a deterministic order
    private var allBlockParsers: ArrayList<OpenBlockParser> = ArrayList()
    // private var allBlockParsers: HashSet<AbstractBlockParser> = HashSet<AbstractBlockParser>()
    private let inlineParserContext: InlineParserContext
    private let includeSourceSpans: IncludeSourceSpans
    private let includeBlocksSourceSpans: Bool
    private let blockAndInlineSpans: Bool
    private let maxOpenBlockParsers: Int

    public init(
        blockParserFactories: ArrayList<BlockParserFactory>,
        inlineParserFactory: InlineParserFactory,
        delimiterProcessors: ArrayList<DelimiterProcessor>,
        inlineParserContext: InlineParserContext,
        includeSourceSpans: IncludeSourceSpans,
        maxOpenBlockParsers: Int
    ) {
        this.blockParserFactories = blockParserFactories
        this.inlineParserFactory = inlineParserFactory
        this.delimiterProcessors = delimiterProcessors

        this.inlineParserContext = inlineParserContext
        this.includeSourceSpans = includeSourceSpans
        this.includeBlocksSourceSpans = includeSourceSpans.need
        this.blockAndInlineSpans = includeSourceSpans == IncludeSourceSpans.BLOCKS_AND_INLINES
        this.maxOpenBlockParsers = maxOpenBlockParsers

        this.blockParserFactoryKinds = Array<Int64>(blockParserFactories.size, repeat: 0)
        for (i in 0..blockParserFactories.size) {
            let kind = DocumentParser.factoryKind(blockParserFactories[i])
            this.blockParserFactoryKinds[i] = kind
            if (kind == 0) {
                this.hasCustomBlockFactories = true
            } else if (kind >= 11) {
                this.hasCustomBlockFactories = true
            }
        }
        this.documentBlockParser = DocumentBlockParser()
        let documentOpen = OpenBlockParser.forDocument(this.documentBlockParser)
        this.activeOp = documentOpen
        openBlockParsers.add(documentOpen)
    }

    private static func factoryKind(f: BlockParserFactory): Int64 {
        match (f) {
            case _: BlockQuoteParserFactory => 1
            case _: HeadingParserFactory => 2
            case _: FencedCodeBlockParserFactory => 3
            case _: HtmlBlockParserFactory => 4
            case _: ThematicBreakParserFactory => 5
            case _: ListBlockParserFactory => 6
            case _: IndentedCodeBlockParserFactory => 7
            case _ => f.getFastStartKind()
        }
    }

    private func fastRejectCustomKind(kind: Int64): Bool {
        if (kind == 11) {
            // YAML front matter: line must start with "---".
            if (nextNonSpace + 2 >= lineSize) {
                return true
            }
            if (lineBytes[nextNonSpace] != b'-' || lineBytes[nextNonSpace + 1] != b'-' ||
                lineBytes[nextNonSpace + 2] != b'-') {
                return true
            }
            return false
        } else if (kind == 12) {
            // Alert: indent < 4, then "> [!..." or promotion marker "[!..." (with optional space after '>').
            if (indent >= Parsing.CODE_BLOCK_INDENT || nextNonSpace >= lineSize) {
                return true
            }
            let b = lineBytes[nextNonSpace]
            if (b == b'>') {
                var j = nextNonSpace + 1
                if (j < lineSize && (lineBytes[j] == b' ' || lineBytes[j] == b'\t')) {
                    j++
                }
                if (j + 1 >= lineSize || lineBytes[j] != b'[' || lineBytes[j + 1] != b'!') {
                    return true
                }
                return false
            }
            if (b == b'[') {
                if (nextNonSpace + 1 >= lineSize || lineBytes[nextNonSpace + 1] != b'!') {
                    return true
                }
                return false
            }
            return true
        } else if (kind == 13) {
            // Table separator row: first non-space char must be '|', '-' or ':'.
            if (nextNonSpace >= lineSize) {
                return true
            }
            let b = lineBytes[nextNonSpace]
            return !(b == b'|' || b == b'-' || b == b':')
        } else if (kind == 14) {
            // Footnote definition: indent < 4 and line starts with "[^".
            if (indent >= Parsing.CODE_BLOCK_INDENT || nextNonSpace + 1 >= lineSize) {
                return true
            }
            return !(lineBytes[nextNonSpace] == b'[' && lineBytes[nextNonSpace + 1] == b'^')
        }
        return false
    }

    @Frozen
    public static func getDefaultBlockParserTypes(): HashSet<NodeType> {
        return CORE_FACTORY_TYPES
    }

    public static func calculateBlockParserFactories(
        customBlockParserFactories: ArrayList<BlockParserFactory>,
        enabledBlockTypes: HashSet<NodeType>
    ): ArrayList<BlockParserFactory> {
        var list: ArrayList<BlockParserFactory> = ArrayList<BlockParserFactory>(customBlockParserFactories.size + enabledBlockTypes.size)
        // By having the custom factories come first, extensions are able to change behavior of core syntax.
        for (f in customBlockParserFactories) {
            list.add(f)
        }
        for (blockType in enabledBlockTypes) {
            list.add(NODES_TO_CORE_FACTORIES.get(blockType).getOrThrow())
        }
        return list
    }

    /**
     * The main parsing function. Returns a parsed document AST.
     */
    public func parse(input: String): Document {
        this.input = input
        this.needReplaceNull = input.indexOf(b'\0').isSome()
        lineStart = 0
        let n = input.size
        let hasCr = input.indexOf(b'\r').isSome()
        if (!hasCr) {
            var pos = 0
            while (pos < n) {
                let nlOpt = input.indexOf(b'\n', pos)
                if (nlOpt.isNone()) {
                    lineStart = n
                    parseLine(input[pos..n], pos)
                    break
                }
                let end = nlOpt.getOrThrow()
                lineStart = end + 1
                if (end == pos) {
                    parseLine("", pos)
                } else {
                    parseLine(input[pos..end], pos)
                }
                pos = end + 1
            }
        } else {
            let data = unsafe { input.rawData() }
            var pos = 0
            while (pos < n) {
                var end = pos
                while (end < n) {
                    let b = data[end]
                    if (b == b'\n' || b == b'\r') {
                        break
                    }
                    end++
                }
                if (end >= n) {
                    lineStart = n
                    parseLine(input[pos..n], pos)
                    break
                }
                let nextStart = if (data[end] == b'\r' && end + 1 < n && data[end + 1] == b'\n') {
                    end + 2
                } else {
                    end + 1
                }
                lineStart = nextStart
                parseLine(if (end == pos) { "" } else { input[pos..end] }, pos)
                pos = nextStart
            }
        }
        if (n == 0) {
            lineStart = 0
        }

        let document = finalizeAndProcess()
        document.sourceSizeHint = n
        return document
    }

    @Frozen
    public func parse(input: InputStream): Document {
        this.needReplaceNull = true
        lineStart = 0
        let reader = StringLineReader(input)
        while (let Some((line, lbs)) <- reader.readln()) {
            parseLine(line, lineStart)
            lineStart += line.size
            lineStart += lbs
        }

        return finalizeAndProcess()
    }

    public func getLine(): SourceLine {
        return line
    }

    private var input: String = "" // 所有行的内容
    private var lineStart: Int = -1
    public func getNextLine(): String {
        // parse(String) 快速路径在解析每行前把 lineStart 指向下一行起点，这里按需查找下一行行尾，
        // 保持与基线 getNextLine 相同的语义且不增加正常解析的热路径开销。
        if (lineStart < 0 || lineStart >= input.size) {
            return ""
        }
        let nextBreak = Characters.findLineBreak(input, lineStart)
        if (nextBreak >= lineStart) {
            return input[lineStart..nextBreak]
        }
        return ""
    }

    public func getIndex(): Int64 {
        return index
    }

    public func getNextNonSpaceIndex(): Int64 {
        return nextNonSpace
    }

    public func getColumn(): Int64 {
        return column
    }

    public func getIndent(): Int64 {
        return indent
    }

    public func isBlank(): Bool {
        return blank
    }

    @Frozen
    public func getActiveBlockParser(): AbstractBlockParser {
        return activeOp.blockParser
    }

    func activeOpen(): OpenBlockParser {
        return activeOp
    }

    private func setLine(ln: String, inputIndex: Int): Unit {
        lineIndex++
        index = 0
        column = 0
        columnIsInTab = false

        let content = if (needReplaceNull) {
            prepareLine(ln)
        } else {
            ln
        }
        var sourceSpan: ?SourceSpan = None
        if (includeBlocksSourceSpans) {
            sourceSpan = SourceSpan.of(lineIndex, 0, inputIndex, content.size)
        }
        this.line = SourceLine.of(content, sourceSpan)
        this.lineContent = content
        this.lineBytes = unsafe { content.rawData() }
        this.lineSize = content.size

        // Internal spans use replaced byte offsets (U+FFFD is 3 UTF-8 bytes). Record original NUL
        // positions so public spans can be mapped back to original byte coordinates after parsing.
        if (includeBlocksSourceSpans && needReplaceNull && ln.indexOf(b'\0').isSome()) {
            let raw = unsafe { ln.rawData() }
            let positions = ArrayList<Int>()
            for (i in 0..ln.size) {
                if (raw[i] == b'\0') {
                    positions.add(i)
                }
            }
            let map = nulLineInfos ?? HashMap<Int, NulLineInfo>()
            map[lineIndex] = NulLineInfo(inputIndex, positions)
            nulLineInfos = Some(map)
        }
    }

    /**
     * Map SourceSpans on NUL-containing lines from internal replaced UTF-8 byte coordinates back to
     * original input byte coordinates. Must run after inline parsing and post processors.
     */
    func fixNulSourceSpans(document: Node): Unit {
        if (let Some(infoMap) <- nulLineInfos) {
            if (infoMap.isEmpty()) {
                return
            }
            let stack = ArrayList<Node>()
            stack.add(document)
            while (!stack.isEmpty()) {
                let node = stack.remove(at: stack.size - 1)
                var child = node.getFirstChild()
                while (let Some(c) <- child) {
                    stack.add(c)
                    child = c.getNext()
                }
                let spans = node.getSourceSpans()
                if (spans.isEmpty()) {
                    continue
                }
                let newSpans = ArrayList<SourceSpan>(spans.size)
                for (s in spans) {
                    if (let Some(info) <- infoMap.get(s.getLineIndex())) {
                        let c0 = mapOriginalOffset(s.getColumnIndex(), info.nulPositions)
                        let c1 = mapOriginalOffset(s.getColumnIndex() + s.getLength(), info.nulPositions)
                        newSpans.add(SourceSpan.of(s.getLineIndex(), c0, info.inputIndex + c0, c1 - c0))
                    } else {
                        newSpans.add(s)
                    }
                }
                node.setSourceSpans(newSpans)
            }
        }
    }

    private static func mapOriginalOffset(x: Int, nulPositions: ArrayList<Int>): Int {
        var k: Int = 0
        while (k < nulPositions.size) {
            let p = nulPositions[k]
            let replacedStart = p + 2 * k
            let replacedEnd = replacedStart + 3
            if (x >= replacedEnd) {
                k++
            } else if (x > replacedStart) {
                // Boundary inside the 3-byte U+FFFD sequence: clamp to the original NUL byte.
                return p
            } else {
                break
            }
        }
        return x - 2 * k
    }

    /**
     * Analyze a line of text and update the document appropriately. We parse markdown text by calling this on each
     * line of input, then finalizing the document.
     */
    @Frozen
    private func parseLine(ln: String, inputIndex: Int): Unit {
        setLine(ln, inputIndex)

        // For each containing block, try to parse the associated line start.
        // Bail out on failure: container will point to the last matching block.
        // Set all_matched to false if not all containers match.
        // The document will always match, can be skipped
        var matches: Int64 = 1
        for (i in 1..openBlockParsers.size) {
            let openBlockParser = openBlockParsers[i]
            findNextNonSpace()

            contMatched = false
            contFinalize = false
            contNewIndex = -1
            contNewColumn = -1
            fastTryContinue(openBlockParser)
            if (contMatched) {
                openBlockParser.sourceIndex = getIndex()
                if (contFinalize) {
                    addSourceSpans()
                    closeBlockParsers(openBlockParsers.size - i)
                    return
                } else {
                    if (contNewIndex != -1) {
                        setNewIndex(contNewIndex)
                    } else if (contNewColumn != -1) {
                        setNewColumn(contNewColumn)
                    }
                    matches++
                }
            } else {
                break
            }
        }

        var unmatchedBlocks: Int64 = openBlockParsers.size - matches
        var blockParser: OpenBlockParser = openBlockParsers[matches - 1]
        var startedNewBlock = false
        var lastIndex: Int = index
        // Unless last matched container is a code block, try container starts,
        // adding children to the last matched container:
        var tryBlockStarts: Bool = blockParser.isParagraphFlag || blockParser.isContainerFlag
        while (tryBlockStarts) {
            lastIndex = index
            findNextNonSpace()

            if (blank || (indent < Parsing.CODE_BLOCK_INDENT && nextNonSpace < lineSize &&
                ((lineBytes[nextNonSpace] >= b'a' && lineBytes[nextNonSpace] <= b'z') ||
                (lineBytes[nextNonSpace] >= b'A' && lineBytes[nextNonSpace] <= b'Z') ||
                (lineBytes[nextNonSpace] >= 0x80 && Characters.isLetter(lineContent, nextNonSpace))))) {
                setNewIndex(nextNonSpace)
                break
            }

            var blockStart: BlockStartImpl = if (let Some(v) <- findBlockStart(blockParser)) {
                v
            } else {
                setNewIndex(nextNonSpace)
                break
            }

            startedNewBlock = true
            var sourceIndex = getIndex()

            // We're starting a new block. If we have any previous blocks that need to be closed, we need to do it now.
            if (unmatchedBlocks > 0) {
                closeBlockParsers(unmatchedBlocks)
                unmatchedBlocks = 0
            }

            if (blockStart.getNewIndex() != -1) {
                setNewIndex(blockStart.getNewIndex())
            } else if (blockStart.getNewColumn() != -1) {
                setNewColumn(blockStart.getNewColumn())
            }

            var replacedSourceSpans: ?ArrayList<SourceSpan> = None
            if (blockStart.getReplaceParagraphLines() >= 1 || blockStart.isReplaceActiveBlockParser()) {
                if (let Some(paragraphParser) <- activeOp.paragraph) {
                    var lines = if (blockStart.isReplaceActiveBlockParser()) {
                        Int64.Max
                    } else {
                        blockStart.getReplaceParagraphLines()
                    }
                    replacedSourceSpans = replaceParagraphLines(lines, paragraphParser)
                } else if (blockStart.isReplaceActiveBlockParser()) {
                    replacedSourceSpans = prepareActiveBlockParserForReplacement(activeOp.blockParser)
                }
            }

            if (blockStart.hasFastOpenParsers()) {
                for (newOpen in blockStart.getFastOpenParsers()) {
                    newOpen.sourceIndex = sourceIndex
                    addChild(newOpen)
                    if (let Some(v) <- replacedSourceSpans) {
                        newOpen.block.setSourceSpans(v)
                    }
                    blockParser = newOpen
                    tryBlockStarts = newOpen.isContainerFlag
                }
            } else {
                for (newBlockParser in blockStart.getBlockParsers()) {
                    let newOpen = OpenBlockParser(newBlockParser, sourceIndex)
                    addChild(newOpen)
                    if (let Some(v) <- replacedSourceSpans) {
                        newOpen.block.setSourceSpans(v)
                    }
                    blockParser = newOpen
                    tryBlockStarts = newOpen.isContainerFlag
                }
            }
        }

        // What remains at the offset is a text line. Add the text to the
        // appropriate block.

        // First check for a lazy paragraph continuation:
        if (!startedNewBlock && !blank && activeOp.blockParser.canHaveLazyContinuationLines()) {
            // lazy paragraph continuation
            activeOp.sourceIndex = lastIndex
            addLine()
        } else {

            // finalize any blocks not matched
            if (unmatchedBlocks > 0) {
                closeBlockParsers(unmatchedBlocks)
            }

            if (!blockParser.isContainerFlag) {
                addLine()
            } else if (!blank) {
                // create paragraph container for line
                let paragraphOpen = OpenBlockParser.forParagraph(ParagraphParser())
                paragraphOpen.sourceIndex = lastIndex
                addChild(paragraphOpen)
                addLine()
            } else {
                // This can happen for a list item like this:
                // ```
                // *
                // list item
                // ```
                //
                // The first line does not start a paragraph yet, but we still want to record source positions.
                addSourceSpans()
            }
        }
    }

    private func fastTryContinue(open: OpenBlockParser): Unit {
        match (open.kind) {
            case 1 => open.blockQuote.getOrThrow().fastTryContinue(this)
            case 2 => open.document.getOrThrow().fastTryContinue(this)
            case 3 => open.fenced.getOrThrow().fastTryContinue(this)
            case 5 => open.htmlBlock.getOrThrow().fastTryContinue(this)
            case 6 => open.indented.getOrThrow().fastTryContinue(this)
            case 7 => open.listBlock.getOrThrow().fastTryContinue(this)
            case 8 => open.listItem.getOrThrow().fastTryContinue(this)
            case 9 => open.paragraph.getOrThrow().fastTryContinue(this)
            case 4 => ()
            case 10 => ()
            case _ =>
                if (let Some(blockContinue: BlockContinueImpl) <- open.blockParser.tryContinue(this)) {
                    contMatched = true
                    if (blockContinue.isFinalize()) {
                        contFinalize = true
                    } else {
                        contNewIndex = blockContinue.getNewIndex()
                        contNewColumn = blockContinue.getNewColumn()
                    }
                }
        }
    }

    private func fastCanContain(active: OpenBlockParser, child: Block): Bool {
        match (active.kind) {
            case 1 => return true
            case 2 => return true
            case 3 => return false
            case 4 => return false
            case 5 => return false
            case 6 => return false
            case 7 => return active.listBlock.getOrThrow().canContain(child)
            case 8 => return active.listItem.getOrThrow().canContain(child)
            case 9 => return false
            case 10 => return false
            case _ => return active.blockParser.canContain(child)
        }
    }

    private func fastAddLine(open: OpenBlockParser, line: SourceLine): Unit {
        match (open.kind) {
            case 3 => open.fenced.getOrThrow().addLine(line)
            case 5 => open.htmlBlock.getOrThrow().addLine(line)
            case 6 => open.indented.getOrThrow().addLine(line)
            case 9 => open.paragraph.getOrThrow().fastAddLine(line)
            case 1 => ()
            case 2 => ()
            case 4 => ()
            case 7 => ()
            case 8 => ()
            case 10 => ()
            case _ => open.blockParser.addLine(line)
        }
    }

    private func fastAddSourceSpan(open: OpenBlockParser, sourceSpan: SourceSpan): Unit {
        match (open.kind) {
            case 9 => open.paragraph.getOrThrow().addSourceSpanFast(sourceSpan)
            case 0 => open.blockParser.addSourceSpan(sourceSpan)
            case _ => open.block.addSourceSpan(sourceSpan)
        }
    }

    private func findNextNonSpace(): Unit {
        var i: Int64 = index
        var colsNum: Int64 = column

        let length: Int64 = lineSize
        let bytes = lineBytes
        if (i < length) {
            let c0 = bytes[i]
            if (c0 != b' ' && c0 != b'\t') {
                blank = false
                nextNonSpace = i
                nextNonSpaceColumn = colsNum
                indent = 0
                return
            }
        }
        blank = true
        while (i < length) {
            let c = bytes[i]
            if (c == b' ') {
                i++
                colsNum++
                continue
            } else if (c == b'\t') {
                i++
                colsNum += (4 - (colsNum % 4))
                continue
            }
            blank = false
            break
        }

        nextNonSpace = i
        nextNonSpaceColumn = colsNum
        indent = nextNonSpaceColumn - column
    }

    private func setNewIndex(newIndex: Int64): Unit {
        if (newIndex == index) {
            // Staying where we are, so keep a partially consumed tab (e.g. after ">\t") as it is
            return
        }
        if (newIndex >= nextNonSpace) {
            // We can start from here, no need to calculate tab stops again
            index = nextNonSpace
            column = nextNonSpaceColumn
        }
        let length: Int64 = lineSize
        let bytes = lineBytes
        while (index < newIndex && index != length) {
            let c = bytes[index]
            if (c == b'\t') {
                index++
                column = Parsing.columnsToNextTabStop(column) + column
            } else {
                index++
                column++
            }
        }
        // If we're going to an index as opposed to a column, we're never within a tab
        columnIsInTab = false
    }

    private func setNewColumn(newColumnNum: Int64): Unit {
        if (newColumnNum >= nextNonSpaceColumn) {
            // We can start from here, no need to calculate tab stops again
            index = nextNonSpace
            column = nextNonSpaceColumn
        }
        let length: Int64 = lineSize
        let bytes = lineBytes
        while (column < newColumnNum && index != length) {
            let c = bytes[index]
            if (c == b'\t') {
                index++
                column = Parsing.columnsToNextTabStop(column) + column
            } else {
                index++
                column++
            }
        }
        if (column > newColumnNum) {
            // Last character was a tab and we overshot our target
            index--
            column = newColumnNum
            columnIsInTab = true
        } else {
            columnIsInTab = false
        }
    }

    /**
     * append contents
     */
    private func addLine(): Unit {
        if (!columnIsInTab && index == 0 && !includeBlocksSourceSpans) {
            fastAddLine(activeOp, line)
            return
        }
        var content: String
        if (columnIsInTab) {
            let afterTab: Int64 = index + 1
            let rest = lineContent[afterTab..lineSize]
            let spaces: Int64 = Parsing.columnsToNextTabStop(column)
            let sb: StringBuilder = StringBuilder(spaces + rest.size)
            sb.append(" " * spaces)
            sb.append(rest)
            content = sb.toString()
        } else if (index == 0) {
            content = lineContent
        } else {
            content = lineContent[index..lineSize]
        }
        var sourceSpan: ?SourceSpan = None
        if (blockAndInlineSpans && index < (line.getSourceSpan()?.getLength() ??
            -1)) {
            // Note that if we're in a partially consumed tab the length of the source span and the content don't match.
            sourceSpan = line.getSourceSpan()?.subSpan(index)
        }
        fastAddLine(activeOp, SourceLine.of(content, sourceSpan))
        if (includeBlocksSourceSpans) {
            addSourceSpans()
        }
    }

    private func addSourceSpans(): Unit {
        if (includeBlocksSourceSpans) {
            // Don't add source spans for Document itself (it would get the whole source text), so start at 1, not 0
            for (i in 1..openBlockParsers.size) {
                var openBlockParser = openBlockParsers[i]
                // In case of a lazy continuation line, the index is less than where the block parser would expect the
                // contents to start, so let's use whichever is smaller.
                let blockIndex = min(openBlockParser.sourceIndex, index)
                let length = lineSize - blockIndex
                if (let Some(ss) <- line.getSourceSpan() && length != 0) {
                    fastAddSourceSpan(openBlockParser, ss.subSpan(blockIndex))
                }
            }
        }
    }

    private func advance(): Unit {
        let lineChar = lineBytes[index]
        if (lineChar == b'\t') {
            index++
            column = Parsing.columnsToNextTabStop(column) + column
        } else {
            index++
            column++
        }
    }

    @Frozen
    private func findBlockStart(blockParser: OpenBlockParser): Option<BlockStartImpl> {
        if (openBlockParsers.size > maxOpenBlockParsers) {
            return None
        }
        if (!hasCustomBlockFactories && indent < Parsing.CODE_BLOCK_INDENT) {
            if (nextNonSpace >= lineSize) {
                return None
            }
            let b = lineBytes[nextNonSpace]
            let possible = b == b'#' || b == b'`' || b == b'~' || b == b'<' || b == b'>' ||
                b == b'-' || b == b'*' || b == b'_' || b == b'+' || b == b'=' ||
                (b >= b'0' && b <= b'9')
            if (!possible) {
                return None
            }
        }
        var matchedBlockParser: ?MatchedBlockParserImpl = None
        for (i in 0..blockParserFactories.size) {
            let kind = blockParserFactoryKinds[i]
            if (kind == 0 || kind >= 11) {
                if (kind >= 11 && fastRejectCustomKind(kind)) {
                    continue
                }
                let matched = if (let Some(m) <- matchedBlockParser) {
                    m.setMatchedBlockParser(blockParser.blockParser)
                    m
                } else {
                    let m = MatchedBlockParserImpl(blockParser.blockParser)
                    matchedBlockParser = Some(m)
                    m
                }
                let result: ?BlockStart = blockParserFactories[i].tryStart(this, matched)
                if (let Some(v: BlockStartImpl) <- result) {
                    return v
                }
            } else {
                let result: Option<BlockStartImpl> = match (kind) {
                    case 1 => BlockQuoteParserFactory.fastTryStart(this, blockParser)
                    case 2 => HeadingParserFactory.fastTryStart(this, blockParser)
                    case 3 => FencedCodeBlockParserFactory.fastTryStart(this, blockParser)
                    case 4 => HtmlBlockParserFactory.fastTryStart(this, blockParser)
                    case 5 => ThematicBreakParserFactory.fastTryStart(this, blockParser)
                    case 6 => ListBlockParserFactory.fastTryStart(this, blockParser)
                    case 7 => IndentedCodeBlockParserFactory.fastTryStart(this, blockParser)
                    case _ => None
                }
                if (let Some(v) <- result) {
                    return v
                }
            }
        }
        return None
    }

    /**
     * Finalize a block. Close it and do any necessary postprocessing, e.g. creating string_content from strings,
     * setting the 'tight' or 'loose' status of a list, and parsing the beginnings of paragraphs for reference
     * definitions.
     */
    private func finalize(open: OpenBlockParser): Unit {
        match (open.kind) {
            case 9 => open.paragraph.getOrThrow().fastFinalize(definitions)
            case 3 => open.fenced.getOrThrow().closeBlock()
            case 5 => open.htmlBlock.getOrThrow().closeBlock()
            case 6 => open.indented.getOrThrow().closeBlock()
            case 1 => ()
            case 2 => ()
            case 4 => ()
            case 7 => ()
            case 8 => ()
            case 10 => ()
            case _ =>
                addDefinitionsFrom(open.blockParser)
                open.blockParser.closeBlock()
        }
    }

    private func addDefinitionsFrom(blockParser: BlockParser): Unit {
        for (ref in blockParser.getDefinitions()) {
            definitions.addDefinition(ref)
        }
    }

    /**
     * Prepares the input line replacing {@code \0}
     */
    private static func prepareLine(line: String): String {
        line.replace("\0", "\u{FFFD}")
    }

    /**
     * Walk through a block & children recursively, parsing string content into inline content where appropriate.
     */
    private func processInlines(): Unit {
        var context = InlineParserContextImpl(
            inlineParserContext.getCustomInlineContentParserFactories(),
            delimiterProcessors,
            inlineParserContext.getCustomLinkProcessors(),
            inlineParserContext.getCustomLinkMarkers(),
            definitions,
            inlineParserContext.getDelimiterOpenCloseProcessor(),
            inlineParserContext.getMaxInlineNesting()
        )
        if (let Some(ctx) <- (this.inlineParserContext as InlineParserContextImpl)) {
            if (ctx.ctxCalc.isNone()) {
                ctx.calc()
            }
            context.ctxCalc = ctx.ctxCalc
        }
        var inlineParser: InlineParser = inlineParserFactory.create(context)

        match (inlineParser) {
            case ip: InlineParserImpl =>
                for (open in allBlockParsers) {
                    match (open.kind) {
                        case 9 => open.paragraph.getOrThrow().parseInlinesFast(ip)
                        case 4 => open.heading.getOrThrow().parseInlinesFast(ip)
                        case 0 => open.blockParser.parseInlines(ip)
                        case 1 => ()
                        case 2 => ()
                        case 3 => ()
                        case 5 => ()
                        case 6 => ()
                        case 7 => ()
                        case 8 => ()
                        case 10 => ()
                        case _ => ()
                    }
                }
            case _ =>
                for (open in allBlockParsers) {
                    match (open.kind) {
                        case 9 => open.blockParser.parseInlines(inlineParser)
                        case 4 => open.blockParser.parseInlines(inlineParser)
                        case 0 => open.blockParser.parseInlines(inlineParser)
                        case _ => ()
                    }
                }
        }
    }

    /**
     * Add block of type tag as a child of the tip. If the tip can't  accept children, close and finalize it and try
     * its parent, and so on til we find a block that can accept children.
     */
    private func addChild(openBlockParser: OpenBlockParser): Unit {
        let newBlock = openBlockParser.block
        while (!fastCanContain(activeOp, newBlock)) {
            closeBlockParsers(1)
        }

        activeOp.block.appendChild(newBlock)
        activateBlockParser(openBlockParser)
    }

    @Frozen
    private func activateBlockParser(openBlockParser: OpenBlockParser): Unit {
        openBlockParsers.add(openBlockParser)
        activeOp = openBlockParser
    }

    private func deactivateBlockParser(): OpenBlockParser {
        let removed = openBlockParsers.remove(at: openBlockParsers.size - 1)
        if (!openBlockParsers.isEmpty()) {
            activeOp = openBlockParsers[openBlockParsers.size - 1]
        }
        return removed
    }

    private func replaceParagraphLines(lines: Int, paragraphParser: ParagraphParser): ArrayList<SourceSpan> {
        // Remove lines from paragraph as the new block is using them.
        // If all lines are used, this also unlinks the Paragraph block.
        var sourceSpans = paragraphParser.removeLines(lines)
        // Close the paragraph block parser, which will finalize it.
        closeBlockParsers(1)
        return sourceSpans
    }
    private func prepareActiveBlockParserForReplacement(blockParser: AbstractBlockParser): ArrayList<SourceSpan> {
        // Note that we don't want to parse inlines here, as it's getting replaced.
        deactivateBlockParser()

        // Do this so that source positions are calculated, which we will carry over to the replacing block.
        blockParser.closeBlock()
        blockParser.getBlock().unlink()
        return blockParser.getBlock().getSourceSpans()
    }

    private func finalizeAndProcess(): Document {
        closeBlockParsers(openBlockParsers.size)
        processInlines()
        return documentBlockParser.getBlock()
    }

    @Frozen
    private func closeBlockParsers(count: Int): Unit {
        for (_ in 0..count) {
            let open = deactivateBlockParser()
            finalize(open)
            // Remember for inline parsing. Note that a lot of blocks don't need inline parsing. We could have a
            // separate interface (e.g. BlockParserWithInlines) so that we only have to remember those that actually
            // have inlines to parse.
            allBlockParsers.add(open)
        }
    }
}

class MatchedBlockParserImpl <: MatchedBlockParser {
    private var matchedBlockParser: AbstractBlockParser

    public MatchedBlockParserImpl(matchedBlockParser: AbstractBlockParser) {
        this.matchedBlockParser = matchedBlockParser
    }

    public func getMatchedBlockParser(): AbstractBlockParser {
        return matchedBlockParser
    }

    public func getParagraphLines(): SourceLines {
        match (matchedBlockParser) {
            case v: ParagraphParser => v.getParagraphLines()
            case _ => SourceLines.empty()
        }
    }

    func setMatchedBlockParser(blockParser: AbstractBlockParser): Unit {
        this.matchedBlockParser = blockParser
    }
}

class NulLineInfo {
    let inputIndex: Int
    let nulPositions: ArrayList<Int>

    init(inputIndex: Int, nulPositions: ArrayList<Int>) {
        this.inputIndex = inputIndex
        this.nulPositions = nulPositions
    }
}

class OpenBlockParser {
    let blockParser: AbstractBlockParser
    var sourceIndex: Int
    let block: Block
    let isContainerFlag: Bool
    let isParagraphFlag: Bool
    let kind: Int64
    var paragraph: ?ParagraphParser = None
    var blockQuote: ?BlockQuoteParser = None
    var document: ?DocumentBlockParser = None
    var fenced: ?FencedCodeBlockParser = None
    var heading: ?HeadingParser = None
    var htmlBlock: ?HtmlBlockParser = None
    var indented: ?IndentedCodeBlockParser = None
    var listBlock: ?ListBlockParser = None
    var listItem: ?ListItemParser = None
    var thematic: ?ThematicBreakParser = None

    // 自定义块解析器包装：创建时一次性计算标志
    init(blockParser: AbstractBlockParser, sourceIndex: Int) {
        this.blockParser = blockParser
        this.sourceIndex = sourceIndex
        this.block = blockParser.getBlock()
        this.isContainerFlag = blockParser.isContainer()
        this.isParagraphFlag = this.block is Paragraph
        this.kind = 0
    }

    private init(
        blockParser: AbstractBlockParser,
        kind: Int64,
        block: Block,
        isContainer: Bool,
        isParagraph: Bool
    ) {
        this.blockParser = blockParser
        this.sourceIndex = 0
        this.block = block
        this.isContainerFlag = isContainer
        this.isParagraphFlag = isParagraph
        this.kind = kind
    }

    static func forDocument(p: DocumentBlockParser): OpenBlockParser {
        let o = OpenBlockParser(p, 2, p.getBlock(), true, false)
        o.document = Some(p)
        return o
    }

    static func forBlockQuote(p: BlockQuoteParser): OpenBlockParser {
        let o = OpenBlockParser(p, 1, p.getBlock(), true, false)
        o.blockQuote = Some(p)
        return o
    }

    static func forFenced(p: FencedCodeBlockParser): OpenBlockParser {
        let o = OpenBlockParser(p, 3, p.getBlock(), false, false)
        o.fenced = Some(p)
        return o
    }

    static func forHeading(p: HeadingParser): OpenBlockParser {
        let o = OpenBlockParser(p, 4, p.getBlock(), false, false)
        o.heading = Some(p)
        return o
    }

    static func forHtmlBlock(p: HtmlBlockParser): OpenBlockParser {
        let o = OpenBlockParser(p, 5, p.getBlock(), false, false)
        o.htmlBlock = Some(p)
        return o
    }

    static func forIndented(p: IndentedCodeBlockParser): OpenBlockParser {
        let o = OpenBlockParser(p, 6, p.getBlock(), false, false)
        o.indented = Some(p)
        return o
    }

    static func forListBlock(p: ListBlockParser): OpenBlockParser {
        let o = OpenBlockParser(p, 7, p.getBlock(), true, false)
        o.listBlock = Some(p)
        return o
    }

    static func forListItem(p: ListItemParser): OpenBlockParser {
        let o = OpenBlockParser(p, 8, p.getBlock(), true, false)
        o.listItem = Some(p)
        return o
    }

    static func forParagraph(p: ParagraphParser): OpenBlockParser {
        let o = OpenBlockParser(p, 9, p.getBlock(), false, true)
        o.paragraph = Some(p)
        return o
    }

    static func forThematic(p: ThematicBreakParser): OpenBlockParser {
        let o = OpenBlockParser(p, 10, p.getBlock(), false, false)
        o.thematic = Some(p)
        return o
    }
}
