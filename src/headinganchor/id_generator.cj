package commonmark4cj.headinganchor

/**
 * Generates strings to be used as identifiers.
 *
 * Use [builder] to create an instance.
 */
public class IdGenerator {
    // Mirrors Java's `[\w\-_]+` with Pattern.UNICODE_CHARACTER_CLASS: alphabetic characters
    // (including letter numbers and other alphabetic characters), marks, decimal digits,
    // connector punctuation and join controls.
    private static let allowedCharacters: Regex = Regex(
        "[\\p{Alphabetic}\\p{M}\\p{Nd}\\p{Pc}\\x{200C}\\x{200D}\\-_]+",
        [RegexFlag.Unicode]
    )
    private let identityMap: HashMap<String, Int64>
    private let prefix: String
    private let suffix: String
    private let defaultIdentifier: String

    init(builder: IdGeneratorBuilder) {
        this.defaultIdentifier = builder.strDefaultId
        this.prefix = builder.strPrefix
        this.suffix = builder.strSuffix
        this.identityMap = HashMap<String, Int64>()
    }

    /**
     * @return a new builder with default arguments
     */
    public static func builder(): IdGeneratorBuilder {
        return IdGeneratorBuilder()
    }

    /**
     * Generate an ID based on the provided text and previously generated IDs.
     *
     * This method is not thread safe, concurrent calls can end up with non-unique identifiers.
     *
     * @param text text that the identifier should be based on. Will be normalised, then used to generate the
     * identifier.
     * @return `text` if this is the first instance that the `text` has been passed to the method.
     * Otherwise, `text + "-" + X` will be returned, where X is the number of times that `text` has previously
     * been passed in. If `text` is empty, the default identifier given in the constructor will be used.
     */
    public func generateId(text: ?String): String {
        var normalizedIdentity: String = match (text) {
            case Some(value) => normalizeText(value)
            case None => defaultIdentifier
        }

        if (normalizedIdentity.isEmpty()) {
            normalizedIdentity = defaultIdentifier
        }

        if (let Some(currentCount) <- identityMap.get(normalizedIdentity)) {
            identityMap[normalizedIdentity] = currentCount + 1
            return prefix + normalizedIdentity + "-" + currentCount.toString() + suffix
        } else {
            identityMap[normalizedIdentity] = 1
            return prefix + normalizedIdentity + suffix
        }
    }

    /**
     * Assume we've been given a space separated text.
     *
     * @param text text to normalize to an ID
     */
    private func normalizeText(text: String): String {
        let arr: Array<Byte> = unsafe { text.rawData() }
        let n = arr.size
        var allAscii = true
        var i = 0
        while (i < n) {
            if (arr[i] >= 0x80) {
                allAscii = false
                break
            }
            i++
        }
        if (allAscii) {
            let out = Array<Byte>(n, repeat: 0)
            var dst = 0
            var changed = false
            i = 0
            while (i < n) {
                let b = arr[i]
                var c = b
                if (c >= b'A' && c <= b'Z') {
                    c = b + 32
                    changed = true
                } else if (c == b' ') {
                    c = b'-'
                    changed = true
                }
                if ((c >= b'a' && c <= b'z') || (c >= b'0' && c <= b'9') || c == b'-' || c == b'_') {
                    out[dst] = c
                    dst++
                } else {
                    changed = true
                }
                i++
            }
            if (!changed && dst == n) {
                return text
            }
            return unsafe { String.withRawData(out[0..dst]) }
        }
        let firstPassNormalising: String = text.toLower().replace(" ", "-")

        let sb = StringBuilder()
        for (matchData in allowedCharacters.findAll(firstPassNormalising)) {
            sb.append(matchData.matchString())
        }
        return sb.toString()
    }
}

public class IdGeneratorBuilder {
    var strDefaultId: String = "id"
    var strPrefix: String = ""
    var strSuffix: String = ""

    public func build(): IdGenerator {
        return IdGenerator(this)
    }

    /**
     * @param value default value for the id to take if no generated id can be extracted. Default "id"
     * @return `this`
     */
    public func defaultId(value: String): IdGeneratorBuilder {
        strDefaultId = value
        return this
    }

    /**
     * @param value set the value to be prepended to every id generated. Default ""
     * @return `this`
     */
    public func prefix(value: String): IdGeneratorBuilder {
        strPrefix = value
        return this
    }

    /**
     * @param value set the value to be appended to every id generated. Default ""
     * @return `this`
     */
    public func suffix(value: String): IdGeneratorBuilder {
        strSuffix = value
        return this
    }
}
