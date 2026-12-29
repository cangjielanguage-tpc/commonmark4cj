// DEPENDENCE: ../z_test.cj
// EXEC: cjc %import-path %L %l %f z_test.cj --test
// EXEC: ./main

import commonmark4cj.yamlfrontmatter.*
import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*
import std.collection.*
import std.core.*

@Test
public class LinkedHashMapTest {
    private static let EXTENSIONS: Iterable<Extension> = ArrayList<Extension>([YamlFrontMatterExtension.create()])
    private static let PARSER: Parser = Parser.builder().extensions(EXTENSIONS).build()

    @TestCase
    public func addUpdatesValueAndKeepsInsertionOrder(): Unit {
        let map = emptyMap()

        assertTrue(map.add("first", valueOf("1")).isNone())
        assertTrue(map.add("second", valueOf("2")).isNone())

        let oldValue = map.add("first", valueOf("10"))
        assertTrue(oldValue.isSome())
        assertEquals(valueOf("1"), oldValue.getOrThrow())

        assertEquals(2, map.size)
        assertEquals(valueOf("10"), map["first"])
        assertEquals(ArrayList<String>(["first", "second"]), keyList(map))

        map["first"] = valueOf("11")
        assertEquals(valueOf("11"), map["first"])
        assertEquals(ArrayList<String>(["first", "second"]), keyList(map))

        assertTrue(map.contains("first"))
        assertFalse(map.contains("missing"))
        assertTrue(map.contains(all: ArrayList<String>(["first", "second"])))
        assertFalse(map.contains(all: ArrayList<String>(["first", "missing"])))

        map.add(all: ArrayList<(String, ArrayList<String>)>([
            ("third", valueOf("3")),
            ("second", valueOf("20"))
        ]))
        assertEquals(3, map.size)
        assertEquals(ArrayList<String>(["first", "second", "third"]), keyList(map))
        assertEquals(valueOf("20"), map["second"])

        let values = ArrayList<ArrayList<String>>()
        for (value in map.values()) {
            values.add(value)
        }
        assertEquals(3, values.size)
        assertEquals(valueOf("11"), values[0])
        assertEquals(valueOf("20"), values[1])
        assertEquals(valueOf("3"), values[2])

        assertTrue(map.get("missing").isNone())
    }

    @TestCase
    public func removeReindexesFollowingEntries(): Unit {
        let map = emptyMap()
        map.add("first", valueOf("1"))
        map.add("second", valueOf("2"))
        map.add("third", valueOf("3"))
        map.add("fourth", valueOf("4"))

        let removed = map.remove("second")
        assertTrue(removed.isSome())
        assertEquals(valueOf("2"), removed.getOrThrow())
        assertEquals(3, map.size)
        assertEquals(ArrayList<String>(["first", "third", "fourth"]), keyList(map))
        assertEquals(valueOf("3"), map["third"])
        assertEquals(valueOf("4"), map["fourth"])

        // 删除中间元素后，后续元素的位置索引必须被重排，才能继续按原顺序更新。
        let oldValue = map.add("third", valueOf("30"))
        assertTrue(oldValue.isSome())
        assertEquals(valueOf("3"), oldValue.getOrThrow())
        assertEquals(valueOf("30"), map["third"])
        assertEquals(ArrayList<String>(["first", "third", "fourth"]), keyList(map))

        assertTrue(map.remove("first").isSome())
        assertEquals(ArrayList<String>(["third", "fourth"]), keyList(map))

        assertTrue(map.remove("missing").isNone())

        map.remove(all: ArrayList<String>(["third", "fourth"]))
        assertTrue(map.isEmpty())
        assertEquals(0, map.size)
        assertTrue(map.get("third").isNone())
    }

    @TestCase
    public func removeIfRebuildsIndexesAndKeepsOrder(): Unit {
        let map = emptyMap()
        map.add("a", valueOf("1"))
        map.add("b", valueOf("2"))
        map.add("c", valueOf("3"))
        map.add("d", valueOf("4"))

        map.removeIf({ key: String, value: ArrayList<String> => value[0] == "2" || value[0] == "4" })
        assertEquals(2, map.size)
        assertEquals(ArrayList<String>(["a", "c"]), keyList(map))
        assertEquals(valueOf("3"), map["c"])

        let oldValue = map.add("c", valueOf("30"))
        assertTrue(oldValue.isSome())
        assertEquals(valueOf("3"), oldValue.getOrThrow())
        assertEquals(ArrayList<String>(["a", "c"]), keyList(map))
        assertEquals(valueOf("30"), map["c"])

        map.add("e", valueOf("5"))
        assertEquals(ArrayList<String>(["a", "c", "e"]), keyList(map))

        map.removeIf({ key: String, value: ArrayList<String> => true })
        assertTrue(map.isEmpty())
        assertEquals(0, map.size)
    }

    @TestCase
    public func entryViewReadsWritesAndRemoves(): Unit {
        let map = emptyMap()
        map.add("a", valueOf("1"))
        map.add("b", valueOf("2"))

        let view = map.entryView("a")
        assertEquals("a", view.key)
        assertEquals(valueOf("1"), view.value.getOrThrow())

        view.value = Some(valueOf("10"))
        assertEquals(valueOf("10"), map["a"])
        assertEquals(ArrayList<String>(["a", "b"]), keyList(map))

        let missingView = map.entryView("missing")
        assertTrue(missingView.value.isNone())
        missingView.value = Some(valueOf("99"))
        assertEquals(3, map.size)
        assertEquals(ArrayList<String>(["a", "b", "missing"]), keyList(map))
        assertEquals(valueOf("99"), map["missing"])

        missingView.value = None
        assertEquals(2, map.size)
        assertEquals(ArrayList<String>(["a", "b"]), keyList(map))
        assertTrue(map.get("missing").isNone())

        view.value = None
        assertEquals(1, map.size)
        assertEquals(ArrayList<String>(["b"]), keyList(map))
        assertTrue(map.get("a").isNone())
    }

    @TestCase
    public func clearRemovesAllEntries(): Unit {
        let map = emptyMap()
        map.add("a", valueOf("1"))
        map.add("b", valueOf("2"))
        assertFalse(map.isEmpty())
        assertEquals(2, map.size)

        map.clear()
        assertTrue(map.isEmpty())
        assertEquals(0, map.size)
        assertTrue(map.get("a").isNone())
        assertFalse(map.contains("a"))

        map.add("c", valueOf("3"))
        assertEquals(1, map.size)
        assertEquals(ArrayList<String>(["c"]), keyList(map))
        assertEquals(valueOf("3"), map["c"])
    }

    @TestCase
    public func missingKeyIndexerThrowsNoneValueException(): Unit {
        let map = emptyMap()
        var caught = false
        try {
            let value = map["missing"]
        } catch (e: NoneValueException) {
            caught = true
            @PowerAssert(e.toString().contains("Value does not exist."))
        }
        assertTrue(caught)
    }

    private func emptyMap(): Map<String, ArrayList<String>> {
        return YamlFrontMatterVisitor.readData(PARSER.parse("---\n---\n"))
    }

    private func valueOf(value: String): ArrayList<String> {
        return ArrayList<String>([value])
    }

    private func keyList(map: Map<String, ArrayList<String>>): ArrayList<String> {
        let result = ArrayList<String>()
        for ((key, _) in map) {
            result.add(key)
        }
        return result
    }
}
