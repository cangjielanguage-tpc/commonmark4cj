/**
 * commonmark extension for headings with auto generated ids
 */
package commonmark4cj.headinganchor

internal import commonmark4cj.commonmark.*
internal import std.collection.*
internal import std.regex.*
internal import std.unicode.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
