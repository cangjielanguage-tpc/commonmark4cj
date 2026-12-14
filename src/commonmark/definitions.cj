package commonmark4cj.commonmark

/**
 * A node that can be registered as a definition (link reference, footnote, ...) and looked up
 * later by its node type name and label.
 */
public interface Definition {
    func getNodeType(): NodeType

    func getLabel(): ?String
}

/*
 * 此类用于管理BlockParser产出的定义（链接引用、脚注等）
 * 场景: 一些节点需要引用其他处定义的链接/脚注
 * 设计: 不使用泛型，使用简化的数据结构
 *      key: 定义节点类型名+lable
 *      value: 定义对象
 * 限制: 所有的定义节点必须实现Definition接口
 */
public class Definitions {
    private let defs: HashMap<String, Definition> = HashMap()

    @Frozen
    public func addDefinition(ref: Definition): Unit {
        let k = key(ref.getNodeType(), ref.getLabel().getOrThrow())
        defs.addIfAbsent(k, ref)
    }

    @Frozen
    public func getDefinition(typ: String, label: String): ?Definition {
        return defs.get(key(typ, label))
    }

    // 链接引用标签需要按 CommonMark 规则做大小写与空白规范化；
    // 其他定义类型（如未来的脚注）先保持原始标签。
    private func key(typ: String, label: String): String {
        let normalized: String = if (typ == LinkReferenceDefinitionType) {
            Escaping.normalizeLabelContent(label)
        } else {
            label
        }
        return typ + normalized
    }
}
