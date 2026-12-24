# 架构与约束

`moon_djot` 处理内存中的 Djot 字符串（对标 `jgm/djot.js` `v0.3.2`）与结构化 AST、HTML5、规范化 Djot、RAG 章节切片及 Pandoc JSON `v1.23` 之间的转换。处理顺序为：可选的 `extract_frontmatter` 剥离头部 YAML/TOML 元数据并记录精确行数与码元偏移 → 块级流式扫描（`block`）协同行内 opener 栈（`inline`）与 14 状态属性扫描器（`attr`）产出扁平 `Event` 数组 → `parser` 归约为 `Doc` 树（完成松紧列表判定、标题章节折叠、唯一锚点 ID 生成和二分行号定位，必要时通过 `shift_doc_positions` 回填原文件真实行号）→ 交由 `filter`、`html`、`renderer`、`ast`（目录、RAG 切片、纯文本与资源清单）或 `pandoc` 消费。

行内定界符按类型维护显式 opener 栈单趟匹配，未闭合定界符直接保留为文本事件；行内属性若到块末尾仍未闭合，会退回起点按普通文本重扫，避免回溯放大。事件偏移与 `SourceLoc.offset` 按 UTF-16 码元计数，与 JavaScript 参考实现的 `sourcepos` 保持一致；转义、属性反转义、JSON 写出与标题 ID 提取按完整 Unicode 标量值或代理对处理，不截断增补平面字符。`html`、`filter`、`extract_toc`、`extract_chunks`、`to_plain_text`、`collect_assets`、`shift_doc_positions` 和纯文本提取均使用显式工作栈迭代，避免深层嵌套触发调用栈溢出。

核心库接口只读写内存 `String`，零第三方依赖，不访问文件系统或动态脚本运行时；仓库通过 `moon.work` 将命令行工具（`cmd/`）、可运行示例（`examples/`）与浏览器在线工作台（`playground/`）隔离为独立工作区模块。`render_html` 默认按上游语义原样输出 `=html` 原始片段与链接目标；处理不可信输入时可通过内置的 `@djot.sanitize` / `@filter.sanitize_doc`（或 CLI `--sanitize`）移除原始 HTML、`on*` 事件属性、`srcdoc`、危险 `style` 表达式及 `javascript:` / `vbscript:` / `data:` 伪协议。
