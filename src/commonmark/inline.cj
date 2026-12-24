package commonmark4cj.commonmark

public abstract class EmphasisDelimiterProcessor <: DelimiterProcessor {
    private let delimiterChar: Rune
    private let delimiterText: String
    private let strongDelimiterText: String

    protected init(delimiterChar: Rune) {
        this.delimiterChar = delimiterChar
        this.delimiterText = delimiterChar.toString()
        this.strongDelimiterText = delimiterText * 2
    }

    public override func getOpeningCharacter(): Rune {
        return delimiterChar
    }

    public override func getClosingCharacter(): Rune {
        return delimiterChar
    }

    public override func getMinLength(): Int64 {
        return 1
    }

    func processFast(opening: Delimiter, closing: Delimiter, includeSourceSpans: Bool): Int {
        // "multiple of 3" rule for internal delimiter runs
        if ((opening.canCloseBool || closing.canOpenBool) && closing.getOriginalLength() % 3 != 0 &&
            (opening.getOriginalLength() + closing.getOriginalLength()) % 3 == 0) {
            return 0
        }

        var usedDelimiters = 0
        let emphasis: Node = if (opening.getLength() >= 2 && closing.getLength() >= 2) {
            usedDelimiters = 2
            StrongEmphasis(strongDelimiterText)
        } else {
            usedDelimiters = 1
            Emphasis(delimiterText)
        }

        let opener = opening.getOpener()
        let closerText = closing.getCloser()
        if (includeSourceSpans) {
            let sourceSpans = SourceSpans.empty()
            sourceSpans.addAllFromTexts(opening.getOpeners(usedDelimiters))
            for (node in Nodes.between(opener, closerText)) {
                emphasis.appendChild(node)
                sourceSpans.addAll(node.getSourceSpans())
            }
            sourceSpans.addAllFromTexts(closing.getClosers(usedDelimiters))
            emphasis.setSourceSpans(sourceSpans.getSourceSpans())
        } else {
            for (node in Nodes.between(opener, closerText)) {
                emphasis.appendChild(node)
            }
        }
        opener.insertAfter(emphasis)

        return usedDelimiters
    }

    public override func process(openingRun: DelimiterRun, closingRun: DelimiterRun): Int {
        // "multiple of 3" rule for internal delimiter runs
        if ((openingRun.canClose() || closingRun.canOpen()) && closingRun.getOriginalLength() % 3 != 0 &&
            (openingRun.getOriginalLength() + closingRun.getOriginalLength()) % 3 == 0) {
            return 0
        }

        var usedDelimiters = 0
        // calculate actual number of delimiters used from this closer
        let emphasis: Node = if (openingRun.getLength() >= 2 && closingRun.getLength() >= 2) {
            usedDelimiters = 2
            StrongEmphasis(strongDelimiterText)
        } else {
            usedDelimiters = 1
            Emphasis(delimiterText)
        }

        let sourceSpans = SourceSpans.empty()
        sourceSpans.addAllFromTexts(openingRun.getOpeners(usedDelimiters))

        let opener = openingRun.getOpener()
        for (node in Nodes.between(opener, closingRun.getCloser())) {
            emphasis.appendChild(node)
            sourceSpans.addAll(node.getSourceSpans())
        }

        sourceSpans.addAllFromTexts(closingRun.getClosers(usedDelimiters))

        emphasis.setSourceSpans(sourceSpans.getSourceSpans())
        opener.insertAfter(emphasis)

        return usedDelimiters
    }
}

public class UnderscoreDelimiterProcessor <: EmphasisDelimiterProcessor {
    public init() {
        super(r'_')
    }
}

public class AsteriskDelimiterProcessor <: EmphasisDelimiterProcessor {
    public init() {
        super(r'*')
    }
}
