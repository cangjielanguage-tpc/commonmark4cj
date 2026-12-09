<div align="center">
<h1>commonmark4cj</h1>
</div>

<p align="center">
<img alt="" src="https://img.shields.io/badge/release-v1.2.0-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/build-pass-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/cjc-v1.2.1-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/cjcov-95.6%25-brightgreen" style="display: inline-block;" />
<img alt="" src="https://img.shields.io/badge/project-open-brightgreen" style="display: inline-block;" />
</p>

## 介绍

用于根据CommonMark规范（以及一些扩展）解析和呈现Markdown文本。

### 特性

- 🚀 解析markdown文本

- 🛠️ Node树状结构

- 💡 遍历/渲染Node树


### 路线

<img alt="" src="./doc/assets/image.png" style="display: inline-block;" />


## 软件架构

### 架构

```mermaid
flowchart LR
    md[/MarkdownText/] -->parser(Parser解析)
    parser --> node[Node树]
    node --> renderer(Renderer渲染)
    renderer <--> visitor[[Visitor遍历]]
    renderer --> res[/渲染结果/]
```

### 源码目录

```shell
├── doc                    #文档目录，包括设计文档，API接口文档等
│   └── feature_api.md     #API接口文档
├── src                    #源码目录
│   └── commonmark         #描述关键代码文件的功能
│   ├── strikethrough      #删除线功能的插件代码
│   └── table              #表格功能的插件代码
├── CHANGELOG.MD           #修改日志
├── cjpm.toml              #编译
├── LICENSE                #license 文件
├── README.md              #整体介绍
├── README.OpenSource      #开源介绍
```

### 接口说明

主要类和函数接口说明详见 [API](./doc/feature_api.md)


## 使用说明

### 编译构建

描述具体的编译过程：

```shell
cjpm build
```

### 功能示例

#### Node

markdown解析得到的节点树，不同类型节点为不同的Node子类

示例代码如下：

```cangjie
import commonmark4cj.commonmark.*

main(): Int64 {
    var tb = Text("bb") // node子类
    var ta = Text("aa")
    ta.appendChild(tb)
    var firstChild: ?Node = ta.getFirstChild()
    var lastChild: ?Node = ta.getLastChild()
    println((firstChild.getOrThrow() as Text).getOrThrow().getLiteral())
    println((lastChild.getOrThrow() as Text).getOrThrow().getLiteral())

    var next: ?Node = firstChild.getOrThrow().getNext()
    var prev: ?Node = lastChild.getOrThrow().getPrevious()
    println(next.isNone())
    println(prev.isNone())
    var tc = Text("cc")
    ta.appendChild(tc)
    lastChild = ta.getLastChild()
    firstChild = ta.getFirstChild()
    println((lastChild.getOrThrow() as Text).getOrThrow().getLiteral())
    println((firstChild.getOrThrow() as Text).getOrThrow().getLiteral())

    next = firstChild.getOrThrow().getNext()
    prev = lastChild.getOrThrow().getPrevious()
    println(next.isNone())
    println(prev.isNone())
    println((next.getOrThrow() as Text).getOrThrow().getLiteral())
    println((prev.getOrThrow() as Text).getOrThrow().getLiteral())

    return 0
}
```

 执行结果如下： 

```
bb
bb
true
true
cc
bb
false
false
cc
bb
```

#### Parse

解析器 用于将markdown格式的文本解析成对应的Node对象

示例代码如下：

```cangjie
import commonmark4cj.commonmark.*

main(): Int64 {
    let parser: Parser = Parser.builder().customBlockParserFactory(DashBlockParserFactory()).build()

    let document: Node = parser.parse("hey\n\n---\n")

    println(document.getFirstChild().getOrThrow().toString())
    println((document.getFirstChild().getOrThrow().getFirstChild().getOrThrow() as Text).getOrThrow().getLiteral())
    println(document.getLastChild().getOrThrow().toString())

    return 0
}

class DashBlockParserFactory <: AbstractBlockParserFactory {
    public override func tryStart(state: ParserState, matchedBlockParser: MatchedBlockParser): ?BlockStart {
        if (state.getLine().getContent() == ("---")) {
            return BlockStart.of(DashBlockParser())
        }
        return BlockStart.none()
    }
}

class DashBlock <: CustomBlock {
    public func getNodeType(): NodeType {
        "DashBlock"
    }
}

class DashBlockParser <: AbstractBlockParser {
    private var dash: DashBlock = DashBlock()

    public override func getBlock(): Block {
        return dash
    }

    public override func tryContinue(parserState: ParserState): ?BlockContinue {
        return BlockContinue.none()
    }
}
```

 执行结果如下： 

```
Paragraph{}
hey
DashBlock{}
```

#### Render

使用Visitor遍历Node节点树，在此过程中可自定义节点渲染

示例代码如下：

```cangjie
import commonmark4cj.commonmark.*

main(): Int64 {
    let rendered: String = htmlAllowingRenderer().render(
        parse("paragraph with <span id='foo' class=\"bar\">inline &amp; html</span>"))
    println(rendered)
    return 0
}

func htmlAllowingRenderer(): HtmlRenderer {
    return HtmlRenderer.builder().escapeHtml(false).build()
}

func parse(source: String): Node {
    return Parser.builder().build().parse(source)
}
```

执行结果如下： 

```
<p>paragraph with <span id='foo' class="bar">inline &amp; html</span></p>
```

## 版本迁移

### v1.2.0：`LinkInfo.text()` 改为 `LinkInfo.text(Scanner)`

对标 commonmark-java 0.31.0+，`LinkInfo` 获取括号内文本的方法由无参改为需要传入 `Scanner`：

| 旧接口（v1.1.x 及以前） | 新接口（v1.2.0 起） | 说明 |
| --- | --- | --- |
| `LinkInfo.text(): String` | `LinkInfo.text(scanner: Scanner): String` | 获取 `[foo]` 中 `foo` 的文本 |

**迁移示例**

在 `LinkProcessor` 中调用 `LinkInfo.text()` 的代码，改为传入 `process` 方法拿到的 `scanner`：

```cangjie
// 旧写法：编译报错
func process(linkInfo: LinkInfo, scanner: Scanner, context: InlineParserContext): ?LinkResult {
    let text = linkInfo.text()
    // ...
}
```

```cangjie
// 新写法：传入同一个 scanner
func process(linkInfo: LinkInfo, scanner: Scanner, context: InlineParserContext): ?LinkResult {
    let text = linkInfo.text(scanner)
    // ...
}
```

若你的扩展自己实现/继承了 `LinkInfo`，同样需要把 `text(): String` 改为 `text(scanner: Scanner): String`。

**约束说明**

- 必须在链接处理阶段调用，且 `scanner` 必须是 `LinkProcessor.process` 传入的**同一个** Scanner 实例；
- 提取文本**不会改变** Scanner 的当前位置；
- 该变更为性能优化：旧实现会在解析每个候选链接时立即复制括号内容，深层嵌套图片会退化为 O(n²)；新版改为按源区间懒提取并缓存。

## 约束与限制

| 编号 | 依赖构建工具      | 版本号    |
| ---- | ----------------- | --------- |
| 1    | **cjc**           | v1.2.1    |

## 开源协议

本项目基于 [BSD-2-Clause](./LICENSE) ，请自由的享受和参与开源。    

## 参与贡献

欢迎给我们提交PR，欢迎给我们提交Issue，欢迎参与任何形式的贡献。