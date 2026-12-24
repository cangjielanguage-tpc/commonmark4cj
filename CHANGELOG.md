## v1.2.0

### 新特性（Features）

- 升级 core 模块，对标 commonmark-java 0.33.0：新增 `MarkdownRenderer`、`UrlSanitizer`、`AttributesAwareAttributeProvider`、`Parser.Builder.maxOpenBlockParsers/maxInlineNesting` 限制及懒提取 `LinkInfo` 文本；CommonMark spec 升级至 0.31.2；适配仓颉新版本 1.2.1
- 补齐全部 commonmark-java 0.33.0 扩展插件：
  - `ins`：`++插入++`
  - `heading-anchor`：标题自动生成 `id` 锚点
  - `image-attributes`：图片属性 `{width=.. height=..}`
  - `task-list-items`：任务列表 `- [ ]` / `- [x]`
  - `yaml-front-matter`：YAML Front Matter
  - `autolink`：裸 URL / 邮箱自动链接
  - `gfm-alerts`：`> [!NOTE]` 等告警块，支持自定义类型、自定义标题与嵌套配置
  - `footnotes`：`[^1]` 引用与 `^[inline]` 内联脚注
- 新增 `commonmark4cj.github` 扩展预设：`GitHubExtensions.create()` 按固定顺序组合 autolink、footnotes、gfm-alerts、strikethrough、table、task-list-items
- 各扩展提供与 commonmark-java 0.33.0 对齐的 HTML / TextContent / Markdown 渲染能力（按上游支持范围）
- 新增公开 API（均为向后兼容的新增项）：`FastHtmlNodeRenderer`（快速 HTML 渲染类）、`Node.getFastKind()`、`Node.fastRender()`（`protected open` 扩展点）、`BlockParserFactory.getFastStartKind()`、`HtmlNodeRendererContext.mayHaveAttributeProviders()`、`AttributesAwareAttributeProvider.getApplicableTags()/shouldExtendAttributes()`、`Attributes.isEmpty()`、`SourceLines.hasSourceSpans()`

### 性能优化（Performance）

- 核心场景（CommonMark `spec.txt`）与全插件场景（全部 10 个扩展）下，相对 commonmark-java 0.33.0 均达到 `cj/java <= 1`。主要优化项：新增快速 HTML 渲染路径与输出缓冲、类型化块解析器与行内解析快速路径、Scanner / 转义 / 标签规范化快速路径、扩展块解析与渲染专项优化。详见 `doc/performance_optimization_overview.md`

### 修复（Bug Fixes）

- 修复 `Characters.isPunctuationCodePoint` 未将 ASCII `/` 计入标点的问题，使强调分隔符的边界判定与 commonmark-java 0.33.0 / CommonMark 规范一致
- 修复 `Parser.parseReader` 读取非法 UTF-8 字节时的解码：按 commonmark-java 0.33.0 行为替换为 U+FFFD（容错解码）

### 不兼容变更（Breaking Changes）

- `LinkInfo.text()` 改为 `LinkInfo.text(scanner: Scanner)`：调用方需传入 `LinkProcessor.process` 的同一个 `Scanner` 实例；提取文本不会改变 Scanner 位置。该变更用于消除深层嵌套图片的 O(n²) 文本复制，迁移方法见 README「版本迁移」
- 核心节点多数访问器/树操作方法（如 `getNext`、`getFirstChild`、`getLiteral`、`setInfo`、`isTight`、`getLevel`、`getDestination` 等）由 `open` 改为非 `open` 以支持静态分派；`Node.getParent()`、`Block.getParent()`、`Block.setParent()` 保持可覆写。下游若继承核心节点并覆写其余访问器需适配
- 移除公共包中 `Option<T>()` 调用语法糖（`extend<T> Option<T> { operator func ()(): T }`）：下游若使用 `opt()` 简写取值，需改为 `opt.getOrThrow()` 或自行定义同等扩展

### 测试与基准（Tests & Benchmarks）

- 新增全插件基准场景：`test/resources/all_plugins.md`、`test/benchmark/test_parse_all_ext.cj`、`test_render_all_ext.cj`
- 新增 CommonMark 规范全量 / CRLF / Markdown round-trip 与上游 0.33.0 对齐用例
- 新增优化边界回归 `optimization_parity_test` 及下游兼容回归 `downstream_compat_test`

## v1.1.3
- 适配仓颉新版本 1.2.0

## v1.1.2
- 适配 cangjie ohos 6.1.1

## v1.1.1
- 适配仓颉新版本 1.1.3

## v1.1.0
- 对标库版本0.25.1

## v1.0.3
- 适配仓颉新版本 1.0.0

## v1.0.2
- 适配仓颉新版本 0.60.5

## v1.0.1
- 适配仓颉新版本 0.58.3

## v1.0.0
- 解析markdown文本
- Node树状结构
- 遍历/渲染Node树

