package commonmark4cj.imageattributes

class ImageAttributesAttributeProvider <: AttributesAwareAttributeProvider {
    private static let APPLICABLE_TAGS: Array<String> = ["img"]

    public func shouldExtendAttributes(node: Node, tagName: String): Bool { // cjlint-ignore !G.FUN.02 接口方法签名要求
        return tagName == "img"
    }

    public func getApplicableTags(): ?Array<String> { // cjlint-ignore !G.FUN.02 接口方法签名要求
        return Some(APPLICABLE_TAGS)
    }

    public func setAttributes(node: Node, tagName: String, attributes: Attributes): Unit { // cjlint-ignore !G.FUN.02 接口方法签名要求
        if (let image: Image <- node) {
            image.accept(ImageAttributesVisitor(attributes))
        }
    }
}

class ImageAttributesVisitor <: AbstractVisitor {
    private let attributes: Attributes

    init(attributes: Attributes) {
        this.attributes = attributes
    }

    public override func visit(customNode: CustomNode): Unit {
        if (let imageAttributes: ImageAttributes <- customNode) {
            for ((key, value) in imageAttributes.getAttributes().entries()) {
                attributes.put(key, value)
            }
            // Now that we have used the image attributes we remove the node.
            imageAttributes.unlink()
        }
    }
}
