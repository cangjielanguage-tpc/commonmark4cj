package commonmark4cj.headinganchor

class HeadingIdAttributeProvider <: AttributesAwareAttributeProvider {
    private let idGenerator: IdGenerator

    private init(defaultId: String, prefix: String, suffix: String) {
        idGenerator = IdGenerator.builder().defaultId(defaultId).prefix(prefix).suffix(suffix).build()
    }

    public static func create(defaultId: String, prefix: String, suffix: String): HeadingIdAttributeProvider {
        return HeadingIdAttributeProvider(defaultId, prefix, suffix)
    }

    private static let APPLICABLE_TAGS: Array<String> = ["h1", "h2", "h3", "h4", "h5", "h6"]

    public func shouldExtendAttributes(node: Node, tagName: String): Bool { // cjlint-ignore !G.FUN.02 接口方法签名要求
        if (tagName.size != 2) {
            return false
        }
        return tagName == "h1" || tagName == "h2" || tagName == "h3" ||
            tagName == "h4" || tagName == "h5" || tagName == "h6"
    }

    public func getApplicableTags(): ?Array<String> { // cjlint-ignore !G.FUN.02 接口方法签名要求
        return Some(APPLICABLE_TAGS)
    }

    public func setAttributes(node: Node, tagName: String, attributes: Attributes): Unit { // cjlint-ignore !G.FUN.02 接口方法签名要求
        if (let heading: Heading <- node) {
            attributes.put("id", idGenerator.generateId(headingIdText(heading)))
        }
    }

    public func setAttributes(node: Node, tagName: String, attributes: HashMap<String, String>): Unit { // cjlint-ignore !G.FUN.02 接口方法签名要求
        if (let heading: Heading <- node) {
            attributes["id"] = idGenerator.generateId(headingIdText(heading))
        }
    }
}

func headingIdText(heading: Heading): String {
    let wordList = ArrayList<String>(4)
    collectHeadingWords(heading, wordList)
    let sb = StringBuilder()
    for (word in wordList) {
        sb.append(word)
    }
    return sb.toString().trimAscii()
}

func collectHeadingWords(node: Node, wordList: ArrayList<String>): Unit {
    var child = node.getFirstChild()
    while (let Some(v) <- child) {
        child = v.getNext()
        if (let text: Text <- v) {
            wordList.add(text.getLiteral())
        } else if (let code: Code <- v) {
            wordList.add(code.getLiteral())
        } else {
            collectHeadingWords(v, wordList)
        }
    }
}
