# 架构与语义约束

`moon_djot` 是内存态的 Djot（对标 `jgm/djot.js` `v0.3.2`）解析、AST 改写与多格式转换库。核心库只依赖 MoonBit 标准库，接收 `String` 并输出结构化事件流、强类型 `Doc` AST 或目标文本，不直接访问文件系统、网络或宿主运行时。

## 处理管线

```text
Djot String
  │
  ▼  1. 两阶段无回溯事件扫描（block + inline + attr）
Array[@ast.Event]  ──►  render_events()
  │
  ▼  2. 容器归约、松紧列表判定、章节折叠、引用与源码坐标绑定（parser）
@ast.Doc (强类型 Block / Inline + References + Footnotes + Warnings)
  │
  ├──►  apply_filter / apply_filters（filter：显式栈非递归节点改写与剪枝）
  │
  ├──►  render_html（html：显式工作栈 HTML5 渲染与传递性尾注编号）
  ├──►  render_ast / render_ast_json（parser：缩进调试树与 JSON AST）
  ├──►  render_djot（renderer：上下文敏感转义与列宽折行格式化）
  └──►  to_pandoc_json ◄──► from_pandoc_json（pandoc：Pandoc JSON API v1.23 双向转换）
```

## 核心不变量与边界

1. **线性扫描与无回溯定界**：
   - 行内定界符（`_`、`*`、`{+`、`{-`、`{=`、`^`、`~`、`[` 等）通过按类型分桶的显式 opener 栈单趟匹配；未闭合定界符退化为普通文本事件，不触发指数回溯。
   - 紧跟行内元素或词尾的 `{...}` 由 14 状态机 `AttributeParser` 扫描；若直到块末尾仍未闭合，回退为普通文本并重扫内部行内结构。
2. **UTF-16 码元偏移与增补平面安全**：
   - `Event` 的 `startpos` / `endpos` 及 `SourceLoc.offset` 按 UTF-16 码元计，与上游 JavaScript 参考实现的 `sourcepos` 完全一致。
   - 字符串转义、属性解码、JSON 序列化和标题 ID 生成均按完整 Unicode 标量值或代理对成对处理，不截断 Emoji 与 CJK 扩展区字符。
3. **显式栈迭代遍历**：
   - `html::render_html`、`filter::apply_filter` 与 `ast::inlines_to_plain_text` 均采用显式工作栈实现，深层嵌套容器或行内节点不会消耗宿主调用栈导致爆栈。
4. **明确的非目标与安全边界**：
   - **不做 HTML / XSS 清洗**：与上游 `djot.js` 一致，`=html` 原始块/原始行内以及链接目标原样输出到 HTML；处理不可信输入时应通过 `@filter.Filter` 过滤 `RawBlock` / `RawInline` 并校验 URL scheme，或在下游接入 HTML sanitizer。
   - **不包含文件 I/O 与动态脚本加载**：文件读写由宿主程序负责；AST 过滤通过编译期类型安全的 `@filter.Filter` 完成，不动态执行外部 `.js` 脚本。
   - **暂未暴露 `HTMLRenderOptions.overrides`**：当前 `render_html` 输出标准 HTML5 标签映射，自定义节点渲染可在 `apply_filter` 中改写 AST 或转为 `RawInline(format="html", ...)` 实现。
