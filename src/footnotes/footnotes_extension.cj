package commonmark4cj.footnotes

/**
 * Extension for footnotes with syntax like GitHub Flavored Markdown:
 *
 * ```
 * Some text with a footnote[^1].
 *
 * [^1]: The text of the footnote.
 * ```
 *
 * The `[^1]` is a [FootnoteReference], with "1" being the label. The line with `[^1]: ...` is a
 * [FootnoteDefinition], with the contents as child nodes.
 *
 * All the footnotes (definitions) will be rendered in a list at the end of a document, no matter
 * where they appear in the source. The footnotes will be numbered starting from 1 depending on the
 * order in which they appear in the text. The footnote reference is a link to the footnote, and
 * from the footnote there is a link back to the reference (or multiple).
 *
 * There is also optional support for inline footnotes via
 * [FootnotesExtensionBuilder.inlineFootnotes].
 */
public class FootnotesExtension <: ParserExtension & HtmlRendererExtension & MarkdownRendererExtension {
    private let inlineFootnotes: Bool

    init(inlineFootnotes: Bool) {
        this.inlineFootnotes = inlineFootnotes
    }

    /** The extension with the default configuration (no support for inline footnotes). */
    public static func create(): Extension {
        return builder().build()
    }

    public static func builder(): FootnotesExtensionBuilder {
        return FootnotesExtensionBuilder()
    }

    public override func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder
            .customBlockParserFactory(FootnoteBlockParserFactory())
            .linkProcessor(FootnoteLinkProcessor())
        if (inlineFootnotes) {
            parserBuilder.linkMarker(r'^')
        }
    }

    public override func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({ context => FootnoteHtmlNodeRenderer(context) })
    }

    public override func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(FootnoteMarkdownNodeRendererFactory())
    }
}

/** Builder for configuring the footnotes extension. */
public class FootnotesExtensionBuilder {
    private var _inlineFootnotes: Bool = false

    /**
     * Enable support for inline footnotes without definitions, e.g.:
     *
     * ```
     * Some text^[this is an inline footnote]
     * ```
     */
    public func inlineFootnotes(inlineFootnotesEnabled: Bool): FootnotesExtensionBuilder {
        this._inlineFootnotes = inlineFootnotesEnabled
        return this
    }

    public func build(): FootnotesExtension {
        return FootnotesExtension(_inlineFootnotes)
    }
}
