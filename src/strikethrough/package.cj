/**
 * commonmark extension for GFM strikethrough using ~~ (GitHub Flavored Markdown)
 */
package commonmark4cj.strikethrough

internal import commonmark4cj.commonmark.*
internal import std.collection.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
