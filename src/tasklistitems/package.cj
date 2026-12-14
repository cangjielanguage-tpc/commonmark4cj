/**
 * commonmark extension for task list items (GFM style)
 */
package commonmark4cj.tasklistitems

internal import commonmark4cj.commonmark.*
internal import std.collection.*
internal import std.unicode.*

extend<T> Option<T> {
    operator func ()(): T {
        this.getOrThrow()
    }
}
