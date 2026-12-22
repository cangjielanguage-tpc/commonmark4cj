/**
 * commonmark extension for GFM strikethrough using ~~ (GitHub Flavored Markdown)
 */
package commonmark4cj.table

internal import commonmark4cj.commonmark.*
internal import std.collection.*

func StringFromArrayListByte(sb: ArrayList<Byte>): String {
    unsafe { String.fromUtf8Unchecked(sb.getRawArray()[..sb.size]) }
}
