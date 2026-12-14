package commonmark4cj.headinganchor

class HeadingIdAttributeProvider <: AttributeProvider {
    private let idGenerator: IdGenerator

    private init(defaultId: String, prefix: String, suffix: String) {
        idGenerator = IdGenerator.builder()
            .defaultId(defaultId)
            .prefix(prefix)
            .suffix(suffix)
            .build()
    }

    public static func create(defaultId: String, prefix: String, suffix: String): HeadingIdAttributeProvider {
        return HeadingIdAttributeProvider(defaultId, prefix, suffix)
    }

    public func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit {
        if (let heading: Heading <- node) {
            let wordList = ArrayList<String>()
            heading.accept(WordsVisitor(wordList))

            var finalString = ""
            for (word in wordList) {
                finalString += word
            }
            finalString = finalString.trimAscii().toLower()

            attributes["id"] = idGenerator.generateId(finalString)
        }
    }
}

class WordsVisitor <: AbstractVisitor {
    private let wordList: ArrayList<String>

    init(wordList: ArrayList<String>) {
        this.wordList = wordList
    }

    public override func visit(text: Text): Unit {
        wordList.add(text.getLiteral())
    }

    public override func visit(code: Code): Unit {
        wordList.add(code.getLiteral())
    }
}
