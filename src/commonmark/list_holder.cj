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
    private let marker: Rune

    public init(parent: ?ListHolder, list: BulletList) {
        super(parent)
        marker = list.getBulletMarker()
    }

    public func getMarker(): Rune {
        return marker
    }
}

class OrderedListHolder <: ListHolder {
    private let delimiter: Rune
    private var counter: Int

    public init(parent: ?ListHolder, list: OrderedList) {
        super(parent)
        delimiter = list.getDelimiter()
        counter = list.getStartNumber()
    }

    public func getDelimiter(): Rune {
        return delimiter
    }

    public func getCounter(): Int {
        return counter
    }

    public func increaseCounter(): Unit {
        counter++
    }
}
