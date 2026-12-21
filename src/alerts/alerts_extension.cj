package commonmark4cj.alerts

func copyAllowedTypes(source: Map<String, String>): HashMap<String, String> {
    let copy = HashMap<String, String>()
    for ((alertType, title) in source) {
        copy.add(alertType, title)
    }
    return copy
}

/**
 * Extension for GFM alerts using `[!TYPE]` syntax (GitHub Flavored Markdown).
 *
 * Create with [create] or [builder] and configure on parser/renderer builders. Parsed alerts
 * become [Alert] blocks. If custom alert titles are allowed via [AlertsExtensionBuilder.allowCustomTitles],
 * the inline formatting of those titles will be parsed into [AlertTitle] nodes.
 */
public class AlertsExtension <: ParserExtension & HtmlRendererExtension & TextContentRendererExtension &
    MarkdownRendererExtension {
    /**
     * The standard GitHub Flavored Markdown (GFM) types that the extension enables by default.
     * These can be overwritten with [AlertsExtensionBuilder.setAllowedTypes].
     */
    public static let STANDARD_TYPES: HashMap<String, String> = createStandardTypes()

    private static func createStandardTypes(): HashMap<String, String> {
        let types = HashMap<String, String>()
        types.add("NOTE", "Note")
        types.add("TIP", "Tip")
        types.add("IMPORTANT", "Important")
        types.add("WARNING", "Warning")
        types.add("CAUTION", "Caution")
        return types
    }

    /** A map of alert marker (`[!TYPE]`) to the default title for that marker. */
    private let allowedTypes: HashMap<String, String>

    private let customTitlesAllowed: Bool
    private let nestedAlertsAllowed: Bool

    init(builder: AlertsExtensionBuilder) {
        this.allowedTypes = copyAllowedTypes(builder.allowedTypes)
        this.customTitlesAllowed = builder.customTitlesAllowed
        this.nestedAlertsAllowed = builder.nestedAlertsAllowed
    }

    public static func create(): Extension {
        return builder().build()
    }

    public static func builder(): AlertsExtensionBuilder {
        return AlertsExtensionBuilder()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        let allowedTypesSet = HashSet<String>()
        for ((alertType, _) in allowedTypes) {
            allowedTypesSet.add(alertType)
        }
        parserBuilder.customBlockParserFactory(
            AlertBlockParserFactory(allowedTypesSet, customTitlesAllowed, nestedAlertsAllowed))
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        let types = this.allowedTypes
        rendererBuilder.nodeRendererFactory({ context => AlertHtmlNodeRenderer(context, types) })
    }

    public override func ext(rendererBuilder: TextContentRendererBuilder): Unit {
        let types = this.allowedTypes
        rendererBuilder.nodeRendererFactory({ context => AlertTextContentNodeRenderer(context, types) })
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(AlertMarkdownNodeRendererFactory())
    }
}

/** Builder for configuring the alerts extension. */
public class AlertsExtensionBuilder {
    var allowedTypes: HashMap<String, String> = copyAllowedTypes(AlertsExtension.STANDARD_TYPES)
    var customTitlesAllowed: Bool = false
    var nestedAlertsAllowed: Bool = false

    /**
     * Sets which alert types will be recognized and parsed into [Alert] blocks,
     * completely overwriting any previous configuration.
     *
     * By default, [AlertsExtension.STANDARD_TYPES] are used.
     *
     * @param allowedTypes A map of alert type to the default title for that type. Must not be
     *     empty or contain any empty keys or values. Additionally, all alert types must be uppercase.
     * @return `this`
     */
    public func setAllowedTypes(allowedTypes: Map<String, String>): AlertsExtensionBuilder {
        if (allowedTypes.size == 0) {
            throw IllegalArgumentException("allowedTypes must not be empty")
        }
        for ((alertType, title) in allowedTypes) {
            validateTypeAndTitle(alertType, title)
        }
        this.allowedTypes = copyAllowedTypes(allowedTypes)
        return this
    }

    /**
     * Adds a custom alert type with a default title.
     *
     * This can also be used to override the default title of standard GFM types.
     *
     * @param type the alert type (must be uppercase)
     * @param title the default title for this alert type
     * @return `this`
     */
    public func addCustomType(alertType: String, title: String): AlertsExtensionBuilder {
        validateTypeAndTitle(alertType, title)
        allowedTypes.add(alertType, title)
        return this
    }

    /**
     * Allows or disallows custom titles on alerts. Inline formatting is supported within these
     * titles.
     *
     * @param allow Whether to allow or disallow custom titles on alerts.
     * @return `this`
     */
    public func allowCustomTitles(allow: Bool): AlertsExtensionBuilder {
        customTitlesAllowed = allow
        return this
    }

    /**
     * Allows or disallows parsing alerts within non-root blocks (`Document`).
     *
     * When disallowed, if an alert appears within another block, it will be parsed as a
     * regular `BlockQuote`.
     *
     * @param allow Whether to allow or disallow parsing alerts within non-root blocks.
     * @return `this`
     */
    public func allowNestedAlerts(allow: Bool): AlertsExtensionBuilder {
        nestedAlertsAllowed = allow
        return this
    }

    /**
     * @return a configured [Extension]
     */
    public func build(): Extension {
        return AlertsExtension(this)
    }

    private func validateTypeAndTitle(alertType: String, title: String): Unit {
        if (alertType.isEmpty()) {
            throw IllegalArgumentException("Type must not be empty")
        }
        if (alertType != alertType.toUpper()) {
            throw IllegalArgumentException("Type must be uppercase: ${alertType}")
        }
        if (title.isEmpty()) {
            throw IllegalArgumentException("Default title must not be empty: ${alertType}")
        }
    }
}
