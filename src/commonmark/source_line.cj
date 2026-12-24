package commonmark4cj.commonmark

/**
 * A set of lines ({@link SourceLine}) from the input source.
 */
public class SourceLines {
    private var lines: ArrayList<SourceLine> = ArrayList()

    public static func empty(): SourceLines {
        return SourceLines()
    }

    public static func of(sourceLine: SourceLine): SourceLines {
        let sourceLines: SourceLines = SourceLines()
        sourceLines.addLine(sourceLine)
        return sourceLines
    }

    @Frozen
    public static func of(sourceLines: ArrayList<SourceLine>): SourceLines {
        let result: SourceLines = SourceLines()
        for (line in sourceLines) {
            result.lines.add(line)
        }
        return result
    }

    // 内部共享底层列表，调用方需保证不再修改传入列表（性能优化，避免逐段落复制）
    static func ofShared(sourceLines: ArrayList<SourceLine>): SourceLines {
        let result: SourceLines = SourceLines()
        result.lines = sourceLines
        return result
    }

    public func addLine(sourceLine: SourceLine): Unit {
        lines.add(sourceLine)
    }

    @Frozen
    public func getLines(): ArrayList<SourceLine> {
        return lines
    }

    public func isEmpty(): Bool {
        return lines.isEmpty()
    }

    public func getContent(): String {
        if (lines.size == 0) {
            return ""
        }
        if (lines.size == 1) {
            return lines[0].getContent()
        }
        let sb: StringBuilder = StringBuilder()
        for (i in 0..lines.size) {
            if (i != 0) {
                sb.append('\n')
            }
            sb.append(lines[i].getContent())
        }
        return sb.toString()
    }

    public func hasSourceSpans(): Bool {
        for (line in lines) {
            if (line.getSourceSpan().isSome()) {
                return true
            }
        }
        return false
    }

    @Frozen
    public func getSourceSpans(): ArrayList<SourceSpan> {
        let sourceSpans: ArrayList<SourceSpan> = ArrayList()
        for (line in lines) {
            let sourceSpan = line.getSourceSpan()
            if (let Some(sourceSpan) <- sourceSpan) {
                sourceSpans.add(sourceSpan)
            }
        }
        return sourceSpans
    }
}

/**
 * A line or part of a line from the input source.
 */
public class SourceLine {
    private let content: String
    private let sourceSpan: ?SourceSpan

    @Frozen
    public static func of(content: String, sourceSpan: ?SourceSpan): SourceLine {
        return SourceLine(content, sourceSpan)
    }

    @Frozen
    private SourceLine(content: String, sourceSpan: ?SourceSpan) {
        this.content = content
        this.sourceSpan = sourceSpan
    }

    @Frozen
    public func getContent(): String {
        return content
    }

    @Frozen
    public func getSourceSpan(): ?SourceSpan {
        return sourceSpan
    }

    public func substring(beginIndex: Int, endIndex: Int): SourceLine {
        let newContent: String = content[beginIndex..endIndex]
        var newSourceSpan: ?SourceSpan = None
        if (let Some(sourceSpan) <- sourceSpan) {
            let length: Int = endIndex - beginIndex
            if (length != 0) {
                let columnIndex: Int = sourceSpan.getColumnIndex() + beginIndex
                let inputIndex: Int = sourceSpan.getInputIndex() + beginIndex
                newSourceSpan = SourceSpan.of(sourceSpan.getLineIndex(), columnIndex, inputIndex, length)
            }
        }
        return SourceLine.of(newContent, newSourceSpan)
    }
}
