# moon_djot

`moon_djot` 是轻量标记语言 [Djot](https://djot.net) 的纯 MoonBit 解析、AST 过滤与多格式转换库，参考上游官方实现 [`jgm/djot.js`](https://github.com/jgm/djot.js)（`v0.3.2`，MIT 许可证）设计。核心库只依赖 MoonBit 标准库，可同时编译到 `wasm-gc`、`wasm`、`js` 和 `native` 四个后端。

## 这是干什么的

平时写文档最常用的是 Markdown（CommonMark），但 Markdown 在做工程化文档系统时有几个常见痛点：

- `*` 和 `_` 同时承担斜体和加粗，嵌套时依赖 17 条上下文启发式规则，容易产生歧义或回溯性能问题；
- 标准语法缺少统一的块级/行内属性，想给标题、段落、表格或某个词挂载 `#id`、`.class`、`key="val"` 往往只能混写内联 HTML；
- 缺少原生的围栏容器（`::: warning`）、表格标题（`^ 表名`）、定义列表、上标/下标、高亮/增删批注、数学公式标记以及自动 `<section>` 章节层级。

**Djot** 是 CommonMark 与 Pandoc 作者 John MacFarlane 为解决这些问题重新设计的轻量标记语言。语法接近 Markdown，但把易歧义处统一改为无回溯的确定性规则（例如 `_斜体_` 与 `*加粗*` 分工固定，`{#id .cls}` 统一挂载属性，表格表头分隔行必须紧贴起始 `|` 以免与破折号混淆）。

`moon_djot` 将内存中的 Djot 文本转换为事件流、强类型 MoonBit AST 或目标格式文本，面向静态文档生成、知识库渲染、编辑器诊断格式化和 Pandoc 出版流水线复用。

---

## 已实现范围与非目标边界

- **对标基线与规范测试**：对齐 [`@djot/djot` v0.3.2](https://github.com/jgm/djot.js)（MIT License）。仓库纳入上游 `test/` 目录下全部 25 个功能 `.test` 文件共 **317 / 317** 条官方规范用例（覆盖 HTML 输出、AST 结构输出与 `sourcepos` 源码坐标），另含 `pathological.spec.ts` 中的 20 组反回溯极端嵌套输入、属性键冲突与 CJK/Emoji 代理对测试，共 **344 项测试**在 `wasm-gc`、`wasm`、`js`、`native` 四后端通过。
- **已实现能力**：
  - 两阶段无回溯流式事件扫描（`parse_events` / `render_events`）：块级容器、列表样式动态收窄、管道表格、围栏代码/原始块、嵌套 `:::` 围栏容器、引用与脚注定义、14 状态机跨行属性、智能标点与属性未闭合回退重扫。
  - 强类型 AST 构建（`parse` / `parse_from_events`）：`Doc` / `Block`（13 种变体）/ `Inline`（25 种变体），松紧列表判定，自动 `<section>` 章节折叠与标题唯一 ID 生成，UTF-16 行列偏移 `line:col:offset` 定位与 `Warning` 告警回调。
  - 目标渲染与双向互转：显式工作栈非递归 HTML5 渲染（`render_html` / `to_html`，20,000 层嵌套不爆栈）、缩进及 JSON AST 导出（`render_ast` / `render_ast_json`）、支持列宽折行的规范化 Djot 格式化（`render_djot`）、非递归强类型 AST 过滤器（`apply_filter` / `apply_filters`），以及 Pandoc JSON AST（`pandoc-api-version: [1, 23]`）双向转换（`to_pandoc_json` / `from_pandoc_json`）。
- **容易与 Markdown 混淆的语法语义约定**：
  - **斜体与加粗**：`_emph_` 固定生成 `<em>`，`*strong*` 固定生成 `<strong>`；词内嵌套需加花括号显式定界（如 `词{*内加粗*}`）。
  - **属性挂载方向**：块级属性独占一行写在目标块**上方**（如 `{#intro}\n# 标题`）；行内属性紧贴在目标元素或词尾**后方**（如 `[标签]{.badge}` 或 `word{#id}`）。行首孤立的行内属性（如 `{.a} foo`）不会挂载到后方单词，而是触发 `Ignoring unattached attribute` 告警并忽略。
  - **表格分隔行与表标题**：表头分隔行单元格必须紧贴起始 `|`（如 `|:---|---:|`），写成带前导空格的 `| --- |` 按规范属于普通数据行（内容解析为长破折号 `<td>—</td>`）；表格标题需在表格下方**空一行**后以 `^ 表名` 开头。
  - **数学公式定界符**：行内公式写作 `` $`E = mc^2` ``，陈列公式写作 `` $$`x^2` ``，末尾**不加**额外 `$`（末尾多写的 `$` 会作为普通文本字符输出）。
- **明确的非目标与原版差异**：
  - **内存转换库，不含文件与网络 I/O**：核心 API 接收并返回 `String`，文件读写与网络传输由宿主程序负责；`cmd/main` 通过 `-e/--input` 接收文本以保持四后端零外部依赖编译。
  - **默认不做 HTML / XSS 清洗**：与上游 `djot.js` 一致，`render_html` 会原样输出 `=html` 原始块/行内片段（忽略 `=latex` 等非 HTML 原始格式）并保留原始链接地址。处理不可信用户输入时，应先用 `@filter.Filter` 拦截 `RawBlock` / `RawInline` 与危险 URL scheme（见 [`examples/ssg_outline`](examples/ssg_outline/main.mbt)），或在下游接入 HTML sanitizer。
  - **静态类型过滤器替代动态脚本**：不提供原版通过 JS `Function(...)` 动态加载外部 `.js` 脚本文件的运行时机制，改为提供编译期类型安全的 `@filter.Filter`。
  - **暂未暴露 `HTMLRenderOptions.overrides`**：`render_html` 实现标准 HTML5 默认标签映射，暂不提供原版 JS 按标签名覆盖字符串渲染的回调表。
  - **Pandoc 互转边界**：由于 Pandoc AST `1.23` 无独立 `Mark` 构造器，Djot 的 `{=高亮=}` 导出 Pandoc 时编码为 `Span.mark`，导回时还原为 `[高亮]{.mark}`（`<span class="mark">`）；Pandoc 的 `Underline` 导入 Djot 时按上游约定转为 `[...]{.underline}`；Djot 管道表格单元格仅承载行内元素，导入含多块级内容的复杂 Pandoc 单元格时会降级为 `((content omitted))`。

公开接口清单见各包 `pkg.generated.mbti`，内部管线与不变量说明见 [ARCHITECTURE.md](ARCHITECTURE.md)。

---

## 环境与下游安装

已验证工具链：`moonc v1.0.0-rc2+ca74ebe6d`、`moon 0.1.20261207`、`moonrun 0.1.20261207`（CI 固定安装 `1.0.0-rc2+ca74ebe6d`）。支持 `wasm-gc`（默认首选目标）、`wasm`、`js`（需 Node.js）与 `native`（需本机 C 编译器）。

在下游 MoonBit 项目中添加依赖（发布至 mooncakes 后可直接按版本号安装，或通过 Git 仓库引用）：

```sh
moon add KonnyakuMatcha/moon_djot
```

在消费方 `moon.pkg` 中导入所需包：

```moonbit nocheck
///|
import {
  "KonnyakuMatcha/moon_djot" @djot,
  "KonnyakuMatcha/moon_djot/ast",
  "KonnyakuMatcha/moon_djot/filter",
}
```

---

## 同一输入在各目标输出中的对照示例

下面用同一段包含块属性、标题、加粗、数学公式和带属性链接的 Djot 文本，对照展示 `moon_djot` 在 HTML5、缩进 AST、规范化 Djot 与 Pandoc JSON 四种输出上的一致性。

**输入 Djot：**

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

**1. HTML5 输出（`to_html` / `--to html`）：**
标题自动包裹进 `<section>`，块属性 `#note` 上移到 `<section>`：

```html
<section id="note">
<h1>简介</h1>
<p>支持 <strong>加粗</strong>、<span class="math inline">\(x^2\)</span> 与 <a href="https://djot.net" class="ext">链接</a>。</p>
</section>
```

**2. 缩进 AST 输出（`render_ast` / `--to astpretty`）：**

```text
doc
  section id="note"
    heading level=1
      str text="简介"
    para
      str text="支持 "
      strong
        str text="加粗"
      str text="、"
      inline_math text="x^2"
      str text=" 与 "
      link destination="https://djot.net" class="ext"
        str text="链接"
      str text="。"
```

**3. 规范化 Djot 格式化输出（`render_djot` / `--to djot`）：**
保留显式属性 `{#note}` 与 `{.ext}`，再次解析渲染得到的 HTML 与原输入完全一致：

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

**4. Pandoc JSON AST v1.23 输出（`to_pandoc_json(compact=true)` / `--to pandoc --compact`）：**

```json
{"pandoc-api-version":[1,23],"meta":{},"blocks":[{"t":"Div","c":[["note",["section"],[]],[{"t":"Header","c":[1,["",[],[]],[{"t":"Str","c":"简介"}]]},{"t":"Para","c":[{"t":"Str","c":"支持"},{"t":"Space"},{"t":"Strong","c":[{"t":"Str","c":"加粗"}]},{"t":"Str","c":"、"},{"t":"Math","c":[{"t":"InlineMath"},"x^2"]},{"t":"Space"},{"t":"Str","c":"与"},{"t":"Space"},{"t":"Link","c":[["",["ext"],[]],[{"t":"Str","c":"链接"}],["https://djot.net",""]]},{"t":"Str","c":"。"}]}]]}]}
```

---

## 代码示例（由 `moon test` 自动编译校验）

```mbt check
///|
test "readme example" {
  let src = "{#sec1}\n# 标题\n\n你好 *MoonBit*，公式 $`a + b` 与 [标签]{.tag}。\n"
  let doc = @moon_djot.parse(src)

  // 1. 渲染 HTML5
  let html = @moon_djot.render_html(doc)
  assert_eq(
    html, "<section id=\"sec1\">\n<h1>标题</h1>\n<p>你好 <strong>MoonBit</strong>，公式 <span class=\"math inline\">\\(a + b\\)</span> 与 <span class=\"tag\">标签</span>。</p>\n</section>\n",
  )

  // 2. 往返格式化为 Djot 并校验语义等价
  let formatted = @moon_djot.render_djot(doc, wrap_width=72)
  assert_eq(@moon_djot.to_html(formatted), html)

  // 3. 使用 AST Filter 批量为所有 Strong 节点加上自定义 class
  @moon_djot.apply_filter(
    doc,
    @filter.Filter::new(inline_exit=fn(node) {
      match node {
        @ast.Inline::Strong(children~, meta~) => {
          let attrs = @ast.Attributes::from_array([("class", "hl")])
          @filter.Replace(
            @ast.Inline::Strong(
              children~,
              meta=@ast.NodeMeta::new(attributes=Some(attrs), pos=meta.pos),
            ),
          )
        }
        _ => @filter.Keep
      }
    }),
  )
  assert_true(
    @moon_djot.render_html(doc).contains(
      "<strong class=\"hl\">MoonBit</strong>",
    ),
  )
}
```

---

## 三个可运行下游工作流示例

以下三个独立可执行包仅通过公开接口构建，各自对输出结果执行断言，并在 CI 中逐一运行验证：

| 下游场景与入口 | 输入与处理流程 | 可断言结果 |
| :--- | :--- | :--- |
| 静态文档与安全过滤：`examples/ssg_outline` | 解析含章节、围栏块、脚注与 `javascript:` 链接的文档，提取目录大纲并剥离危险链接后渲染 HTML5 | 提取 2 级章节 ID（`guide`、`安装与编译`），剔除 `javascript:`，保留尾注回跳 |
| 编辑器诊断与折行格式化：`examples/lint_format` | 同时收集解析期孤立属性告警与渲染期未定义引用断链告警，补齐引用后按 52 列折行重排并校验幂等性 | 捕获 2 条分阶段诊断告警，修复后零告警且二次折行逐字节幂等 |
| 符号展开与出版互转：`examples/pandoc_bridge` | 用 `Filter` 将 `:rocket:` 展开为 `🚀`，导出 Pandoc JSON v1.23 再导回 `Doc` 渲染 HTML5 | JSON 含 `pandoc-api-version: [1,23]`、`Table` 与 `InlineMath`，往返保留表格标题与 `Span.mark` |

```sh
moon run examples/ssg_outline --target wasm-gc --deny-warn
moon run examples/lint_format --target wasm-gc --deny-warn
moon run examples/pandoc_bridge --target wasm-gc --deny-warn
```

---

## 命令行工具与本地验证

```sh
# 运行内置综合语法演示
moon run cmd/main -- --demo

# 指定输入文本并转换为 HTML / 缩进 AST（含源码坐标）/ Pandoc JSON / 折行 Djot
moon run cmd/main -- -t html -e "# Hello\n\n*Djot* in MoonBit."
moon run cmd/main -- -t astpretty -p -e " - a\n - b\n"
moon run cmd/main -- -t pandoc --compact -e "Hello $`x^2`!"
moon run cmd/main -- -t djot -w 40 -e "A long paragraph that will be wrapped cleanly at column forty."

# 接口检查、格式化检查、全目标零警告类型检查与四后端测试（344 项测试）
moon info
moon fmt --check
moon check --target all --deny-warn
moon test --target all --deny-warn

# 运行原生基准测试
moon bench --target native
```

---

## 包结构

| 包路径 | 说明 |
| :--- | :--- |
| `KonnyakuMatcha/moon_djot`（根包） | 顶层公开入口：`parse_events`、`render_events`、`parse`、`render_html`、`to_html`、`render_ast`、`render_ast_json`、`render_djot`、`apply_filter`、`apply_filters`、`to_pandoc_json`、`from_pandoc_json` |
| `ast` | 强类型 `Doc` / `Block` / `Inline` 代数数据类型、保序 `Attributes`、源码位置 `Pos` 与非递归纯文本提取 |
| `attr` | 14 状态机属性解析器（支持 `#id`、`.class`、裸值、跨行转义引号值与 `%...%` 注释） |
| `inline` | 基于显式 opener 栈的无回溯行内扫描器与未闭合属性回退重扫机制 |
| `block` | 流式块级容器事件解析器（标题、列表样式动态收窄、管道表格、围栏代码/原始块、围栏 `div`、脚注与引用定义） |
| `parser` | 事件流到 AST 构建器（章节树自动折叠、松紧列表判定、标题唯一 ID 生成与二分行号定位）及 `renderAST` / JSON 序列化 |
| `html` | 基于显式工作栈的非递归 HTML5 渲染器（深层嵌套不爆栈，支持传递性脚注编号与尾注回跳） |
| `renderer` | 带列宽折行与上下文敏感转义的 Djot 源码格式化器 |
| `filter` | 非递归 AST 遍历与节点替换 / 多节点拼接 / 删除 / 子树剪枝过滤器 |
| `pandoc` | Pandoc JSON AST（`pandoc-api-version: [1, 23]`）双向转换器 |
| `cmd/main` | 多格式命令行转换与演示工具 |
| `examples/*` | 三个独立的下游工作流可执行示例包（`ssg_outline`、`lint_format`、`pandoc_bridge`） |

---

## 基准测试参考（Apple Silicon, `--target native`）

以下耗时为单机实测参考（受硬件负载影响，可通过 `moon bench --target native` 本地复现）：

| 基准项 | 说明 | 平均耗时 |
| :--- | :--- | :--- |
| `bench_parse_and_render_html` | 10 节完整文档（含属性、表格、公式、任务列表、引用，约 4.2 KB）解析并渲染 HTML5 | `~222.8 µs` |
| `bench_format_djot_and_pandoc` | 10 节 AST 同时格式化为 72 列折行 Djot 与紧凑 Pandoc JSON | `~372.3 µs` |
| `bench_non_backtracking_delimiters` | 1,000 组未闭合交错定界符 `_a *b [c `（9,000 字符）线性扫描 | `~128.3 µs` |

---

## 开源许可与致谢

本项目采用 [MIT License](LICENSE) 开源。语法规范、两阶段事件解析思路及 `spec_conformance_test.mbt` 中的规范测试用例源自 John MacFarlane 的 [`jgm/djot.js`](https://github.com/jgm/djot.js)（`v0.3.2`，MIT License）。
