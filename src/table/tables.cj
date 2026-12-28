package commonmark4cj.table

func renderChildren(parent: Node, render: (Node) -> Unit): Unit {
    var node: ?Node = parent.getFirstChild()
    while (let Some(v) <- node) {
        node = v.getNext()
        render(v)
    }
}

let TableBlockType: NodeType = "TableBlock"
let TableBodyType: NodeType = "TableBody"
let TableCellType: NodeType = "TableCell"
let TableHeadType: NodeType = "TableHead"
let TableRowType: NodeType = "TableRow"

public abstract class TableNodeRenderer <: NodeRenderer {
    public override func getNodeTypes(): HashSet<NodeType> {
        return HashSet<NodeType>([TableBlockType, TableHeadType, TableBodyType, TableRowType, TableCellType])
    }

    public override func render(node: Node): Unit {
        let kind = node.getFastKind()
        if (kind == 115) {
            if (let n: TableCell <- node) {
                renderCell(n)
            }
        } else if (kind == 114) {
            if (let n: TableRow <- node) {
                renderRow(n)
            }
        } else if (kind == 111) {
            if (let n: TableBlock <- node) {
                renderBlock(n)
            }
        } else if (kind == 112) {
            if (let n: TableHead <- node) {
                renderHead(n)
            }
        } else if (kind == 113) {
            if (let n: TableBody <- node) {
                renderBody(n)
            }
        }
    }

    protected func renderBlock(node: TableBlock): Unit

    protected func renderHead(node: TableHead): Unit

    protected func renderBody(node: TableBody): Unit

    protected func renderRow(node: TableRow): Unit

    protected func renderCell(node: TableCell): Unit
}

public class TableBlock <: CustomBlock {
    public init() {
        this.fastKind = 111
    }

    public override func getNodeType(): NodeType {
        return TableBlockType
    }
}

public class TableBody <: CustomNode {
    public init() {
        this.fastKind = 113
    }

    public override func getNodeType(): NodeType {
        return TableBodyType
    }
}

public class TableCell <: CustomNode {
    private var header: Bool = false
    private var alignment: ?Alignment = None
    private var width: Int = 0

    public init() {
        this.fastKind = 115
    }

    /**
     * @return whether the cell is a header or not
     */
    public func isHeader(): Bool {
        return header
    }

    public func setHeader(header: Bool): Unit {
        this.header = header
    }

    /**
     * @return the cell alignment
     */
    public func getAlignment(): ?Alignment {
        return alignment
    }
    public func setAlignment(alignment: ?Alignment): Unit {
        this.alignment = alignment
    }

    public func getWidth(): Int {
        this.width
    }
    public func setWidth(width: Int): Unit {
        this.width = width
    }

    protected override func toStringAttributes(): String {
        return "alignment:${alignment}, width:${width}"
    }
    public override func getNodeType(): NodeType {
        return TableCellType
    }
}

/**
 * How the cell is aligned horizontally.
 */
public enum Alignment <: ToString {
    | LEFT
    | CENTER
    | RIGHT

    public func toString(): String {
        match (this) {
            case LEFT => "LEFT"
            case CENTER => "CENTER"
            case RIGHT => "RIGHT"
        }
    }
}

class TableCellInfo {
    private let alignment: ?Alignment
    private let width: Int

    public func getAlignment(): ?Alignment {
        return alignment
    }

    public func getWidth(): Int {
        return width
    }

    public TableCellInfo(alignment: ?Alignment, width: Int) {
        this.alignment = alignment
        this.width = width
    }
}

public class TableHead <: CustomNode {
    public init() {
        this.fastKind = 112
    }

    public override func getNodeType(): NodeType {
        return TableHeadType
    }
}

public class TableRow <: CustomNode {
    public init() {
        this.fastKind = 114
    }

    public override func getNodeType(): NodeType {
        return TableRowType
    }
}

public class TablesExtension <: ParserExtension & HtmlRendererExtension & TextContentRendererExtension & MarkdownRendererExtension {
    /**
     * The default limit for the maximum number of cells, see {@link TablesExtensionBuilder#maxCells(?Int64)}.
     */
    public static let DEFAULT_MAX_CELLS: Int64 = 1_000_000

    private let maxCells: ?Int64

    init(maxCells: ?Int64) {
        this.maxCells = maxCells
    }

    public static func create(): Extension {
        return builder().build()
    }

    /**
     * @return a builder to configure the behavior of the extension.
     */
    public static func builder(): TablesExtensionBuilder {
        return TablesExtensionBuilder()
    }

    public func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customBlockParserFactory(TableBlockFactory(maxCells))
    }

    public func ext(rendererBuilder: HtmlRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => TableHtmlNodeRenderer(context)
        })
    }

    public func ext(rendererBuilder: TextContentRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory({
            context => TableTextContentNodeRenderer(context)
        })
    }

    public func ext(rendererBuilder: MarkdownRendererBuilder): Unit {
        rendererBuilder.nodeRendererFactory(TableMarkdownNodeRendererFactory())
    }
}

public class TablesExtensionBuilder {
    private var maxCellsValue: ?Int64 = Some(TablesExtension.DEFAULT_MAX_CELLS)

    /**
     * Set the maximum number of cells that are parsed for a single table; if more cells are
     * present in the source, parsing will throw an exception. This is to guard against
     * malicious input.
     *
     * <p>The default is {@link TablesExtension#DEFAULT_MAX_CELLS}; use None for no limit.
     *
     * @param maxCells the maximum number of cells, or None for no limit
     * @return `this`
     */
    public func maxCells(maxCells: ?Int64): TablesExtensionBuilder {
        this.maxCellsValue = maxCells
        return this
    }

    /**
     * @return a configured extension
     */
    public func build(): Extension {
        return TablesExtension(this.maxCellsValue)
    }
}

class TableMarkdownNodeRenderer <: TableNodeRenderer {
    private let writer: MarkdownWriter
    private let context: MarkdownNodeRendererContext
    // The pipe is escaped when rendering cell content because a pipe in the cell text would
    // otherwise split the cell.
    private let pipe: CharMatcher = AsciiMatcher.builder().c(b'|').build()
    // The alignments of the current table's columns, in order.
    private let columns: ArrayList<?Alignment> = ArrayList<?Alignment>()

    public init(context: MarkdownNodeRendererContext) {
        this.context = context
        this.writer = context.getWriter()
    }

    protected func renderBlock(tableBlock: TableBlock): Unit {
        columns.clear()
        writer.pushTight(true)
        renderChildren(tableBlock, {v: Node => context.render(v)})
        writer.popTight()
        writer.block()
    }

    protected func renderHead(tableHead: TableHead): Unit {
        renderChildren(tableHead, {v: Node => context.render(v)})

        // The header row is followed by the column alignments.
        for (alignment in columns) {
            writer.raw("|")
            if (let Some(a) <- alignment) {
                match (a) {
                    case Alignment.LEFT => writer.raw(":---")
                    case Alignment.RIGHT => writer.raw("---:")
                    case Alignment.CENTER => writer.raw(":---:")
                }
            } else {
                writer.raw("---")
            }
        }
        writer.raw("|")
        writer.block()
    }

    protected func renderBody(tableBody: TableBody): Unit {
        renderChildren(tableBody, {v: Node => context.render(v)})
    }

    protected func renderRow(tableRow: TableRow): Unit {
        renderChildren(tableRow, {v: Node => context.render(v)})
        writer.raw("|")
        writer.block()
    }

    protected func renderCell(tableCell: TableCell): Unit {
        if (let Some(parent) <- tableCell.getParent()) {
            if (let Some(grandParent) <- parent.getParent() && grandParent is TableHead) {
                columns.add(tableCell.getAlignment())
            }
        }
        writer.raw("|")
        writer.pushRawEscape(pipe)
        renderChildren(tableCell, {v: Node => context.render(v)})
        writer.popRawEscape()
    }
}

class TableMarkdownNodeRendererFactory <: MarkdownNodeRendererFactory {
    public func create(context: MarkdownNodeRendererContext): NodeRenderer {
        return TableMarkdownNodeRenderer(context)
    }

    public func getSpecialCharacters(): Set<Byte> {
        return HashSet<Byte>([b'|'])
    }
}

class TableHtmlNodeRenderer <: TableNodeRenderer {
    private let context: HtmlNodeRendererContext
    private let htmlWriter: HtmlWriter
    private let extendTable: Bool
    private let extendThead: Bool
    private let extendTbody: Bool
    private let extendTr: Bool
    private let extendTh: Bool
    private let extendTd: Bool

    public init(context: HtmlNodeRendererContext) {
        this.htmlWriter = context.getWriter()
        this.context = context
        this.extendTable = context.mayHaveAttributeProviders("table")
        this.extendThead = context.mayHaveAttributeProviders("thead")
        this.extendTbody = context.mayHaveAttributeProviders("tbody")
        this.extendTr = context.mayHaveAttributeProviders("tr")
        this.extendTh = context.mayHaveAttributeProviders("th")
        this.extendTd = context.mayHaveAttributeProviders("td")
    }

    protected func renderBlock(tableBlock: TableBlock): Unit {
        htmlWriter.line()
        if (extendTable) {
            let attributes = getAttributes(tableBlock, "table")
            if (attributes.isEmpty()) {
                htmlWriter.raw("<table>")
            } else {
                htmlWriter.tag("table", attributes)
            }
        } else {
            htmlWriter.raw("<table>")
        }
        renderTableBlockChildren(tableBlock)
        htmlWriter.raw("</table>")
        htmlWriter.line()
    }

    private func renderTableBlockChildren(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            let kind = v.getFastKind()
            if (kind == 112) {
                if (let head: TableHead <- v) {
                    renderHead(head)
                    continue
                }
            } else if (kind == 113) {
                if (let body: TableBody <- v) {
                    renderBody(body)
                    continue
                }
            }
            context.render(v)
        }
    }

    protected func renderHead(tableHead: TableHead): Unit {
        htmlWriter.line()
        if (extendThead) {
            let attributes = getAttributes(tableHead, "thead")
            if (attributes.isEmpty()) {
                htmlWriter.raw("<thead>")
            } else {
                htmlWriter.tag("thead", attributes)
            }
        } else {
            htmlWriter.raw("<thead>")
        }
        renderTableSectionChildren(tableHead)
        htmlWriter.raw("</thead>")
        htmlWriter.line()
    }

    private func renderTableSectionChildren(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            if (v.getFastKind() == 114) {
                if (let row: TableRow <- v) {
                    renderRow(row)
                    continue
                }
            }
            context.render(v)
        }
    }

    protected func renderBody(tableBody: TableBody): Unit {
        htmlWriter.line()
        if (extendTbody) {
            let attributes = getAttributes(tableBody, "tbody")
            if (attributes.isEmpty()) {
                htmlWriter.raw("<tbody>")
            } else {
                htmlWriter.tag("tbody", attributes)
            }
        } else {
            htmlWriter.raw("<tbody>")
        }
        renderTableSectionChildren(tableBody)
        htmlWriter.raw("</tbody>")
        htmlWriter.line()
    }

    protected func renderRow(tableRow: TableRow): Unit {
        htmlWriter.line()
        if (extendTr) {
            let attributes = getAttributes(tableRow, "tr")
            if (attributes.isEmpty()) {
                htmlWriter.raw("<tr>")
            } else {
                htmlWriter.tag("tr", attributes)
            }
        } else {
            htmlWriter.raw("<tr>")
        }
        renderTableRowChildren(tableRow)
        htmlWriter.raw("</tr>")
        htmlWriter.line()
    }

    private func renderTableRowChildren(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            if (v.getFastKind() == 115) {
                if (let cell: TableCell <- v) {
                    renderCell(cell)
                    continue
                }
            }
            context.render(v)
        }
    }

    private func renderTableChildren(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            context.render(v)
        }
    }

    protected func renderCell(tableCell: TableCell): Unit {
        let isHeader = tableCell.isHeader()
        let tagName = if (isHeader) {
            "th"
        } else {
            "td"
        }
        htmlWriter.line()
        if ((isHeader && extendTh) || (!isHeader && extendTd)) {
            htmlWriter.tag(tagName, getCellAttributes(tableCell, tagName))
        } else if (let Some(alignment) <- tableCell.getAlignment()) {
            let open = if (isHeader) {
                match (alignment) {
                    case LEFT => "<th align=\"left\">"
                    case CENTER => "<th align=\"center\">"
                    case RIGHT => "<th align=\"right\">"
                }
            } else {
                match (alignment) {
                    case LEFT => "<td align=\"left\">"
                    case CENTER => "<td align=\"center\">"
                    case RIGHT => "<td align=\"right\">"
                }
            }
            htmlWriter.raw(open)
        } else if (isHeader) {
            htmlWriter.raw("<th>")
        } else {
            htmlWriter.raw("<td>")
        }
        renderTableChildren(tableCell)
        if (isHeader) {
            htmlWriter.raw("</th>")
        } else {
            htmlWriter.raw("</td>")
        }
        htmlWriter.line()
    }

    private func getAttributes(node: Node, tagName: String): Attributes {
        return context.extendAttributes(node, tagName, Attributes())
    }

    private func getCellAttributes(tableCell: TableCell, tagName: String): Attributes {
        let attributes: Attributes = Attributes()
        if (let Some(alignment) <- tableCell.getAlignment()) {
            attributes.put("align", getAlignValue(alignment))
        }
        return context.extendAttributes(tableCell, tagName, attributes)
    }

    private static func getAlignValue(alignment: Alignment): String {
        match (alignment) {
            case LEFT => return "left"
            case CENTER => return "center"
            case RIGHT => return "right"
        }
    }
}

class TableTextContentNodeRenderer <: TableNodeRenderer {
    private let context: TextContentNodeRendererContext
    private let textContentWriter: TextContentWriter

    public init(context: TextContentNodeRendererContext) {
        this.textContentWriter = context.getWriter()
        this.context = context
    }

    protected func renderBlock(tableBlock: TableBlock): Unit {
        // Render rows tight
        textContentWriter.pushTight(true)
        renderChildren(tableBlock, {v: Node => context.render(v)})
        textContentWriter.popTight()
        textContentWriter.block()
    }

    protected func renderHead(tableHead: TableHead): Unit {
        renderChildren(tableHead, {v: Node => context.render(v)})
    }

    protected func renderBody(tableBody: TableBody): Unit {
        renderChildren(tableBody, {v: Node => context.render(v)})
    }

    protected func renderRow(tableRow: TableRow): Unit {
        renderChildren(tableRow, {v: Node => context.render(v)})
        textContentWriter.block()
    }

    protected func renderCell(tableCell: TableCell): Unit {
        renderChildren(tableCell, {v: Node => context.render(v)})
        // For the last cell in row, don't render the delimiter
        if (tableCell.getNext().isSome()) {
            textContentWriter.write("|")
            textContentWriter.whitespace()
        }
    }
}
