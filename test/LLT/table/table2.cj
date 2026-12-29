// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main 
//--filter=t36

import commonmark4cj.commonmark.*
import commonmark4cj.table.*

let EXTENSIONS: Array<Extension> = [TablesExtension.create()]
let md: Parser = Parser.builder().extensions(EXTENSIONS).build()
let RENDERER: HtmlRenderer = HtmlRenderer.builder().extensions(EXTENSIONS).build()

@Test
func t35(): Unit {
    let str = #"Abc|Def
-|-
|b11|b12|
"#
    let node = md.parse(str)
    @Assert(node.getLastChild()() is TableBlock)
    @Expect(
        "<table>\n<thead>\n<tr>\n<th>Abc</th>\n<th>Def</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>b11</td>\n<td>b12</td>\n</tr>\n</tbody>\n</table>\n",
        RENDERER.render(node))
}

@Test
func t36(): Unit {
    let str = #"Abc|
---|
1|"#
    let node = md.parse(str)
    @Assert(node.getLastChild()() is TableBlock)
    @Expect(
        "<table>\n<thead>\n<tr>\n<th>Abc</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>1</td>\n</tr>\n</tbody>\n</table>\n",
        RENDERER.render(node))
}
