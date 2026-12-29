// EXEC: cjc %import-path %L %l %f --test
// EXEC: ./main

package commonmark

import commonmark4cj.commonmark.*
import std.unittest.*
import std.unittest.testmacro.*

@Test
public class BitSetTest {
    @TestCase
    func test1(): Unit {
        let bb = BitSet()
        bb.set(0)
        bb.set(2)
        bb.set(4)
        @PowerAssert(bb.get(0))
        @PowerAssert(!bb.get(1))
        @PowerAssert(bb.get(2))
        @PowerAssert(!bb.get(3))
        @PowerAssert(bb.get(4))
        bb.set(63)
        @PowerAssert(bb.get(63))
        bb.set(64)
        @PowerAssert(bb.get(64))
        @PowerAssert(!bb.get(65))
    }

    @TestCase
    func bitset_01(): Unit {
        var bit = BitSet()
        @Assert(bit.get(0),false)
        bit.set(20)
        @Assert(bit.get(20),true)
    }

    @TestCase
    func bitset_02(): Unit {
        var bit = BitSet()
        @Assert(bit.get(922337),false)
        bit.set(922337)
        @Assert(bit.get(922337),true)
    }

    @TestCase
    func bitset_03(): Unit {
        var bit = BitSet()
        @Assert(bit.get(214748),false)
        bit.set(214748)
        @Assert(bit.get(214748),true)
    }

    @TestCase
    func bitset_04(): Unit {
        var bit = BitSet()
        @Assert(bit.get(21474),false)
        bit.set(21474)
        @Assert(bit.get(21474),true)
    }

    @TestCase
    func bitset_05(): Unit {
        var bit = BitSet()
        @Assert(bit.get(21474),false)
        bit.set(0)
        @Assert(bit.get(0),true)
    }

    @TestCase
    func bitset_06(): Unit {
        var bit = BitSet()
        @Assert(bit.get(214748),false)
        bit.set(214748)
        @Assert(bit.get(214748),true)
    }

    @TestCase
    func bitset_07(): Unit {
        var bit = BitSet()
        @Assert(bit.get(214748),false)
        @AssertThrows[IllegalArgumentException](bit.set(-214748))
    }

    @TestCase
    func bitset_08(): Unit {
        var bit = BitSet()
        bit.set(214748)
        @Assert(bit.get(214748),true)
    }

    @TestCase
    func bitset_09(): Unit {
        var bit = BitSet()
        bit.set(214748)
        @Assert(bit.get(0),false)
    }

    @TestCase
    func bitset_10(): Unit {
        var bit = BitSet()
        bit.set(214748)
        @Assert(bit.get(26),false)
    }

    @TestCase
    func bitset_11(): Unit {
        var bit = BitSet()
        var bit1 = BitSet()
        bit1.set(1)
        @Assert(bit.get(1),false)
        // bit.or(bit1)
        // @Assert(bit.get(1),true)
    }
}

let BitSet_max_int: Int64 = Int64(UInt32.Max)

extend BitSet {
    func get(i: Int64): Bool {
        let r = validate(i)
        return this.get(r)
    }
    func set(i: Int64): Unit {
        let r = validate(i)
        return this.set(r)
    }

    @OverflowWrapping
    func validate(i: Int64): Rune {
        let u32 = UInt32(i)
        if (Int64(u32) != i) {
            throw IllegalArgumentException("BitSet only support ASCII-Byte and Rune-UInt32")
        }
        return Rune(u32)
    }
}
