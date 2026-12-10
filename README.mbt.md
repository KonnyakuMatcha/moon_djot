# moon_djot

[![CI](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml/badge.svg)](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml)

纯 MoonBit 实现的 [Djot](https://djot.net) 轻量标记语言解析与转换库，移植自官方参考实现 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`）。核心库只依赖 MoonBit 标准库，不通过 FFI 调用外部解析器，支持 `wasm-gc`、`wasm`、`js` 和 `native` 四个后端。

Djot 由 CommonMark 与 Pandoc 作者 John MacFarlane 设计，语法接近 Markdown，但去掉了需要回溯的定界启发式规则，并内置块级/行内属性（`{#id .class k="v"}`）、围栏容器（`::: tip`）、带标题的管道表格、定义列表、任务列表、上下标、增删高亮标记、数学公式和自动 `<section>` 章节树。

## 支持范围与边界

- 两阶段无回溯事件解析（`parse_events`）：标题、引用、无序/有序/罗马数字/字母/任务/定义列表、管道表格、围栏代码与原始块、嵌套 `:::` 围栏 `div`、链接引用与脚注定义、跨行属性及智能标点。
- 类型化 AST 构建（`parse`）：13 种块节点与 25 种行内节点，松紧列表判定，章节自动嵌套与标题唯一 ID 生成，UTF-16 行列偏移（`line:col:offset`）记录及告警回调。
- HTML5 渲染（`render_html` / `to_html`）：显式栈迭代实现，深层嵌套不依赖宿主递归调用栈；支持源码位置属性（`data-startpos` / `data-endpos`）和文末脚注回跳列表。
- AST 过滤、格式化与互转：提供非递归 `Filter` 节点改写接口（`apply_filter`）、支持列宽折行的 Djot 源码输出（`render_djot`）、缩进及 JSON AST 导出（`render_ast` / `render_ast_json`），以及 Pandoc JSON AST（`pandoc-api-version: [1, 23]`）双向转换（`to_pandoc_json` / `from_pandoc_json`）。
- 测试基线：包含上游 `jgm/djot.js` `v0.3.2` 目录下 25 个功能 `.test` 文件的全部 317 条规范用例、20 组反回溯深层嵌套用例及 CJK/Emoji 代理对测试，共 344 项测试。

与 Markdown 相比，Djot 有几处语法行为经常容易混用：`_emph_` 固定渲染 `<em>`，`*strong*` 固定渲染 `<strong>`，词内加粗或斜体需写成 `词{*内*}`；块属性独占一行写在目标块上方，行内属性紧贴词尾或元素后方（行首孤立的 `{.a} text` 不会挂到后面的词上，而是触发 `Ignoring unattached attribute` 告警）；表格分隔行必须紧贴 `|`（如 `|:---|---:|`），写成 `| --- |` 会当作含长破折号的普通单元格，表格标题需在表下方空一行写 `^ 标题`；公式写作 `` $`E = mc^2` `` 和 `` $$`x^2` ``，末尾不加 `$`。

这是内存文本转换库，接口接收并返回 `String`，不包含文件读写或网络传输。与上游 `djot.js` 一致，`render_html` 会原样输出 `=html` 原始片段与链接地址，不做 HTML / XSS 清洗；处理外部不可信输入时应先通过 `Filter` 过滤原始块与危险协议（见 `examples/ssg_outline`），或在下游接入 HTML 清洗工具。

与 JS 原版相比有两处裁剪：不提供基于 JS `Function(...)` 动态加载外部过滤脚本的机制，统一使用编译期类型化的 `@filter.Filter`；`render_html` 暂未暴露按标签名覆盖渲染的 `overrides` 回调表。另外在 Pandoc 互转中，由于 Pandoc AST `1.23` 没有独立 `Mark` 节点，`{=高亮=}` 导出为 `Span.mark`、导回时还原为 `[高亮]{.mark}`；Pandoc `Underline` 导入为 `[...]{.underline}`；含多块级内容的复杂 Pandoc 表格单元格导入 Djot 管道表格时会替换为 `((content omitted))`。

## 环境与安装

验证工具链：`moonc v1.0.0-rc2+ca74ebe6d`，`moon 0.1.20261207`，`moonrun 0.1.20261207`（CI 固定安装 `1.0.0-rc2+ca74ebe6d`）。JS 目标需要 Node.js，native 目标需要本机 C 编译器。

在 MoonBit 项目中添加依赖：

```sh
moon add KonnyakuMatcha/moon_djot
```

在调用方的 `moon.pkg` 中导入：

```text
import {
  "KonnyakuMatcha/moon_djot" @djot,
  "KonnyakuMatcha/moon_djot/ast" @ast,
  "KonnyakuMatcha/moon_djot/filter" @filter,
}
```

## 快速使用

下面的测试块由 `moon test` 自动检查：

```mbt check
///|
test "basic usage" {
  let src = "{#sec1}\n# 标题\n\n你好 *MoonBit*，公式 $`a + b` 与 [标签]{.tag}。\n"
  let doc = @moon_djot.parse(src)

  let html = @moon_djot.render_html(doc)
  assert_eq(
    html, "<section id=\"sec1\">\n<h1>标题</h1>\n<p>你好 <strong>MoonBit</strong>，公式 <span class=\"math inline\">\\(a + b\\)</span> 与 <span class=\"tag\">标签</span>。</p>\n</section>\n",
  )

  let formatted = @moon_djot.render_djot(doc, wrap_width=72)
  assert_eq(@moon_djot.to_html(formatted), html)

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

仓库内带有一个命令行入口 `cmd/main`，支持 `--to html|astpretty|ast|events|djot|pandoc` 和 `--from djot|pandoc`：

```sh
moon run cmd/main -- --demo
moon run cmd/main -- -t html -e "# Hello\n\n*Djot* in MoonBit."
moon run cmd/main -- -t astpretty -p -e " - a\n - b\n"
moon run cmd/main -- -t pandoc --compact -e "Hello $`x^2`!"
moon run cmd/main -- -t djot -w 40 -e "A long paragraph that will be wrapped cleanly at column forty."
```

## 同一输入的四种输出

输入 Djot：

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

HTML 输出（`to_html`，标题自动归入 `<section>`，`#note` 上移到外层 `<section>`）：

```html
<section id="note">
<h1>简介</h1>
<p>支持 <strong>加粗</strong>、<span class="math inline">\(x^2\)</span> 与 <a href="https://djot.net" class="ext">链接</a>。</p>
</section>
```

缩进 AST 输出（`render_ast`）：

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

Djot 格式化输出（`render_djot`）：

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

Pandoc JSON AST v1.23 输出（`to_pandoc_json(compact=true)`）：

```json
{"pandoc-api-version":[1,23],"meta":{},"blocks":[{"t":"Div","c":[["note",["section"],[]],[{"t":"Header","c":[1,["",[],[]],[{"t":"Str","c":"简介"}]]},{"t":"Para","c":[{"t":"Str","c":"支持"},{"t":"Space"},{"t":"Strong","c":[{"t":"Str","c":"加粗"}]},{"t":"Str","c":"、"},{"t":"Math","c":[{"t":"InlineMath"},"x^2"]},{"t":"Space"},{"t":"Str","c":"与"},{"t":"Space"},{"t":"Link","c":[["",["ext"],[]],[{"t":"Str","c":"链接"}],["https://djot.net",""]]},{"t":"Str","c":"。"}]}]]}]}
```

## 下游示例

| 示例包 | 内容 | 检查结果 |
| --- | --- | --- |
| `examples/ssg_outline` | 提取章节标题与 ID 生成目录，剔除 `javascript:` 链接并渲染 HTML5 | 提取两级章节 ID（`guide`、`安装与编译`），剥离危险链接并保留尾注 |
| `examples/lint_format` | 收集解析期孤立属性与渲染期未定义引用告警，修复后按 52 列折行重排 | 捕获 2 条分阶段告警，修复后零告警且二次格式化逐字节幂等 |
| `examples/pandoc_bridge` | 用 `Filter` 把 `:rocket:` 展开为 `🚀`，经 Pandoc JSON v1.23 导出再导回渲染 | 校验 `pandoc-api-version: [1,23]`，保留表格标题与 `Span.mark` |

```sh
moon run examples/ssg_outline --target wasm-gc --deny-warn
moon run examples/lint_format --target wasm-gc --deny-warn
moon run examples/pandoc_bridge --target wasm-gc --deny-warn
```

三个示例只依赖公开接口，不调用包内私有辅助函数，运行时对输出做断言。

## 主要接口与项目结构

| 用途 | 接口 |
| --- | --- |
| 事件流扫描与调试 | `parse_events`、`render_events` |
| 构建 AST | `parse`、`parse_from_events` |
| HTML5 渲染 | `render_html`、`to_html` |
| AST 文本与 JSON 导出 | `render_ast`、`render_ast_json` |
| Djot 源码格式化 | `render_djot` |
| AST 遍历与改写 | `apply_filter`、`apply_filters` |
| Pandoc JSON v1.23 互转 | `to_pandoc`、`to_pandoc_json`、`from_pandoc`、`from_pandoc_json` |

完整公开签名见 [pkg.generated.mbti](pkg.generated.mbti)，解析阶段与内部约束见 [ARCHITECTURE.md](ARCHITECTURE.md)。

```text
moon_djot/
  ast/                  # Doc / Block / Inline 类型定义、保序属性与 UTF-16 辅助函数
  attr/                 # 14 状态属性扫描器（#id .class k="v" %comment%）
  inline/               # opener 栈行内解析器与未闭合属性回退重扫
  block/                # 流式块级事件解析器
  parser/               # 事件流归约为 AST、章节折叠、ID 生成与 AST 序列化
  html/                 # 显式栈 HTML5 渲染器
  renderer/             # 带列宽折行的 Djot 格式化器
  filter/               # 非递归 AST 过滤器
  pandoc/               # Pandoc JSON AST v1.23 导入与导出
  cmd/main/             # 命令行转换工具
  examples/             # 三个公开 API 示例包与示例文档
```

## 验证与基准

```sh
moon info
moon fmt --check
moon check --target all --deny-warn
moon test --target all --deny-warn
moon bench --target native
```

上述检查和测试在 GitHub Actions（Ubuntu / macOS / Windows）中自动执行。`bench_test.mbt` 包含常规多节文档解析渲染、格式化与 Pandoc 导出，以及 1,000 组未闭合交错定界符线性扫描三项基准，用于观察本地改动前后的性能回归。

## 许可证

本项目采用 [MIT](LICENSE) 许可证。语法设计、两阶段事件解析结构及 `spec_conformance_test.mbt` 中的规范测试源自 John MacFarlane 的 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`，MIT License）。
