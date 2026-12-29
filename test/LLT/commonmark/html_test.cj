// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
func html1(): Unit {
    let md = Parser.builder().build()
    let renderer = HtmlRenderer.builder().build()

    var node = md.parse("<a>asd</a>")
    @Expect("<p><a>asd</a></p>\n", renderer.render(node))

    node = md.parse("### <a>asd</a>")
    @Expect("<h3><a>asd</a></h3>\n", renderer.render(node))

    node = md.parse(#"<a>  adsfa
    asd
    </a>"#)
    @Expect("<p><a>  adsfa\nasd\n</a></p>\n", renderer.render(node))

    node = md.parse(#"  <a> as d  </a>
    <a>asd</a>"#)
    @Expect("<p><a> as d  </a>\n<a>asd</a></p>\n", renderer.render(node))
}
