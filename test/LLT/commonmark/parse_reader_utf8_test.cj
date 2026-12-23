// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main

package commonmark

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.io.*
import std.collection.*

@Test
public class ParseReaderUtf8Test {
    @TestCase
    public func replacesInvalidBytesWithReplacementChar(): Unit {
        let parser = Parser.builder().build()
        let renderer = HtmlRenderer.builder().build()
        // "hi" + 0xFF + "a" + 截断的 3 字节序列 0xE4 0xB8 + "中"(E4 B8 AD) + 换行
        let bytes: Array<Byte> = [b'h', b'i', UInt8(0xFF), b'a', UInt8(0xE4), UInt8(0xB8), UInt8(0xE4), UInt8(0xB8),
            UInt8(0xAD), b'\n']
        let buffer = ByteBuffer()
        buffer.write(bytes)
        buffer.seek(SeekPosition.Begin(0))
        let html = renderer.render(parser.parseReader(buffer))
        @Expect("<p>hi\u{FFFD}a\u{FFFD}\u{FFFD}中</p>\n", html)
    }

    @TestCase
    public func keepsValidUtf8Lines(): Unit {
        let parser = Parser.builder().build()
        let renderer = HtmlRenderer.builder().build()
        let content = "# 标题\n\n正文\n"
        let buffer = ByteBuffer()
        buffer.write(content.toArray())
        buffer.seek(SeekPosition.Begin(0))
        @Expect(renderer.render(parser.parse(content)), renderer.render(parser.parseReader(buffer)))
    }
}
