package commonmark4cj.headinganchor

/**
 * Extension for adding auto generated IDs to headings.
 *
 * Create it with [create] or [builder] and then configure it on the renderer builder.
 *
 * The heading text will be used to create the id. Multiple headings with the same text will result in
 * appending a hyphen and number. For example:
 *
 * ```
 * # Heading
 * # Heading
 * ```
 *
 * will result in
 *
 * ```
 * <h1 id="heading">Heading</h1>
 * <h1 id="heading-1">Heading</h1>
 * ```
 *
 * @see IdGenerator the IdGenerator class if just the ID generation part is needed
 */
public class HeadingAnchorExtension <: HtmlRendererExtension {
    private let defaultId: String
    private let idPrefix: String
    private let idSuffix: String

    init(builder: HeadingAnchorExtensionBuilder) {
        this.defaultId = builder.strDefaultId
        this.idPrefix = builder.strIdPrefix
        this.idSuffix = builder.strIdSuffix
    }

    /**
     * @return the extension built with default settings
     */
    public static func create(): Extension {
        return HeadingAnchorExtension(builder())
    }

    /**
     * @return a builder to configure the extension settings
     */
    public static func builder(): HeadingAnchorExtensionBuilder {
        return HeadingAnchorExtensionBuilder()
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.attributeProviderFactory({
            context => HeadingIdAttributeProvider.create(defaultId, idPrefix, idSuffix)
        })
    }
}

public class HeadingAnchorExtensionBuilder {
    var strDefaultId: String = "id"
    var strIdPrefix: String = ""
    var strIdSuffix: String = ""

    /**
     * @param value default value for the id to take if no generated id can be extracted. Default "id"
     * @return `this`
     */
    public func defaultId(value: String): HeadingAnchorExtensionBuilder {
        strDefaultId = value
        return this
    }

    /**
     * @param value set the value to be prepended to every id generated. Default ""
     * @return `this`
     */
    public func idPrefix(value: String): HeadingAnchorExtensionBuilder {
        strIdPrefix = value
        return this
    }

    /**
     * @param value set the value to be appended to every id generated. Default ""
     * @return `this`
     */
    public func idSuffix(value: String): HeadingAnchorExtensionBuilder {
        strIdSuffix = value
        return this
    }

    /**
     * @return a configured extension
     */
    public func build(): Extension {
        return HeadingAnchorExtension(this)
    }
}
