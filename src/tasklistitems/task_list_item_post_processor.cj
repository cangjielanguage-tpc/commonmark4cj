package commonmark4cj.tasklistitems

class TaskListItemPostProcessor <: PostProcessor {
    public func process(node: Node): Node {
        node.accept(TaskListItemVisitor())
        return node
    }
}

class TaskListItemVisitor <: AbstractVisitor {
    public override func visit(listItem: ListItem): Unit {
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
        visitChildren(listItem)
    }

    /**
     * Mirrors Java's `^\[([xX\s])]\s+(.*)` matcher: returns the checked flag and the text after the marker.
     */
    private func matchTaskListItem(literal: String): ?(Bool, String) {
        let runes = literal.toRuneArray()
        if (runes.size < 4) {
            return None
        }
        if (runes[0] != r'[') {
            return None
        }
        let mark = runes[1]
        if (!(mark == r'x' || mark == r'X' || mark.isAsciiWhiteSpace())) {
            return None
        }
        if (runes[2] != r']') {
            return None
        }
        if (!runes[3].isAsciiWhiteSpace()) {
            return None
        }

        let rest = StringBuilder()
        var index = 4
        while (index < runes.size && runes[index].isAsciiWhiteSpace()) {
            index++
        }
        while (index < runes.size) {
            // Java's `(.*)` cannot match line terminators, so such a literal is not a task marker.
            if (isLineTerminator(runes[index])) {
                return None
            }
            rest.append(runes[index])
            index++
        }
        return (mark == r'x' || mark == r'X', rest.toString())
    }

    private func isLineTerminator(rune: Rune): Bool {
        return rune == r'\n' || rune == r'\r' || rune == Rune(0x85) ||
            rune == Rune(0x2028) || rune == Rune(0x2029)
    }
}
