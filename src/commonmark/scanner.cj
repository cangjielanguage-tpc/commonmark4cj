package commonmark4cj.commonmark

public class Scanner {

    /**
     * Character representing the end of input source (or outside of the text in case of the "previous" methods).
     * <p>
     * Note that we can use NULL to represent this because CommonMark does not allow those in the input (we replace them
     * in the beginning of parsing).
     */
    public static let END: Byte = b'\0'
    public static let END_RUNE: Rune = r'\0'

    // Lines without newlines at the end. The scanner will yield `\n` between lines because they're significant for
    // parsing and the let output. There is no `\n` after the last line.
    public let lines: ArrayList<SourceLine>
    // Which line we're at.
    public var lineIndex: Int
    // The index within the line. let index : If == length(), we pretend that there's a `\n` and only advance after we yield
    // that.
    public var index: Int
    private var index_rune: Rune = END_RUNE // 当前index的Rune
    private var index_next = (-1, -1) // (lineIndex, index) 下一个index的坐标(计算了Rune长度) 用于判断是否已进行peek

    // Current line or "" if at the end of the lines (using "" instead of None saves a None check)
    var line: SourceLine = SourceLine.of("", None)
    private var lineLength: Int = 0
    private var lineBytes: Array<Byte> = Array<Byte>(0, repeat: 0)

    Scanner(lines: ArrayList<SourceLine>, lineIndex: Int, index: Int) {
        this.lines = lines
        this.lineIndex = lineIndex
        this.index = index
        if (!lines.isEmpty()) {
            checkPosition(lineIndex, index)
            setLine(lines[lineIndex])
        }
    }

    public static func of(lines: SourceLines): Scanner {
        return Scanner(lines.getLines(), 0, 0)
    }

    public func peekRune(): Rune {
        if (index < lineLength) {
            let b = lineBytes[index]
            if (b < 0x80) {
                return Rune(UInt32(b))
            }
            if (index_next[0] > lineIndex || (index_next[0] == lineIndex && index_next[1] > index)) {
                return index_rune
            } else {
                let (r, len) = Rune.fromUtf8(lineBytes, index)
                index_rune = r
                index_next = (lineIndex, index + len)
                return index_rune
            }
        } else {
            if (lineIndex < lines.size - 1) {
                return r'\n'
            } else {
                // Don't return newline for end of last line
                return END_RUNE
            }
        }
    }
    public func peekLine(): String {
        if (index < lineLength) {
            return line.getContent()[index..]
        } else {
            if (lineIndex < lines.size - 1) {
                return '\n'
            } else {
                return ''
            }
        }
    }
    public func peek(): Byte {
        if (index < lineLength) {
            lineBytes[index]
        } else {
            if (lineIndex < lines.size - 1) {
                b'\n'
            } else {
                b'\0'
            }
        }
    }
    public func peekPrev(): Byte {
        if (index > 0) {
            lineBytes[index - 1]
        } else {
            if (lineIndex > 0) {
                b'\n'
            } else {
                b'\0'
            }
        }
    }

    public func peekCodePoint(): Rune {
        peekRune()
    }

    public func peekPreviousCodePoint(): Rune {
        if (index > 0) {
            let b = lineBytes[index - 1]
            if (b < 0x80) {
                return Rune(UInt32(b))
            }
            let (r, _) = Rune.getPreviousFromUtf8(lineBytes, index)
            return r
        } else {
            if (lineIndex > 0) {
                return r'\n'
            } else {
                return END_RUNE
            }
        }
    }

    public func hasNext(): Bool {
        if (index < lineLength) {
            return true
        } else {
            // No newline at end of last line
            return lineIndex < lines.size - 1
        }
    }

    public func next(): Unit {
        if (index < lineLength) {
            let b = lineBytes[index]
            if (b < HIGH_1_UInt8) {
                index++
                return
            }
            let len: Int = match (b) {
                case v where v < HIGH_3_UInt8 => 2
                case v where v < HIGH_4_UInt8 => 3
                case v where v < HIGH_5_UInt8 => 4
                case _ => throw IllegalStateException()
            }
            let nextIndex = index + len
            if (nextIndex <= lineLength) {
                index = nextIndex
            } else {
                lineIndex++
                if (lineIndex < lines.size) {
                    setLine(lines[lineIndex])
                } else {
                    setLine(SourceLine.of("", None))
                }
                index = 0
            }
        } else {
            lineIndex++
            if (lineIndex < lines.size) {
                setLine(lines[lineIndex])
            } else {
                setLine(SourceLine.of("", None))
            }
            index = 0
        }
    }

    // Fast scan for plain text: advances over bytes until a special character or end of input, returning the stopping byte.
    func skipText(special: BitSet): Byte {
        var idx = index
        let bytes = lineBytes
        let len = lineLength
        let w0 = special.words[0]
        let w1 = special.words[1]
        while (idx < len) {
            let b = bytes[idx]
            if (b < 64) {
                if (((w0 >> b) & 1) == 1) {
                    index = idx
                    return b
                }
                idx++
            } else if (b < 128) {
                if (((w1 >> (b % 64)) & 1) == 1) {
                    index = idx
                    return b
                }
                idx++
            } else {
                index = idx
                let r = peekRune()
                if (special.get(r)) {
                    return b
                }
                next()
                idx = index
            }
        }
        index = idx
        return peek()
    }
    public func next(b: Byte): Bool {
        if (peek() == b) {
            next()
            true
        } else {
            false
        }
    }

    /**
     * Check if the specified Rune is next and advance the position.
     *
     * @param c the Rune to check (including newline characters)
     * @return true if matched and position was advanced, false otherwise
     */
    public func nextRune(c: Rune): Bool {
        if (peekRune() == c) {
            next()
            return true
        } else {
            return false
        }
    }

    /**
     * Check if we have the specified content on the line and advanced the position. Note that if you want to match
     * newline characters, use {@link #next(Rune)}.
     *
     * @param content the text content to match on a single line (excluding newline characters)
     * @return true if matched and position was advanced, false otherwise
     */
    public func next(content: String): Bool {
        if (index < lineLength && index + content.size <= lineLength) {
            // Can't use startsWith because it's not available on CharSequence
            for (i in 0..content.size) {
                if (lineBytes[index + i] != content[i]) {
                    return false
                }
            }
            index += content.size
            return true
        } else {
            return false
        }
    }

    public func matchMultipleRune(c: Rune): Int {
        let size = if (c.isAscii()) {
            1
        } else {
            Rune.utf8Size(c)
        }
        var count: Int = 0
        while (peekRune() == c) {
            count += size
            next()
        }
        return count
    }
    public func matchMultiple(b: Byte): Int {
        if (b >= 0x80) {
            // 非 ASCII 字节必须按 Rune 步进，避免停留在 UTF-8 续字节上
            var count: Int = 0
            while (hasNext() && peek() == b) {
                count++
                next()
            }
            return count
        }
        var count: Int = 0
        while (true) {
            if (index < lineLength) {
                let bytes = lineBytes
                let len = lineLength
                var i = index
                while (i < len && bytes[i] == b) {
                    i++
                }
                if (i > index) {
                    count += i - index
                    index = i
                }
                if (i < len) {
                    return count
                }
            }
            if (lineIndex < lines.size - 1 && peek() == b) {
                count++
                next()
                continue
            }
            return count
        }
        return count
    }

    public func matches(matcher: CharMatcher): Int {
        var count: Int = 0
        while (matcher.matches(peek())) {
            count++
            next()
        }
        return count
    }

    public func whitespace(): Int {
        var count: Int = 0
        while (true) {
            match (peek()) {
                case ' ' | '\t' | '\n' | '\u{000B}' | '\f' | '\r' =>
                    count++
                    next()
                case _ => return count
            }
        }
        return count
    }

    public func find(c: Byte): Int {
        if (c == Scanner.END) {
            // 基线中 END 优先于匹配，find(END) 恒返回 -1，且扫描停在首个 NUL/输入末尾
            while (peek() != Scanner.END) {
                next()
            }
            return -1
        }
        var count: Int = 0
        while (true) {
            if (index < lineLength) {
                let bytes = lineBytes
                let len = lineLength
                var i = index
                while (i < len) {
                    let b = bytes[i]
                    if (b == c) {
                        count += i - index
                        index = i
                        return count
                    }
                    if (b >= 128) {
                        break
                    }
                    i++
                }
                if (i > index) {
                    count += i - index
                    index = i
                }
            }
            let cur = peek()
            if (cur == Scanner.END) {
                return -1
            } else if (cur == c) {
                return count
            }
            count++
            next()
        }
        return count
    }

    public func find(matcher: CharMatcher): Int {
        var count: Int = 0
        while (true) {
            let c = peek()
            if (c == END) {
                return -1
            } else if (matcher.matches(c)) {
                return count
            }
            count++
            next()
        }
        return count
    }

    /**
     * Find the nearest occurrence of {@code c} at or before the current position and at or after
     * {@code bound}.
     * <p>
     * The current character is included. If found, the scanner is left at the match. Otherwise it is
     * left at {@code bound} and {@code -1} is returned. {@link #END} is skipped and never matches.
     *
     * @param c character to find (including a newline)
     * @param bound inclusive lower bound, must not be after the current position
     * @return the number of characters moved backward, or {@code -1} if not found
     * @throws IllegalArgumentException if {@code bound} is after the current position or outside the input
     */
    public func findPrev(c: Byte, bound: SourcePosition): Int {
        checkLowerBound(bound)
        return findPrev(c, None, bound.lineIndex, bound.index)
    }

    /**
     * Find the nearest character matched by {@code matcher} at or before the current position and at
     * or after {@code bound}.
     * <p>
     * See {@link #findPrev(Byte, SourcePosition)} for the bound, {@link #END}, and a search with no
     * match. {@link #END} is not passed to {@code matcher}.
     *
     * @param matcher matcher applied to each character
     * @param bound inclusive lower bound, must not be after the current position
     * @return the number of characters moved backward, or {@code -1} if not found
     * @throws IllegalArgumentException if {@code bound} is after the current position or outside the input
     */
    public func findPrev(matcher: CharMatcher, bound: SourcePosition): Int {
        checkLowerBound(bound)
        return findPrev(END, matcher, bound.lineIndex, bound.index)
    }

    // matcher == None matches c exactly, so the char overload does not need a matcher.
    private func findPrev(c: Byte, matcher: ?CharMatcher, boundLine: Int, boundIndex: Int): Int {
        var count: Int = 0
        while (true) {
            let cur = peek()
            let matched = if (let Some(m) <- matcher) {
                cur != END && m.matches(cur)
            } else {
                cur != END && cur == c
            }
            if (matched) {
                return count
            }
            if (lineIndex == boundLine && index == boundIndex) {
                return -1
            }
            let lineBefore = lineIndex
            let indexBefore = index
            prev()
            // Beginning of input: prev() is a no-op, so stop instead of spinning.
            if (lineIndex == lineBefore && index == indexBefore) {
                return -1
            }
            count++
        }
        return -1
    }

    // Move back by one character, reversing next(). From index zero the position moves to the
    // previous line's length (the newline between lines). At the beginning of the input, including
    // an empty input, the position is left unchanged.
    private func prev(): Unit {
        if (index > 0) {
            // Step back to the start of the previous UTF-8 sequence so that index stays on a
            // character boundary (continuation bytes are 0b10xxxxxx).
            var start = index - 1
            while (start > 0 && (UInt32(line.getContent()[start]) & 0xC0u32) == 0x80u32) {
                start--
            }
            index = start
        } else if (lineIndex > 0) {
            lineIndex--
            if (lineIndex < lines.size) {
                setLine(lines[lineIndex])
            } else {
                // Landed past the end (after next() at EOF); same representation as next().
                setLine(SourceLine.of("", None))
            }
            index = lineLength
        }
        index_next = (-1, -1) // reset the peekRune cache after moving backward
    }

    // Don't expose the Int index, because it would be good if we could switch input to a Collection<String> of lines later
    // instead of one contiguous String.
    public func position(): SourcePosition {
        return SourcePosition(lineIndex, index)
    }

    public func setPosition(position: SourcePosition): Unit {
        checkPosition(position.lineIndex, position.index)
        this.lineIndex = position.lineIndex
        this.index = position.index
        setLine(lines[this.lineIndex])
        index_next = (-1, -1) // reset index_next
    }

    // Internal fast restore used by the inline parser after speculative parsing; the position is
    // always a previously observed valid scanner position.
    func restore(lineIndex: Int, index: Int): Unit {
        if (this.lineIndex != lineIndex) {
            this.lineIndex = lineIndex
            this.index = index
            setLine(lines[lineIndex])
        } else {
            this.index = index
        }
        index_next = (-1, -1)
    }

    func getSourceContent(begin: SourcePosition, end: SourcePosition): String {
        if (begin.lineIndex == end.lineIndex) {
            let content = lines[begin.lineIndex].getContent()
            if (begin.index == 0 && end.index == content.size) {
                return content
            }
            return content[begin.index..end.index]
        }
        let sb = StringBuilder()
        let first = lines[begin.lineIndex].getContent()
        sb.append(first[begin.index..first.size])
        for (i in begin.lineIndex + 1..end.lineIndex) {
            sb.append('\n')
            sb.append(lines[i].getContent())
        }
        sb.append('\n')
        let last = lines[end.lineIndex].getContent()
        sb.append(last[..end.index])
        return sb.toString()
    }

    // For cases where the caller appends the result to a StringBuilder, we could offer another method to avoid some
    // unnecessary copying.
    public func getSource(begin: SourcePosition, end: SourcePosition): SourceLines {
        if (begin.lineIndex == end.lineIndex) {
            // Shortcut for common case of text from a single line
            let line: SourceLine = lines[begin.lineIndex]
            let newContent: String = line.getContent()[begin.index..end.index]
            let sourceSpan = line.getSourceSpan()
            let newSourceSpan: ?SourceSpan = sourceSpan?.subSpan(begin.index, end.index)
            return SourceLines.of(SourceLine.of(newContent, newSourceSpan))
        } else {
            let sourceLines: SourceLines = SourceLines.empty()

            let firstLine: SourceLine = lines[begin.lineIndex]
            sourceLines.addLine(firstLine.substring(begin.index, firstLine.getContent().size))

            // Lines between begin and end (we are appending the full line)
            for (line in begin.lineIndex + 1..end.lineIndex) {
                sourceLines.addLine(lines[line])
            }

            let lastLine: SourceLine = lines[end.lineIndex]
            sourceLines.addLine(lastLine.substring(0, end.index))
            return sourceLines
        }
    }

    private func setLine(line: SourceLine): Unit {
        this.line = line
        let content = line.getContent()
        this.lineLength = content.size
        this.lineBytes = unsafe { content.rawData() }
    }

    /**
     * @throws IllegalArgumentException if {@code position} is outside the input
     */
    private func checkLowerBound(position: SourcePosition): Unit {
        // Empty input has no lines; its only position is the canonical (0, 0) cursor.
        if (lines.isEmpty()) {
            if (position.lineIndex != 0) {
                throw IllegalArgumentException("Line index ${position.lineIndex} out of range, number of lines: ${lines.size}")
            }
            if (position.index != 0) {
                throw IllegalArgumentException("Index ${position.index} out of range, line length: 0")
            }
        } else {
            checkPosition(position.lineIndex, position.index)
        }
        if (position.lineIndex > lineIndex || (position.lineIndex == lineIndex && position.index > index)) {
            throw IllegalArgumentException(
                "Bound line ${position.lineIndex} index ${position.index} is after the current position line ${lineIndex} index ${index}")
        }
    }

    private func checkPosition(lineIndex: Int, index: Int): Unit {
        if (lineIndex < 0 || lineIndex >= lines.size) {
            throw IllegalArgumentException("Line index ${lineIndex} out of range, number of lines: ${lines.size}")
        }
        let line: SourceLine = lines[lineIndex]
        if (index < 0 || index > line.getContent().size) {
            throw IllegalArgumentException("Index ${index} out of range, line length: ${line.getContent().size}")
        }
    }
}
