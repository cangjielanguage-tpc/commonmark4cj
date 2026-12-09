// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main
//
// 上游翻译：commonmark-java 0.33.0
//   commonmark/src/test/java/org/commonmark/parser/beta/ScannerTest.java
// 覆盖方法：testNext / testMultipleLines / testCodePoints / testTextBetween /
//   testFindPrevSingleSteps / testFindPrevAcrossLines / testFindPrev /
//   testFindPrevBounds / testCodeUnitMovement / testFindPrevSource / nextString
//
// 模型适配说明（本库 Scanner 为 UTF-8 字节模型，上游为 Java char/UTF-16 模型）：
// - 位置为 SourcePosition(lineIndex, byteIndex)，计数单位是“字符步”（一个 UTF-8 序列算 1 步）；
// - peek() 返回 Byte，peekCodePoint()/peekPreviousCodePoint() 返回 Rune；
// - testCodeUnitMovement 中的 UTF-16 代理项断言改写为 UTF-8 多字节序列的等价断言，
//   搜索续字节（如 0x8A）在本模型下不可命中，改为搜索首字节（0xF0）。
//
// AI 补充：空输入下非法 bound、bound 在当前光标之后、全等 matcher 等边界。

import commonmark4cj.commonmark.*
import std.core.*
import std.collection.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class ScannerFindPrevTest {
    // ---------- 上游测试用例 ----------

    @TestCase
    public func testNext(): Unit {
        let scanner = scannerOf([line("foo bar")])
        scanner.setPosition(SourcePosition(0, 4))
        checkByte("testNext peek b", scanner.peek(), b'b')
        scanner.next()
        checkByte("testNext peek a", scanner.peek(), b'a')
        scanner.next()
        checkByte("testNext peek r", scanner.peek(), b'r')
        scanner.next()
        checkByte("testNext peek END", scanner.peek(), Scanner.END)
    }

    @TestCase
    public func testMultipleLines(): Unit {
        let scanner = scannerOf([line("ab"), line("cde")])
        checkBool("multiple hasNext 1", scanner.hasNext(), true)
        checkRune("multiple prev 1", scanner.peekPreviousCodePoint(), Scanner.END_RUNE)
        checkByte("multiple peek a", scanner.peek(), b'a')
        scanner.next()

        checkBool("multiple hasNext 2", scanner.hasNext(), true)
        checkRune("multiple prev 2", scanner.peekPreviousCodePoint(), r'a')
        checkByte("multiple peek b", scanner.peek(), b'b')
        scanner.next()

        checkBool("multiple hasNext 3", scanner.hasNext(), true)
        checkRune("multiple prev 3", scanner.peekPreviousCodePoint(), r'b')
        checkByte("multiple peek newline", scanner.peek(), b'\n')
        scanner.next()

        checkBool("multiple hasNext 4", scanner.hasNext(), true)
        checkRune("multiple prev 4", scanner.peekPreviousCodePoint(), r'\n')
        checkByte("multiple peek c", scanner.peek(), b'c')
        scanner.next()

        checkBool("multiple hasNext 5", scanner.hasNext(), true)
        checkRune("multiple prev 5", scanner.peekPreviousCodePoint(), r'c')
        checkByte("multiple peek d", scanner.peek(), b'd')
        scanner.next()

        checkBool("multiple hasNext 6", scanner.hasNext(), true)
        checkRune("multiple prev 6", scanner.peekPreviousCodePoint(), r'd')
        checkByte("multiple peek e", scanner.peek(), b'e')
        scanner.next()

        checkBool("multiple hasNext 7", scanner.hasNext(), false)
        checkRune("multiple prev 7", scanner.peekPreviousCodePoint(), r'e')
        checkByte("multiple peek END", scanner.peek(), Scanner.END)
    }

    @TestCase
    public func testCodePoints(): Unit {
        let emoji = "😊".toRuneArray()[0]
        let scanner = scannerOf([line("😊")])

        checkBool("codePoints hasNext 1", scanner.hasNext(), true)
        checkRune("codePoints prev 1", scanner.peekPreviousCodePoint(), Scanner.END_RUNE)
        checkRune("codePoints cp 1", scanner.peekCodePoint(), emoji)
        // 本库 next() 跳过整个 UTF-8 序列（上游需两次 next() 跳过 UTF-16 代理对）。
        scanner.next()

        checkBool("codePoints hasNext 2", scanner.hasNext(), false)
        checkRune("codePoints prev 2", scanner.peekPreviousCodePoint(), emoji)
        checkRune("codePoints cp 2", scanner.peekCodePoint(), Scanner.END_RUNE)
    }

    @TestCase
    public func testTextBetween(): Unit {
        let scanner = scannerOf([
            SourceLine.of("ab", SourceSpan.of(10, 3, 13, 2)),
            SourceLine.of("cde", SourceSpan.of(11, 4, 20, 3))
        ])

        let start = scanner.position()

        scanner.next()
        checkSourceLines("textBetween a", scanner.getSource(start, scanner.position()), "a",
            [SourceSpan.of(10, 3, 13, 1)])

        let afterA = scanner.position()

        scanner.next()
        checkSourceLines("textBetween ab", scanner.getSource(start, scanner.position()), "ab",
            [SourceSpan.of(10, 3, 13, 2)])

        let afterB = scanner.position()

        scanner.next()
        checkSourceLines("textBetween ab\\n", scanner.getSource(start, scanner.position()), "ab\n",
            [SourceSpan.of(10, 3, 13, 2)])

        scanner.next()
        checkSourceLines("textBetween ab\\nc", scanner.getSource(start, scanner.position()), "ab\nc",
            [SourceSpan.of(10, 3, 13, 2), SourceSpan.of(11, 4, 20, 1)])

        scanner.next()
        checkSourceLines("textBetween ab\\ncd", scanner.getSource(start, scanner.position()), "ab\ncd",
            [SourceSpan.of(10, 3, 13, 2), SourceSpan.of(11, 4, 20, 2)])

        scanner.next()
        checkSourceLines("textBetween ab\\ncde", scanner.getSource(start, scanner.position()), "ab\ncde",
            [SourceSpan.of(10, 3, 13, 2), SourceSpan.of(11, 4, 20, 3)])

        checkSourceLines("textBetween b\\ncde", scanner.getSource(afterA, scanner.position()), "b\ncde",
            [SourceSpan.of(10, 4, 14, 1), SourceSpan.of(11, 4, 20, 3)])

        checkSourceLines("textBetween \\ncde", scanner.getSource(afterB, scanner.position()), "\ncde",
            [SourceSpan.of(11, 4, 20, 3)])
    }

    @TestCase
    public func testFindPrevSingleSteps(): Unit {
        let scanner = scannerOf([line("abc")])
        let start = scanner.position()
        scanner.next()
        let b = scanner.position()
        scanner.next()
        let c = scanner.position()
        scanner.next()
        let eof = scanner.position()
        checkByte("single peek END", scanner.peek(), Scanner.END)
        checkBool("single hasNext", scanner.hasNext(), false)

        checkInt("single find c", scanner.findPrev(b'c', start), 1)
        checkPos("single pos c", scanner, c)
        checkInt("single find b", scanner.findPrev(b'b', start), 1)
        checkPos("single pos b", scanner, b)
        checkInt("single find a", scanner.findPrev(b'a', start), 1)
        checkPos("single pos a", scanner, start)

        // A miss at the beginning stays there.
        checkInt("single find z", scanner.findPrev(b'z', start), -1)
        checkPos("single pos start", scanner, start)
        checkByte("single peek a", scanner.peek(), b'a')

        // Stepping back from the end and forward again returns to the end.
        scanner.setPosition(eof)
        checkInt("single find c from eof", scanner.findPrev(b'c', start), 1)
        scanner.next()
        checkPos("single pos eof", scanner, eof)
        checkByte("single peek END again", scanner.peek(), Scanner.END)

        let emptyLine = scannerOf([line("")])
        let emptyLinePos = emptyLine.position()
        checkByte("single empty peek", emptyLine.peek(), Scanner.END)
        checkBool("single empty hasNext", emptyLine.hasNext(), false)
        checkInt("single empty find any", emptyLine.findPrev(AnyCharMatcher(), emptyLinePos), -1)
        checkPos("single empty pos", emptyLine, emptyLinePos)
        checkByte("single empty peek again", emptyLine.peek(), Scanner.END)
    }

    @TestCase
    public func testFindPrevAcrossLines(): Unit {
        let scanner = scannerOf([line("ab"), line("c")])
        let start = scanner.position()
        scanner.next()
        scanner.next()
        let newline = scanner.position()
        checkByte("across peek newline", scanner.peek(), b'\n')
        scanner.next()
        scanner.next()
        checkByte("across peek END", scanner.peek(), Scanner.END)
        checkBool("across hasNext", scanner.hasNext(), false)

        checkInt("across find c", scanner.findPrev(b'c', start), 1)
        checkInt("across find newline", scanner.findPrev(b'\n', start), 1)
        checkPos("across pos newline", scanner, newline)
        checkInt("across find b", scanner.findPrev(b'b', start), 1)
        checkByte("across peek b", scanner.peek(), b'b')
        scanner.next()
        checkPos("across pos newline 2", scanner, newline)
        checkInt("across find a", scanner.findPrev(b'a', start), 2)
        checkPos("across pos start", scanner, start)
        checkInt("across find z", scanner.findPrev(b'z', start), -1)
        checkPos("across pos start 2", scanner, start)

        // Unequal lengths: cached line content/length must follow the line we step onto.
        let uneven = scannerOf([line("a"), line("bbb")])
        let unevenStart = uneven.position()
        uneven.next()
        uneven.next()
        checkByte("uneven peek b", uneven.peek(), b'b')
        checkInt("uneven find newline", uneven.findPrev(b'\n', unevenStart), 1)
        checkInt("uneven find a", uneven.findPrev(b'a', unevenStart), 1)
        uneven.next()
        checkByte("uneven peek newline", uneven.peek(), b'\n')
        uneven.next()
        uneven.next()
        uneven.next()
        uneven.next()
        checkByte("uneven peek END", uneven.peek(), Scanner.END)
        checkInt("uneven find b", uneven.findPrev(b'b', unevenStart), 1)
        checkByte("uneven peek b again", uneven.peek(), b'b')

        // Consecutive empty lines, including an empty final line: no newline after the last line.
        let blanks = scannerOf([line(""), line(""), line("")])
        let blanksStart = blanks.position()
        checkByte("blanks peek newline", blanks.peek(), b'\n')
        blanks.next()
        let secondNewline = blanks.position()
        checkByte("blanks peek newline 2", blanks.peek(), b'\n')
        blanks.next()
        let blanksEof = blanks.position()
        checkByte("blanks peek END", blanks.peek(), Scanner.END)
        checkBool("blanks hasNext", blanks.hasNext(), false)
        checkInt("blanks find newline", blanks.findPrev(b'\n', blanksStart), 1)
        checkPos("blanks pos newline", blanks, secondNewline)
        blanks.setPosition(blanksEof)
        checkInt("blanks find x", blanks.findPrev(b'x', blanksStart), -1)
        checkPos("blanks pos start", blanks, blanksStart)
        checkByte("blanks peek newline 3", blanks.peek(), b'\n')
        blanks.next()
        blanks.next()
        checkByte("blanks peek END 2", blanks.peek(), Scanner.END)

        // Empty final line steps back onto the preceding newline, not a made-up terminal one.
        let trailingBlank = scannerOf([line("a"), line("")])
        let trailingStart = trailingBlank.position()
        trailingBlank.next()
        let precedingNewline = trailingBlank.position()
        checkByte("trailing peek newline", trailingBlank.peek(), b'\n')
        trailingBlank.next()
        checkByte("trailing peek END", trailingBlank.peek(), Scanner.END)
        checkBool("trailing hasNext", trailingBlank.hasNext(), false)
        checkInt("trailing find any", trailingBlank.findPrev(AnyCharMatcher(), trailingStart), 1)
        checkPos("trailing pos newline", trailingBlank, precedingNewline)
        checkByte("trailing peek newline 2", trailingBlank.peek(), b'\n')
        trailingBlank.next()
        checkByte("trailing peek END 2", trailingBlank.peek(), Scanner.END)
        checkInt("trailing find a", trailingBlank.findPrev(b'a', trailingStart), 2)
        checkPos("trailing pos start", trailingBlank, trailingStart)
        checkByte("trailing peek a", trailingBlank.peek(), b'a')
    }

    @TestCase
    public func testFindPrev(): Unit {
        let scanner = scannerOf([line("abXcdX")])
        let start = scanner.position()
        checkInt("find a at start", scanner.findPrev(b'a', start), 0)
        checkPos("find pos start", scanner, start)
        checkInt("find matcher a at start", scanner.findPrev(EqualsCharMatcher(b'a'), start), 0)
        checkPos("find pos start 2", scanner, start)

        scanner.next()
        scanner.next()
        let firstX = scanner.position()
        checkByte("find peek X", scanner.peek(), b'X')
        checkInt("find X at firstX", scanner.findPrev(b'X', start), 0)
        checkPos("find pos firstX", scanner, firstX)

        scanner.next()
        scanner.next()
        // Between the two matches: the nearer (earlier) X, not one after the cursor.
        checkByte("find peek d", scanner.peek(), b'd')
        checkInt("find X nearer", scanner.findPrev(b'X', start), 2)
        checkPos("find pos firstX 2", scanner, firstX)

        scanner.next()
        scanner.next()
        scanner.next()
        let secondX = scanner.position()
        checkByte("find peek secondX", scanner.peek(), b'X')
        scanner.next()
        checkByte("find peek END", scanner.peek(), Scanner.END)
        // Match immediately before EOF counts the step off the sentinel.
        checkInt("find X from EOF", scanner.findPrev(b'X', start), 1)
        checkPos("find pos secondX", scanner, secondX)
        checkByte("find peek X again", scanner.peek(), b'X')

        scanner.next()
        checkInt("find matcher X from EOF", scanner.findPrev(EqualsCharMatcher(b'X'), start), 1)
        checkPos("find pos secondX 2", scanner, secondX)

        checkInt("find z miss", scanner.findPrev(b'z', start), -1)
        checkPos("find pos start 3", scanner, start)
        checkByte("find peek a", scanner.peek(), b'a')

        scanner.setPosition(secondX)
        scanner.next()
        checkInt("find END not matched", scanner.findPrev(Scanner.END, start), -1)
        checkPos("find pos start 4", scanner, start)
        scanner.setPosition(secondX)
        scanner.next()
        checkInt("find END matcher not matched", scanner.findPrev(EqualsCharMatcher(Scanner.END), start), -1)
        checkPos("find pos start 5", scanner, start)

        let any = AnyCharMatcher()
        scanner.setPosition(secondX)
        checkInt("find any at secondX", scanner.findPrev(any, start), 0)
        checkPos("find pos secondX 3", scanner, secondX)
        scanner.next()
        checkInt("find any after secondX", scanner.findPrev(any, start), 1)
        checkPos("find pos secondX 4", scanner, secondX)
        checkByte("find peek X 2", scanner.peek(), b'X')

        let lines = scannerOf([line("ab"), line("c")])
        let linesStart = lines.position()
        lines.next()
        lines.next()
        let newline = lines.position()
        lines.next()
        lines.next()
        checkByte("find lines peek END", lines.peek(), Scanner.END)
        checkInt("find lines newline", lines.findPrev(b'\n', linesStart), 2)
        checkPos("find lines pos newline", lines, newline)
        checkByte("find lines peek newline", lines.peek(), b'\n')
        checkInt("find lines matcher newline", lines.findPrev(EqualsCharMatcher(b'\n'), linesStart), 0)
        checkPos("find lines pos newline 2", lines, newline)

        let empty = Scanner.of(SourceLines.empty())
        let emptyPos = empty.position()
        checkInt("find empty a", empty.findPrev(b'a', emptyPos), -1)
        checkInt("find empty END", empty.findPrev(Scanner.END, emptyPos), -1)
        checkInt("find empty any", empty.findPrev(any, emptyPos), -1)
        checkInt("find empty END matcher", empty.findPrev(EqualsCharMatcher(Scanner.END), emptyPos), -1)
        checkPos("find empty pos", empty, emptyPos)
        checkByte("find empty peek", empty.peek(), Scanner.END)

        let text = scannerOf([line("a")])
        let textStart = text.position()
        text.next()
        checkInt("find text any", text.findPrev(any, textStart), 1)
        checkByte("find text peek a", text.peek(), b'a')
    }

    @TestCase
    public func testFindPrevBounds(): Unit {
        let scanner = scannerOf([line("aXbYc")])
        let start = scanner.position()
        scanner.next()
        let x = scanner.position()
        scanner.next()
        scanner.next()
        let y = scanner.position()
        scanner.next()
        scanner.next()
        let eof = scanner.position()
        checkByte("bounds peek END", scanner.peek(), Scanner.END)

        // Inclusive bound on the same line, including a match sitting on the bound.
        checkInt("bounds Y from x", scanner.findPrev(b'Y', x), 2)
        checkPos("bounds pos y", scanner, y)
        scanner.setPosition(eof)
        checkInt("bounds Y from eof", scanner.findPrev(b'Y', y), 2)
        checkPos("bounds pos y 2", scanner, y)
        checkByte("bounds peek Y", scanner.peek(), b'Y')

        // A match before the bound is excluded; a miss stays on the bound.
        scanner.setPosition(eof)
        checkInt("bounds X before bound", scanner.findPrev(b'X', y), -1)
        checkPos("bounds pos y 3", scanner, y)
        checkByte("bounds peek Y 2", scanner.peek(), b'Y')
        scanner.setPosition(eof)
        checkInt("bounds z miss", scanner.findPrev(b'z', y), -1)
        checkPos("bounds pos y 4", scanner, y)

        // Start and bound are the same position: only that character is checked.
        checkInt("bounds Y at bound", scanner.findPrev(b'Y', y), 0)
        checkPos("bounds pos y 5", scanner, y)
        checkInt("bounds X at bound", scanner.findPrev(b'X', y), -1)
        checkPos("bounds pos y 6", scanner, y)
        scanner.setPosition(eof)
        checkInt("bounds c at eof", scanner.findPrev(b'c', eof), -1)
        checkPos("bounds pos eof", scanner, eof)
        checkByte("bounds peek END 2", scanner.peek(), Scanner.END)

        scanner.setPosition(eof)
        checkInt("bounds matcher Y from x", scanner.findPrev(EqualsCharMatcher(b'Y'), x), 2)
        checkPos("bounds pos y 7", scanner, y)
        scanner.setPosition(eof)
        checkInt("bounds matcher X from y", scanner.findPrev(EqualsCharMatcher(b'X'), y), -1)
        checkPos("bounds pos y 8", scanner, y)
        checkInt("bounds matcher Y at y", scanner.findPrev(EqualsCharMatcher(b'Y'), y), 0)

        // Across lines the bound is still inclusive and stops the search.
        let lines = scannerOf([line("aXb"), line("cYd")])
        let lineStart = lines.position()
        lines.next()
        let lineX = lines.position()
        lines.next()
        lines.next()
        let newline = lines.position()
        checkByte("bounds lines peek newline", lines.peek(), b'\n')
        lines.next()
        let secondStart = lines.position()
        lines.next()
        let lineY = lines.position()
        lines.next()
        lines.next()
        let linesEof = lines.position()

        checkInt("bounds lines Y from newline", lines.findPrev(b'Y', newline), 2)
        checkPos("bounds lines pos lineY", lines, lineY)
        lines.setPosition(linesEof)
        checkInt("bounds lines newline from start", lines.findPrev(b'\n', lineStart), 4)
        checkPos("bounds lines pos newline", lines, newline)
        checkByte("bounds lines peek newline 2", lines.peek(), b'\n')

        lines.setPosition(linesEof)
        checkInt("bounds lines X from newline", lines.findPrev(b'X', newline), -1)
        checkPos("bounds lines pos newline 2", lines, newline)
        checkByte("bounds lines peek newline 3", lines.peek(), b'\n')
        lines.setPosition(linesEof)
        checkInt("bounds lines a from secondStart", lines.findPrev(b'a', secondStart), -1)
        checkPos("bounds lines pos secondStart", lines, secondStart)

        lines.setPosition(linesEof)
        checkInt("bounds lines a from start", lines.findPrev(b'a', lineStart), 7)
        checkPos("bounds lines pos start", lines, lineStart)
        lines.setPosition(linesEof)
        checkInt("bounds lines matcher newline", lines.findPrev(EqualsCharMatcher(b'\n'), newline), 4)
        checkPos("bounds lines pos newline 3", lines, newline)
        lines.setPosition(linesEof)
        checkInt("bounds lines matcher X", lines.findPrev(EqualsCharMatcher(b'X'), secondStart), -1)
        checkPos("bounds lines pos secondStart 2", lines, secondStart)

        // Future and out-of-range bounds throw before the cursor moves.
        lines.setPosition(lineX)
        checkByte("bounds lines peek X", lines.peek(), b'X')
        expectThrows({ =>
            lines.findPrev(b'a', lineY)
            ()
        })
        expectThrows({ =>
            lines.findPrev(AnyCharMatcher(), linesEof)
            ()
        })
        expectThrows({ =>
            lines.findPrev(b'a', SourcePosition(-1, 0))
            ()
        })
        expectThrows({ =>
            lines.findPrev(b'a', SourcePosition(0, -1))
            ()
        })
        expectThrows({ =>
            lines.findPrev(b'a', SourcePosition(0, 4))
            ()
        })
        expectThrows({ =>
            lines.findPrev(b'a', SourcePosition(2, 0))
            ()
        })
        checkPos("bounds lines pos lineX", lines, lineX)
        checkByte("bounds lines peek X 2", lines.peek(), b'X')

        let empty = Scanner.of(SourceLines.empty())
        let origin = empty.position()
        checkInt("bounds empty x", empty.findPrev(b'x', origin), -1)
        checkInt("bounds empty any", empty.findPrev(AnyCharMatcher(), origin), -1)
        checkInt("bounds empty END", empty.findPrev(Scanner.END, origin), -1)
        checkPos("bounds empty pos", empty, origin)
        expectThrows({ =>
            empty.findPrev(b'x', SourcePosition(0, 1))
            ()
        })
        expectThrows({ =>
            empty.findPrev(AnyCharMatcher(), SourcePosition(1, 0))
            ()
        })
        checkPos("bounds empty pos 2", empty, origin)
        checkByte("bounds empty peek", empty.peek(), Scanner.END)

        // Same-line bound equal to the start still accepts the character there.
        scanner.setPosition(start)
        checkInt("bounds a at start", scanner.findPrev(b'a', start), 0)
        checkPos("bounds pos start", scanner, start)
    }

    // 上游 testCodeUnitMovement 的 UTF-8 适配：A + U+1F60A + Z。
    @TestCase
    public func testCodeUnitMovement(): Unit {
        let emoji = "😊".toRuneArray()[0]
        let scanner = scannerOf([line("A😊Z")])
        let start = scanner.position()
        checkByte("codeunit peek A", scanner.peek(), b'A')
        checkRune("codeunit cp A", scanner.peekCodePoint(), r'A')
        checkRune("codeunit prev 1", scanner.peekPreviousCodePoint(), Scanner.END_RUNE)

        scanner.next()
        checkInt("codeunit peek emoji lead", byteValue(scanner.peek()), 0xF0)
        checkRune("codeunit cp emoji", scanner.peekCodePoint(), emoji)
        checkRune("codeunit prev A", scanner.peekPreviousCodePoint(), r'A')

        scanner.next()
        checkByte("codeunit peek Z", scanner.peek(), b'Z')
        checkRune("codeunit cp Z", scanner.peekCodePoint(), r'Z')
        checkRune("codeunit prev emoji", scanner.peekPreviousCodePoint(), emoji)
        scanner.next()
        checkBool("codeunit hasNext", scanner.hasNext(), false)
        checkByte("codeunit peek END", scanner.peek(), Scanner.END)
        checkRune("codeunit cp END", scanner.peekCodePoint(), Scanner.END_RUNE)
        checkRune("codeunit prev Z", scanner.peekPreviousCodePoint(), r'Z')

        checkInt("codeunit find Z", scanner.findPrev(b'Z', start), 1)
        checkByte("codeunit peek Z 2", scanner.peek(), b'Z')
        // 搜索 UTF-8 首字节（0xF0）：从 Z 退 1 步到达 emoji 首字节。
        checkInt("codeunit find emoji lead", scanner.findPrev(leadByte(0xF0), start), 1)
        checkInt("codeunit peek emoji lead 2", byteValue(scanner.peek()), 0xF0)
        checkRune("codeunit cp emoji 2", scanner.peekCodePoint(), emoji)
        checkRune("codeunit prev A 2", scanner.peekPreviousCodePoint(), r'A')

        scanner.next()
        checkByte("codeunit peek Z 3", scanner.peek(), b'Z')
        checkInt("codeunit find emoji lead from Z", scanner.findPrev(leadByte(0xF0), start), 1)
        checkInt("codeunit peek emoji lead 3", byteValue(scanner.peek()), 0xF0)
        checkRune("codeunit cp emoji 3", scanner.peekCodePoint(), emoji)

        while (scanner.hasNext()) {
            scanner.next()
        }
        checkInt("codeunit find emoji lead from eof", scanner.findPrev(leadByte(0xF0), start), 2)
        checkInt("codeunit peek emoji lead 4", byteValue(scanner.peek()), 0xF0)
        checkRune("codeunit cp emoji 4", scanner.peekCodePoint(), emoji)

        while (scanner.hasNext()) {
            scanner.next()
        }
        checkInt("codeunit find A from eof", scanner.findPrev(b'A', start), 3)
        checkByte("codeunit peek A 2", scanner.peek(), b'A')
        checkRune("codeunit cp A 2", scanner.peekCodePoint(), r'A')
        checkRune("codeunit prev start", scanner.peekPreviousCodePoint(), Scanner.END_RUNE)
    }

    @TestCase
    public func testFindPrevSource(): Unit {
        let scanner = scannerOf([
            SourceLine.of("ab", SourceSpan.of(10, 3, 13, 2)),
            SourceLine.of("cde", SourceSpan.of(11, 4, 20, 3))
        ])
        let start = scanner.position()
        while (scanner.hasNext()) {
            scanner.next()
        }
        let end = scanner.position()
        checkByte("source peek END", scanner.peek(), Scanner.END)
        checkInt("source find b", scanner.findPrev(b'b', start), 5)
        checkByte("source peek b", scanner.peek(), b'b')
        checkSourceLines("source getSource", scanner.getSource(scanner.position(), end), "b\ncde",
            [SourceSpan.of(10, 4, 14, 1), SourceSpan.of(11, 4, 20, 3)])
    }

    @TestCase
    public func nextString(): Unit {
        let scanner = scannerOf([line("hey ya"), line("hi")])
        checkBool("nextString hoy", scanner.next("hoy"), false)
        checkBool("nextString hey", scanner.next("hey"), true)
        checkBool("nextString space", scanner.next(b' '), true)
        checkBool("nextString yo", scanner.next("yo"), false)
        checkBool("nextString ya", scanner.next("ya"), true)
        checkBool("nextString trailing space", scanner.next(" "), false)
    }
}

// ---------- 断言与工具 ----------

func scannerOf(lines: Array<SourceLine>): Scanner {
    let list = ArrayList<SourceLine>()
    for (line in lines) {
        list.add(line)
    }
    return Scanner.of(SourceLines.of(list))
}

func line(content: String): SourceLine {
    return SourceLine.of(content, None)
}

func checkInt(name: String, actual: Int, expected: Int): Unit {
    if (actual != expected) {
        println("FAIL ${name}: expected ${expected} but was ${actual}")
    }
    @PowerAssert(actual == expected)
}

func checkByte(name: String, actual: Byte, expected: Byte): Unit {
    if (actual != expected) {
        println("FAIL ${name}: expected ${expected} but was ${actual}")
    }
    @PowerAssert(actual == expected)
}

func checkRune(name: String, actual: Rune, expected: Rune): Unit {
    if (actual != expected) {
        println("FAIL ${name}: expected ${expected} but was ${actual}")
    }
    @PowerAssert(actual == expected)
}

func checkBool(name: String, actual: Bool, expected: Bool): Unit {
    if (actual != expected) {
        println("FAIL ${name}: expected ${expected} but was ${actual}")
    }
    @PowerAssert(actual == expected)
}

func checkPos(name: String, scanner: Scanner, expected: SourcePosition): Unit {
    let actual = scanner.position()
    if (actual.lineIndex != expected.lineIndex || actual.index != expected.index) {
        println("FAIL ${name}: expected (${expected.lineIndex}, ${expected.index}) but was (${actual.lineIndex}, ${actual.index})")
    }
    @PowerAssert(actual.lineIndex == expected.lineIndex && actual.index == expected.index)
}

func checkSourceLines(name: String, actual: SourceLines, expectedContent: String, expectedSpans: Array<SourceSpan>): Unit {
    if (actual.getContent() != expectedContent) {
        println("FAIL ${name}: expected content [${escape(expectedContent)}] but was [${escape(actual.getContent())}]")
    }
    @PowerAssert(actual.getContent() == expectedContent)
    let spans = actual.getSourceSpans()
    if (spans.size != expectedSpans.size) {
        println("FAIL ${name}: expected ${expectedSpans.size} spans but was ${spans.size}")
    }
    @PowerAssert(spans.size == expectedSpans.size)
    for (i in 0..expectedSpans.size) {
        if (spans[i] != expectedSpans[i]) {
            println("FAIL ${name}: span ${i} expected ${expectedSpans[i]} but was ${spans[i]}")
        }
        @PowerAssert(spans[i] == expectedSpans[i])
    }
}

func expectThrows(action: () -> Unit): Unit {
    @AssertThrows[IllegalArgumentException](action())
}

func byteValue(b: Byte): Int64 {
    return Int64(UInt32(b))
}

func leadByte(value: Int64): Byte {
    return UInt8(UInt32(value))
}

func escape(s: String): String {
    return s.replace("\n", "\\n").replace("\t", "\\t")
}

class AnyCharMatcher <: CharMatcher {
    public func matches(b: Byte): Bool {
        return true
    }
}

class EqualsCharMatcher <: CharMatcher {
    private let target: Byte

    init(target: Byte) {
        this.target = target
    }

    public func matches(b: Byte): Bool {
        return b == target
    }
}
