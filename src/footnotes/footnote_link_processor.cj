package commonmark4cj.footnotes

/**
 * For turning e.g. `[^foo]` into a [FootnoteReference], and `^[foo]` into an [InlineFootnote].
 */
class FootnoteLinkProcessor <: LinkProcessor {
    public func process(linkInfo: LinkInfo, scanner: Scanner, context: InlineParserContext): ?LinkResult {
        if (let Some(marker) <- linkInfo.marker()) {
            if (marker.getLiteral() == "^") {
                // An inline footnote like ^[footnote text]. Note that we only get the marker here if
                // the option is enabled on the extension.
                return LinkResult.wrapTextIn(InlineFootnote(), linkInfo.afterTextBracket()).includeMarker()
            }
        }

        if (linkInfo.destination().isSome()) {
            // If it's an inline link, it can't be a footnote reference
            return LinkResult.none()
        }

        let text = linkInfo.text(scanner)
        if (!text.startsWith("^")) {
            // Footnote reference needs to start with [^
            return LinkResult.none()
        }

        if (let Some(label) <- linkInfo.label()) {
            if (context.getDefinition("LinkReferenceDefinition", label).isSome()) {
                // If there's a label after the text and the label has a definition -> it's a link,
                // and it should take preference, e.g. in `[^foo][bar]` if `[bar]` has a definition,
                // `[^foo]` won't be a footnote reference.
                return LinkResult.none()
            }
        }

        let label = text[1..text.size]
        // Check if we have a definition, otherwise ignore (same behavior as for link reference
        // definitions). Note that the definition parser already checked the syntax of the label, we
        // don't need to check again.
        if (context.getDefinition(FootnoteDefinitionType, label).isNone()) {
            return LinkResult.none()
        }

        // For footnotes, we only ever consume the text part of the link, not the label part (if
        // any)
        let position = linkInfo.afterTextBracket()
        // If the marker is `![`, we don't want to include the `!`, so start from bracket
        return LinkResult.replaceWith(FootnoteReference(label), position)
    }
}
