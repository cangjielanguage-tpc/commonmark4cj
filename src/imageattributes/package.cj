/**
 * commonmark extension for adding attributes to image nodes
 */
package commonmark4cj.imageattributes

internal import commonmark4cj.commonmark.*
internal import std.collection.*
internal import std.unicode.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
