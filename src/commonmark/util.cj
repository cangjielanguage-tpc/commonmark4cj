package commonmark4cj.commonmark

import std.unicode.*

/* Character range of ascii type：0-127*/
public type AsciiByte = Byte

public class Escaping {
    public static let ESCAPABLE: String = "[!\"#$%&\'()*+,./:;<=>?@\\[\\\\\\]^_`{|}~-]"

    public static let ENTITY: String = "&(?:#x[a-f0-9]{1,6}|#[0-9]{1,7}|[a-z][a-z0-9]{1,31});"

    private static let ENTITY_OR_ESCAPED_CHAR = Regex(
        "\\\\" + ESCAPABLE + '|'.toString() + ENTITY,
        IgnoreCase
    )

    // From RFC 3986 (see "reserved", "unreserved") except don't escape '[' or ']' to be compatible with JS encodeURI
    private static let ESCAPE_IN_URI = Regex("(%[a-fA-F0-9]{0,2}|[^:/?#@!$&'()*+,;=a-zA-Z0-9\\-._~])")

    static let amp: Array<Byte> = "&amp;".toArray()
    static let lt: Array<Byte> = "&lt;".toArray()
    static let gt: Array<Byte> = "&gt;".toArray()
    static let quot: Array<Byte> = "&quot;".toArray()

    public static func escapeHtml(input: String): String {
        // Avoid building a new string in the majority of cases (nothing to escape)
        let arr: Array<Byte> = unsafe { input.rawData() }
        let n = arr.size
        var extra: Int64 = 0
        var i: Int64 = 0
        while (i < n) {
            let b = arr[i]
            if (b == b'&') {
                extra += 4
            } else if (b == b'<') {
                extra += 3
            } else if (b == b'>') {
                extra += 3
            } else if (b == b'"') {
                extra += 5
            }
            i++
        }
        if (extra == 0) {
            return input
        }
        let out = Array<Byte>(n + extra, repeat: 0)
        var src: Int64 = 0
        var dst: Int64 = 0
        i = 0
        while (i < n) {
            let b = arr[i]
            if (b == b'&') {
                if (i > src) {
                    arr.copyTo(out, src, dst, i - src)
                    dst += i - src
                }
                out[dst] = b'&'
                out[dst + 1] = b'a'
                out[dst + 2] = b'm'
                out[dst + 3] = b'p'
                out[dst + 4] = b';'
                dst += 5
                src = i + 1
            } else if (b == b'<') {
                if (i > src) {
                    arr.copyTo(out, src, dst, i - src)
                    dst += i - src
                }
                out[dst] = b'&'
                out[dst + 1] = b'l'
                out[dst + 2] = b't'
                out[dst + 3] = b';'
                dst += 4
                src = i + 1
            } else if (b == b'>') {
                if (i > src) {
                    arr.copyTo(out, src, dst, i - src)
                    dst += i - src
                }
                out[dst] = b'&'
                out[dst + 1] = b'g'
                out[dst + 2] = b't'
                out[dst + 3] = b';'
                dst += 4
                src = i + 1
            } else if (b == b'"') {
                if (i > src) {
                    arr.copyTo(out, src, dst, i - src)
                    dst += i - src
                }
                out[dst] = b'&'
                out[dst + 1] = b'q'
                out[dst + 2] = b'u'
                out[dst + 3] = b'o'
                out[dst + 4] = b't'
                out[dst + 5] = b';'
                dst += 6
                src = i + 1
            }
            i++
        }
        if (src < n) {
            arr.copyTo(out, src, dst, n - src)
        }
        return unsafe { String.withRawData(out) }
    }

    /**
     * Replace entities and backslash escapes with literal characters.
     */
    public static func unescapeString(s: String): String {
        //        match (BACKSLASH_OR_AMP.find(s)) {
        //            case None => return s
        //            case _ => return replaceAll(ENTITY_OR_ESCAPED_CHAR, s, UnescapeReplacer())
        //        }
        for (b in s) {
            if (b == b'\\' || b == b'&') {
                return replaceAll(ENTITY_OR_ESCAPED_CHAR, s, UnescapeReplacer())
            }
        }
        return s
    }

    public static func percentEncodeUrl(s: String): String {
        let str = s |> map<Byte, ToString> {
            b => if (b < 128) {
                String(Rune(b))
            } else {
                "%${b.format("X")}"
            }
        } |> collectString(delimiter: "")
        return replaceAll(ESCAPE_IN_URI, str, UriReplacer())
    }

    public static func normalizeReference(input: String): String {
        // Strip '[' and ']'
        let stripped: String = input[1..input.size - 1]
        return normalizeLabelContent(stripped)
    }

    public static func normalizeLabelContent(input: String): String {
        // 对齐 commonmark-java：先按 Java String.trim() 剥除首尾所有 <= U+0020 的字符，
        // 再 toLowerCase(Locale.ROOT) 再 toUpperCase(Locale.ROOT)，以便将 U+1E9E（ẞ）折叠为 "SS"；
        // 随后把 [ \t\r\n]+ 折叠为单个空格。
        let bytes = unsafe { input.rawData() }
        let n = bytes.size
        var start = 0
        var end = n
        while (start < end && bytes[start] <= b' ') {
            start++
        }
        while (end > start && bytes[end - 1] <= b' ') {
            end--
        }
        // ASCII 快速路径：toLower().toUpper() 对 ASCII 等价于把 a-z 大写，且避免 Unicode 转换与数组分配
        var allAscii = true
        for (i in start..end) {
            if (bytes[i] >= 0x80) {
                allAscii = false
                break
            }
        }
        if (!allAscii) {
            return normalizeLabelContentUnicode(input, start, end)
        }
        var needChange = start != 0 || end != n
        for (i in start..end) {
            let b = bytes[i]
            if ((b >= b'a' && b <= b'z') || b == b' ' || b == b'\t' || b == b'\r' || b == b'\n') {
                needChange = true
                break
            }
        }
        if (!needChange) {
            return input
        }
        let out = Array<Byte>(end - start, repeat: 0)
        var o = 0
        var inWs = false
        for (i in start..end) {
            var b = bytes[i]
            if (b == b' ' || b == b'\t' || b == b'\r' || b == b'\n') {
                if (!inWs) {
                    out[o] = b' '
                    o++
                    inWs = true
                }
            } else {
                if (b >= b'a' && b <= b'z') {
                    b = UInt8(UInt32(b) - 32)
                }
                out[o] = b
                o++
                inWs = false
            }
        }
        if (o == out.size) {
            return unsafe { String.withRawData(out) }
        }
        let trimmed = Array<Byte>(o, repeat: 0)
        out.copyTo(trimmed, 0, 0, o)
        return unsafe { String.withRawData(trimmed) }
    }

    private static func normalizeLabelContentUnicode(input: String, start: Int, end: Int): String {
        let caseFolded: String = input[start..end].toLower().toUpper()
        let sb = StringBuilder()
        var inWhitespace = false
        for (r in caseFolded.toRuneArray()) {
            if (r == r' ' || r == r'\t' || r == r'\r' || r == r'\n') {
                if (!inWhitespace) {
                    sb.append(r' ')
                    inWhitespace = true
                }
            } else {
                sb.append(r)
                inWhitespace = false
            }
        }
        return sb.toString()
    }

    private static func replaceAll(p: Regex, s: String, replacer: Replacer): String {
        let matcher: Array<MatchData> = p.findAll(s)

        if (matcher.size < 1) {
            return s
        }

        var sb: StringBuilder = StringBuilder(s.size + 16)
        var lastEnd: Int64 = 0

        var pos: Position
        var i: Int64 = 0
        while (i < matcher.size) {
            pos = matcher[i].matchPosition()
            sb.append(s[lastEnd..pos.start])
            replacer.replace(matcher[i].matchString(), sb)
            lastEnd = pos.end
            i++
        }

        if (lastEnd != s.size) {
            sb.append(s[lastEnd..])
        }
        return sb.toString()
    }
}

class UnescapeReplacer <: Replacer {
    public func replace(input: String, sb: StringBuilder): Unit {
        if (input[0] == b'\\') {
            sb.append(input[1..])
        } else {
            sb.append(Html5Entities.entityToString(input))
        }
    }
}

class UriReplacer <: Replacer {
    private static let HEX_DIGITS: Array<Rune> = [r'0', r'1', r'2', r'3', r'4', r'5', r'6', r'7', r'8', r'9', r'A', r'B',
        r'C', r'D', r'E', r'F']

    public func replace(input: String, sb: StringBuilder): Unit {
        if (input[0] == b'%') {
            if (input.size == 3) {
                // Already percent-encoded, preserve
                sb.append(input)
            } else {
                // %25 is the percent-encoding for %
                sb.append("%25")
                sb.append(input[1..])
            }
        } else {
            for (b in input) {
                sb.append('%')
                sb.append(HEX_DIGITS[Int64((b >> 4) & 0xF)])
                sb.append(HEX_DIGITS[Int64(b & 0xF)])
            }
        }
    }
}

public interface Replacer {
    func replace(input: String, sb: StringBuilder): Unit
}

public class Html5Entities {
    private static let NAMED_CHARACTER_REFERENCES: HashMap<String, String> = readEntities()
    private static let NUMERIC_PATTERN = Regex("^&#[Xx]?")

    public static func entityToString(input: String): String {
        if (!input.startsWith("&") || !input.endsWith(";")) {
            return input
        }
        let md: ?MatchData = NUMERIC_PATTERN.find(input)
        if (md.isSome()) {
            try {
                let codePointString: String = input[md.getOrThrow().matchPosition().end..input.size - 1]
                let codePoint: Int64
                if (md.getOrThrow().matchPosition().end == 2) {
                    codePoint = Int64.parse(codePointString)
                } else {
                    codePoint = Int64.parse("0x" + codePointString)
                }
                // Invalid code points (including the surrogate range, which is not a valid set of
                // Unicode code points) are replaced by U+FFFD (0.33).
                if (codePoint <= 0 || codePoint > 0x10FFFF ||
                    (codePoint >= 0xD800 && codePoint <= 0xDFFF)) {
                    return "\u{FFFD}"
                }

                return String(Rune(codePoint))
            } catch (e: Exception) {
                return "\u{FFFD}"
            }
        } else {
            let name: String = input[1..input.size - 1]
            let s: ?String = NAMED_CHARACTER_REFERENCES.get(name)
            return s ?? input
        }
    }

    @Frozen
    public static func readEntities(): HashMap<String, String> {
        return entities_dict
    }
}

public class Parsing {
    public static let CODE_BLOCK_INDENT: Int64 = 4

    public static func columnsToNextTabStop(column: Int64): Int64 {
        // Tab stop is 4
        return 4 - (column % 4)
    }
}

const HIGH_1_UInt8: UInt8 = 0b10000000 // 0x80
const HIGH_2_UInt8: UInt8 = 0b11000000 // 0xc0
const HIGH_3_UInt8: UInt8 = 0b11100000 // 0xe0
const HIGH_4_UInt8: UInt8 = 0b11110000 // 0xf0
const HIGH_5_UInt8: UInt8 = 0b11111000 // 0xf8
const HIGH_6_UInt8: UInt8 = 0b11111100 // 0xfc

class StringLineReader {
    StringLineReader(let input: InputStream) {
    }
    let buf: Array<UInt8> = [0]
    let buffer = ByteBuffer()
    let line = ArrayList<Byte>()
    /* 
     * return (行内容, 换行符长度)
     */
    func readln(): ?(String, Int64) {
        readFromSrc()
        if (buffer.bytes().size == 0) {
            return None
        }

        line.clear()
        var lineBreakSize = 0
        while (let Some(b) <- buffer.readByte()) {
            match (b) {
                case b'\r' =>
                    if (lineBreakSize != 0) {
                        buffer.seek(SeekPosition.Current(-1))
                        break
                    }
                    lineBreakSize++
                case b'\n' =>
                    lineBreakSize++
                    break
                case _ =>
                    if (lineBreakSize != 0) {
                        buffer.seek(SeekPosition.Current(-1))
                        break
                    }
                    line.add(b)
            }
        }
        return (decodeUtf8Lossy(line), lineBreakSize)
    }
    func readFromSrc(): Unit {
        while (input.read(buf) == 1) {
            buffer.write(buf)
        }
    }

    // 合法 UTF-8 直接构造；非法字节逐字节替换为 U+FFFD（每个非法字节产出一个 U+FFFD）。
    // 注意与 Java Reader 按最大子部分（maximal subpart）替换的数量不同，契约见 parse_reader_utf8_test.cj
    private static func decodeUtf8Lossy(bytes: ArrayList<Byte>): String {
        let data = bytes.toArray()
        try {
            return String.fromUtf8(data)
        } catch (e: IllegalArgumentException) {
            ()
        }
        let out = ArrayList<Byte>()
        var i = 0
        while (i < bytes.size) {
            let b = bytes[i]
            if (b < 0x80) {
                out.add(b)
                i++
                continue
            }
            try {
                let (_, len) = Rune.fromUtf8(data, i)
                for (j in 0..len) {
                    out.add(bytes[i + j])
                }
                i += len
            } catch (e: IllegalArgumentException) {
                out.add(UInt8(0xEF))
                out.add(UInt8(0xBF))
                out.add(UInt8(0xBD))
                i++
            }
        }
        return String.fromUtf8(out.toArray())
    }
}
