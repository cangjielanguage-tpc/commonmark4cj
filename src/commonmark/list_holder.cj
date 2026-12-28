package commonmark4cj.commonmark

public abstract class ListHolder {
    private let parent: ?ListHolder

    init(parent: ?ListHolder) {
        this.parent = parent
    }

    public func getParent(): ?ListHolder {
        return parent
    }
}

class BulletListHolder <: ListHolder {
    private let marker: String

    public init(parent: ?ListHolder, list: BulletList) {
        super(parent)
        marker = list.getMarker() ?? "-"
    }

    public func getMarker(): String {
        return marker
    }
}

class OrderedListHolder <: ListHolder {
    private let delimiter: String
    private var counter: Int

    public init(parent: ?ListHolder, list: OrderedList) {
        super(parent)
        delimiter = list.getMarkerDelimiter() ?? "."
        counter = list.getMarkerStartNumber() ?? 1
    }

    public func getDelimiter(): String {
        return delimiter
    }

    public func getCounter(): Int {
        return counter
    }

    public func increaseCounter(): Unit {
        counter++
    }
}
