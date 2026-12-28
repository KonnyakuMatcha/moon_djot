# Changelog

## [0.4.1] - 2026-12-28

- 工具链与接口：升级至 `moonc v1.0.0-rc3+59b6157b9`，将 `HTMLRenderContext` 调整为抽象公开结构以消除新增的 `pub_struct_all_private` 编译告警，并刷新全部 `.mbti` 接口文件头。
- 打包与示例：新增 `.moonignore` 排除工作区 CLI、示例与在线工作台文件以精简 `mooncakes.io` 发布包；新增 `examples/handbook.dj` 并规范化 `examples/overview.dj`，使 README 中所有命令行示例可直接复现。

## [0.4.0] - 2026-12-24

- `ast` & 根包: 新增 `Frontmatter`、`extract_frontmatter`、`shift_doc_positions` 与 `parse_with_frontmatter`，支持剥离 YAML（`---`）与 TOML（`+++`）文档头元数据（含行内/多行列表），并自动回填正文 AST 与告警在原始文件中的真实行号和码元偏移。
- `html` & 根包: 新增 `render_toc_html`，支持将 `Array[TocEntry]` 直接渲染为嵌套 `<nav class="toc">` 目录 HTML。
- `ast` & 根包: 新增面向 AI 知识库（RAG）与静态站搜索索引的章节树切片器 `DocChunk` / `extract_chunks`（保留完整父级标题路径面包屑 `heading_path`）、全文纯文本导出 `to_plain_text` 以及自动解析引用定义的链接/图片资源盘点 `DocAsset` / `collect_assets`。
- `cmd` & `examples`: CLI 新增 `--frontmatter` 与 `-t toc|plain|chunks` 输出模式；新增第四个下游示例包 `examples/rag_kb`。
- `playground`: 新增纯 MoonBit 编译到浏览器的交互式在线工作台 `playground/` 与 GitHub Pages 自动部署工作流 `.github/workflows/pages.yml`。

## [0.3.0] - 2026-12-22

- `parser`: 新增 `doc_from_json` 与 `from_ast_json`（及顶层 `from_ast` / `from_ast_json`），支持从 `@djot/djot` 原生 JSON AST 无损反序列化回 `Doc`（含全部块级/行内节点、属性、引用表、脚注与 `SourceLoc` 源码坐标）。
- `filter`: 新增 `SanitizeOptions`、`is_safe_url`、`sanitize_filter` 与 `sanitize_doc`（及顶层 `sanitize`），支持一键剥离 `=html` 原始片段、`on*` 事件属性、`srcdoc`、危险 `style` 以及混淆后的 `javascript:` / `vbscript:` / `data:` 伪协议（覆盖行内链接、自动链接、图片与引用定义表）。
- `ast`: 新增显式栈迭代的章节目录提取器 `TocEntry` 与 `extract_toc`。
- `cmd` & `examples`: CLI 新增 `--from ast` 与 `--sanitize` 选项及白盒测试；将 `examples/` 拆分为 `moon.work` 独立消费模块，避免空可执行包污染 `mooncakes.io` 公开 API 索引。

## [0.2.0] - 2026-12-11

- `cmd`: 通过 `moon.work` 将命令行工具拆分为独立模块 `KonnyakuMatcha/moon_djot_cli`（核心库保持零第三方依赖），接入 `moonbitlang/x/fs` 与 `@env.exit`，跨四后端支持本地文件读取、`-o/--output` 写出、`--out-dir` 批量目录转换、`--check`/`--write` 格式化检查与原地重写，以及 `--lint`/`--strict` 告警非零退出码（新增 5 组 CLI 白盒集成测试）。
- `html`: 新增 `HTMLOverrides` 与 `HTMLRenderContext`，对齐上游 `HTMLRenderOptions.overrides`，同时支持按 `Doc` / `Block` / `Inline` 模式匹配回调与按 AST 标签名（`block_tags` / `inline_tags`）覆盖渲染；回调内通过 `render_blocks`、`render_inlines`、`render_block_default`、`render_inline_default` 与主渲染器共享松紧列表状态、链接引用表和尾注编号，并公开 `escape_html` 与 `escape_attr`。
- 根包 `render_html` 与 `to_html` 增加可选 `overrides~` 参数，保持原有调用签名兼容。
- `examples/ssg_outline`: 增加基于 `HTMLOverrides` 将 `::: tip` 围栏块自定义渲染为 `<aside class="callout tip" role="note">` 的示例与断言。

## [0.1.0] - 2026-12-10

- 实现对标 `jgm/djot.js` `v0.3.2` 的两阶段无回溯事件解析器（`attr`、`inline`、`block`）与强类型 `Doc` AST 构建器（`parser`）。
- 实现显式栈迭代 HTML5 渲染器（`html`）、支持列宽折行的 Djot 格式化器（`renderer`）、非递归 AST 过滤器（`filter`）及 Pandoc JSON AST `v1.23` 双向转换器（`pandoc`）。
- 提供 `cmd/main` 命令行转换工具与三个公开接口示例包（`ssg_outline`、`lint_format`、`pandoc_bridge`）。
- 纳入上游 25 个 `.test` 文件全部 317 条规范测试、20 组反回溯深层嵌套测试与 Unicode 代理对测试，支持 `wasm-gc`、`wasm`、`js`、`native` 四后端。
