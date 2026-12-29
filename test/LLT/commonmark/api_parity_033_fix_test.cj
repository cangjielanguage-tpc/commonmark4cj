// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：SIT 接口一致性修复回归（API-01/02/03/13/14/27/28/29）
//   API-01 DefinitionMap.keySet/values
//   API-02 BulletList 可空 marker API 与旧方法兼容
//   API-03 OrderedList 可空 marker API 与旧方法兼容
//   API-13 TablesExtension.DEFAULT_MAX_CELLS/builder/maxCells 与单元格上限保护
//   API-14 StrikethroughExtension.builder/requireTwoTildes 与默认单波浪线行为
//   API-27 可空 setter 显式置 None 清空
//   API-28 Html5Entities.entityToString 非实体/短串原样返回与合法实体解析
//   API-29 ListBlockParserFactory 段落中断判断按块类型（Paragraph）
import commonmark4cj.commonmark.*
import commonmark4cj.table.*
import commonmark4cj.strikethrough.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ApiParity033FixTest {
    @TestCase
    public func definitionMapKeySetAndValues(): Unit {
        let map = DefinitionMap("link")
        let first = LinkReferenceDefinition("First Label", "/first", None)
        let second = LinkReferenceDefinition("second", "/second", Some("t"))
        map.putIfAbsent("First Label", first)
        map.putIfAbsent("second", second)

        let keys = map.keySet()
        @Expect(2, keys.size)
        @PowerAssert(keys.contains("FIRST LABEL"))
        @PowerAssert(keys.contains("SECOND"))

        let values = map.values()
        @Expect(2, values.size)
        let destinations = HashSet<String>()
        for (d in values) {
            destinations.add(d.getDestination())
        }
        @PowerAssert(destinations.contains("/first"))
        @PowerAssert(destinations.contains("/second"))
    }

    @TestCase
    public func bulletListMarkerApi(): Unit {
        let list = BulletList()
        @PowerAssert(list.getMarker().isNone())
        @PowerAssert(list.getBulletMarker() == r'\u{0}')

        list.setMarker(Some("*"))
        @PowerAssert(list.getMarker() == Some("*"))
        @PowerAssert(list.getBulletMarker() == r'*')

        list.setMarker(None)
        @PowerAssert(list.getMarker().isNone())

        list.setBulletMarker(r'+')
        @PowerAssert(list.getMarker() == Some("+"))
        list.setBulletMarker(r'\u{0}')
        @PowerAssert(list.getMarker().isNone())

        let old = BulletList(r'-')
        @PowerAssert(old.getMarker() == Some("-"))
        @PowerAssert(old.getBulletMarker() == r'-')
        @PowerAssert(BulletList(r'\u{0}').getMarker().isNone())
    }

    @TestCase
    public func orderedListMarkerApi(): Unit {
        let list = OrderedList()
        @PowerAssert(list.getMarkerStartNumber().isNone())
        @PowerAssert(list.getMarkerDelimiter().isNone())
        @Expect(0, list.getStartNumber())
        @PowerAssert(list.getDelimiter() == r'\u{0}')

        list.setMarkerStartNumber(Some(0))
        @PowerAssert(list.getMarkerStartNumber() == Some(0))
        @Expect(0, list.getStartNumber())
        list.setMarkerDelimiter(Some(")"))
        @PowerAssert(list.getMarkerDelimiter() == Some(")"))
        @PowerAssert(list.getDelimiter() == r')')

        list.setMarkerStartNumber(Some(3))
        list.setMarkerDelimiter(Some("."))
        @Expect(3, list.getStartNumber())
        @PowerAssert(list.getDelimiter() == r'.')

        list.setStartNumber(0)
        @PowerAssert(list.getMarkerStartNumber().isNone())
        list.setDelimiter(r'\u{0}')
        @PowerAssert(list.getMarkerDelimiter().isNone())

        let old = OrderedList(7, r')')
        @PowerAssert(old.getMarkerStartNumber() == Some(7))
        @PowerAssert(old.getMarkerDelimiter() == Some(")"))
        @PowerAssert(OrderedList(0, r'.').getMarkerStartNumber().isNone())
    }

    @TestCase
    public func nullableSettersClearValues(): Unit {
        let code = FencedCodeBlock()
        code.setFenceCharacter("~")
        @PowerAssert(code.getFenceCharacter() == Some("~"))
        @PowerAssert(code.getFenceChar() == r'~')
        code.setFenceCharacter(None)
        @PowerAssert(code.getFenceCharacter().isNone())
        @PowerAssert(code.getFenceChar() == r'\u{0}')

        code.setOpeningFenceLength(4)
        @PowerAssert(code.getOpeningFenceLength() == Some(4))
        @Expect(4, code.getFenceLength())
        code.setClosingFenceLength(5)
        @PowerAssert(code.getClosingFenceLength() == Some(5))
        code.setClosingFenceLength(None)
        @PowerAssert(code.getClosingFenceLength().isNone())
        code.setOpeningFenceLength(None)
        @PowerAssert(code.getOpeningFenceLength().isNone())
        @Expect(0, code.getFenceLength())

        let item = ListItem()
        item.setMarkerIndent(2)
        item.setContentIndent(4)
        @PowerAssert(item.getMarkerIndent() == Some(2))
        @PowerAssert(item.getContentIndent() == Some(4))
        item.setMarkerIndent(None)
        item.setContentIndent(None)
        @PowerAssert(item.getMarkerIndent().isNone())
        @PowerAssert(item.getContentIndent().isNone())

        let thematicBreak = ThematicBreak()
        thematicBreak.setLiteral("---")
        @PowerAssert(thematicBreak.getLiteral() == Some("---"))
        thematicBreak.setLiteral(None)
        @PowerAssert(thematicBreak.getLiteral().isNone())
    }

    @TestCase
    public func tablesMaxCellsDefaultAndBuilder(): Unit {
        @Expect(1_000_000, TablesExtension.DEFAULT_MAX_CELLS)

        let limitedParser = Parser.builder()
            .extensions([TablesExtension.builder().maxCells(Some(4)).build()])
            .build()
        // 4 个单元格（表头 2 + 表体 2）未超过上限
        let allowed = limitedParser.parse("|a|b|\n|-|-|\n|c|d|\n")
        @PowerAssert(allowed.getFirstChild().isSome())
        // 5 个单元格（表头 3 + 表体 2）超过上限，抛出 IllegalArgumentException
        var thrown = false
        try {
            limitedParser.parse("|a|b|c|\n|-|-|-|\n|d|e|\n")
        } catch (e: IllegalArgumentException) {
            thrown = true
            @PowerAssert(e.toString().contains("maxCells = 4"))
        }
        @Expect(true, thrown)

        // maxCells(None) 表示不限制
        let unlimitedParser = Parser.builder()
            .extensions([TablesExtension.builder().maxCells(None).build()])
            .build()
        let unlimited = unlimitedParser.parse("|a|b|c|\n|-|-|-|\n|d|e|\n")
        @PowerAssert(unlimited.getFirstChild().isSome())

        // 默认 create() 走默认上限 1_000_000，普通表格正常解析
        let defaultParser = Parser.builder().extensions([TablesExtension.create()]).build()
        let normal = defaultParser.parse("|a|b|\n|-|-|\n|c|d|\n")
        @PowerAssert(normal.getFirstChild().isSome())
    }

    @TestCase
    public func strikethroughDefaultsAndBuilder(): Unit {
        let defaultExt = StrikethroughExtension.create()
        let defaultParser = Parser.builder().extensions([defaultExt]).build()
        let defaultRenderer = HtmlRenderer.builder().extensions([defaultExt]).build()
        @Expect(
            "<p><del>foo</del> <del>bar</del></p>\n",
            defaultRenderer.render(defaultParser.parse("~foo~ ~~bar~~"))
        )

        let strictExt = StrikethroughExtension.builder().requireTwoTildes(true).build()
        let strictParser = Parser.builder().extensions([strictExt]).build()
        let strictRenderer = HtmlRenderer.builder().extensions([strictExt]).build()
        @Expect(
            "<p>~foo~ <del>bar</del></p>\n",
            strictRenderer.render(strictParser.parse("~foo~ ~~bar~~"))
        )
    }
}

// API-28 / API-29 SIT 12_api_coverage Java oracle 交叉验证回归（20261229）
class ApiParityParaBlockParser <: AbstractBlockParser {
    private let para: Block
    public init(blk: Block) {
        this.para = blk
    }
    public override func getBlock(): Block { para }
    public override func tryContinue(state: ParserState): Option<BlockContinue> { BlockContinue.none() }
}

class ApiParityListMatchedParser <: MatchedBlockParser {
    private let bp: AbstractBlockParser
    private let lines: SourceLines
    public init(bp: AbstractBlockParser, lines: SourceLines) {
        this.bp = bp
        this.lines = lines
    }
    public func getMatchedBlockParser(): AbstractBlockParser { bp }
    public func getParagraphLines(): SourceLines { lines }
}

class ApiParityListParserState <: ParserState {
    private let line: SourceLine
    private let active: AbstractBlockParser
    public init(content: String, active: AbstractBlockParser) {
        this.line = SourceLine.of(content, None)
        this.active = active
    }
    public func getLine(): SourceLine { line }
    public func getNextLine(): String { "" }
    public func getIndex(): Int64 { 0 }
    public func getNextNonSpaceIndex(): Int64 { 0 }
    public func getColumn(): Int64 { 0 }
    public func getIndent(): Int64 { 0 }
    public func isBlank(): Bool { false }
    public func getActiveBlockParser(): AbstractBlockParser { active }
}

@Test
public class ApiParity033EntityListRegressionTest {
    @TestCase
    public func entityToStringNonEntityReturnsInputVerbatim(): Unit {
        let nonEntities = [
            "plain", "xamp;", "xlt;", "xgt;", "amp;", "&amp", "&#65", "&#x41",
            "not;entity", "", "x", "&", ";", "&;", "&#", "&amp;;x"
        ]
        for (s in nonEntities) {
            @Expect(s, Html5Entities.entityToString(s))
        }
        // 合法实体解析不受守卫影响
        @Expect("&", Html5Entities.entityToString("&amp;"))
        @Expect("A", Html5Entities.entityToString("&#65;"))
        @Expect("B", Html5Entities.entityToString("&#x42;"))
        @Expect("B", Html5Entities.entityToString("&#X42;"))
        @Expect("\u{FFFD}", Html5Entities.entityToString("&#0;"))
        @Expect("\u{FFFD}", Html5Entities.entityToString("&#xD800;"))
        @Expect("\u{FFFD}", Html5Entities.entityToString("&#;"))
        @Expect("\u{FFFD}", Html5Entities.entityToString("&#x;"))
        @Expect("&unknown;", Html5Entities.entityToString("&unknown;"))
        // 端到端正文中的普通 "xamp;" 文本不被改写
        let html = HtmlRenderer.builder().build().render(Parser.builder().build().parse("xamp; &amp; &\n"))
        @Expect("<p>xamp; &amp; &amp;</p>\n", html)
    }

    @TestCase
    public func listFactoryParagraphInterruptUsesBlockType(): Unit {
        let factory = ListBlockParserFactory()
        let paraParser = ApiParityParaBlockParser(Paragraph())
        let paraMatched = ApiParityListMatchedParser(
            paraParser, SourceLines.of(SourceLine.of("open paragraph", None)))

        // 自定义 BlockParser 产出 Paragraph 块时同样视为段落内：2. 不可打断，1. 可打断
        @PowerAssert(factory.tryStart(ApiParityListParserState("2. item", paraParser), paraMatched).isNone())
        @PowerAssert(factory.tryStart(ApiParityListParserState("1. item", paraParser), paraMatched).isSome())
        // 空列表项不可打断段落
        @PowerAssert(factory.tryStart(ApiParityListParserState("-", paraParser), paraMatched).isNone())

        // 非段落上下文对照：2. 可正常启动有序列表
        let docParser = ApiParityParaBlockParser(Document())
        let docMatched = ApiParityListMatchedParser(docParser, SourceLines.empty())
        @PowerAssert(factory.tryStart(ApiParityListParserState("2. item", docParser), docMatched).isSome())

        // 端到端主链对照：段落中 2. 不中断、1. 中断（规范行为）
        let htmlTwo = HtmlRenderer.builder().build().render(
            Parser.builder().build().parse("open paragraph\n2. item\n"))
        @Expect("<p>open paragraph\n2. item</p>\n", htmlTwo)
        let htmlOne = HtmlRenderer.builder().build().render(
            Parser.builder().build().parse("open paragraph\n1. item\n"))
        @Expect("<p>open paragraph</p>\n<ol>\n<li>item</li>\n</ol>\n", htmlOne)
    }
}
