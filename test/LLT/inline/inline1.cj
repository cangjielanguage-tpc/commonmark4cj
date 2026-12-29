// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj -Woff unused --test --debug-macro
// EXEC: ./main 
//--filter=*.t1 --show-all-output

internal import commonmark4cj.commonmark.*
internal import commonmark4cj.table.*
internal import std.collection.*
internal import std.regex.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func t1(): Unit {
    let extensions: Array<Extension> = [TablesExtension.create()]
    let parser = Parser.builder().extensions(extensions).build()
    let doc = parser.parse(#"| f\|oo  |
| ------ |
| b `\|` az |
| b **\|** im |"#)
    let html = HtmlRenderer.builder().extensions(extensions).build().render(doc)
    @Expect("<table>\n<thead>\n<tr>\n<th>f|oo</th>\n</tr>\n</thead>\n<tbody>\n<tr>\n<td>b <code>|</code> az</td>\n</tr>\n<tr>\n<td>b <strong>|</strong> im</td>\n</tr>\n</tbody>\n</table>\n",
        html)
}

@Test
func t2(): Unit {
    let str = #"b **\|** im"#.toArray()
    let (r1, l1) = Rune.getPreviousFromUtf8(str, 1)
    @PowerAssert(r1 == r'b' && l1 == 1)
    let (r2, l2) = Rune.getPreviousFromUtf8(str, 2)
    @PowerAssert(r2 == r' ' && l2 == 1)
    let (r3, l3) = Rune.getPreviousFromUtf8(str, 3)
    @PowerAssert(r3 == r'*' && l3 == 1)
    let (r4, l4) = Rune.getPreviousFromUtf8(str, 4)
    @PowerAssert(r4 == r'*' && l4 == 1)
}
