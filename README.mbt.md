# moon_djot

[![CI](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml/badge.svg)](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml)
[![Mooncakes](https://img.shields.io/badge/mooncakes-v0.4.1-blue)](https://mooncakes.io/docs/KonnyakuMatcha/moon_djot)
[![Playground](https://img.shields.io/badge/playground-live-orange)](https://konnyakumatcha.github.io/moon_djot/)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

[Djot](https://djot.net) 轻量标记语言的纯 MoonBit 解析与转换库，移植自 John MacFarlane（CommonMark 与 Pandoc 作者）的官方参考实现 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`）。

相比传统 Markdown，Djot 采用无回溯的线性定界规则，原生内置块级与行内属性（`{#id .class k="v"}`）、围栏容器（`::: tip`）、带标题表格、任务与定义列表、数学公式、批注标记及自动 `<section>` 章节嵌套。核心库零第三方依赖，支持 `wasm-gc`、`wasm`、`js` 和 `native` 四个后端，通过上游全部 25 个 `.test` 文件共 317 条规范测试（总计 361 项测试），并提供纯 MoonBit 编译的[浏览器在线工作台](https://konnyakumatcha.github.io/moon_djot/)。

## 安装

验证工具链：`moonc v1.0.0-rc3+59b6157b9`（`moon 0.1.20261218`）。

```sh
moon add KonnyakuMatcha/moon_djot@0.4.1
```

在 `moon.pkg` 中按需导入：

```text
import {
  "KonnyakuMatcha/moon_djot",
  "KonnyakuMatcha/moon_djot/ast",
  "KonnyakuMatcha/moon_djot/filter",
  "KonnyakuMatcha/moon_djot/html",
}
```

## 快速开始

### 解析、目录提取与格式化

```mbt check
///|
test "parse, extract toc, and format" {
  let src = "{#intro}\n# 快速上手\n\n支持 *加粗*、公式 $`a + b` 与 [标签]{.tag}。\n"
  let doc = @moon_djot.parse(src)

  // 提取章节目录（自动合并显式 #id 与标题生成的锚点）
  let toc = @moon_djot.extract_toc(doc)
  assert_eq(toc[0].id, "intro")
  assert_eq(toc[0].text, "快速上手")

  // 渲染 HTML5 并校验往返格式化语义一致
  let html = @moon_djot.render_html(doc)
  assert_eq(
    html, "<section id=\"intro\">\n<h1>快速上手</h1>\n<p>支持 <strong>加粗</strong>、公式 <span class=\"math inline\">\\(a + b\\)</span> 与 <span class=\"tag\">标签</span>。</p>\n</section>\n",
  )
  let formatted = @moon_djot.render_djot(doc, wrap_width=72)
  assert_eq(@moon_djot.to_html(formatted), html)
}
```

### 安全清洗与自定义节点渲染

处理外部不可信输入时可先调用 `sanitize` 剥离原始 HTML、`on*` 事件属性和危险链接协议，并可通过 `HTMLOverrides` 定制特定节点的 HTML 输出：

```mbt check
///|
test "sanitize untrusted input and override node html" {
  let untrusted =
    #|::: tip
    #|点击 [外链](javascript:alert(1)){onclick="bad()"} 或查看 {=重点=}。
    #|:::
    #|
  let doc = @moon_djot.parse(untrusted)
  @moon_djot.sanitize(doc)

  let overrides = @html.HTMLOverrides::new(block=fn(b, ctx) {
    match b {
      @ast.Block::Div(children~, meta~) =>
        Some(
          ctx.render_open_tag("aside", meta, extra_attrs=[("role", "note")]) +
          "\n" +
          ctx.render_blocks(children) +
          "</aside>\n",
        )
      _ => None
    }
  })
  let html = @moon_djot.render_html(doc, overrides~)
  assert_eq(
    html, "<aside role=\"note\" class=\"tip\">\n<p>点击 <span>外链</span> 或查看 <mark>重点</mark>。</p>\n</aside>\n",
  )
}
```

## 命令行工具

仓库通过 `moon.work` 提供独立的命令行模块 `cmd/main`，支持 `--from djot|ast|pandoc` 与 `--to html|astpretty|ast|events|djot|pandoc|toc|plain|chunks`：

```sh
moon run cmd/main -- examples/overview.dj -o overview.html                    # 转换单个文件
moon run cmd/main -- --frontmatter -t toc examples/handbook.dj                # 剥离头部元数据并输出嵌套 <nav> 目录 HTML
moon run cmd/main -- --frontmatter -t chunks examples/handbook.dj             # 按章节树导出带路径面包屑的 RAG JSON 切片
moon run cmd/main -- --sanitize examples/overview.dj -o safe.html             # 清洗不可信 HTML/属性/协议后输出
moon run cmd/main -- --out-dir dist -t html examples/overview.dj examples/handbook.dj
moon run cmd/main -- --check -w 72 examples/overview.dj                       # 检查是否已按规范折行（CI 非零退出）
moon run cmd/main -- --lint examples/overview.dj examples/handbook.dj         # 检查未挂载属性与未定义引用断链
```

## 同一输入的输出对照

输入 Djot：

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

HTML5 输出（`to_html`）：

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

Pandoc JSON AST v1.23 输出（`to_pandoc_json`）：

```json
{
  "pandoc-api-version": [1, 23],
  "meta": {},
  "blocks": [
    {
      "t": "Div",
      "c": [
        ["note", ["section"], []],
        [
          {"t": "Header", "c": [1, ["", [], []], [{"t": "Str", "c": "简介"}]]},
          {"t": "Para", "c": [
            {"t": "Str", "c": "支持"}, {"t": "Space"},
            {"t": "Strong", "c": [{"t": "Str", "c": "加粗"}]},
            {"t": "Str", "c": "、"},
            {"t": "Math", "c": [{"t": "InlineMath"}, "x^2"]},
            {"t": "Space"}, {"t": "Str", "c": "与"}, {"t": "Space"},
            {"t": "Link", "c": [["", ["ext"], []], [{"t": "Str", "c": "链接"}], ["https://djot.net", ""]]},
            {"t": "Str", "c": "。"}
          ]}
        ]
      ]
    }
  ]
}
```

## 主要接口

| 用途 | 公开接口 |
| --- | --- |
| 事件流扫描 | `parse_events`、`render_events` |
| 构建 AST 与 Frontmatter 解析 | `parse`、`parse_from_events`、`extract_frontmatter`、`parse_with_frontmatter` |
| HTML5 渲染与节点覆盖 | `render_html`、`to_html`、`render_toc_html`、`@html.HTMLOverrides`、`@html.HTMLRenderContext` |
| 原生 AST 序列化与反序列化 | `render_ast`、`render_ast_json`、`from_ast`、`from_ast_json` |
| Djot 规范化折行输出 | `render_djot` |
| 目录、RAG 切片、纯文本与资源提取 | `extract_toc`、`extract_chunks`、`to_plain_text`、`collect_assets` |
| AST 过滤与安全清洗 | `apply_filter`、`apply_filters`、`sanitize`、`@filter.sanitize_doc` |
| Pandoc JSON v1.23 互转 | `to_pandoc`、`to_pandoc_json`、`from_pandoc`、`from_pandoc_json` |

完整函数签名见 [pkg.generated.mbti](pkg.generated.mbti)，解析阶段说明见 [ARCHITECTURE.md](ARCHITECTURE.md)，版本变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## 目录结构与独立示例

```text
moon_djot/
  ast/        # Doc / Block / Inline 类型、Frontmatter、目录与 RAG 章节切片提取
  attr/       # 14 状态属性扫描器（#id .class k="v" %comment%）
  inline/     # opener 栈无回溯行内解析器
  block/      # 流式块级容器事件解析器
  parser/     # 事件流归约为 AST、章节折叠与原生 JSON AST 读写
  html/       # 显式栈 HTML5 渲染器、目录 <nav> 渲染与 HTMLOverrides 节点覆盖
  renderer/   # 带列宽折行的 Djot 源码格式化器
  filter/     # 非递归 AST 遍历器与 HTML/XSS 安全清洗器
  pandoc/     # Pandoc JSON AST v1.23 双向转换器
  cmd/        # 独立 CLI 工作区模块（文件转换、--frontmatter、--check/--write、--lint）
  examples/   # 独立下游示例工作区模块
  playground/ # 纯 MoonBit 编译到浏览器的在线交互式工作台（GitHub Pages）
```

运行四个下游工作流示例（均只调用公开接口并内置断言）：

```sh
moon run examples/ssg_outline --target wasm-gc   # 目录提取、XSS 清洗、自定义 <aside> 覆盖渲染
moon run examples/lint_format --target wasm-gc   # 解析期与渲染期双阶段告警收集、52 列幂等折行
moon run examples/pandoc_bridge --target wasm-gc # 自定义符号展开与 Pandoc JSON v1.23 往返校验
moon run examples/rag_kb --target wasm-gc        # Frontmatter 行号对齐解析、目录渲染、RAG 切片与资源盘点
bash playground/build.sh                         # 本地构建静态在线工作台到 playground/dist/
```

## 与原版差异及边界

- 核心库（`KonnyakuMatcha/moon_djot`）只做内存 `String` 转换、零第三方依赖；本地文件读写与批量处理集中在独立工作区模块 `cmd/`。
- 与上游 `djot.js` 一致，`render_html` 默认原样输出 `=html` 原始片段与链接目标；渲染外部不可信输入前请调用 `sanitize`（或 CLI `--sanitize`）。
- 不支持运行时动态加载外部 `.js` 脚本过滤文件，改为使用编译期类型化的 `@filter.Filter` 与 `@html.HTMLOverrides`。
- Pandoc `1.23` 互转中：`{=高亮=}` 导出为 `Span.mark`、导回为 `[高亮]{.mark}`；`Underline` 导入为 `[...]{.underline}`；含多块级内容的复杂 Pandoc 表格单元格导入管道表格时降级为 `((content omitted))`。

## 开发与测试

```sh
moon fmt --check
moon check --target all --deny-warn
moon test --target all --deny-warn
moon bench --target native
```

## 许可证

[MIT](LICENSE)。语法设计与规范测试用例源自 John MacFarlane 的 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`，MIT License）。
