package commonmark4cj.footnotes

func renderChildren(parent: Node, render: (Node) -> Unit): Unit {
    var node: ?Node = parent.getFirstChild()
    while (let Some(v) <- node) {
        node = v.getNext()
        render(v)
    }
}

/**
 * HTML rendering for footnotes.
 *
 * Footnotes are numbered according to the order of references, starting at 1. Definitions are
 * rendered at the end of the document, regardless of where the definition was in the source, and
 * ordered by number. Definitions have links back to their references (one or more).
 *
 * Nested footnotes: text in footnote definitions can reference other footnotes, even ones that
 * aren't referenced in the main text. We start with the references in the main text, then perform a
 * breadth-first search over references inside definitions to find all definitions that need to be
 * rendered before rendering them (backrefs require knowing all references up front).
 */
class NodeKeyMap<V> {
    private let keys: ArrayList<Node> = ArrayList<Node>()
    private let values: ArrayList<V> = ArrayList<V>()

    func get(key: Node): ?V {
        let n = keys.size
        var i = 0
        while (i < n) {
            if (refEq(keys[i], key)) {
                return Some<V>(values[i])
            }
            i++
        }
        return None
    }

    func add(key: Node, value: V): Unit {
        let n = keys.size
        var i = 0
        while (i < n) {
            if (refEq(keys[i], key)) {
                values[i] = value
                return
            }
            i++
        }
        keys.add(key)
        values.add(value)
    }
}

class FootnoteHtmlNodeRenderer <: NodeRenderer {
    private let html: HtmlWriter
    private let context: HtmlNodeRendererContext
    private let extendSection: Bool
    private let extendSup: Bool
    private let extendA: Bool
    private let extendLi: Bool
    private let extendP: Bool

    /** All definitions (even potentially unused ones), for looking up references */
    private var definitionMap: HashMap<String, FootnoteDefinition> = HashMap<String, FootnoteDefinition>()

    /** Definitions that were referenced, in order in which they should be rendered. */
    private let referencedDefinitions: NodeKeyMap<ReferencedDefinition> = NodeKeyMap<ReferencedDefinition>()
    private let referencedOrder: ArrayList<Node> = ArrayList<Node>()

    /**
     * Information about references that should be rendered as footnotes. This doesn't contain all
     * references, just the ones from inside definitions.
     */
    private let references: NodeKeyMap<ReferenceEntry> = NodeKeyMap<ReferenceEntry>()

    public init(context: HtmlNodeRendererContext) {
        this.html = context.getWriter()
        this.context = context
        this.extendSection = context.mayHaveAttributeProviders("section")
        this.extendSup = context.mayHaveAttributeProviders("sup")
        this.extendA = context.mayHaveAttributeProviders("a")
        this.extendLi = context.mayHaveAttributeProviders("li")
        this.extendP = context.mayHaveAttributeProviders("p")
    }

    private func extendSectionAttrs(node: Node, attrs: Attributes): Attributes {
        return if (extendSection) {
            context.extendAttributes(node, "section", attrs)
        } else {
            attrs
        }
    }

    private func extendSupAttrs(node: Node, attrs: Attributes): Attributes {
        return if (extendSup) {
            context.extendAttributes(node, "sup", attrs)
        } else {
            attrs
        }
    }

    private func extendAAttrs(node: Node, attrs: Attributes): Attributes {
        return if (extendA) {
            context.extendAttributes(node, "a", attrs)
        } else {
            attrs
        }
    }

    private func extendLiAttrs(node: Node, attrs: Attributes): Attributes {
        return if (extendLi) {
            context.extendAttributes(node, "li", attrs)
        } else {
            attrs
        }
    }

    private func extendPAttrs(node: Node, attrs: Attributes): Attributes {
        return if (extendP) {
            context.extendAttributes(node, "p", attrs)
        } else {
            attrs
        }
    }

    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([FootnoteReferenceType, InlineFootnoteType, FootnoteDefinitionType])
    }

    public override func beforeRoot(rootNode: Node): Unit {
        // Collect all definitions first, so we can look them up when encountering a reference
        // later.
        if (let rootDef: FootnoteDefinition <- rootNode) {
            addDefinition(rootDef)
            return
        }
        collectDefinitions(rootNode)
    }

    private func addDefinition(definition: FootnoteDefinition): Unit {
        let key = Escaping.normalizeLabelContent(definition.getLabel())
        if (!definitionMap.contains(key)) {
            definitionMap.add(key, definition)
        }
    }

    private func collectDefinitions(parent: Node): Unit {
        var node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            if (v.getFastKind() == 101) {
                if (let definition: FootnoteDefinition <- v) {
                    addDefinition(definition)
                }
            } else {
                collectDefinitions(v)
            }
        }
    }

    public override func render(node: Node): Unit {
        if (node.getFastKind() == 102) {
            if (let reference: FootnoteReference <- node) {
                renderReferenceNode(reference)
            }
        } else if (node.getFastKind() == 103) {
            if (let inlineFootnote: InlineFootnote <- node) {
                renderInlineFootnoteNode(inlineFootnote)
            }
        }
    }

    private func renderReferenceNode(reference: FootnoteReference): Unit {
        // This is called for all references, even ones inside definitions that we render at the
        // end. Inside definitions, we have registered the reference already.
        let (found, info) = getReference(reference)
        let effective: ?ReferenceInfo = if (found) {
            info
        } else {
            tryRegisterReference(reference)
        }
        if (let Some(ri) <- effective) {
            renderReference(reference, ri)
        } else {
            // A reference without a corresponding definition is rendered as plain text
            html.text("[^${reference.getLabel()}]")
        }
    }

    private func renderInlineFootnoteNode(inlineFootnote: InlineFootnote): Unit {
        let (found, existing) = getReference(inlineFootnote)
        let info: ReferenceInfo = if (found && existing.isSome()) {
            existing.getOrThrow()
        } else {
            registerReference(inlineFootnote, None)
        }
        renderReference(inlineFootnote, info)
    }

    public override func afterRoot(_: Node): Unit {
        // Now render the referenced definitions if there are any.
        if (referencedOrder.isEmpty()) {
            return
        }

        let firstDef = referencedOrder[0]
        let attrs = Attributes()
        attrs.put("class", "footnotes")
        attrs.put("data-footnotes", None)
        html.tag("section", extendSectionAttrs(firstDef, attrs))
        html.line()
        html.tag("ol")
        html.line()

        // Check whether there are any footnotes inside the definitions that we're about to render.
        // For those, we might need to render more definitions. So do a breadth-first search to find
        // all relevant definitions.
        let check = ArrayList<Node>()
        for (def in referencedOrder) {
            check.add(def)
        }
        var checkIndex: Int64 = 0
        while (checkIndex < check.size) {
            let def = check[checkIndex]
            checkIndex++
            scanChildren(def, check)
        }

        for (def in referencedOrder) {
            // This will also render any footnote references inside definitions
            renderDefinition(def, referencedDefinitions.get(def).getOrThrow())
        }

        html.raw("</ol>")
        html.line()
        html.raw("</section>")
        html.line()
    }

    /**
     * Scan children of a definition for references, without descending into nested inline
     * footnotes (those are queued separately for breadth-first processing).
     */
    private func scanChildren(parent: Node, queue: ArrayList<Node>): Unit {
        var node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            let kind = v.getFastKind()
            if (kind == 102) {
                if (let reference: FootnoteReference <- v) {
                    handleReference(reference, queue)
                }
            } else if (kind == 103) {
                if (let inlineFootnote: InlineFootnote <- v) {
                    queue.add(inlineFootnote)
                    putReference(inlineFootnote, registerReference(inlineFootnote, None))
                }
            } else {
                scanChildren(v, queue)
            }
        }
    }

    private func handleReference(reference: FootnoteReference, queue: ArrayList<Node>): Unit {
        if (let Some(definition) <- lookupDefinition(reference.getLabel())) {
            if (findReferenced(definition).isNone()) {
                queue.add(definition)
            }
            putReference(reference, registerReference(definition, Some(definition.getLabel())))
        }
    }

    private func lookupDefinition(label: String): ?FootnoteDefinition {
        return definitionMap.get(Escaping.normalizeLabelContent(label))
    }

    private func findReferenced(node: Node): ?ReferencedDefinition {
        return referencedDefinitions.get(node)
    }

    private func getReference(node: Node): (Bool, ?ReferenceInfo) {
        if (let Some(entry) <- references.get(node)) {
            return (true, entry.info)
        }
        return (false, None)
    }

    private func putReference(node: Node, info: ?ReferenceInfo): Unit {
        references.add(node, ReferenceEntry(info))
    }

    private func tryRegisterReference(reference: FootnoteReference): ?ReferenceInfo {
        if (let Some(definition) <- lookupDefinition(reference.getLabel())) {
            return registerReference(definition, Some(definition.getLabel()))
        }
        return None
    }

    private func registerReference(node: Node, label: ?String): ReferenceInfo {
        // The first referenced definition gets number 1, second one 2, etc.
        let existing = findReferenced(node)
        let referenced: ReferencedDefinition = if (let Some(v) <- existing) {
            v
        } else {
            let num = referencedOrder.size + 1
            let key = definitionKey(label, num)
            let created = ReferencedDefinition(num, key)
            referencedDefinitions.add(node, created)
            referencedOrder.add(node)
            created
        }
        let definitionNumber = referenced.definitionNumber
        // The reference number for that particular definition. E.g. if there's two references for
        // the same definition, the first one is 1, the second one 2, etc. This is needed to give
        // each reference a unique ID so that each reference can get its own backlink from the
        // definition.
        let refNumber = referenced.references.size + 1
        let key = referenced.definitionKey
        let id = referenceId(key, refNumber)
        referenced.references.add(id)

        return ReferenceInfo(id, definitionId(key), definitionNumber)
    }

    private func renderReference(node: Node, referenceInfo: ReferenceInfo): Unit {
        let supAttributes = Attributes()
        supAttributes.put("class", "footnote-ref")
        html.tag("sup", extendSupAttrs(node, supAttributes))

        let href = "#${referenceInfo.definitionId}"
        let attrs = Attributes()
        attrs.put("href", href)
        attrs.put("id", referenceInfo.id)
        attrs.put("data-footnote-ref", None)
        html.tag("a", extendAAttrs(node, attrs))
        html.raw("${referenceInfo.definitionNumber}")
        html.raw("</a>")
        html.raw("</sup>")
    }

    private func renderDefinition(definition: Node, referenced: ReferencedDefinition): Unit {
        let attrs = Attributes()
        attrs.put("id", definitionId(referenced.definitionKey))
        html.tag("li", extendLiAttrs(definition, attrs))
        html.line()

        let lastChild = definition.getLastChild()
        if (let Some(last) <- lastChild && last is Paragraph) {
            // Add backlinks into last paragraph before </p>. This is what GFM does.
            let lastParagraph = (last as Paragraph).getOrThrow()
            var node: ?Node = definition.getFirstChild()
            while (let Some(v) <- node && v != lastParagraph) {
                if (v is Paragraph) {
                    // Because we're manually rendering the <p> for the last paragraph, do the same
                    // for all other paragraphs for consistency (Paragraph rendering might be
                    // overwritten by a custom renderer).
                    if (extendP) {
                        html.tag("p", context.extendAttributes(v, "p", Attributes()))
                    } else {
                        html.raw("<p>")
                    }
                    renderChildNodes(v)
                    html.raw("</p>")
                    html.line()
                } else {
                    context.render(v)
                }
                node = v.getNext()
            }

            if (extendP) {
                html.tag("p", context.extendAttributes(lastParagraph, "p", Attributes()))
            } else {
                html.raw("<p>")
            }
            renderChildNodes(lastParagraph)
            html.raw(" ")
            renderBackrefs(definition, referenced)
            html.raw("</p>")
            html.line()
        } else if (definition is InlineFootnote) {
            if (extendP) {
                html.tag("p", context.extendAttributes(definition, "p", Attributes()))
            } else {
                html.raw("<p>")
            }
            renderChildNodes(definition)
            html.raw(" ")
            renderBackrefs(definition, referenced)
            html.raw("</p>")
            html.line()
        } else {
            renderChildNodes(definition)
            html.line()
            renderBackrefs(definition, referenced)
        }

        html.raw("</li>")
        html.line()
    }

    private func renderChildNodes(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            context.render(v)
        }
    }

    private func renderBackrefs(definition: Node, referenced: ReferencedDefinition): Unit {
        let refs = referenced.references
        for (i in 0..refs.size) {
            let ref = refs[i]
            let refNumber = i + 1
            let idx = "${referenced.definitionNumber}" + if (refNumber > 1) {
                "-${refNumber}"
            } else {
                ""
            }

            let attrs = Attributes()
            attrs.put("href", "#${ref}")
            attrs.put("class", "footnote-backref")
            attrs.put("data-footnote-backref", None)
            attrs.put("data-footnote-backref-idx", idx)
            attrs.put("aria-label", "Back to reference ${idx}")
            html.tag("a", extendAAttrs(definition, attrs))
            if (refNumber > 1) {
                let supAttributes = Attributes()
                supAttributes.put("class", "footnote-ref")
                html.tag("sup", extendSupAttrs(definition, supAttributes))
                html.raw("${refNumber}")
                html.raw("</sup>")
            }
            // U+21A9 LEFTWARDS ARROW WITH HOOK
            html.raw("\u{21A9}")
            html.raw("</a>")
            if (i + 1 < refs.size) {
                html.raw(" ")
            }
        }
    }

    private func referenceId(definitionKey: String, number: Int64): String {
        return "fnref${definitionKey}" + if (number == 1) {
            ""
        } else {
            "-${number}"
        }
    }

    private func definitionKey(label: ?String, number: Int64): String {
        // Named definitions use the pattern "fn-{name}" and inline definitions use "fn{number}" so
        // as not to conflict. "fn{number}" is also what pandoc uses (for all types), starting with
        // number 1.
        if (let Some(name) <- label) {
            return "-${name}"
        } else {
            return "${number}"
        }
    }

    private func definitionId(definitionKey: String): String {
        return "fn${definitionKey}"
    }
}

class ReferencedDefinition {
    /** The definition number, starting from 1, and in order in which they're referenced. */
    let definitionNumber: Int64

    /**
     * The unique key of the definition. Together with a static prefix it forms the ID used in
     * the HTML.
     */
    let definitionKey: String

    /** The IDs of references for this definition, for backrefs. */
    let references: ArrayList<String> = ArrayList<String>()

    init(definitionNumber: Int64, definitionKey: String) {
        this.definitionNumber = definitionNumber
        this.definitionKey = definitionKey
    }
}

class ReferenceEntry {
    let info: ?ReferenceInfo

    init(info: ?ReferenceInfo) {
        this.info = info
    }
}

class ReferenceInfo {
    /**
     * The ID of the reference; in the corresponding definition, a link back to this reference
     * will be rendered.
     */
    let id: String

    /** The ID of the definition, for linking to the definition. */
    let definitionId: String

    /** The definition number, rendered in superscript. */
    let definitionNumber: Int64

    init(id: String, definitionId: String, definitionNumber: Int64) {
        this.id = id
        this.definitionId = definitionId
        this.definitionNumber = definitionNumber
    }
}
