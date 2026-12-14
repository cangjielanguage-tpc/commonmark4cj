// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 覆盖项：C5（0.33 API 表面补齐后的行为验证）
//   C5-api-writer：TextContentWriter.write(Rune)、stripNewlines(boolean)
//   C5-api-markdown-writer：MarkdownWriter.raw(Rune)
//   C5-api-fence-character：FencedCodeBlock.getFenceCharacter/setFenceCharacter 与解析写入
//   C5-api-definition-map：DefinitionMap 非泛型表面仍可用

import commonmark4cj.commonmark.*
import std.core.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ApiSurface033Test {
    @TestCase
    public func textContentWriterWriteChar(): Unit {
        let sb = StringBuilder()
        let writer = TextContentWriter(sb)
        writer.write(r'a')
        writer.write(r'b')
        @Expect("ab", sb.toString())
    }

    @TestCase
    public func textContentBuilderStripNewlines(): Unit {
        let renderer = TextContentRenderer.builder().stripNewlines(true).build()
        @Expect(
            "a b",
            renderer.render(Parser.builder().build().parse("a\nb"))
        )
    }

    @TestCase
    public func markdownWriterRawChar(): Unit {
        let sb = StringBuilder()
        let writer = MarkdownWriter(sb)
        writer.raw(r'a')
        writer.raw(r'b')
        @Expect("ab", sb.toString())
    }

    @TestCase
    public func fenceCharacterApi(): Unit {
        let document = Parser.builder().build().parse("~~~\nx\n~~~\n")
        let block = match (document.getFirstChild()) {
            case Some(value) => if (value is FencedCodeBlock) {
                (value as FencedCodeBlock).getOrThrow()
            } else {
                FencedCodeBlock()
            }
            case None => FencedCodeBlock()
        }
        @Expect("~", block.getFenceCharacter() ?? "<none>")
        @Expect("~", "${block.getFenceChar()}")

        let astBlock = FencedCodeBlock()
        @Expect("<none>", astBlock.getFenceCharacter() ?? "<none>")
        astBlock.setFenceCharacter("~")
        @Expect("~", astBlock.getFenceCharacter() ?? "<none>")
        astBlock.setLiteral("x")
        let doc = Document()
        doc.appendChild(astBlock)
        @Expect("~~~\nx\n~~~\n", MarkdownRenderer.builder().build().render(doc))
    }

    @TestCase
    public func definitionMapApi(): Unit {
        let map = DefinitionMap("link")
        let definition = LinkReferenceDefinition("label", "/url", None)
        map.putIfAbsent("label", definition)
        let found = map.get("LABEL")
        @PowerAssert(found.isSome())
        @Expect("label", found.getOrThrow().getLabel() ?? "<none>")
        @Expect("/url", found.getOrThrow().getDestination())
    }
}
