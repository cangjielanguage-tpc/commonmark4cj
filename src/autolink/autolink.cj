package commonmark4cj.autolink

/**
 * Extension for automatically turning plain URLs and email addresses into links.
 *
 * Create it with [create] or [builder] and then configure it on the parser builder.
 * The parsed links are turned into normal [Link] nodes.
 */
public class AutolinkExtension <: ParserExtension {
    private let linkTypes: HashSet<AutolinkType>

    init(builder: AutolinkExtensionBuilder) {
        this.linkTypes = builder._linkTypes
    }

    /**
     * @return the extension with default options
     */
    public static func create(): Extension {
        return builder().build()
    }

    /**
     * @return a builder to configure the behavior of the extension.
     */
    public static func builder(): AutolinkExtensionBuilder {
        return AutolinkExtensionBuilder()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.postProcessor(AutolinkPostProcessor(linkTypes))
    }
}

public class AutolinkExtensionBuilder {
    var _linkTypes: HashSet<AutolinkType> = HashSet<AutolinkType>(
        [AutolinkType.URL, AutolinkType.EMAIL, AutolinkType.WWW])

    /**
     * @param linkTypes the link types that should be converted. By default, all [AutolinkType]s
     * are converted.
     * @return `this`
     */
    public func linkTypes(linkTypes: HashSet<AutolinkType>): AutolinkExtensionBuilder {
        if (linkTypes.isEmpty()) {
            throw IllegalArgumentException("linkTypes must not be empty")
        }
        this._linkTypes = HashSet<AutolinkType>(linkTypes)
        return this
    }

    /**
     * @param linkTypes the link types that should be converted. By default, all [AutolinkType]s
     * are converted.
     * @return `this`
     */
    public func linkTypes(linkTypes: Array<AutolinkType>): AutolinkExtensionBuilder {
        if (linkTypes.size == 0) {
            throw IllegalArgumentException("linkTypes must not be empty")
        }
        this._linkTypes = HashSet<AutolinkType>(linkTypes)
        return this
    }

    /**
     * @return a configured extension
     */
    public func build(): Extension {
        return AutolinkExtension(this)
    }
}
