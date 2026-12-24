# commonmark4cj 性能优化概述

> 本文记录本轮性能优化的目标、方法、历程、各项优化思路与实测收益，供后续维护和继续优化参考。
> 详细测量台账（含每轮命令、原始数据、逐项复核与兼容性评估过程）归档在仓库本地 `tmp/performance_optimization_ledger.md`，不纳入版本控制。

## 1. 背景与目标

commonmark4cj 是 commonmark-java 0.33.0 的仓颉移植版，公共 API、AST 语义、扩展行为均以 commonmark-java 0.33.0 为基准。本轮优化目标：

- 在**核心场景**（CommonMark 规范文本 `spec.txt` 的解析与 HTML 渲染）下，`cj/java <= 1`；
- 在**全插件场景**（同时加载全部 10 个扩展：`alerts`、`autolink`、`footnotes`、`headinganchor`、`imageattributes`、`ins`、`strikethrough`、`table`、`tasklistitems`、`yamlfrontmatter`）下，同样做到 `cj/java <= 1`；
- 全程保持正确性与兼容性：CommonMark 规范 652 例、全库回归、与 Java 0.33.0 输出逐字节一致、真实下游项目不改源码即可编译并通过测试。

约束：

- 库以 **release** 模式构建（`cjpm build --release`：`--fast-math -O2 -s`），基准驱动以 `cjc -O2` 编译并动态链接 release 库；
- 对标 Java 固定为 commonmark-java **0.33.0**（含对应 0.33.0 扩展包）；
- 基准与回归在 Linux、Windows 两个平台的独立环境中验证，关注跨平台稳定性；
- 性能改动不得以牺牲公共 API 兼容、规范语义或下游可用性为代价。

## 2. 基准与测量方法

### 2.1 四个基准用例

| 场景 | 输入 | 用例 | 说明 |
|---|---|---|---|
| 核心解析 | `test/resources/spec.txt`（约 205 KB） | `test/benchmark/test_parse.cj` | 覆盖规范级块解析/行内解析广度 |
| 核心渲染 | 同一 `spec.txt` 解析出的 AST | `test/benchmark/test_render.cj` | 解析一次后循环渲染，隔离解析成本 |
| 全插件解析 | `test/resources/all_plugins.md`（约 48 KB，2,105 行） | `test/benchmark/test_parse_all_ext.cj` | 同时加载 10 个扩展，覆盖扩展解析与后处理热路径 |
| 全插件渲染 | 同一 `all_plugins.md` 的 AST，加载 10 个扩展渲染器 | `test/benchmark/test_render_all_ext.cj` | 覆盖扩展渲染器、属性提供器、表格/脚注/alerts 等 |

全插件语料按模板重复 60 个章节，包含 YAML front matter、60 个标题、120 个 GFM alert、60 张 3 列表格、120 个任务列表项、60 个带属性图片、120 处脚注引用 + 60 个脚注定义、围栏/缩进代码块、HTML 块、引用式链接定义，以及 `*em*`、`**strong**`、`` `code` ``、`~~strike~~`、`++ins++`、裸 URL 等行内元素，保证每种扩展节点高频、均匀出现。

### 2.2 对标与采样

- Java 驱动（`TestParse`、`TestRender`、`TestParseAllExt`、`TestRenderAllExt`）与仓颉用例保持结构同构：同一输入文件、同一套扩展及注册顺序、同一迭代数组 `[10, 100, 1000, 10000]`、同样的循环计时与输出格式（`ns/op`）。
- 渐进迭代用于摊薄冷启动/首次分配噪声，主对比口径取 **10000 次**；10/100/1000 次数据保留观察规模效应。
- 关键改动前后做同会话 A/B 或双轮测量，降低跨时段环境噪声影响；每项优化先看 profile 热点再动手，收益不足或有语义风险的改动予以回退。
- 正确性门禁：CommonMark 规范全量示例 652/652、CRLF/round-trip 652/652、全库回归 119 个用例文件、`all_plugins.md` 与 Java 0.33.0 的 HTML 输出逐字节交叉验证、真实下游 `markdown4cj` 编译与测试、语义探针与基线逐字节对比。

## 3. 优化历程总览

### 3.1 核心场景阶段（spec.txt，10000 次主口径，单位 ms/op）

| 阶段 | 主题 | 主要手段 | Parse | Render |
|---|---|---|---:|---:|
| 基线 | — | 初始移植实现 | 8.82–9.00 | 2.77–2.85 |
| 1 | 渲染快速路径 + 字符串/扫描热点 | `FastHtmlNodeRenderer`；`escapeHtml` 两遍字节扫描；`Scanner` 缓存行字节与 `skipText` | 8.33–8.46 | 1.823–1.828 |
| 2 | 解析主循环重构 | `DocumentParser.parse(String)` 单遍字节切行；BlockParser 复用与状态重置；`EmphasisDelimiterProcessor` 缓存分隔符文本；Fenced 初始化去冗余 | 6.49 | 1.052 |
| 3 | 去虚化与字段访问静态化 | 核心 `Node`/`Block` 访问器去 `open`；`appendChild` 免冗余 `unlink`；渲染/解析热字段直接访问 | 5.867–5.897 | 0.937–0.941 |
| 4 | 消除解析器接口分派 + 行内解析 | 类型化 `OpenBlockParser` 字段替代接口循环；核心块解析器静态直调；行内快速 `tryParse` 与 `parseInlineInto` 直接挂载；`normalizeLabelContent` ASCII 快速路径；`Scanner` ASCII 快速路径；分隔符处理优化 | 4.95 → 3.98 → 3.51 → 3.01–3.15 | — |
| 5 | 解析细部削峰 | 分隔符核心快速路径与 ASCII 标点分类；`mergeChildTextNodes` 快速返回；Fenced 改 `ArrayList<String>`；`Scanner.find/matchMultiple` 快速路径；LF 快速切行；`LinkReferenceDefinitionParser` 首行快速拒绝与惰性分配；`findBlockStart` 不可能起始字符快速拒绝；`processDelimiters` 无分隔符早退 | 2.40–2.41 | — |
| 6 | 收尾与 API 收敛 | 快速辅助方法保持包内可见，清理公开 API 暴露 | 正式基准见第 5 节 | 正式基准见第 5 节 |
| 兼容修复 | 下游兼容性回归收尾 | 恢复 `Node.getParent`/`Block.getParent`/`Block.setParent` 的 `open`/覆写语义；新增内部 `getParentFast()` 抵消热路径开销；移除 `isBlockNode` 字段与 `appendChild` 校验；`Node.fastRender` 默认回退 | 基本持平（部分平台略有回收） | 基本持平 |

### 3.2 全插件场景阶段（all_plugins.md，10000 次主口径，单位 ms/op）

| 阶段 | 主要手段 | Parse | Render | 同期 Java（Parse / Render） | cj/java |
|---|---|---:|---:|---:|---:|
| 全插件初始基线 | 未做扩展专项优化，通用慢路径 | 4.418 | 6.252 | 2.496 / 1.059 | 1.770 / 5.902 |
| 场景与扩展感知渲染首轮 | 新增场景与用例；`FastHtmlNodeRenderer` 扩展感知混合渲染；属性提供器 tag 索引/掩码；footnote identity map；autolink/tasklist 去 visitor 与预筛；ins/strike 空 sourceSpans 守卫；块工厂 fast-kind/预筛；`getSourceContent` 复用 | 3.287 | 1.260 | 2.696 / 1.023 | 1.219 / 1.232 |
| 最终态 | 解析：`parseInlineInto` 字节位图判定、`Scanner.restore`、`openersBottom` generation 数组、AutolinkInput ASCII 快路径、Table 行切分快速切片、post-processor 叶子跳过、HtmlBlock 字节前缀分派等；渲染：`HtmlBuffer` 直接字节输出、tag/属性整块写入、转义段复制、属性提供器适用性缓存、表格子树直接渲染、静态对齐 cell 标签 | **约 2.44–2.47** | **约 0.90–0.91** | 2.51–2.55 / 0.94–0.95 | **约 0.96–0.97 / 0.95–0.97** |

相对全插件初始基线：parse 约 **1.8×** 加速，render 约 **6.9×** 加速。

## 4. 各项优化思路与收益

> 阶段收益存在叠加关系，百分比为对应测量区间的大致贡献，不是严格可加；个别未单独拆分的项以定性方式说明。

### 4.1 解析器主循环与类型化开放块（parse 收益最大项之一）

- **思路**：profile 显示初始解析主要耗时在运行时接口分派（`GetMTable`、`GetMethodOuterTI`、`IsSubType` 等，动态分派约 24%），来源是块循环对 `tryContinue/isContainer/canContain/addLine` 与 `ParserState` getter 的反复调用。
- **做法**：将开放块栈改为类型化 `OpenBlockParser` 字段（`kind/block/paragraph/...`），核心块解析路径改为直接静态调用，避免每行接口调用和类型检查；`DocumentParser.parse(String)` 改用单遍字节切行并复用 `SourceLine`、BlockParser 状态重置；Fenced 内容改 `ArrayList<String>` 惰性构建。
- **实测收益**：阶段 2 parse 降至 6.49 ms；阶段 4 引入类型化开放块后主循环再降至 4.95 ms。
- **教训**：曾尝试“按类 `match` 分派”替代接口调用，接口分派虽降到约 3%，但多分支 `IsSubType` 升到约 18%，总耗时反而从 5.87 ms 退到 6.06 ms，随即回退，改为零每行类型检查的类型化字段方案。

### 4.2 字符串/标签规范化与扫描热点

- **思路**：链接引用标签规范化在 profile 中 inclusive 占比约 20%（`toLower/toUpper/RunesToUtf8Bytes` 等 Unicode 路径）；扫描器与 HTML 转义也是高频分配/遍历点。
- **做法**：`normalizeLabelContent` 增加 ASCII 快速路径（非 ASCII 回退 Unicode 逻辑）；`Escaping.escapeHtml` 两遍字节扫描并支持直接写入输出缓冲；`Scanner` 缓存行字节、`skipText`、`find`/`matchMultiple`、ASCII `peekRune`/`peekPreviousCodePoint` 快速路径（非 ASCII、NUL/END 边界保留语义回退）；`Definitions` 二级 map；`LinkReferenceDefinitionParser` 首行快速拒绝与惰性分配。
- **实测收益**：阶段 4 中 ASCII 快路径使 parse 从 4.95 ms 降至 3.98 ms（约 -20%）；`escapeHtml`/`Scanner` 优化是 render 与 parse 共同基础收益。

### 4.3 行内解析与分隔符处理

- **思路**：规范文本与全插件文本都包含大量 `*`/`_`/`~`/`+` 分隔符、链接、代码段；原实现每次行内解析分配较多临时对象，且分隔符处理有大量重复扫描。
- **做法**：`EmphasisDelimiterProcessor` 缓存分隔符文本并增加核心快速路径（ASCII 标点分类）；`parseInlineInto` 直接挂载节点并支持字节位图快速判定；`mergeChildTextNodes` 单节点快速返回与栈复用；`processDelimiters` 在无分隔符时提前返回；`openersBottom` 改为 generation 数组；核心行内解析器跨 block 复用并重置状态；`parseInlineInto` 避免每次 `Array<Node>` 分配。
- **实测收益**：阶段 4–5 中 parse 从 3.98 ms 进一步降至约 3.0 ms，再降至 2.40 ms；行内解析与文本合并是这一区间的主要贡献。

### 4.4 节点访问器去虚化与字段访问静态化（收益高但需注意兼容性）

- **思路**：热路径上频繁调用 `getLiteral/getInfo/isTight/...`、`getFirstChild/getNext/...`、`appendChild` 等；这些方法若全部保持 `open`，仓颉运行时需虚派发，且无法充分内联。
- **做法**：将核心 `Node`/`Block` 的约 80 个访问器与树操作方法去掉 `open`（公共名称与签名保持不变）；热字段静态访问；`appendChild` 在确定无旧链接时省去冗余 `unlink`。
- **实测收益**：阶段 3 使 parse 从 6.49 ms 降至约 5.87 ms，render 降至约 0.94 ms，是后续进一步静态化优化的前提。
- **兼容权衡（重要）**：真实下游 `markdown4cj` 会覆写 `getParent()`，并存在 `extend Node { func isBlockNode(): Bool }` 的命名扩展；`cecab4e` 的去 `open` + `Block.getParent/setParent` 移除 + `isBlockNode` 字段 + `appendChild` 校验曾导致下游编译失败与 3 个用例运行期异常。收尾阶段做了兼容修复：
  - 恢复 `Node.getParent`、`Block.getParent`、`Block.setParent` 的 `open`/覆写语义，移除 `isBlockNode` 与 block/inline 校验；
  - 新增包内 `getParentFast()` 并在 `isInTightList`、`isOnlyParagraphOfDocument`、`ListItemParser.canContain`、`omitSingleParagraphP` 条件等热路径使用，恢复性能；
  - 实测：全部访问器恢复 `open` 会使所有扩展场景 parse 退化约 **+27.8%**、render 退化约 **+35%**，因此不做全覆盖恢复；仅选择性恢复 `getParent` 并用 `getParentFast()` 抵消热点开销后，与 Java 对比仍保持双平台 `cj/java < 1`（修复前同会话诊断约 parse +0.6%、render +0.8% 的代价在最终实现中已基本收回）。

### 4.5 HTML 渲染快速路径与输出缓冲

- **思路**：基线 render 约 2.8 ms，主要花在 visitor 分发、StringBuilder 逐段拼接、转义与属性对象分配上。
- **做法**：
  - **核心快速渲染**：`FastHtmlNodeRenderer` 按具体节点类的 `fastRender` 直接渲染核心节点，跳过 visitor/`NodeType` 查表；仅在扩展覆盖核心节点渲染时退回慢路径；混合模式下自定义节点（`CustomNode`/`CustomBlock`，`isCustomRender=true`）与直接继承 `Node` 的未知节点分别经 `NodeRendererMap` 与 `renderUnknown` 回退，保证语义一致；
  - **输出缓冲**：`HtmlBuffer` 预估容量直接写字节数组，最终一次性生成字符串；`tag`/属性整块写入；属性值转义采用段复制而非逐字符拼接；
  - **属性提供器**：按 tag 建立适用性索引与掩码，跳过不可能适用的 `extendAttributes` 调用与 `Attributes` 分配；`Attributes.isEmpty()` 快速判定；
  - **扩展渲染器**：表格内部节点由表格 renderer 直接递归渲染（静态对齐 cell 标签）、footnote 按 fast-kind 分派与 identity map、alerts 按标题节点 fast-kind 判断默认标题、ins/strike 空 spans 守卫等。
- **实测收益**：核心场景 render 从 2.77–2.85 ms 降至阶段 1 的 1.82 ms，再经阶段 2–3 降至约 0.86–0.87 ms（约 3.3×）；全插件场景 render 从 6.25 ms 降至 0.90 ms（约 6.9×）。

### 4.6 全插件扩展专项优化

- **思路**：初始全插件场景中扩展代码大量走通用路径：逐节点 visitor 遍历、闭包/临时集合分配、属性对象无条件构造、表格逐 cell 走 `NodeRendererMap`、脚注线性查找等。
- **做法**：
  - **解析侧**：块工厂 `getFastStartKind()` 预筛（只对可能触发的工厂调用 `tryStart`），`findBlockStart` 起始字符快速拒绝；autolink ASCII 输入快路径与去 visitor；tasklist 预筛；table 行切分快速切片；post-processor 叶子跳过；HtmlBlock 字节前缀分派；alert/footnote 等块解析避免重复切片与分配；`parseInlineInto` 字节位图判定。
  - **渲染侧**：上节所述 `HtmlBuffer`、属性提供器适用性缓存、表格子树直接渲染、footnote identity map/按 kind 分派、alert 默认标题快速路径、autolink/tasklist/strikethrough/ins/imageattributes/headinganchor 渲染器去 visitor 与去闭包、属性提供器 tag 缓存（`mayHaveAttributeProviders`）。
- **实测收益**：全插件 parse 4.418 → 约 2.44 ms（约 1.8×），render 6.252 → 约 0.90 ms（约 6.9×）；相对 Java 0.33.0 从 1.770 / 5.902 降至约 0.96–0.97 / 0.95–0.97（双平台）。

### 4.7 `fastKind` 快路径标签与类型判别

- **思路**：热路径若依赖 `getNodeType()` 字符串比较或 `HashMap<NodeType, Renderer>` 查找，成本偏高；仓颉的 `is`/`match` 多分支类型检查也伴随运行时开销。用构造时写入的数值字段做 O(1) 判别更便宜。
- **做法**：`Node.fastKind` 仅作稀疏内部标签：核心节点仅 `Text=1`、`Link=2`、`ListItem=3`；扩展节点按段编号（`Footnote* 101–103`、`Table* 111–115`、`Alert* 121–122`、`Strikethrough 131 / Ins 132`、`ImageAttributes 141`、`TaskListItemMarker 151`）。核心节点渲染本身通过 `fastRender` 虚派发，不依赖 `fastKind`；扩展内部多节点分派、`inline_parser_impl` 文本合并、post-processor 跳过等使用 `fastKind`。另设块工厂 `getFastStartKind()` 做块起始预筛（与节点标签同类思想，独立编号）。
- **现状与注意**：`fastKind` 与公共 `NodeType` 体系不是替代关系，但存在边界风险：`fastKind` 为 `protected var`、`getFastKind()` 为 `public`，下游若自定义编号可能与内置编号冲突，或覆写 `getNodeType()` 后与 `fastKind` 不一致。当前下游以 `CustomNode`/`CustomBlock` 为主（走 `isCustomRender` 慢路径兜底），实际影响有限；后续如调整应将其严格视作内部稳定实现细节。

## 5. 最终结果

### 5.1 核心场景（spec.txt，10000 次主口径）

| 平台 | Cangjie Parse | Java 0.33.0 Parse | cj/java | Cangjie Render | Java 0.33.0 Render | cj/java |
|---|---:|---:|---:|---:|---:|---:|
| Linux | 2.074 ms | 2.965 ms | **0.699** | 0.872 ms | 1.369 ms | **0.637** |
| Windows | 1.925 ms | 2.907 ms | **0.662** | 0.755 ms | 1.301 ms | **0.580** |

相对初始基线：parse 约 **4.3×** 加速，render 约 **3.3×** 加速。

### 5.2 全插件场景（all_plugins.md，10000 次主口径，同会话双轮）

| 平台 | Cangjie Parse | Java 0.33.0 Parse | cj/java | Cangjie Render | Java 0.33.0 Render | cj/java |
|---|---|---|---|---|---|---|
| Linux | 2.446–2.472 ms | 2.511–2.554 ms | **0.968–0.974** | 0.902–0.914 ms | 0.944–0.946 ms | **0.953–0.968** |
| Windows | 2.480–2.505 ms | 2.492–2.531 ms | **0.990–0.995** | 0.876–0.884 ms | 0.998–1.043 ms | **0.848–0.878** |

相对全插件初始基线：parse 约 **1.8×** 加速，render 约 **6.9×** 加速。

> 单次测量存在约 ±1% 的波动；上表为双轮同会话对比结果，各轮均满足 `cj/java < 1`。

## 6. 正确性与兼容性保障

优化过程中按“先证语义、再谈性能”的原则做了多层门禁：

- **规范与功能**：CommonMark 规范示例 652/652、CRLF 652/652、Markdown round-trip 652/652；全库 119 个 LLT/HLT 用例文件在 Linux、Windows 双平台均全绿。
- **对照 Java 0.33.0**：核心用例交叉验证 27/27 一致；全插件用例 3/3 逐字节一致（含首次渲染、再次渲染与 Builder 变体）。
- **针对性复核**：新增 `optimization_parity_test`（9 例）覆盖快速路径边界：`getNextLine` 语义、自定义块解析器 `addSourceSpan`、非 ASCII 字母行、自定义强调分隔符、非 ASCII `matchMultiple`、`find(END)`、空行 LRD 状态、带前导空格 fenced info、快/慢 HTML 渲染器在多组选项下逐字节一致。
- **真实下游兼容**：使用真实下游仓库 `markdown4cj`（不改源码，仅替换 commonmark4cj path 依赖）验证：修复前出现 2 类编译错误与 3 个运行期失败，均定位到去 `open`/`isBlockNode` 命名冲突/`appendChild` 校验；修复后下游在双平台编译通过、94 个可运行 LLT 中 93 PASS / 1 SKIP，语义探针（解析树、HTML/Markdown/Text 渲染、source spans、增量解析）与基线输出 32,993,964 字节逐字节一致；新增 `downstream_compat_test`（4 例）固化这些场景。
- **本轮发现并修复的语义回归**（复核轮次与全插件轮次）：
  - `DocumentParser.parse(String)` 快速路径丢失 `lineBreak` 导致 `ParserState.getNextLine()` 异常；
  - `fastAddSourceSpan` 绕过自定义块解析器的 `addSourceSpan` 覆写；
  - 块起始预筛把字母判断收窄为 ASCII 遗漏非 ASCII 字母；
  - `FastHtmlNodeRenderer` 缺少 `sanitizeUrls` 的 `rel="nofollow"`；
  - fenced code 空语言时的 `class="language-"` 行为差异；
  - `Scanner.matchMultiple(Byte)` 非 ASCII 续字节误判、`find(END)` 遇到 NUL 的行为差异；
  - `SourceLines.ofShared` 之后 NUL 截断差异、LRD 空行状态差异；
  - `StringLineReader.decodeUtf8Lossy` 恢复、alert 无自定义标题时的默认标题回退；
  - 下游兼容 3 项（`getParent` 去 `open`、`isBlockNode` 命名冲突、`appendChild` 校验）。

## 7. 遗留权衡与后续建议

1. **约 78 个核心访问器仍为非 `open`**：这是性能优化的有意取舍（全部恢复实测 parse +27.8%、render +35%）。真实下游目前仅覆写 `getParent`，已恢复；若未来有下游需要覆写其他方法，可在不牺牲热路径的前提下（如将核心热路径改为 `getParentFast()` 类似的内部直读方法）逐项开放。
2. **`appendChild/prependChild` 恢复宽松语义**：与 Java 0.33.0 在 block/inline 非法组合上的抛异常行为有意偏离，以兼容真实下游依赖的宽松用法；正常 AST/规范/交叉验证不受影响。
3. **`FastHtmlNodeRenderer` 为公开类**：属新增 API；核心快速路径按具体节点类分派，若下游继承核心节点并覆写 `getNodeType()`/`accept()` 可能绕过快速路径语义（`CustomNode`/`CustomBlock`/直接 `Node` 子类已有回退）。`TableHtmlNodeRenderer` 直接递归表内节点，若下游单独为 `TableHead/TableRow/TableCell` 注册自定义 renderer 会被绕过。
4. **`fastKind` 与 `NodeType` 的边界**：`fastKind` 应视为内部实现细节，编号勿作为公共契约；后续可集中常量定义并收紧可见性。
5. **`NodeRendererMap` 缓存 `cachedNodeType`**：缓存 `getNodeType()` 首次结果，不支持运行期动态改变节点类型的非常规用法。
6. **性能优化继续演进的方向**：解析侧剩余热点主要是仓颉运行时接口分派、行内分隔符与自动链接后处理；渲染侧主要是扩展渲染器属性分配与脚注/表格收集。若继续优化，仍应坚持 release 构建、Java 0.33.0 对照、双平台与同会话多轮测量，并以全量回归、交叉验证、下游兼容探针作为门禁。

## 8. 相关文件

- 基准用例：`test/benchmark/test_parse.cj`、`test_render.cj`、`test_parse_all_ext.cj`、`test_render_all_ext.cj`；全插件语料 `test/resources/all_plugins.md`。
- 专项用例：`test/LLT/commonmark/optimization_parity_test.cj`（9 例）、`test/LLT/commonmark/downstream_compat_test.cj`（4 例）、`test/LLT/inline/scanner_test.cj`、`test/LLT/table/t1.cj`。
- 核心改动文件：
  - 解析：`src/commonmark/document_parser.cj`、`block_parser.cj`、`inline_parser_impl.cj`、`scanner.cj`、`util.cj`、`definitions.cj`、`inline.cj`、`delimiter_open_close_processor.cj`、`bit_set.cj`、`source_line.cj` 及各 `*_inline_parser.cj`；
  - 节点与渲染：`src/commonmark/node.cj`、`block_node.cj`、`html_renderer.cj`、`renderer.cj`、`text_renderer.cj`、`markdown_renderer.cj`；
  - 扩展：`src/{table,alerts,autolink,footnotes,headinganchor,imageattributes,ins,strikethrough,tasklistitems,yamlfrontmatter}/*`。
- 详细台账：`tmp/performance_optimization_ledger.md`（本地归档，不提交）。
