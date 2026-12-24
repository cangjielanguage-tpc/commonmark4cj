package commonmark4cj.tasklistitems

class TaskListItemPostProcessor <: PostProcessor {
    public func process(node: Node): Node {
        processChildren(node)
        return node
    }

    private func processChildren(parent: Node): Unit {
        var child = parent.getFirstChild()
        while (let Some(v) <- child) {
            child = v.getNext()
            if (v.getFastKind() == 3) {
                if (let listItem: ListItem <- v) {
                    processListItem(listItem)
                }
            }
            if (v.getFirstChild().isSome()) {
                processChildren(v)
            }
        }
    }

    private func processListItem(listItem: ListItem): Unit {
        let paragraph = listItem.getFirstChild()
        if (let Some(paragraphNode) <- paragraph) {
            if (let paragraphElement: Paragraph <- paragraphNode) {
                let firstChild = paragraphElement.getFirstChild()
                if (let Some(firstNode) <- firstChild) {
                    if (let textNode: Text <- firstNode) {
                        let task = matchTaskListItem(textNode.getLiteral())
                        if (let Some((isChecked, remainingText)) <- task) {
                            // Add the task list item marker node as the first child of the list item.
                            listItem.prependChild(TaskListItemMarker(isChecked))

                            // Parse the node using the input after the task marker.
                            textNode.setLiteral(remainingText)
                        }
                    }
                }
            }
        }
    }

    /**
     * Mirrors Java's `^\[([xX\s])]\s+(.*)` matcher: returns the checked flag and the text after the marker.
     */
    private func matchTaskListItem(literal: String): ?(Bool, String) {
        let bytes: Array<Byte> = unsafe { literal.rawData() }
        let size = bytes.size
        if (size < 4) {
            return None
        }
        if (bytes[0] != b'[') {
            return None
        }
        let mark = bytes[1]
        if (!(mark == b'x' || mark == b'X' || isAsciiWhiteByte(mark))) {
            return None
        }
        if (bytes[2] != b']' || !isAsciiWhiteByte(bytes[3])) {
            return None
        }
        var index = 4
        while (index < size && isAsciiWhiteByte(bytes[index])) {
            index++
        }
        let restStart = index
        var rest = ""
        var i = restStart
        while (i < size) {
            let b = bytes[i]
            if (b < 0x80) {
                // Java's `(.*)` cannot match line terminators, so such a literal is not a task marker.
                if (b == b'\n' || b == b'\r') {
                    return None
                }
                i++
            } else {
                // Non-ASCII: decode the remainder for line terminator checks.
                let runes = literal[restStart..].toRuneArray()
                for (rune in runes) {
                    if (isLineTerminator(rune)) {
                        return None
                    }
                }
                break
            }
        }
        rest = literal[restStart..]
        return (mark == b'x' || mark == b'X', rest)
    }

    private func isAsciiWhiteByte(b: Byte): Bool {
        return b == b' ' || b == b'\t' || b == b'\n' || b == b'\r' || b == b'\v' || b == b'\f'
    }

    private func isLineTerminator(rune: Rune): Bool {
        return rune == r'\n' || rune == r'\r' || rune == Rune(0x85) || rune == Rune(0x2028) || rune == Rune(0x2029)
    }
}
