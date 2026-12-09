package commonmark4cj.table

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
        if (let n: TableBlock <- node) {
            renderBlock(n)
        } else if (let n: TableHead <- node) {
            renderHead(n)
        } else if (let n: TableBody <- node) {
            renderBody(n)
        } else if (let n: TableRow <- node) {
            renderRow(n)
        } else if (let n: TableCell <- node) {
            renderCell(n)
        }
    }

    protected func renderBlock(node: TableBlock): Unit

    protected func renderHead(node: TableHead): Unit

    protected func renderBody(node: TableBody): Unit

    protected func renderRow(node: TableRow): Unit

    protected func renderCell(node: TableCell): Unit
}

public class TableBlock <: CustomBlock {
    public override func getNodeType(): NodeType {
        return TableBlockType
    }
}

public class TableBody <: CustomNode {
    public override func getNodeType(): NodeType {
        return TableBodyType
    }
}

public class TableCell <: CustomNode {
    private var header: Bool = false
    private var alignment: ?Alignment = None
    private var width: Int = 0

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

    public override func toStringAttributes(): String {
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
    public override func getNodeType(): NodeType {
        return TableHeadType
    }
}

public class TableRow <: CustomNode {
    public override func getNodeType(): NodeType {
        return TableRowType
    }
}

public class TablesExtension <: ParserExtension & HtmlRendererExtension & TextContentRendererExtension &
    MarkdownRendererExtension {
    private init() {
    }

    public static func create(): Extension {
        return TablesExtension()
    }

    public func ext(parserBuilder: ParserBuilder): Unit {
        parserBuilder.customBlockParserFactory(TableBlockFactory())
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
        renderChildren(tableBlock)
        writer.popTight()
        writer.block()
    }

    protected func renderHead(tableHead: TableHead): Unit {
        renderChildren(tableHead)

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
        renderChildren(tableBody)
    }

    protected func renderRow(tableRow: TableRow): Unit {
        renderChildren(tableRow)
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
        renderChildren(tableCell)
        writer.popRawEscape()
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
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

    public init(context: HtmlNodeRendererContext) {
        this.htmlWriter = context.getWriter()
        this.context = context
    }

    protected func renderBlock(tableBlock: TableBlock): Unit {
        htmlWriter.line()
        htmlWriter.tag("table", getAttributes(tableBlock, "table"))
        renderChildren(tableBlock)
        htmlWriter.tag("/table")
        htmlWriter.line()
    }

    protected func renderHead(tableHead: TableHead): Unit {
        htmlWriter.line()
        htmlWriter.tag("thead", getAttributes(tableHead, "thead"))
        renderChildren(tableHead)
        htmlWriter.tag("/thead")
        htmlWriter.line()
    }

    protected func renderBody(tableBody: TableBody): Unit {
        htmlWriter.line()
        htmlWriter.tag("tbody", getAttributes(tableBody, "tbody"))
        renderChildren(tableBody)
        htmlWriter.tag("/tbody")
        htmlWriter.line()
    }

    protected func renderRow(tableRow: TableRow): Unit {
        htmlWriter.line()
        htmlWriter.tag("tr", getAttributes(tableRow, "tr"))
        renderChildren(tableRow)
        htmlWriter.tag("/tr")
        htmlWriter.line()
    }

    protected func renderCell(tableCell: TableCell): Unit {
        var tagName: String = "td"
        if (tableCell.isHeader()) {
            tagName = "th"
        }
        htmlWriter.line()
        htmlWriter.tag(tagName, getCellAttributes(tableCell, tagName))
        renderChildren(tableCell)
        htmlWriter.tag("/" + tagName)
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

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            var next: ?Node = v.getNext()
            context.render(node.getOrThrow())
            node = next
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
        renderChildren(tableBlock)
        textContentWriter.popTight()
        textContentWriter.block()
    }

    protected func renderHead(tableHead: TableHead): Unit {
        renderChildren(tableHead)
    }

    protected func renderBody(tableBody: TableBody): Unit {
        renderChildren(tableBody)
    }

    protected func renderRow(tableRow: TableRow): Unit {
        renderChildren(tableRow)
        textContentWriter.block()
    }

    protected func renderCell(tableCell: TableCell): Unit {
        renderChildren(tableCell)
        // For the last cell in row, don't render the delimiter
        if (tableCell.getNext().isSome()) {
            textContentWriter.write("|")
            textContentWriter.whitespace()
        }
    }

    private func renderChildren(parent: Node): Unit {
        var node: ?Node = parent.getFirstChild()
        while (let Some(v) <- node) {
            node = v.getNext()
            context.render(v)
        }
    }
}
