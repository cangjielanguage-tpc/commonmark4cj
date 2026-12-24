package commonmark4cj.commonmark

public abstract class AbstractBlockParser <: BlockParser {
    var sourceIndex: Int = -1

    public open func isContainer(): Bool {
        return false
    }

    public open func canHaveLazyContinuationLines(): Bool {
        return false
    }

    @Frozen
    public open func canContain(_: Block): Bool {
        return false
    }

    public open func addLine(_: SourceLine): Unit {}

    public open func addSourceSpan(sourceSpan: SourceSpan): Unit {
        getBlock().addSourceSpan(sourceSpan)
    }

    @Frozen
    public open func getDefinitions(): ArrayList<Definition> {
        return EMPTY_DEFINITION_LIST
    }
    private static let EMPTY_DEFINITION_LIST = ArrayList<Definition>(1)

    public open func closeBlock(): Unit {}

    public open func parseInlines(_: InlineParser): Unit {}
}

public abstract class AbstractBlockParserFactory <: BlockParserFactory {}

/* BlockContinue */
public open class BlockContinue {
    protected init() {}

    @Frozen
    public static func none(): Option<BlockContinue> {
        return None
    }

    public static func atIndex(newIndex: Int64): BlockContinue {
        return BlockContinueImpl(newIndex, -1, false)
    }

    public static func atColumn(newColumn: Int64): BlockContinue {
        return BlockContinueImpl(-1, newColumn, false)
    }

    public static func finished(): BlockContinue {
        return BlockContinueImpl(-1, -1, true)
    }
}

/**
 * Parser for a specific block node.
 *
 * Implementations should subclass {@link AbstractBlockParser} instead of implementing this directly.
 */
public interface BlockParser {
    /**
     * Return true if the block that is parsed is a container (contains other blocks), or false if it's a leaf.
     */
    func isContainer(): Bool

    /**
     * Return true if the block can have lazy continuation lines.
     *
     * Lazy continuation lines are lines that were rejected by this {@link #tryContinue(ParserState)} but didn't match
     * any other block parsers either.
     *
     * If true is returned here, those lines will get added via {@link #addLine(CharSequence)}. For false, the block is
     * closed instead.
     */
    func canHaveLazyContinuationLines(): Bool

    func canContain(childBlock: Block): Bool

    @Frozen
    func getBlock(): Block

    @Frozen
    func tryContinue(parserState: ParserState): Option<BlockContinue>

    func addLine(line: SourceLine): Unit

    /**
     * Add a source span of the currently parsed block. The default implementation in {@link AbstractBlockParser} adds
     * it to the block. Unless you have some complicated parsing where you need to check source positions, you don't
     * need to override this.
     */
    func addSourceSpan(sourceSpan: SourceSpan): Unit

    /**
     * Return definitions parsed by this parser. The definitions returned here can later be accessed during inline
     * parsing via {@link org.commonmark.parser.InlineParserContext#getDefinition}.
     */
    @Frozen
    func getDefinitions(): ArrayList<Definition>

    func closeBlock(): Unit

    func parseInlines(inlineParser: InlineParser): Unit
}

/**
 * Parser factory for a block node for determining when a block starts.
 *
 * Implementations should subclass {@link BlockParserFactory} instead of implementing this directly.
 */
public interface BlockParserFactory {
    @Frozen
    func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart>

    /**
     * 可选优化钩子：返回内置快速触发类别（0 表示无），供解析器在调用 tryStart 前做廉价预筛。
     * 仅当实现保证该类别语义与 tryStart 前置条件一致时才可返回非 0。
     */
    func getFastStartKind(): Int64 {
        return 0
    }
}

/**
 * Result object for starting parsing of a block, see static methods for constructors.
 */
public abstract class BlockStart {
    protected init() {
    }

    @Frozen
    public static func none(): Option<BlockStart> {
        return None
    }

    @Frozen
    public static func of(blockParsers: Array<AbstractBlockParser>): BlockStart {
        return BlockStartImpl(blockParsers)
    }

    public func atIndex(newIndex: Int64): BlockStart

    public func atColumn(newColumn: Int64): BlockStart

    /*
     * @Deprecated
     */
    public func replaceActiveBlockParser(): BlockStart

    public func replaceParagraphLines(lines: Int): BlockStart
}

/**
 * Open block parser that was last matched during the continue phase. This is different from the currently active
 * block parser, as an unmatched block is only closed when a new block is started.
 * This interface is not intended to be implemented by clients.
 */
public interface MatchedBlockParser {
    func getMatchedBlockParser(): AbstractBlockParser

    func getParagraphLines(): SourceLines
}

/**
 * State of the parser that is used in block parsers.
 * This interface is not intended to be implemented by clients.
 */
public interface ParserState {

    /**
     * @return the current line
     */
    func getLine(): SourceLine
    func getNextLine(): String

    /**
     * @return the current index within the line (0-based)
     */
    func getIndex(): Int64

    /**
     * @return the index of the next non-space character starting from {@link #getIndex()} (may be the same) (0-based)
     */
    func getNextNonSpaceIndex(): Int64

    /**
     * The column is the position within the line after tab characters have been processed as 4-space tab stops.
     * If the line doesn't contain any tabs, it's the same as the {@link #getIndex()}. If the line starts with a tab,
     * followed by text, then the column for the first character of the text is 4 (the index is 1).
     *
     * @return the current column within the line (0-based)
     */
    func getColumn(): Int64

    /**
     * @return the indentation in columns (either by spaces or tab stop of 4), starting from {@link #getColumn()}
     */
    func getIndent(): Int64

    /**
     * @return true if the current line is blank starting from the index
     */
    func isBlank(): Bool

    /**
     * @return the deepest open block parser
     */
    func getActiveBlockParser(): AbstractBlockParser
}

class BlockContent {
    private var sb: StringBuilder

    private var lineCount: Int64 = 0

    public init() {
        sb = StringBuilder()
    }

    public init(content: String) {
        sb = StringBuilder(content)
    }

    public func add(line: String): Unit {
        if (lineCount != 0) {
            sb.append('\n')
        }
        sb.append(line)
        lineCount++
    }

    public func getString(): String {
        return sb.toString()
    }

    public func reset(): Unit {
        sb.reset()
    }
}

public class BlockContinueImpl <: BlockContinue {
    private var newIndex: Int64
    private var newColumn: Int64
    private var finalize: Bool

    public init(newIndex: Int64, newColumn: Int64, finalize: Bool) {
        this.newIndex = newIndex
        this.newColumn = newColumn
        this.finalize = finalize
    }

    public func getNewIndex(): Int64 {
        return newIndex
    }

    public func getNewColumn(): Int64 {
        return newColumn
    }

    public func isFinalize(): Bool {
        return finalize
    }
}

class BlockQuoteParser <: AbstractBlockParser {
    private var block: BlockQuote = BlockQuote()

    public func isContainer(): Bool {
        return true
    }

    public func canContain(_: Block): Bool {
        return true
    }

    @Frozen
    public func getBlock(): BlockQuote {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        if (isMarker(state, nextNonSpace)) {
            var newColumn: Int64 = state.getColumn() + state.getIndent() + 1
            // optional following space or tab
            if (Characters.isSpaceOrTab(state.getLine().getContent(), nextNonSpace + 1)) {
                newColumn++
            }
            return BlockContinue.atColumn(newColumn)
        } else {
            return BlockContinue.none()
        }
    }

    public static func isMarker(state: ParserState, index: Int64): Bool {
        var line = state.getLine().getContent()
        return state.getIndent() < Parsing.CODE_BLOCK_INDENT && index < line.size && line[index] == b'>'
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        let nextNonSpace = dp.nextNonSpace
        if (dp.indent < Parsing.CODE_BLOCK_INDENT && nextNonSpace < dp.lineSize &&
            dp.lineBytes[nextNonSpace] == b'>') {
            var newColumn = dp.column + dp.indent + 1
            if (nextNonSpace + 1 < dp.lineSize &&
                (dp.lineBytes[nextNonSpace + 1] == b' ' || dp.lineBytes[nextNonSpace + 1] == b'\t')) {
                newColumn++
            }
            dp.contMatched = true
            dp.contNewColumn = newColumn
        }
    }
}

public class BlockQuoteParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, _: MatchedBlockParser): Option<BlockStart> {
        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        if (BlockQuoteParser.isMarker(state, nextNonSpace)) {
            var newColumn: Int64 = state.getColumn() + state.getIndent() + 1
            // optional following space or tab
            if (Characters.isSpaceOrTab(state.getLine().getContent(), nextNonSpace + 1)) {
                newColumn++
            }
            return (BlockStart.of(BlockQuoteParser()) as BlockStartImpl).getOrThrow().atColumn(newColumn)
        } else {
            return BlockStart.none()
        }
    }

    static func fastTryStart(dp: DocumentParser, _: OpenBlockParser): Option<BlockStartImpl> {
        let nextNonSpace = dp.nextNonSpace
        if (dp.indent < Parsing.CODE_BLOCK_INDENT && nextNonSpace < dp.lineSize &&
            dp.lineBytes[nextNonSpace] == b'>') {
            var newColumn = dp.column + dp.indent + 1
            if (nextNonSpace + 1 < dp.lineSize &&
                (dp.lineBytes[nextNonSpace + 1] == b' ' || dp.lineBytes[nextNonSpace + 1] == b'\t')) {
                newColumn++
            }
            let open = OpenBlockParser.forBlockQuote(BlockQuoteParser())
            return Some(BlockStartImpl.fastStart(open).fastAtColumn(newColumn))
        }
        return None
    }
}

class BlockStartImpl <: BlockStart {
    private var blockParsers: Array<AbstractBlockParser>
    private var newIndex: Int64 = -1
    private var newColumn: Int64 = -1
    private var replaceActiveBlockParserFlg: Bool = false
    private var replaceParagraphLines_ = 0
    private var fastOpenParsers: ArrayList<OpenBlockParser> = ArrayList<OpenBlockParser>()

    public init(blockParsers: Array<AbstractBlockParser>) {
        this.blockParsers = blockParsers
    }

    static func fastStart(openParser: OpenBlockParser): BlockStartImpl {
        let empty: Array<AbstractBlockParser> = []
        let bs = BlockStartImpl(empty)
        bs.fastOpenParsers.add(openParser)
        return bs
    }

    func addOpenParser(openParser: OpenBlockParser): BlockStartImpl {
        this.fastOpenParsers.add(openParser)
        return this
    }

    func hasFastOpenParsers(): Bool {
        return !fastOpenParsers.isEmpty()
    }

    func getFastOpenParsers(): ArrayList<OpenBlockParser> {
        return fastOpenParsers
    }

    @Frozen
    public func getBlockParsers(): Array<AbstractBlockParser> {
        return blockParsers
    }

    public func getNewIndex(): Int64 {
        return newIndex
    }

    public func getNewColumn(): Int64 {
        return newColumn
    }

    public func isReplaceActiveBlockParser(): Bool {
        return replaceActiveBlockParserFlg
    }

    public func atIndex(newIndex: Int64): BlockStart {
        this.newIndex = newIndex
        return this
    }

    func fastAtIndex(newIndex: Int64): BlockStartImpl {
        this.newIndex = newIndex
        return this
    }

    public func atColumn(newColumn: Int64): BlockStart {
        this.newColumn = newColumn
        return this
    }

    func fastAtColumn(newColumn: Int64): BlockStartImpl {
        this.newColumn = newColumn
        return this
    }

    public func replaceActiveBlockParser(): BlockStart {
        this.replaceActiveBlockParserFlg = true
        return this
    }

    public func replaceParagraphLines(lines: Int): BlockStart {
        if (!(lines >= 1)) {
            throw IllegalArgumentException("Lines must be >= 1")
        }
        this.replaceParagraphLines_ = lines
        return this
    }

    func fastReplaceParagraphLines(lines: Int): BlockStartImpl {
        this.replaceParagraphLines_ = lines
        return this
    }
    func getReplaceParagraphLines(): Int {
        return replaceParagraphLines_
    }
}

class DocumentBlockParser <: AbstractBlockParser {
    private var document: Document = Document()

    public func isContainer(): Bool {
        return true
    }

    public func canContain(_: Block): Bool {
        return true
    }

    @Frozen
    public func getBlock(): Document {
        return document
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        return BlockContinue.atIndex(state.getIndex())
    }

    public func addLine(_: SourceLine): Unit {}

    func fastTryContinue(dp: DocumentParser): Unit {
        dp.contMatched = true
        dp.contNewIndex = dp.index
    }
}

class FencedCodeBlockParser <: AbstractBlockParser {
    public var block: FencedCodeBlock = FencedCodeBlock()

    private var firstLine: ?String = None
    private var otherLines: ?ArrayList<String> = None

    public init(fenceChar: Rune, fenceLength: Int64, fenceIndent: Int64) {
        block.setFenceChar(fenceChar)
        block.setFenceLength(fenceLength)
        block.setOpeningFenceLength(fenceLength)
        block.setFenceIndent(fenceIndent)
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        var newIndex = state.getIndex()
        var line = state.getLine().getContent()
        if (state.getIndent() < Parsing.CODE_BLOCK_INDENT && nextNonSpace < line.size && tryClosing(line, nextNonSpace)) {
            // closing fence - we're at end of line, so we can finalize now
            return BlockContinue.finished()
        } else {
            // skip optional spaces of fence indent
            var i: Int64 = block.getFenceIndent()
            var length: Int64 = line.size
            while (i > 0 && newIndex < length && line[newIndex] == b' ') {
                newIndex++
                i--
            }
        }
        return BlockContinue.atIndex(newIndex)
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        let nextNonSpace = dp.nextNonSpace
        var newIndex = dp.index
        let line = dp.lineContent
        if (dp.indent < Parsing.CODE_BLOCK_INDENT && nextNonSpace < dp.lineSize &&
            dp.lineBytes[nextNonSpace] == UInt8(UInt32(block.getFenceChar())) && tryClosing(line, nextNonSpace)) {
            dp.contMatched = true
            dp.contFinalize = true
            return
        }
        var i: Int64 = block.getFenceIndent()
        while (i > 0 && newIndex < dp.lineSize && dp.lineBytes[newIndex] == b' ') {
            newIndex++
            i--
        }
        dp.contMatched = true
        dp.contNewIndex = newIndex
    }

    public func addLine(line: SourceLine): Unit {
        if (firstLine.isNone()) {
            firstLine = line.getContent()
        } else if (let Some(lines) <- otherLines) {
            lines.add(line.getContent())
        } else {
            let lines = ArrayList<String>()
            lines.add(line.getContent())
            otherLines = Some(lines)
        }
    }

    public func closeBlock(): Unit {
        // first line becomes info string
        block.setInfo(Escaping.unescapeString(firstLine.getOrThrow().trimAscii()))
        if (let Some(lines) <- otherLines) {
            var total = 0
            for (line in lines) {
                total += line.size + 1
            }
            let out = Array<Byte>(total, repeat: 0)
            var pos = 0
            for (line in lines) {
                let src = unsafe { line.rawData() }
                if (src.size > 0) {
                    src.copyTo(out, 0, pos, src.size)
                    pos += src.size
                }
                out[pos] = b'\n'
                pos++
            }
            block.setLiteral(unsafe { String.withRawData(out) })
        } else {
            block.setLiteral("")
        }
    }

    @Frozen
    public static func checkOpener(line: String, index: Int64, indent: Int64): Option<FencedCodeBlockParser> {
        // The fence is only the run of the first character, the info string can start directly
        // after it with the other character (e.g. "```~" or "~~~`").
        let length: Int64 = line.size
        if (index >= length) {
            return None
        }
        let bytes = unsafe { line.rawData() }
        let first = bytes[index]
        if (first == b'`') {
            var i = index
            while (i < length && bytes[i] == b'`') {
                i++
            }
            let backticks = i - index
            if (backticks >= 3) {
                // spec: If the info string comes after a backtick fence, it may not contain any backtick characters.
                var j = i
                while (j < length) {
                    if (bytes[j] == b'`') {
                        return None
                    }
                    j++
                }
                return FencedCodeBlockParser(r'`', backticks, indent)
            }
        } else if (first == b'~') {
            var i = index
            while (i < length && bytes[i] == b'~') {
                i++
            }
            let tildes = i - index
            if (tildes >= 3) {
                // spec: Info strings for tilde code blocks can contain backticks and tildes
                return FencedCodeBlockParser(r'~', tildes, indent)
            }
        }
        return None
    }

    // spec: The content of the code block consists of all subsequent lines, until a closing code fence of the same type
    // as the code block began with (backticks or tildes), and with at least as many backticks or tildes as the opening
    // code fence.
    private func tryClosing(line: String, index: Int64): Bool {
        let fenceChar: Byte = UInt8(UInt32(block.getFenceChar()))
        let fenceLength: Int64 = block.getFenceLength()
        let bytes = unsafe { line.rawData() }
        let length = line.size
        var i = index
        while (i < length && bytes[i] == fenceChar) {
            i++
        }
        let fences = i - index
        if (fences < fenceLength) {
            return false
        }
        // spec: The closing code fence [...] may be followed only by spaces, which are ignored.
        while (i < length && (bytes[i] == b' ' || bytes[i] == b'\t')) {
            i++
        }
        if (i == length) {
            block.setClosingFenceLength(fences)
            return true
        }
        return false
    }
}

public class FencedCodeBlockParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, _: MatchedBlockParser): Option<BlockStart> {
        var indent: Int64 = state.getIndent()
        if (indent >= Parsing.CODE_BLOCK_INDENT) {
            return BlockStart.none()
        }

        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        var blockParser = FencedCodeBlockParser.checkOpener(state.getLine().getContent(), nextNonSpace, indent)
        match (blockParser) {
            case Some(value) => return BlockStart.of(value).atIndex(nextNonSpace + value.block.getFenceLength())
            case _ => return BlockStart.none()
        }
    }

    static func fastTryStart(dp: DocumentParser, _: OpenBlockParser): Option<BlockStartImpl> {
        let indent = dp.indent
        if (indent >= Parsing.CODE_BLOCK_INDENT) {
            return None
        }
        let nextNonSpace = dp.nextNonSpace
        if (nextNonSpace >= dp.lineSize) {
            return None
        }
        let first = dp.lineBytes[nextNonSpace]
        if (first != b'`' && first != b'~') {
            return None
        }
        let blockParser = FencedCodeBlockParser.checkOpener(dp.lineContent, nextNonSpace, indent)
        match (blockParser) {
            case Some(value) =>
                let open = OpenBlockParser.forFenced(value)
                return Some(BlockStartImpl.fastStart(open).fastAtIndex(nextNonSpace + value.block.getFenceLength()))
            case _ => return None
        }
    }
}

class HeadingParser <: AbstractBlockParser {
    private var block: Heading = Heading()
    private var content: SourceLines

    public init(level: Int64, content: SourceLines) {
        block.setLevel(level)
        this.content = content
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(_: ParserState): Option<BlockContinue> {
        // In both ATX and Setext headings, once we have the heading markup, there's nothing more to parse.
        return BlockContinue.none()
    }

    public func parseInlines(inlineParser: InlineParser): Unit {
        inlineParser.parse(content, block)
    }

    func parseInlinesFast(ip: InlineParserImpl): Unit {
        ip.parse(content, block)
    }

    // spec: An ATX heading consists of a string of characters, parsed as inline content, between an opening sequence of
    // 1–6 unescaped # characters and an optional closing sequence of any number of unescaped # characters. The opening
    // sequence of # characters must be followed by a space or by the end of line. The optional closing sequence of #s
    // must be preceded by a space and may be followed by spaces only.
    @Frozen
    public static func getAtxHeading(line: SourceLine): Option<HeadingParser> {
        let scanner = Scanner.of(SourceLines.of(line))
        var level: Int64 = scanner.matchMultiple(b'#')

        if (level == 0 || level > 6) {
            return None
        }

        if (!scanner.hasNext()) {
            // End of line after markers is an empty heading
            return HeadingParser(level, SourceLines.empty())
        }

        var next = scanner.peek()
        if (!(next == b' ' || next == b'\t')) {
            return None
        }

        scanner.whitespace()
        let start = scanner.position()
        var end = start
        var hashCanEnd = true

        while (scanner.hasNext()) {
            let c = scanner.peek()
            match (c) {
                case b'#' =>
                    if (hashCanEnd) {
                        scanner.matchMultiple(b'#')
                        let whitespace = scanner.whitespace()
                        // If there's other characters, the hashes and spaces were part of the heading
                        if (scanner.hasNext()) {
                            end = scanner.position()
                        }
                        hashCanEnd = whitespace > 0
                    } else {
                        scanner.next()
                        end = scanner.position()
                    }
                case b' ' | '\t' =>
                    hashCanEnd = true
                    scanner.next()
                case _ =>
                    hashCanEnd = false
                    scanner.next()
                    end = scanner.position()
            }
        }

        let source = scanner.getSource(start, end)
        let content = source.getContent()
        if (content.isEmpty()) {
            return HeadingParser(level, SourceLines.empty())
        }
        return HeadingParser(level, source)
    }

    // spec: A setext heading underline is a sequence of = characters or a sequence of - characters, with no more than
    // 3 spaces indentation and any number of trailing spaces.
    public static func getSetextHeadingLevel(line: String, index: Int64): Int64 {
        match (line[index]) {
            case '=' =>
                if (isSetextHeadingRest(line, index + 1, b'=')) {
                    return 1
                }
            case '-' =>
                if (isSetextHeadingRest(line, index + 1, b'-')) {
                    return 2
                }
            case _ => return 0
        }
        return 0
    }
    private static func isSetextHeadingRest(line: String, index: Int64, marker: Byte): Bool {
        var afterMarker: Int64 = Characters.skip(marker, line, index, line.size)
        var afterSpace: Int64 = Characters.skipSpaceTab(line, afterMarker, line.size)
        return afterSpace >= line.size
    }
}

public class HeadingParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart> {
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            return BlockStart.none()
        }

        let line = state.getLine()
        let nextNonSpace = state.getNextNonSpaceIndex()
        if (line.getContent()[nextNonSpace] == b'#') {
            let atxHeading = HeadingParser.getAtxHeading(line.substring(nextNonSpace, line.getContent().size))
            if (let Some(atxHeading) <- atxHeading) {
                return BlockStart.of(atxHeading).atIndex(line.getContent().size)
            }
        }

        let setextHeadingLevel = HeadingParser.getSetextHeadingLevel(line.getContent(), nextNonSpace)
        if (setextHeadingLevel > 0) {
            let paragraph = matchedBlockParser.getParagraphLines()
            if (!paragraph.isEmpty()) {
                return BlockStart
                    .of(HeadingParser(setextHeadingLevel, paragraph))
                    .atIndex(line.getContent().size)
                    .replaceParagraphLines(paragraph.getLines().size)
            }
        }

        return BlockStart.none()
    }

    static func fastTryStart(dp: DocumentParser, matched: OpenBlockParser): Option<BlockStartImpl> {
        if (dp.indent >= Parsing.CODE_BLOCK_INDENT) {
            return None
        }

        let line = dp.lineContent
        let nextNonSpace = dp.nextNonSpace
        if (nextNonSpace < dp.lineSize && line[nextNonSpace] == b'#') {
            let atxHeading = HeadingParser.getAtxHeading(dp.line.substring(nextNonSpace, dp.lineSize))
            if (let Some(atxHeading) <- atxHeading) {
                let open = OpenBlockParser.forHeading(atxHeading)
                return Some(BlockStartImpl.fastStart(open).fastAtIndex(dp.lineSize))
            }
        }

        let setextHeadingLevel = HeadingParser.getSetextHeadingLevel(line, nextNonSpace)
        if (setextHeadingLevel > 0) {
            let paragraph = if (let Some(p) <- matched.paragraph) {
                p.getParagraphLines()
            } else {
                SourceLines.empty()
            }
            if (!paragraph.isEmpty()) {
                let open = OpenBlockParser.forHeading(HeadingParser(setextHeadingLevel, paragraph))
                return Some(BlockStartImpl.fastStart(open).fastAtIndex(dp.lineSize).fastReplaceParagraphLines(
                    paragraph.getLines().size))
            }
        }

        return None
    }
}

class HtmlBlockParser <: AbstractBlockParser {
    private static let TAGNAME: String = "[A-Za-z][A-Za-z0-9-]*"
    private static let ATTRIBUTENAME: String = "[a-zA-Z_:][a-zA-Z0-9:._-]*"
    private static let UNQUOTEDVALUE: String = "[^\"'=<>`\\x00-\\x20]+"
    private static let SINGLEQUOTEDVALUE: String = "'[^']*'"
    private static let DOUBLEQUOTEDVALUE: String = "\"[^\"]*\""
    private static let ATTRIBUTEVALUE: String = "(?:" + UNQUOTEDVALUE + "|" + SINGLEQUOTEDVALUE + "|" + DOUBLEQUOTEDVALUE +
        ")"
    private static let ATTRIBUTEVALUESPEC: String = "(?:" + "\\s*=" + "\\s*" + ATTRIBUTEVALUE + ")"
    private static let ATTRIBUTE: String = "(?:" + "\\s+" + ATTRIBUTENAME + ATTRIBUTEVALUESPEC + "?)"

    public static let OPENTAG: String = "<${TAGNAME}${ATTRIBUTE}*" + "\\s*/?>"
    public static let CLOSETAG: String = "</" + TAGNAME + "\\s*[>]"

    public static var BLOCK_PATTERNS: Array<Array<Regex>> = [
        [Regex(""), Regex("")], // not used (no type 0)
        [
            Regex("^<(?:script|pre|style|textarea)(?:\\s|>|$)", IgnoreCase),
            Regex("</(?:script|pre|style|textarea)>", IgnoreCase)
        ],
        [
            Regex("^<!--"),
            Regex("-->")
        ],
        [
            Regex("^<[?]"),
            Regex("\\?>")
        ],
        [
            Regex("^<![A-Za-z]"),
            Regex(">")
        ],
        [
            Regex("^<!\\[CDATA\\["),
            Regex("\\]\\]>")
        ],
        [
            Regex(
                "^</?(?:" + "address|article|aside|" + "base|basefont|blockquote|body|" + "caption|center|col|colgroup|" +
                    "dd|details|dialog|dir|div|dl|dt|" + "fieldset|figcaption|figure|footer|form|frame|frameset|" +
                    "h1|h2|h3|h4|h5|h6|head|header|hr|html|" + "iframe|" + "legend|li|link|" + "main|menu|menuitem|" +
                    "nav|noframes|" + "ol|optgroup|option|" + "p|param|" + "search|section|source|summary|" +
                    "table|tbody|td|tfoot|th|thead|title|tr|track|" + "ul" + ")(?:\\s|[/]?[>]|$)",
                IgnoreCase
            ),
            Regex("") // terminated by blank line
        ],
        [
            Regex("^(?:" + OPENTAG + "|" + CLOSETAG + ")\\s*$", IgnoreCase),
            Regex("") // terminated by blank line
        ]
    ]

    private var block: HtmlBlock = HtmlBlock()
    private var closingPattern: ?Regex

    private var finished: Bool = false
    private var content: BlockContent = BlockContent()

    public init(closingPattern: Regex) {
        if (closingPattern.string().isEmpty()) {
            this.closingPattern = None
        } else {
            this.closingPattern = closingPattern
        }
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        if (finished) {
            return BlockContinue.none()
        }

        // Blank line ends type 6 and type 7 blocks
        if (state.isBlank() && closingPattern.isNone()) {
            return BlockContinue.none()
        } else {
            return BlockContinue.atIndex(state.getIndex())
        }
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        if (finished) {
            return
        }
        if (dp.blank && closingPattern.isNone()) {
            return
        }
        dp.contMatched = true
        dp.contNewIndex = dp.index
    }

    public func addLine(line: SourceLine): Unit {
        content.add(line.getContent())

        if (closingPattern?.matches(line.getContent()) == true) {
            finished = true
        }
    }

    public func closeBlock(): Unit {
        block.setLiteral(content.getString())
        content.reset()
    }
}

public class HtmlBlockParserFactory <: BlockParserFactory {
    private static let BLOCK_TAGS: HashSet<String> = HashSet<String>(
        [
            "address", "article", "aside", "base", "basefont", "blockquote", "body", "caption", "center", "col",
            "colgroup", "dd", "details", "dialog", "dir", "div", "dl", "dt", "fieldset", "figcaption", "figure",
            "footer", "form", "frame", "frameset", "h1", "h2", "h3", "h4", "h5", "h6", "head", "header", "hr",
            "html", "iframe", "legend", "li", "link", "main", "menu", "menuitem", "nav", "noframes", "ol",
            "optgroup", "option", "p", "param", "search", "section", "source", "summary", "table", "tbody", "td",
            "tfoot", "th", "thead", "title", "tr", "track", "ul"
        ]
    )

    public func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart> {
        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        var line = state.getLine().getContent()

        if (state.getIndent() < 4 && line[nextNonSpace] == b'<') {
            for (blockType in 1..8) {
                // Type 7 can not interrupt a paragraph
                if (blockType == 7 && (matchedBlockParser.getMatchedBlockParser().getBlock() is Paragraph ||
                    state.getActiveBlockParser().canHaveLazyContinuationLines())) {
                    continue
                }
                var opener: Regex = HtmlBlockParser.BLOCK_PATTERNS[blockType][0]
                var closer: Regex = HtmlBlockParser.BLOCK_PATTERNS[blockType][1]
                var matches: Bool = opener.matches(line[nextNonSpace..line.size])
                if (matches) {
                    return BlockStart.of(HtmlBlockParser(closer)).atIndex(state.getIndex())
                }
            }
        }
        return BlockStart.none()
    }

    static func fastTryStart(dp: DocumentParser, matched: OpenBlockParser): Option<BlockStartImpl> {
        let nextNonSpace = dp.nextNonSpace
        if (dp.indent >= 4 || nextNonSpace + 1 >= dp.lineSize || dp.lineBytes[nextNonSpace] != b'<') {
            return None
        }
        let allowType7 = !(matched.isParagraphFlag || dp.activeOp.canLazyFlag)
        if (let Some(blockType) <- matchBlockType(dp.lineBytes, dp.lineContent, nextNonSpace, dp.lineSize, allowType7)) {
            let closer: Regex = HtmlBlockParser.BLOCK_PATTERNS[blockType][1]
            let open = OpenBlockParser.forHtmlBlock(HtmlBlockParser(closer))
            return Some(BlockStartImpl.fastStart(open).fastAtIndex(dp.index))
        }
        return None
    }

    private static func foldAsciiLower(b: Byte): Byte {
        if (b >= b'A' && b <= b'Z') {
            return UInt8(Int64(b) + 32)
        }
        return b
    }

    private static func isAsciiLetter(b: Byte): Bool {
        return (b >= b'a' && b <= b'z') || (b >= b'A' && b <= b'Z')
    }

    private static func startsWithIgnoreCase(bytes: Array<Byte>, start: Int64, lineSize: Int64, lowerTag: String): Bool {
        if (start + lowerTag.size > lineSize) {
            return false
        }
        for (j in 0..lowerTag.size) {
            if (foldAsciiLower(bytes[start + j]) != lowerTag[j]) {
                return false
            }
        }
        return true
    }

    private static func startsWithExact(bytes: Array<Byte>, start: Int64, lineSize: Int64, text: String): Bool {
        if (start + text.size > lineSize) {
            return false
        }
        for (j in 0..text.size) {
            if (bytes[start + j] != text[j]) {
                return false
            }
        }
        return true
    }

    private static func isHtmlWhitespaceByte(b: Byte): Bool {
        return b == b' ' || b == b'\t' || b == b'\n' || b == b'\r' || b == UInt8(0x0B) || b == UInt8(0x0C)
    }

    private static func matchType1Tag(bytes: Array<Byte>, tagStart: Int64, lineSize: Int64): Bool {
        var nameLen: Int64 = 0
        if (startsWithIgnoreCase(bytes, tagStart, lineSize, "script")) {
            nameLen = 6
        } else if (startsWithIgnoreCase(bytes, tagStart, lineSize, "pre")) {
            nameLen = 3
        } else if (startsWithIgnoreCase(bytes, tagStart, lineSize, "style")) {
            nameLen = 5
        } else if (startsWithIgnoreCase(bytes, tagStart, lineSize, "textarea")) {
            nameLen = 8
        } else {
            return false
        }
        let next = tagStart + nameLen
        if (next >= lineSize) {
            return true
        }
        let b = bytes[next]
        return b == b'>' || isHtmlWhitespaceByte(b)
    }

    private static func matchType6Tag(bytes: Array<Byte>, line: String, tagStart: Int64, lineSize: Int64): Bool {
        if (tagStart >= lineSize || !isAsciiLetter(bytes[tagStart])) {
            return false
        }
        var i = tagStart + 1
        var hasUpper = bytes[tagStart] >= b'A' && bytes[tagStart] <= b'Z'
        while (i < lineSize) {
            let b = bytes[i]
            if ((b >= b'a' && b <= b'z') || (b >= b'0' && b <= b'9') || b == b'-') {
                i++
            } else if (b >= b'A' && b <= b'Z') {
                hasUpper = true
                i++
            } else {
                break
            }
        }
        if (i < lineSize) {
            let b = bytes[i]
            if (!(b == b'>' || isHtmlWhitespaceByte(b) ||
                (b == b'/' && i + 1 < lineSize && bytes[i + 1] == b'>'))) {
                return false
            }
        }
        let name = if (hasUpper) {
            line[tagStart..i].toLower()
        } else {
            line[tagStart..i]
        }
        return BLOCK_TAGS.contains(name)
    }

    private static func matchBlockType(
        bytes: Array<Byte>,
        line: String,
        start: Int64,
        lineSize: Int64,
        allowType7: Bool
    ): ?Int64 {
        let c1 = bytes[start + 1]
        if (c1 == b'?') {
            return Some(3)
        }
        if (c1 == b'!') {
            if (start + 3 < lineSize && bytes[start + 2] == b'-' && bytes[start + 3] == b'-') {
                return Some(2)
            }
            if (start + 2 < lineSize) {
                let c2 = bytes[start + 2]
                if (c2 == b'[') {
                    if (startsWithExact(bytes, start, lineSize, "<![CDATA[")) {
                        return Some(5)
                    }
                    return None
                }
                if (isAsciiLetter(c2)) {
                    return Some(4)
                }
            }
            return None
        }
        if (c1 == b'/') {
            let tagStart = start + 2
            if (matchType6Tag(bytes, line, tagStart, lineSize)) {
                return Some(6)
            }
            if (allowType7 && HtmlBlockParser.BLOCK_PATTERNS[7][0].matches(line[start..lineSize])) {
                return Some(7)
            }
            return None
        }
        if (isAsciiLetter(c1)) {
            let tagStart = start + 1
            if (matchType1Tag(bytes, tagStart, lineSize)) {
                return Some(1)
            }
            if (matchType6Tag(bytes, line, tagStart, lineSize)) {
                return Some(6)
            }
            if (allowType7 && HtmlBlockParser.BLOCK_PATTERNS[7][0].matches(line[start..lineSize])) {
                return Some(7)
            }
        }
        return None
    }
}

class IndentedCodeBlockParser <: AbstractBlockParser {
    private var block: IndentedCodeBlock = IndentedCodeBlock()
    private var lines: ArrayList<String> = ArrayList<String>()

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            return BlockContinue.atColumn(state.getColumn() + Parsing.CODE_BLOCK_INDENT)
        } else if (state.isBlank()) {
            return BlockContinue.atIndex(state.getNextNonSpaceIndex())
        } else {
            return BlockContinue.none()
        }
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        if (dp.indent >= Parsing.CODE_BLOCK_INDENT) {
            dp.contMatched = true
            dp.contNewColumn = dp.column + Parsing.CODE_BLOCK_INDENT
        } else if (dp.blank) {
            dp.contMatched = true
            dp.contNewIndex = dp.nextNonSpace
        }
    }

    public func addLine(line: SourceLine): Unit {
        lines.add(line.getContent())
    }

    public func closeBlock(): Unit {
        var lastNonBlank: Int64 = lines.size - 1
        while (lastNonBlank >= 0) {
            if (!Characters.isBlank(lines[lastNonBlank])) {
                break
            }
            lastNonBlank--
        }

        var sb: StringBuilder = StringBuilder()
        for (i in 0..lastNonBlank + 1) {
            sb.append(lines[i])
            sb.append('\n')
        }

        var literal: String = sb.toString()
        block.setLiteral(literal)
    }
}

public class IndentedCodeBlockParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, _: MatchedBlockParser): Option<BlockStart> {
        // An indented code block cannot interrupt a paragraph.
        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT && !state.isBlank() &&
            !(state.getActiveBlockParser().getBlock() is Paragraph)) {
            return BlockStart.of(IndentedCodeBlockParser()).atColumn(state.getColumn() + Parsing.CODE_BLOCK_INDENT)
        } else {
            return BlockStart.none()
        }
    }

    static func fastTryStart(dp: DocumentParser, _: OpenBlockParser): Option<BlockStartImpl> {
        if (dp.indent >= Parsing.CODE_BLOCK_INDENT && !dp.blank && !dp.activeOp.isParagraphFlag) {
            let open = OpenBlockParser.forIndented(IndentedCodeBlockParser())
            return Some(BlockStartImpl.fastStart(open).fastAtColumn(dp.column + Parsing.CODE_BLOCK_INDENT))
        }
        return None
    }
}

//@Derive[ToString, Equatable]
public enum State <: Equatable<State> & ToString {
    // Looking for the start of a definition, i.e. `[`
    | START_DEFINITION
    // Parsing the label, i.e. `foo` within `[foo]`
    | LABEL
    // Parsing the destination, i.e. `/url` in `[foo]: /url`
    | DESTINATION
    // Looking for the start of a title, i.e. the first `"` in `[foo]: /url "title"`
    | START_TITLE
    // Parsing the content of the title, i.e. `title` in `[foo]: /url "title"`
    | TITLE

    // End state, no matter what kind of lines we add, they won't be references
    | PARAGRAPH

    public operator func ==(that: State): Bool {
        match ((this, that)) {
            case (START_DEFINITION, START_DEFINITION) => true
            case (LABEL, LABEL) => true
            case (DESTINATION, DESTINATION) => true
            case (START_TITLE, START_TITLE) => true
            case (TITLE, TITLE) => true
            case (PARAGRAPH, PARAGRAPH) => true
            case _ => false
        }
    }

    public operator func !=(that: State): Bool {
        return !(this == that)
    }

    public func toString(): String {
       return match (this) {
            case START_DEFINITION => "START_DEFINITION"
            case LABEL => "LABEL"
            case DESTINATION => "DESTINATION"
            case START_TITLE => "START_TITLE"
            case TITLE => "TITLE"
            case PARAGRAPH => "PARAGRAPH"
        }
    }
}

/**
 * Parser for link reference definitions at the beginning of a paragraph.
 */
public class LinkReferenceDefinitionParser {
    private var state: State = State.START_DEFINITION

    private var paragraphLines: ArrayList<SourceLine> = ArrayList()
    private var definitions: ?ArrayList<LinkReferenceDefinition> = None
    private var sourceSpans: ?ArrayList<SourceSpan> = None
    private static let EMPTY_SOURCE_SPANS: ArrayList<SourceSpan> = ArrayList<SourceSpan>()
    private static let EMPTY_DEFINITIONS: ArrayList<LinkReferenceDefinition> = ArrayList<LinkReferenceDefinition>()

    private var label: ?StringBuilder = None
    private var destination: String = ""
    private var titleDelimiter: Byte = 0
    private var title: ?StringBuilder = None
    private var referenceValid: Bool = false
    private var referenceSourceSpanCount: Int64 = 0

    public func parse(line: SourceLine): Unit {
        paragraphLines.add(line)
        if (state == State.PARAGRAPH) {
            // We're in a paragraph now. Link reference definitions can only appear at the beginning, so once
            // we're in a paragraph, there's no going back.
            return
        }
        if (state == State.START_DEFINITION) {
            // 快速判断该行是否可能开始链接引用定义，避免为普通段落首行创建 Scanner
            let content = line.getContent()
            let bytes = unsafe { content.rawData() }
            let n = bytes.size
            var i = 0
            while (i < n) {
                let b = bytes[i]
                if (b == b' ' || b == b'\t' || b == b'\v' || b == b'\f' || b == b'\r' || b == b'\n') {
                    i++
                } else {
                    break
                }
            }
            if (n > 0 && (i >= n || bytes[i] != b'[')) {
                finishReference()
                state = State.PARAGRAPH
                return
            }
        }
        let scanner: Scanner = Scanner.of(SourceLines.of(line))
        var success = false
        while (scanner.hasNext()) {
            match (state) {
                case START_DEFINITION => success = startDefinition(scanner)
                case LABEL => success = labelFunc(scanner)
                case DESTINATION => success = destinationFunc(scanner)
                case START_TITLE => success = startTitle(scanner)
                case TITLE => success = titleFunc(scanner)
                case _ => throw IllegalStateException("Unknown parsing state: ${state.toString()}")
            }
            // Parsing failed, which means we fall back to treating text as a paragraph.
            if (!success) {
                state = State.PARAGRAPH
                // If parsing of the title part failed, we still have a valid reference that we can add, and we need to
                // do it before the source span for this line is added.
                finishReference()
                return
            }
        }
    }

    public func addSourceSpan(sourceSpan: SourceSpan): Unit {
        if (let Some(spans) <- sourceSpans) {
            spans.add(sourceSpan)
            // Clearing paragraphLines commits the current line to a valid definition. Its span arrives
            // after parsing, so record the boundary here.
            if (paragraphLines.isEmpty()) {
                referenceSourceSpanCount = spans.size
            }
        } else {
            let spans = ArrayList<SourceSpan>()
            spans.add(sourceSpan)
            sourceSpans = Some(spans)
            if (paragraphLines.isEmpty()) {
                referenceSourceSpanCount = 1
            }
        }
    }
    /**
     * @return the lines that are normal paragraph content, without newlines
     */
    func getParagraphLines(): SourceLines {
        return SourceLines.of(paragraphLines)
    }

    func getParagraphLinesShared(): SourceLines {
        return SourceLines.ofShared(paragraphLines)
    }

    func hasParagraphLines(): Bool {
        return !paragraphLines.isEmpty()
    }

    @Frozen
    func getParagraphSourceSpans(): ArrayList<SourceSpan> {
        if (let Some(spans) <- sourceSpans) {
            return spans
        }
        return EMPTY_SOURCE_SPANS
    }

    func hasParagraphSourceSpans(): Bool {
        if (let Some(spans) <- sourceSpans) {
            return !spans.isEmpty()
        }
        return false
    }

    @Frozen
    func getDefinitions(): ArrayList<LinkReferenceDefinition> {
        finishReference()
        if (let Some(defs) <- definitions) {
            return defs
        }
        return EMPTY_DEFINITIONS
    }

    public func getState(): State {
        return state
    }

    func removeLines(lines: Int): ArrayList<SourceSpan> {
        var removedSpans = ArrayList<SourceSpan>()
        if (let Some(spans) <- sourceSpans) {
            removedSpans = spans[max(spans.size - lines, 0)..spans.size]
            removeLast(lines, spans)
        }
        removeLast(lines, paragraphLines)
        return removedSpans
    }

    private func startDefinition(scanner: Scanner): Bool {
        // Finish any outstanding references now. We don't do this earlier because we need addSourceSpan to have been
        // called before we do it.
        finishReference()

        scanner.whitespace()
        if (!scanner.next('[')) {
            return false
        }

        state = State.LABEL
        label = StringBuilder()

        if (!scanner.hasNext()) {
            label?.append('\n')
        }
        return true
    }

    private func labelFunc(scanner: Scanner): Bool {
        let start: SourcePosition = scanner.position()
        if (!LinkScanner.scanLinkLabelContent(scanner)) {
            return false
        }

        label?.append(scanner.getSourceContent(start, scanner.position()))

        if (!scanner.hasNext()) {
            // label might continue on next line
            label?.append('\n')
            return true
        } else if (scanner.next(']')) {
            // end of label
            if (!scanner.next(':')) {
                return false
            }

            // spec: A link label can have at most 999 characters inside the square brackets.
            if ((label?.size ?? 0) > 999) {
                return false
            }

            let normalizedLabel: String = Escaping.normalizeLabelContent(label?.toString() ?? "")
            if (normalizedLabel.isEmpty()) {
                return false
            }

            state = State.DESTINATION

            scanner.whitespace()
            return true
        } else {
            return false
        }
    }

    private func destinationFunc(scanner: Scanner): Bool {
        scanner.whitespace()
        let start: SourcePosition = scanner.position()
        if (!LinkScanner.scanLinkDestination(scanner)) {
            return false
        }

        let rawDestination: String = scanner.getSourceContent(start, scanner.position())
        destination = if (rawDestination.startsWith("<")) {
            rawDestination[1..rawDestination.size - 1]
        } else {
            rawDestination
        }

        let whitespace: Int = scanner.whitespace()
        if (!scanner.hasNext()) {
            // Destination was at end of line, so this is a valid reference for sure (and maybe a title).
            // If not at end of line, wait for title to be valid first.
            referenceValid = true
            paragraphLines.clear()
        } else if (whitespace == 0) {
            // spec: The title must be separated from the link destination by whitespace
            return false
        }

        state = State.START_TITLE
        return true
    }

    private func startTitle(scanner: Scanner): Bool {
        scanner.whitespace()
        if (!scanner.hasNext()) {
            state = State.START_DEFINITION
            return true
        }

        titleDelimiter = 0
        let c: Byte = scanner.peek()
        match (c) {
            case b'"' | b'\'' => titleDelimiter = c
            case b'(' => titleDelimiter = b')'
            case _ => ()
        }

        if (titleDelimiter != 0) {
            state = State.TITLE
            title = StringBuilder()
            scanner.next()
            if (!scanner.hasNext()) {
                title?.append('\n')
            }
        } else {
            // There might be another reference instead, try that for the same character.
            state = State.START_DEFINITION
        }
        return true
    }

    private func titleFunc(scanner: Scanner): Bool {
        let start: SourcePosition = scanner.position()
        if (!LinkScanner.scanLinkTitleContent(scanner, titleDelimiter)) {
            // Invalid title, stop. Title collected so far must not be used.
            title = None
            return false
        }

        title?.append(scanner.getSourceContent(start, scanner.position()))

        if (!scanner.hasNext()) {
            // Title ran until the end of line, so continue on next line (until we find the delimiter)
            title?.append('\n')
            return true
        }

        // Skip delimiter character
        scanner.next()
        scanner.whitespace()
        if (scanner.hasNext()) {
            // spec: No further non-whitespace characters may occur on the line.
            // Title collected so far must not be used.
            title = None
            return false
        }
        referenceValid = true
        paragraphLines.clear()

        // See if there's another definition.
        state = State.START_DEFINITION
        return true
    }

    private func finishReference(): Unit {
        if (!referenceValid) {
            return
        }

        var d: String = Escaping.unescapeString(destination)
        // A title that is still open at the end of input is not a valid title.
        let t: ?String = if (state != State.TITLE && title.isSome()) {
            Escaping.unescapeString(title.getOrThrow().toString())
        } else {
            None
        }
        let definition = LinkReferenceDefinition(label.getOrThrow().toString(), d, t)
        if (let Some(spans) <- sourceSpans) {
            if (referenceSourceSpanCount > 0) {
                definition.setSourceSpans(spans[0..referenceSourceSpanCount])
                spans.remove(0..referenceSourceSpanCount)
            }
            referenceSourceSpanCount = 0
        }
        if (let Some(defs) <- definitions) {
            defs.add(definition)
        } else {
            let defs = ArrayList<LinkReferenceDefinition>()
            defs.add(definition)
            definitions = Some(defs)
        }

        label = None
        referenceValid = false
        destination = ""
        title = None
    }

    private static func removeLast<T>(n: Int, list: ArrayList<T>): Unit {
        if (n >= list.size) {
            list.clear()
        } else {
            list.remove(list.size - n..list.size)
        }
    }
}

class ListBlockParser <: AbstractBlockParser {
    private var block: ListBlock

    private var hadBlankLine: Bool = false
    private var linesAfterBlank: Int64 = -1

    public init(block: ListBlock) {
        this.block = block
    }

    public func isContainer(): Bool {
        return true
    }

    public func canContain(childBlock: Block): Bool {
        if (childBlock is ListItem) {
            // Another list item is added to this list block. If the previous line was blank, that means this list block
            // is "loose" (not tight).
            //
            // spec: A list is loose if any of its constituent list items are separated by blank lines
            if (hadBlankLine && linesAfterBlank == 1) {
                block.setTight(false)
                hadBlankLine = false
            }
            return true
        } else {
            return false
        }
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        if (state.isBlank()) {
            hadBlankLine = true
            linesAfterBlank = 0
        } else if (hadBlankLine) {
            linesAfterBlank++
        }
        // List blocks themselves don't have any markers, only list items. So try to stay in the list.
        // If there is a block start other than list item, canContain makes sure that this list is closed.
        return BlockContinue.atIndex(state.getIndex())
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        if (dp.blank) {
            hadBlankLine = true
            linesAfterBlank = 0
        } else if (hadBlankLine) {
            linesAfterBlank++
        }
        dp.contMatched = true
        dp.contNewIndex = dp.index
    }

    func fastListBlock(): ListBlock {
        return block
    }

    /**
     * Parse a list marker and return data on the marker or null.
     */
    public static func parseList(
        line: String,
        markerIndex: Int64,
        markerColumn: Int64,
        inParagraph: Bool
    ): Option<ListData> {
        var listMarker: ?ListMarkerData = parseListMarker(line, markerIndex)
        if (listMarker.isNone()) {
            return None
        }
        var listBlock: ListBlock = listMarker.getOrThrow().listBlock

        var indexAfterMarker: Int64 = listMarker.getOrThrow().indexAfterMarker
        var markerLength: Int64 = indexAfterMarker - markerIndex
        // marker doesn't include tabs, so counting them as columns directly is ok
        var columnAfterMarker: Int64 = markerColumn + markerLength
        // the column within the line where the content starts
        var contentColumn: Int64 = columnAfterMarker

        // See at which column the content starts if there is content
        var hasContent: Bool = false
        var length: Int64 = line.size
        for (i in indexAfterMarker..length) {
            var c = line[i]
            if (c == b'\t') {
                contentColumn += Parsing.columnsToNextTabStop(contentColumn)
            } else if (c == b' ') {
                contentColumn++
            } else {
                hasContent = true
                break
            }
        }

        if (inParagraph) {
            // If the list item is ordered, the start number must be 1 to interrupt a paragraph.
            if (let ol: OrderedList <- listBlock && ol.getStartNumber() != 1) {
                return None
            }
            // Empty list item can not interrupt a paragraph.
            if (!hasContent) {
                return None
            }
        }

        if (!hasContent || (contentColumn - columnAfterMarker) > Parsing.CODE_BLOCK_INDENT) {
            // If this line is blank or has a code block, default to 1 space after marker
            contentColumn = columnAfterMarker + 1
        }

        return ListData(listBlock, contentColumn)
    }

    private static func parseListMarker(line: String, index: Int64): Option<ListMarkerData> {
        var c = line[index]
        // spec: A bullet list marker is a -, +, or * character.
        if (c == b'-' || c == b'+' || c == b'*') {
            if (isSpaceTabOrEnd(line, index + 1)) {
                var bulletList: BulletList = BulletList(Rune(c))
                // bulletList.setBulletMarker(c)
                return ListMarkerData(bulletList, index + 1)
            } else {
                return None
            }
        } else {
            return parseOrderedList(line, index)
        }
    }

    // spec: An ordered list marker is a sequence of 1–9 arabic digits (0-9), followed by either a `.` character or a
    // `)` character.
    private static func parseOrderedList(line: String, index: Int64): Option<ListMarkerData> {
        var digits: Int64 = 0
        var length: Int64 = line.size
        for (i in index..length) {
            var c: Byte = line[i]
            match (c) {
                case '0' | '1' | '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' =>
                    digits++
                    if (digits > 9) {
                        return None
                    }
                case '.' | ')' =>
                    if (digits >= 1 && isSpaceTabOrEnd(line, i + 1)) {
                        var number: String = line[index..i]
                        var orderedList: OrderedList = OrderedList(Int64.parse(number), Rune(c))
                        return ListMarkerData(orderedList, i + 1)
                    } else {
                        return None
                    }
                case _ => return None
            }
        }
        return None
    }

    private static func isSpaceTabOrEnd(line: String, index: Int64): Bool {
        if (index < line.size) {
            match (line[index]) {
                case ' ' | '\t' => return true
                case _ => return false
            }
        } else {
            return true
        }
    }

    /**
     * Returns true if the two list items are of the same type,
     * with the same delimiter and bullet character. This is used
     * in agglomerating list items into lists.
     */
    public static func listsMatch(a: ListBlock, b: ListBlock): Bool {
        if (let ab: BulletList <- a && let bb: BulletList <- b) {
            return equals(ab.getBulletMarker(), bb.getBulletMarker())
        } else if (let ao: OrderedList <- a && let bo: OrderedList <- b) {
            return equals(ao.getDelimiter(), bo.getDelimiter())
        }
        return false
    }

    private static func equals(a: Option<Rune>, b: Option<Rune>): Bool {
        if (a == None) {
            return b == None
        } else {
            return a == b
        }
    }
}

public class ListBlockParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): Option<BlockStart> {
        var matched: AbstractBlockParser = matchedBlockParser.getMatchedBlockParser()

        if (state.getIndent() >= Parsing.CODE_BLOCK_INDENT) {
            return BlockStart.none()
        }
        var markerIndex: Int64 = state.getNextNonSpaceIndex()
        var markerColumn: Int64 = state.getColumn() + state.getIndent()
        // A paragraph that only has link reference definitions so far is still open (0.32).
        var inParagraph: Bool = matched is ParagraphParser
        var listData: ListData = ListBlockParser.parseList(state.getLine().getContent(), markerIndex, markerColumn,
            inParagraph) ?? return BlockStart.none()

        var newColumn: Int64 = listData.contentColumn
        var listItemParser: ListItemParser = ListItemParser(state.getIndent(), newColumn - state.getColumn())

        // prepend the list block if needed
        if (!(matched is ListBlockParser) || !(ListBlockParser.listsMatch(
            (matched.getBlock() as ListBlock).getOrThrow(),
            listData.listBlock
        ))) {
            var listBlockParser: ListBlockParser = ListBlockParser(listData.listBlock)
            // We start out with assuming a list is tight. If we find a blank line, we set it to loose later.
            listData.listBlock.setTight(true)

            var listBlock: Array<AbstractBlockParser> = [listBlockParser, listItemParser]
            return BlockStart.of(listBlock).atColumn(newColumn)
        } else {
            var listBlock: Array<AbstractBlockParser> = [listItemParser]
            return BlockStart.of(listBlock).atColumn(newColumn)
        }
    }

    static func fastTryStart(dp: DocumentParser, matched: OpenBlockParser): Option<BlockStartImpl> {
        if (dp.indent >= Parsing.CODE_BLOCK_INDENT) {
            return None
        }
        let markerIndex = dp.nextNonSpace
        let markerColumn = dp.column + dp.indent
        // A paragraph that only has link reference definitions so far is still open (0.32).
        let inParagraph = matched.isParagraphFlag
        let listDataOpt = ListBlockParser.parseList(dp.lineContent, markerIndex, markerColumn, inParagraph)
        if (listDataOpt.isNone()) {
            return None
        }
        let listData = listDataOpt.getOrThrow()

        let newColumn = listData.contentColumn
        let listItemParser = ListItemParser(dp.indent, newColumn - dp.column)

        var sameList = false
        if (let Some(lp) <- matched.listBlock) {
            sameList = ListBlockParser.listsMatch(lp.fastListBlock(), listData.listBlock)
        }
        if (!sameList) {
            let listBlockParser = ListBlockParser(listData.listBlock)
            listData.listBlock.setTight(true)
            let bs = BlockStartImpl.fastStart(OpenBlockParser.forListBlock(listBlockParser))
            bs.addOpenParser(OpenBlockParser.forListItem(listItemParser))
            return Some(bs.fastAtColumn(newColumn))
        } else {
            let bs = BlockStartImpl.fastStart(OpenBlockParser.forListItem(listItemParser))
            return Some(bs.fastAtColumn(newColumn))
        }
    }
}

class ListData {
    var listBlock: ListBlock
    var contentColumn: Int64

    init(listBlock: ListBlock, contentColumn: Int64) {
        this.listBlock = listBlock
        this.contentColumn = contentColumn
    }
}

class ListMarkerData {
    var listBlock: ListBlock
    var indexAfterMarker: Int64

    init(listBlock: ListBlock, indexAfterMarker: Int64) {
        this.listBlock = listBlock
        this.indexAfterMarker = indexAfterMarker
    }
}

class ListItemParser <: AbstractBlockParser {
    private var block: ListItem = ListItem()

    /**
     * Minimum number of columns that the content has to be indented (relative to the containing block) to be part of
     * this list item.
     */
    private var contentIndent: Int64

    private var lineBlank: Bool = false

    private var previousLineBlank: Bool = false

    public init(markerIndent: Int64, contentIndent: Int64) {
        this.contentIndent = contentIndent
        block.setMarkerIndent(markerIndent)
        block.setContentIndent(contentIndent)
    }

    public func isContainer(): Bool {
        return true
    }

    public func canContain(_: Block): Bool {
        if (previousLineBlank) {
            // A new block starts after a blank line, and blank lines after an empty list item end
            // the item, so this item already has a block before the blank line. That means the
            // list block is loose.
            //
            // spec: if any of its constituent list items directly contain two block-level elements
            // with a blank line between them
            if (let Some(parent) <- block.getParentFast()) {
                if (let lb: ListBlock <- parent) {
                    lb.setTight(false)
                }
            }
        }
        return true
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        // Only remember whether the previous line was blank, so that blank lines inside a block
        // that continues afterwards (e.g. a code block) don't affect if the list is tight.
        previousLineBlank = lineBlank
        lineBlank = state.isBlank()
        if (lineBlank) {
            if (block.getFirstChild().isNone()) {
                // Blank line after empty list item
                return BlockContinue.none()
            } else {
                return BlockContinue.atIndex(state.getNextNonSpaceIndex())
            }
        }

        if (state.getIndent() >= contentIndent) {
            return BlockContinue.atColumn(state.getColumn() + contentIndent)
        } else {
            return BlockContinue.none()
        }
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        previousLineBlank = lineBlank
        lineBlank = dp.blank
        if (lineBlank) {
            if (block.getFirstChild().isNone()) {
                return
            }
            dp.contMatched = true
            dp.contNewIndex = dp.nextNonSpace
            return
        }
        if (dp.indent >= contentIndent) {
            dp.contMatched = true
            dp.contNewColumn = dp.column + contentIndent
        }
    }
}

class ParagraphParser <: AbstractBlockParser {
    private var block: Paragraph = Paragraph()
    private var linkReferenceDefinitionParser: LinkReferenceDefinitionParser = LinkReferenceDefinitionParser()

    public func canHaveLazyContinuationLines(): Bool {
        return true
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(state: ParserState): Option<BlockContinue> {
        if (!state.isBlank()) {
            return BlockContinue.atIndex(state.getIndex())
        } else {
            return BlockContinue.none()
        }
    }

    public func addLine(line: SourceLine): Unit {
        linkReferenceDefinitionParser.parse(line)
    }

    public func addSourceSpan(sourceSpan: SourceSpan): Unit {
        // Some source spans might belong to link reference definitions, others to the paragraph.
        // The parser will handle that.
        linkReferenceDefinitionParser.addSourceSpan(sourceSpan)
    }

    @Frozen
    public func getDefinitions(): ArrayList<Definition> {
        let parsed = linkReferenceDefinitionParser.getDefinitions()
        let result = ArrayList<Definition>(parsed.size)
        for (def in parsed) {
            result.add(def)
        }
        return result
    }

    public func closeBlock(): Unit {
        for (def in linkReferenceDefinitionParser.getDefinitions()) {
            block.insertBefore(def)
        }

        if (!linkReferenceDefinitionParser.hasParagraphLines()) {
            block.unlink()
        } else if (linkReferenceDefinitionParser.hasParagraphSourceSpans()) {
            block.setSourceSpans(linkReferenceDefinitionParser.getParagraphSourceSpans())
        }
    }

    func fastFinalize(definitions: Definitions): Unit {
        let parsed = linkReferenceDefinitionParser.getDefinitions()
        if (!parsed.isEmpty()) {
            for (def in parsed) {
                definitions.addDefinition(def)
                block.insertBefore(def)
            }
        }
        if (!linkReferenceDefinitionParser.hasParagraphLines()) {
            block.unlink()
        } else if (linkReferenceDefinitionParser.hasParagraphSourceSpans()) {
            block.setSourceSpans(linkReferenceDefinitionParser.getParagraphSourceSpans())
        }
    }

    func fastTryContinue(dp: DocumentParser): Unit {
        if (!dp.blank) {
            dp.contMatched = true
            dp.contNewIndex = dp.index
        }
    }

    func fastAddLine(line: SourceLine): Unit {
        linkReferenceDefinitionParser.parse(line)
    }

    func addSourceSpanFast(sourceSpan: SourceSpan): Unit {
        linkReferenceDefinitionParser.addSourceSpan(sourceSpan)
    }

    public func parseInlines(inlineParser: InlineParser): Unit {
        let lines = linkReferenceDefinitionParser.getParagraphLinesShared()
        if (!lines.isEmpty()) {
            inlineParser.parse(lines, block)
        }
    }

    func parseInlinesFast(ip: InlineParserImpl): Unit {
        let lines = linkReferenceDefinitionParser.getParagraphLinesShared()
        if (!lines.isEmpty()) {
            ip.parse(lines, block)
        }
    }

    public func getParagraphLines(): SourceLines {
        return linkReferenceDefinitionParser.getParagraphLines()
    }
    func removeLines(lines: Int): ArrayList<SourceSpan> {
        return linkReferenceDefinitionParser.removeLines(lines)
    }
}

class ThematicBreakParser <: AbstractBlockParser {
    private var block: ThematicBreak = ThematicBreak()

    public init(literal: String) {
        block.setLiteral(literal)
    }

    @Frozen
    public func getBlock(): Block {
        return block
    }

    @Frozen
    public func tryContinue(_: ParserState): Option<BlockContinue> {
        // a horizontal rule can never container > 1 line, so fail to match
        return BlockContinue.none()
    }

    // spec: A line consisting of 0-3 spaces of indentation, followed by a sequence of three or more matching -, _, or *
    // characters, each followed optionally by any number of spaces, forms a thematic break.
    public static func isThematicBreak(line: String, index: Int64): Bool {
        var dashes: Int64 = 0
        var underscores: Int64 = 0
        var asterisks: Int64 = 0
        var length: Int64 = line.size
        for (i in index..length) {
            match (line[i]) {
                case '-' => dashes++
                case '_' => underscores++
                case '*' => asterisks++
                case ' ' | '\t' =>
                    // Allowed, even between markers
                    continue
                case _ => return false
            }
        }

        return ((dashes >= 3 && underscores == 0 && asterisks == 0) || (underscores >= 3 && dashes == 0 && asterisks == 0) ||
            (asterisks >= 3 && dashes == 0 && underscores == 0))
    }
}

public class ThematicBreakParserFactory <: BlockParserFactory {
    @Frozen
    public func tryStart(state: ParserState, _: MatchedBlockParser): Option<BlockStart> {
        if (state.getIndent() >= 4) {
            return BlockStart.none()
        }
        var nextNonSpace: Int64 = state.getNextNonSpaceIndex()
        var line = state.getLine().getContent()
        if (ThematicBreakParser.isThematicBreak(line, nextNonSpace)) {
            var literal: String = line[state.getIndex()..line.size]
            return BlockStart.of(ThematicBreakParser(literal)).atIndex(line.size)
        } else {
            return BlockStart.none()
        }
    }

    static func fastTryStart(dp: DocumentParser, _: OpenBlockParser): Option<BlockStartImpl> {
        if (dp.indent >= 4) {
            return None
        }
        let nextNonSpace = dp.nextNonSpace
        if (nextNonSpace < dp.lineSize && ThematicBreakParser.isThematicBreak(dp.lineContent, nextNonSpace)) {
            let literal: String = dp.lineContent[dp.index..dp.lineSize]
            let open = OpenBlockParser.forThematic(ThematicBreakParser(literal))
            return Some(BlockStartImpl.fastStart(open).fastAtIndex(dp.lineSize))
        }
        return None
    }
}
