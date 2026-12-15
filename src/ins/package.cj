/**
 * commonmark extension for ins using ++
 */
package commonmark4cj.ins

internal import commonmark4cj.commonmark.*
internal import std.collection.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
