/**
 * commonmark extension for parsing YAML front matter
 */
package commonmark4cj.yamlfrontmatter

internal import commonmark4cj.commonmark.*
internal import std.collection.*
internal import std.regex.*
internal import std.unicode.*
internal import std.core.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
