## v1.3.0
- 对标 commonmark-java 0.33.0 补齐扩展插件：`ins`、`heading-anchor`、`image-attributes`、`task-list-items`、`yaml-front-matter`、`autolink`、`gfm-alerts`、`footnotes`
- 新增 `commonmark4cj.github` 扩展预设：`GitHubExtensions.create()` 按固定顺序组合自动链接、脚注、告警块、删除线、表格与任务列表
- 各插件提供与上游对齐的 HTML / TextContent / Markdown 渲染能力（按上游支持范围）

## v1.2.0
- 升级 core 模块，对标 commonmark-java 0.33.0（新增 MarkdownRenderer、UrlSanitizer 等）
- CommonMark spec 升级至 0.31.2
- 适配仓颉新版本 1.2.1
- 【不兼容变更】`LinkInfo.text()` 改为 `LinkInfo.text(scanner: Scanner)`：调用方需传入 `LinkProcessor.process` 的同一个 `Scanner` 实例；提取文本不会改变 Scanner 位置。该变更用于消除深层嵌套图片的 O(n²) 文本复制，迁移方法见 README「版本迁移」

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

