// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj -Woff unused --test
// EXEC: ./main

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.unicode.*
import std.reflect.{TypeInfo}

@Test
public class HeadingParserTests {
    private static let PARSER: Parser = Parser.builder().build()
    private static let RENDERER: HtmlRenderer = HtmlRenderer.builder().build()

    @TestCase
    public func test1(): Unit {
        @Expect("<h1>test</h1>\n", render("# test"))
    }

    @TestCase
    public func test2(): Unit {
        @Expect("<h2>test</h2>\n", render("## test"))
    }

    @TestCase
    public func test3(): Unit {
        @Expect("<h3>test</h3>\n", render("### test"))
    }

    @TestCase
    public func test4(): Unit {
        @Expect("<h4>test</h4>\n", render("#### test"))
    }

    @TestCase
    public func test5(): Unit {
        @Expect("<h5>test</h5>\n", render("##### test"))
    }

    @TestCase
    public func test6(): Unit {
        @Expect("<h6>test</h6>\n", render("###### test"))
    }

    @TestCase
    public func test7(): Unit {
        @Expect("<p>####### test</p>\n", render("####### test"))
    }

    @TestCase
    public func test8(): Unit {
        @Expect("<p>#######test</p>\n", render("#######test"))
    }

    @TestCase
    public func test9(): Unit {
        @Expect("<p>#test</p>\n", render("#test"))
    }

    @TestCase
    public func test10(): Unit {
        @Expect("<h1>*</h1>\n", render("# *"))
    }

    @TestCase
    public func test11(): Unit {
        @Expect("<h1></h1>\n", render("# \n"))
    }

    @TestCase
    public func test12(): Unit {
        @Expect("<h1></h1>\n", render("# \r"))
    }

    @TestCase
    public func test13(): Unit {
        @Expect("<h1></h1>\n", render("# \t"))
    }

    @TestCase
    public func test14(): Unit {
        @Expect("<h1></h1>\n", render("# \r\t"))
    }

    @TestCase
    public func test15(): Unit {
        @Expect("<h1>&lt;</h1>\n", render("# &lt;"))
    }

    @TestCase
    public func test16(): Unit {
        @Expect("<p>test=</p>\n", render("test="))
    }

    @TestCase
    public func test17(): Unit {
        @Expect("<p>test\t=</p>\n", render("test\t="))
    }
    @TestCase
    public func test18(): Unit {
        @Expect("<h1>test</h1>\n", render("test\r="))
    }
    @TestCase
    public func test19(): Unit {
        @Expect("<p>test\n=</p>\n", render("test\r\t="))
    }
    @TestCase
    public func test20(): Unit {
        @Expect("<p>test=</p>\n", render("test=\n"))
    }
    @TestCase
    public func test21(): Unit {
        @Expect("<h2>test</h2>\n", render("test\n--"))
    }
    @TestCase
    public func test22(): Unit {
        @Expect("<h2>test</h2>\n", render("test\n-------"))
    }
    @TestCase
    public func test23(): Unit {
       @Expect("<h1>test</h1>\n", render("test\n=="))
    }
    @TestCase
    public func test24(): Unit {
       @Expect("<p>test\n== -</p>\n", render("test\n== -"))
    }
    @TestCase
    public func test25(): Unit {
       @Expect("<p>test</p>\n<p>=</p>\n", render("test\n\n="))
    }
    @TestCase
    public func test26(): Unit {
        @Expect("<h1>test</h1>\n", render("\ntest\n="))
    }
    @TestCase
    public func test27(): Unit {
       @Expect("<h1>test</h1>\n<p>=</p>\n", render("# test\n="))
    }
    @TestCase
    public func test28(): Unit {
        @Expect("<h1>test</h1>\n<ul>\n<li></li>\n</ul>\n", render("# test\n-"))
    }
    @TestCase
    public func test29(): Unit {
        @Expect("<h1>test</h1>\n<p>--</p>\n", render("# test\n--"))
    }
    @TestCase
    public func test30(): Unit {
        @Expect("<ul>\n<li>test\n--</li>\n</ul>\n", render("- test\n--"))
    }

    func render(source: String): String {
        let node: Node = PARSER.parse(source)
        return RENDERER.render(node)
    }
  
}
