# moon_djot

[![CI](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml/badge.svg)](https://github.com/KonnyakuMatcha/moon_djot/actions/workflows/ci.yml) · [Mooncakes 文档](https://mooncakes.io/docs/KonnyakuMatcha/moon_djot)

[Djot](https://djot.net) 轻量标记语言的纯 MoonBit 解析与转换库，移植自官方参考实现 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`）。零外部依赖，支持 `wasm-gc`、`wasm`、`js` 和 `native` 四个后端，已通过上游 `test/` 目录下全部 25 个功能 `.test` 文件共 317 条规范用例。

## 安装

验证工具链：`moonc v1.0.0-rc2+ca74ebe6d`（`moon 0.1.20261207`）。

```sh
moon add KonnyakuMatcha/moon_djot@0.3.0
```

在 `moon.pkg` 中按需导入：

```text
import {
  "KonnyakuMatcha/moon_djot" @djot,
  "KonnyakuMatcha/moon_djot/ast" @ast,
  "KonnyakuMatcha/moon_djot/filter" @filter,
}
```

## 快速开始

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

命令行工具 `cmd/main`（独立工作区模块 `cmd/`，不影响核心库零外部依赖）支持文件转换、目录批处理、格式检查与语法/断链 Lint：

```sh
moon run cmd/main -- examples/overview.dj -o overview.html
moon run cmd/main -- --sanitize examples/overview.dj -o safe.html
moon run cmd/main -- --out-dir dist -t html examples/overview.dj
moon run cmd/main -- --check -w 72 examples/overview.dj
moon run cmd/main -- --lint examples/overview.dj
moon run cmd/main -- -f djot -t ast --compact -e "# Hi"
```

## 输出对照

输入 Djot：

```text
{#note}
# 简介

支持 *加粗*、$`x^2` 与 [链接](https://djot.net){.ext}。
```

HTML（`to_html`）：

```html
<section id="note">
<h1>简介</h1>
<p>支持 <strong>加粗</strong>、<span class="math inline">\(x^2\)</span> 与 <a href="https://djot.net" class="ext">链接</a>。</p>
</section>
```

AST（`render_ast`）：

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

Pandoc JSON AST v1.23（`to_pandoc_json(compact=true)`）：

```json
{"pandoc-api-version":[1,23],"meta":{},"blocks":[{"t":"Div","c":[["note",["section"],[]],[{"t":"Header","c":[1,["",[],[]],[{"t":"Str","c":"简介"}]]},{"t":"Para","c":[{"t":"Str","c":"支持"},{"t":"Space"},{"t":"Strong","c":[{"t":"Str","c":"加粗"}]},{"t":"Str","c":"、"},{"t":"Math","c":[{"t":"InlineMath"},"x^2"]},{"t":"Space"},{"t":"Str","c":"与"},{"t":"Space"},{"t":"Link","c":[["",["ext"],[]],[{"t":"Str","c":"链接"}],["https://djot.net",""]]},{"t":"Str","c":"。"}]}]]}]}
```

## 示例与项目结构

仓库内提供三个仅调用公开 API 的示例程序：

```sh
moon run examples/ssg_outline --target wasm-gc   # 提取章节目录、过滤危险链接并输出 HTML5
moon run examples/lint_format --target wasm-gc   # 收集语法/断链告警并按固定列宽幂等格式化
moon run examples/pandoc_bridge --target wasm-gc # 自定义符号展开与 Pandoc JSON v1.23 往返转换
```

| 用途 | 接口 |
| --- | --- |
| 事件流扫描 | `parse_events`、`render_events` |
| 构建 AST | `parse`、`parse_from_events` |
| HTML5 渲染与节点覆盖 | `render_html`、`to_html`、`@html.HTMLOverrides` |
| 原生 AST 导出/导入与格式化 | `render_ast`、`render_ast_json`、`from_ast`、`from_ast_json`、`render_djot` |
| 目录提取、节点过滤与安全清洗 | `extract_toc`、`apply_filter`、`apply_filters`、`sanitize` |
| Pandoc JSON v1.23 互转 | `to_pandoc`、`to_pandoc_json`、`from_pandoc`、`from_pandoc_json` |

完整接口定义见 [pkg.generated.mbti](pkg.generated.mbti)，解析阶段说明见 [ARCHITECTURE.md](ARCHITECTURE.md)，版本变更记录见 [CHANGELOG.md](CHANGELOG.md)。

```text
moon_djot/
  ast/        # Doc / Block / Inline 类型定义与保序属性
  attr/       # 属性解析状态机（#id .class k="v" %comment%）
  inline/     # 无回溯行内解析器
  block/      # 流式块级事件解析器
  parser/     # 事件流归约为 AST、章节折叠与 AST 序列化
  html/       # 非递归 HTML5 渲染器与自定义节点覆盖（HTMLOverrides）
  renderer/   # 带列宽折行的 Djot 格式化器
  filter/     # 非递归 AST 过滤器
  pandoc/     # Pandoc JSON AST v1.23 导入与导出
  cmd/main/   # 独立 CLI 工作区模块（本地文件读写、--out-dir、--check/--write、--lint）
  examples/   # 独立示例工作区模块（ssg_outline、lint_format、pandoc_bridge）
```

## 与原版差异及限制

- 核心库（`KonnyakuMatcha/moon_djot`）仅处理内存 `String` 转换、零第三方依赖；本地文件读写与批量转换由独立工作区模块 `cmd/` 提供。
- 与上游 `djot.js` 一致，`render_html` 默认原样输出 `=html` 原始片段与链接目标；处理外部不可信输入时，可在渲染前调用 `@djot.sanitize(doc)`（或 CLI `--sanitize`）剥离原始 HTML、`on*` 事件属性与危险 URL 协议。
- 不支持动态加载外部 `.js` 过滤脚本，改为使用编译期类型化的 `@filter.Filter` 与 `@html.HTMLOverrides`。
- Pandoc `1.23` 互转中：`{=高亮=}` 导出为 `Span.mark`、导回为 `[高亮]{.mark}`；`Underline` 导入为 `[...]{.underline}`；含多块级内容的复杂 Pandoc 表格单元格导入管道表格时降级为 `((content omitted))`。

## 测试

```sh
moon fmt --check
moon check --target all --deny-warn
moon test --target all --deny-warn
moon bench --target native
```

## 许可证

[MIT](LICENSE)。语法设计与规范测试用例源自 John MacFarlane 的 [jgm/djot.js](https://github.com/jgm/djot.js)（`v0.3.2`，MIT License）。
