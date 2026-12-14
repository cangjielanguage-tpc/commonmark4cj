package commonmark4cj.yamlfrontmatter

import std.collection.*

/**
 * An insertion-ordered Map, mirroring the `LinkedHashMap` used by the upstream YAML visitor.
 */
class LinkedHashMap<K, V> <: Map<K, V> where K <: Hashable & Equatable<K> {
    private var items: ArrayList<(K, V)> = ArrayList<(K, V)>()
    private let positions: HashMap<K, Int64> = HashMap<K, Int64>()

    public init() {}

    public prop size: Int64 {
        get() {
            return items.size
        }
    }

    public func isEmpty(): Bool {
        return items.isEmpty()
    }

    public func iterator(): Iterator<(K, V)> {
        return items.iterator()
    }

    public func get(key: K): ?V {
        if (let Some(index) <- positions.get(key)) {
            let (_, value) = items[index]
            return value
        }
        return None
    }

    public func contains(key: K): Bool {
        return positions.contains(key)
    }

    public func contains(all!: Collection<K>): Bool {
        for (key in all) {
            if (!positions.contains(key)) {
                return false
            }
        }
        return true
    }

    public func keys(): EquatableCollection<K> {
        let result = ArrayList<K>()
        for ((key, _) in items) {
            result.add(key)
        }
        return OrderedKeyCollection<K>(result)
    }

    public func values(): Collection<V> {
        let result = ArrayList<V>()
        for ((_, value) in items) {
            result.add(value)
        }
        return OrderedCollection<V>(result)
    }

    public operator func [](key: K): V {
        return match (get(key)) {
            case None => throw NoneValueException("Value does not exist.")
            case Some(value) => value
        }
    }

    public func add(key: K, value: V): ?V {
        if (let Some(index) <- positions.get(key)) {
            let (existingKey, oldValue) = items[index]
            items[index] = (existingKey, value)
            return oldValue
        }
        items.add((key, value))
        positions[key] = items.size - 1
        return None
    }

    public func add(all!: Collection<(K, V)>): Unit {
        for ((key, value) in all) {
            add(key, value)
        }
    }

    public func remove(key: K): Option<V> {
        if (let Some(index) <- positions.get(key)) {
            let (_, oldValue) = items[index]
            items.remove(at: index)
            positions.remove(key)
            for (i in index..items.size) {
                let (existingKey, _) = items[i]
                positions[existingKey] = i
            }
            return oldValue
        }
        return None
    }

    public func remove(all!: Collection<K>): Unit {
        for (key in all) {
            remove(key)
        }
    }

    public func removeIf(predicate: (K, V) -> Bool): Unit {
        let kept = ArrayList<(K, V)>()
        for ((key, value) in items) {
            if (!predicate(key, value)) {
                kept.add((key, value))
            }
        }
        items = kept
        positions.clear()
        for (i in 0..items.size) {
            let (key, _) = items[i]
            positions[key] = i
        }
    }

    public func clear(): Unit {
        items.clear()
        positions.clear()
    }

    public operator func [](key: K, value!: V): Unit {
        add(key, value)
    }

    public func entryView(key: K): MapEntryView<K, V> {
        return LinkedHashMapEntryView<K, V>(this, key)
    }
}

class LinkedHashMapEntryView<K, V> <: MapEntryView<K, V> where K <: Hashable & Equatable<K> {
    private let map: LinkedHashMap<K, V>
    private let entryKey: K

    init(map: LinkedHashMap<K, V>, key: K) {
        this.map = map
        this.entryKey = key
    }

    public prop key: K {
        get() {
            return entryKey
        }
    }

    public mut prop value: ?V {
        get() {
            return map.get(entryKey)
        }
        set(value) {
            if (let Some(newValue) <- value) {
                map.add(entryKey, newValue)
            } else {
                map.remove(entryKey)
            }
        }
    }
}

class OrderedCollection<T> <: Collection<T> {
    private let items: ArrayList<T>

    init(items: ArrayList<T>) {
        this.items = items
    }

    public prop size: Int64 {
        get() {
            return items.size
        }
    }

    public func isEmpty(): Bool {
        return items.isEmpty()
    }

    public func iterator(): Iterator<T> {
        return items.iterator()
    }
}

class OrderedKeyCollection<K> <: EquatableCollection<K> where K <: Equatable<K> {
    private let items: ArrayList<K>

    init(items: ArrayList<K>) {
        this.items = items
    }

    public prop size: Int64 {
        get() {
            return items.size
        }
    }

    public func isEmpty(): Bool {
        return items.isEmpty()
    }

    public func iterator(): Iterator<K> {
        return items.iterator()
    }

    public func contains(element: K): Bool {
        return items.contains(element)
    }

    public func contains(all!: Collection<K>): Bool {
        for (element in all) {
            if (!items.contains(element)) {
                return false
            }
        }
        return true
    }
}
