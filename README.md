# moon_djot

`moon_djot` 是轻量标记语言 [Djot](https://djot.net) 的 MoonBit 移植实现，参考上游官方参考实现 [`jgm/djot.js`](https://github.com/jgm/djot.js)（`v0.3.2`，MIT 许可证）设计。

## 这是干什么的

平时写文档最常用的是 Markdown（CommonMark），但 Markdown 在做工程化文档系统时有几个老问题：

- `*` 和 `_` 同时表示斜体和加粗，嵌套时有 17 条上下文启发式规则，很容易出现二义性或回溯卡死；
- 标准语法里没有统一的块级/行内属性（想给标题、段落、表格或某个词加 `#id`、`.class`、`key="val"` 只能手写内联 HTML）；
- 缺少原生的围栏容器（`::: warning`）、表格标题（`^ 表名`）、定义列表、上标/下标、高亮/增删批注、数学公式标记以及自动 `<section>` 章节树结构。

**Djot** 是 CommonMark 和 Pandoc 的作者 John MacFarlane 为了解决这些问题重新设计的一门轻量标记语言。语法看起来和 Markdown 很接近，但把容易产生歧义的地方全部改成了无回溯的确定性规则（例如 `_斜体_` 与 `*加粗*` 分工明确，`{#id .cls}` 统一挂载属性，表格分隔行必须紧贴 `|` 开头避免与破折号冲突）。

`moon_djot` 把这套解析与转换引擎完整移植到了 MoonBit 中，无外部依赖，可编译到 `wasm-gc`、`wasm`、`js` 和 `native` 四个后端。你可以用它：

1. 把 `.dj` 文档直接渲染成结构化 HTML5（含自动章节 `<section id="...">`、目录锚点与文末脚注回跳链接）；
2. 解析出带行列偏移坐标（`line:col:offset`）的强类型 MoonBit AST，用于静态站点生成器、知识库、IDE 预览器或 Linter；
3. 用类型安全的 `Filter` 遍历器批量改写文档节点（比如重写链接、替换自定义符号、提取大纲）；
4. 将 AST 格式化回规范的 Djot 源码（支持按指定列宽自动折行），或与 **Pandoc JSON AST（v1.23）** 双向互转，直接接入 Pandoc 生态导出 PDF / DOCX / EPUB。

---

## 支持的规范版本与语义边界

- **对标规范与参考实现版本**：[`@djot/djot` v0.3.2](https://github.com/jgm/djot.js)（MIT License）。
- **官方规范测试集通过情况**：完整纳入上游 `test/` 目录下全部 25 个功能 `.test` 文件共 **317 / 317** 条官方规范用例（涵盖 HTML 输出、AST 结构输出与 `sourcepos` 源码坐标测试），以及 `pathological.spec.ts` 中的 20 组反回溯极端嵌套输入和属性名冲突测试，总计 **343 个测试**在四后端全部通过。
- **关键语法与语义约定（容易与 Markdown 混淆之处）**：
  - **斜体与加粗**：`_emph_` 固定生成 `<em>`，`*strong*` 固定生成 `<strong>`；词内嵌套时使用花括号显式定界（如 `词{*内加粗*}`）。
  - **属性挂载方向**：块级属性独占一行写在目标块**前面**（如 `{#intro}\n# 标题`）；行内属性紧贴在目标元素或词尾**后面**（如 `[标签]{.badge}` 或 `word{#id}`）。行首孤立的行内属性（如 `{.a} foo`）不会挂载到后方单词，而是触发 `Ignoring unattached attribute` 告警并忽略，与上游行为一致。
  - **表格表头分隔行**：分隔行单元格必须紧跟起始 `|`（如 `|:---|---:|`），此时上一行升级为 `<th>`；如果写成带空格的 `| --- |`，按规范属于普通数据行（内容解析为长破折号 `<td>—</td>`）。
  - **数学公式定界符**：行内公式写作 `` $`E = mc^2` ``，陈列公式写作 `` $$`x^2` ``，末尾**不加**额外的 `$`（末尾多写 `$` 会被当作普通文本字符 `$`）。
  - **原始格式块/行内（Raw）**：`render_html` 仅原样输出 `=html` 格式的原始片段，忽略 `=latex` 等其他目标格式；`render_djot` 与 `to_pandoc` 则完整保留所有 `format` 标记。
- **当前适用边界与与 JS 原版的差异说明**：
  - **过滤器接口**：原版 JS CLI 支持通过 `Function(...)` 动态加载外部 `.js` 脚本文件；`moon_djot` 改为提供编译期强类型的 MoonBit `@filter.Filter` 结构（支持 `inline_enter` / `inline_exit` / `block_enter` / `block_exit` / `footnote_enter` 以及 `Keep`、`Replace`、`Splice`、`Stop`）。
  - **Pandoc 互转边界**：导出与导入对齐 Pandoc JSON API `1.23`。由于 Djot 语法中 `{+...+}` 语义为 `<ins>`，Pandoc 的 `Underline` 导入 Djot 时按上游约定转为 `[...]{.underline}`；Djot 管道表格单元格只承载行内元素，导入含多块级内容的 Pandoc 复杂单元格时会替换为 `((content omitted))`。
  - **HTML 自定义标签钩子与文件读写**：当前 `render_html` 实现标准 HTML5 默认映射，暂未暴露原版 JS 的 `overrides` 逐标签回调表；`cmd/main` 命令行演示工具通过 `-e/--input` 接收文本以保持四后端零外部依赖编译。

---

## 同一输入在各目标输出中的对照示例

下面用同一段包含块属性、标题、行内格式、数学公式和链接的 Djot 文本，展示 `moon_djot` 在本地 AST、HTML5、规范化 Djot 与 Pandoc JSON 四种输出上的一致性。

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
保留显式属性 `{#note}` 与 `{.ext}`，再次解析后得到的 HTML 与原输入完全一致：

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

## 代码示例

下面的代码块由 `moon test` 自动编译校验（`mbt check`）：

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

## 命令行演示与常用命令

```bash
# 运行内置综合语法演示
moon run cmd/main -- --demo

# 指定输入文本并转换为 HTML / 缩进 AST（含源码坐标）/ Pandoc JSON / 折行 Djot
moon run cmd/main -- -t html -e "# Hello\n\n*Djot* in MoonBit."
moon run cmd/main -- -t astpretty -p -e " - a\n - b\n"
moon run cmd/main -- -t pandoc --compact -e "Hello $`x^2`!"
moon run cmd/main -- -t djot -w 40 -e "A long paragraph that will be wrapped cleanly at column forty."

# 全目标类型检查与四后端全量测试（343 个测试）
moon check --target all --deny-warn
moon test --target all

# 运行原生基准测试
moon bench --target native
```

---

## 包结构

| 包路径 | 说明 |
| :--- | :--- |
| `KonnyakuMatcha/moon_djot`（根包） | 顶层统一 API：`parse_events`、`parse`、`render_html`、`to_html`、`render_ast`、`render_ast_json`、`render_djot`、`apply_filter`、`to_pandoc_json`、`from_pandoc_json` |
| `ast` | 强类型 `Doc` / `Block` / `Inline` 代数数据类型、保序 `Attributes`、源码位置 `Pos` 与非递归纯文本提取 |
| `attr` | 14 状态机属性解析器（支持 `#id`、`.class`、裸值、跨行转义引号值与 `%...%` 注释） |
| `inline` | 基于显式 opener 栈的无回溯行内扫描器与属性失败回退重扫机制 |
| `block` | 流式块级容器事件解析器（标题、列表样式动态收窄、管道表格、围栏代码/原始块、围栏 `div`、脚注与引用定义） |
| `parser` | 事件流到 AST 构建器（章节树自动折叠、松紧列表判定、标题唯一 ID 生成与二分行号定位）及 `renderAST` / JSON 序列化 |
| `html` | 基于显式工作栈的非递归 HTML5 渲染器（20,000 层嵌套不爆栈，支持嵌套脚注编号与尾注回跳） |
| `renderer` | 带列宽折行与上下文敏感转义的 Djot 源码格式化器 |
| `filter` | 非递归 AST 遍历与节点替换 / 拼接 / 删除 / 剪枝过滤器 |
| `pandoc` | Pandoc JSON AST（`pandoc-api-version: [1, 23]`）双向转换器 |
| `cmd/main` | 多格式命令行转换与演示工具 |

---

## 基准测试参考（Apple Silicon, `--target native`）

| 基准项 | 说明 | 平均耗时 |
| :--- | :--- | :--- |
| `bench_parse_and_render_html` | 10 节完整文档（含属性、表格、公式、任务列表、引用，约 4.2 KB）解析并渲染 HTML5 | `~222.8 µs` |
| `bench_format_djot_and_pandoc` | 10 节 AST 同时格式化为 72 列折行 Djot 与紧凑 Pandoc JSON | `~372.3 µs` |
| `bench_non_backtracking_delimiters` | 1,000 组未闭合交错定界符 `_a *b [c `（9,000 字符）线性扫描 | `~128.3 µs` |

---

## 开源许可与致谢

本项目采用 [MIT License](LICENSE) 开源。语法设计、两阶段事件解析思路及 `spec_conformance_test.mbt` 中的规范测试用例源自 John MacFarlane 的 [`jgm/djot.js`](https://github.com/jgm/djot.js)（`v0.3.2`，MIT License）。
