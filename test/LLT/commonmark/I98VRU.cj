// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.reflect.*

@Test
public class I98VRUTester {
    @TestCase
    func t1(): Unit {
        let md = Parser.builder().build()
        let node = md.parse("nihao仓颉")

        let text = TextContentRenderer.builder().build().render(node)
        @Assert(text,"nihao仓颉")
    }
}