// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 由旧版 scratch 测试重写：原用例依赖同目录过期 Scanner 副本并访问内部字段，
// 现改为针对库内 Scanner 公共 API 的断言测试。

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*

@Test
public class InlineScannerTest {
    @TestCase
    public func byteNavigationAndPosition(): Unit {
        let scanner = scannerOf(["qazwsx"])
        @Expect(0, scanner.position().lineIndex)
        @Expect(0, scanner.position().index)
        @Expect(b'q', scanner.peek())
        @Expect(true, scanner.next(b'q'))
        @Expect(b'a', scanner.peek())
        @Expect(true, scanner.next(b'a'))
        @Expect(b'z', scanner.peek())
        @Expect(true, scanner.next(b'z'))
        @Expect(b'w', scanner.peek())
        @Expect(true, scanner.next(b'w'))
        @Expect(b's', scanner.peek())
        @Expect(4, scanner.position().index)
        @Expect(false, scanner.next(b'x'))
        @Expect(4, scanner.position().index)
        @Expect(false, scanner.next("qq"))
        @Expect(4, scanner.position().index)
        scanner.setPosition(SourcePosition(0, 0))
        @Expect(0, scanner.position().lineIndex)
        @Expect(0, scanner.position().index)
        @Expect(b'q', scanner.peek())
    }

    @TestCase
    public func multilineFindAndPeekLine(): Unit {
        let scanner = scannerOf(["[foo[a", "]"])
        @Expect(b'[', scanner.peek())
        // ']' 在第二行，find 跨行并返回经过的字符步数（6 个字符 + 1 个换行）。
        @Expect(7, scanner.find(b']'))
        @Expect(1, scanner.position().lineIndex)
        @Expect(0, scanner.position().index)
        @Expect(b']', scanner.peek())
        @Expect("]", scanner.peekLine())
        @Expect(true, scanner.next(b']'))
        @Expect(b'\0', scanner.peek())
        @Expect(false, scanner.hasNext())
        // 最后一行末尾不产生换行
        @Expect(false, scanner.next(b'\n'))
    }

    @TestCase
    public func scanLinkLabelContentRejectsNestedBracket(): Unit {
        let scanner = scannerOf(["a[b]"])
        @Expect(false, scanLinkLabelContent(scanner))
    }

    @TestCase
    public func scanLinkLabelContentHandlesEscapesAcrossLines(): Unit {
        let scanner = scannerOf(["a\\]b", "]"])
        @Expect(true, scanLinkLabelContent(scanner))
    }

    @TestCase
    public func nextStringAndWhitespace(): Unit {
        let scanner = scannerOf(["  hey ya", "hi"])
        @Expect(2, scanner.whitespace())
        @Expect(true, scanner.next("hey"))
        @Expect(true, scanner.next(b' '))
        @Expect(false, scanner.next("yo"))
        @Expect(true, scanner.next("ya"))
        @Expect(false, scanner.next(" "))
        @Expect(1, scanner.whitespace())
        @Expect(true, scanner.next("hi"))
        @Expect(false, scanner.hasNext())
    }

    @TestCase
    public func matchMultipleRune(): Unit {
        let scanner = scannerOf(["aaab"])
        @Expect(3, scanner.matchMultipleRune(r'a'))
        @Expect(b'b', scanner.peek())
    }
}

func scannerOf(lines: Array<String>): Scanner {
    let list = ArrayList<SourceLine>()
    for (line in lines) {
        list.add(SourceLine.of(line, None))
    }
    return Scanner.of(SourceLines.of(list))
}

func scanLinkLabelContent(scanner: Scanner): Bool {
    while (scanner.hasNext()) {
        match (scanner.peek()) {
            case b'\\' =>
                scanner.next()
                if (isEscapable(Rune(UInt32(scanner.peek())))) {
                    scanner.next()
                }
            case b']' =>
                return true
            case b'[' =>
                // spec: Unescaped square bracket characters are not allowed inside the opening and closing
                // square brackets of link labels.
                return false
            case _ =>
                scanner.next()
        }
    }
    return true
}

func isEscapable(c: Rune): Bool {
    match (c) {
        case '!' | '"' | '#' | '$' | '%' | '&' | '\'' | '(' | ')' | '*' | '+' | ',' | '-' | '.' | '/' | ':' | ';' | '<' | '=' | '>' | '?' | '@' | '[' | '\\' | ']' | '^' | '_' | '`' | '{' | '|' | '}' | '~' => return true
        case _ => return false
    }
}
