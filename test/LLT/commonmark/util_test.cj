// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.io.*
import std.collection.*
import std.regex.{Regex, Matcher, MatchData, RegexOption, Position}

@Test
public class Tester {
    @TestCase
    func escaping_test(): Unit {
        let escapeString: String = Escaping.escapeHtml("nothing to escape")
        @PowerAssert(escapeString == "nothing to escape")
        let escapeString2: String = Escaping.escapeHtml("&")
        @PowerAssert(escapeString2 == "&amp;")
        let escapeString3: String = Escaping.escapeHtml("<")
        @PowerAssert(escapeString3 == "&lt;")
        let escapeString4: String = Escaping.escapeHtml(">")
        @PowerAssert(escapeString4 == "&gt;")
        let escapeString5: String = Escaping.escapeHtml("\"")
        @PowerAssert(escapeString5 == "&quot;")

        let escapeString6: String = Escaping.escapeHtml("< start")
        @PowerAssert(escapeString6 == "&lt; start")
        let escapeString7: String = Escaping.escapeHtml("end >")
        @PowerAssert(escapeString7 == "end &gt;")
        let escapeString8: String = Escaping.escapeHtml("< both >")
        @PowerAssert(escapeString8 == "&lt; both &gt;")
        let escapeString9: String = Escaping.escapeHtml("< middle & too >")
        @PowerAssert(escapeString9 == "&lt; middle &amp; too &gt;")

        let text = "Example string with special characters: !@#$%^&*()_+|~- and encoded characters: &amp;#x123; &amp;#123; and &amp;test;"
        let unescapeString: String = Escaping.unescapeString(text)
        let t = "Example string with special characters: !@#$%^&*()_+|~- and encoded characters: &#x123; &#123; and &test;"
        @PowerAssert(unescapeString == t)
    }

    @TestCase
    public func testState(): Unit {
        let parser: LinkReferenceDefinitionParser = LinkReferenceDefinitionParser()
        parser.parse(SourceLine.of("[",None))
        var state: State = parser.getState()
        @Assert(getStateString(state), "lable")
    }

    @TestCase
    func cangjie_readln_test(): Unit {
        let arr = ByteBuffer()
        arr.write("---\r\naaa".toArray())
        @PowerAssert(StringReader(arr).readln()?.toArray() == [UInt8(45), UInt8(45), UInt8(45)])
        // @PowerAssert(StringReader(arr).readln()?.toArray() == [45, 45, 45, 13]) // cangjie 49.2以下版本
    }

    @TestCase
    func test(): Unit {
        let text = "Example string with special characters: !@#$%^&*()_+|~- and encoded characters: &amp;#x123; &amp;#123; and &amp;test;"
        let ESCAPABLE: String = "[!\"#$%&\'()*+,./:<=>?@\\[\\\\\\]^_`{|}~-]"

        let ENTITY: String = "&(?:#x[a-f0-9]{1,6}|#[0-9]{1,7}|[a-z][a-z0-9]{1,31})"

        let BACKSLASH_OR_AMP = Regex("[\\\\&]")

        let ENTITY_OR_ESCAPED_CHAR = Regex(
            "\\\\" + ESCAPABLE + '|'.toString() + ENTITY,
            RegexOption().ignoreCase()
        )

        let matcher: Matcher = ENTITY_OR_ESCAPED_CHAR.matcher(text)
        @PowerAssert(matcher.allCount() == 3)
        while (let Some(mds: MatchData) <- matcher.find()) { // 3
            @PowerAssert(mds.matchString() == "&amp")
        }

        @PowerAssert(ENTITY_OR_ESCAPED_CHAR.matcher(text).find().isSome())

        let entities: HashMap<String, String> = Html5Entities.readEntities()
        @PowerAssert(entities.get("QUOT") == Some("\""))
        @PowerAssert(entities.get("rlm") == Some("\u{200F}"))
        @PowerAssert(entities.get("lrm") == Some("\u{200E}"))
        @PowerAssert(entities.get("blank") == Some("\u{2423}"))
        @PowerAssert(entities.get("quaternions") == Some("\u{210D}"))
    }
}

func getStateString(state: State): String {
    match (state) {
        case LABEL => return "lable"
        case _ => return "else"
    }
}