///|
/// 下游工作流 1：静态文档站点的目录（TOC）提取、安全协议过滤与自定义 HTML5 节点渲染。
/// 仅调用公开接口并对关键输出执行断言。
fn assert_cond(ok : Bool, msg : String) -> Unit {
  if !ok {
    abort("example assertion failed: " + msg)
  }
}

///|
fn main {
  let source =
    #|{#guide}
    #|# 快速上手
    #|
    #|欢迎使用 *moon_djot*[^1]。支持行内公式 $`E = mc^2` 与 [外部文档](https://djot.net){.ext}。
    #|
    #|恶意链接示例：[点击这里](javascript:alert(1)) 会被自定义 Filter 拦截降级。
    #|
    #|## 安装与编译
    #|
    #|::: tip
    #|纯 MoonBit 实现，无外部依赖。
    #|:::
    #|
    #|[^1]: 由 John MacFarlane 设计的确定性轻量标记语言。
    #|

  let doc = @djot.parse(source)

  // 1. 提取章节标题目录（level, auto/explicit section id, plain title）
  let toc : Array[(Int32, String, String)] = []
  let mut pending_sec_id = ""
  let toc_collector = @filter.Filter::new(block_enter=fn(b) {
    match b {
      @ast.Block::Section(meta~, ..) => {
        let merged = @ast.merge_auto_and_explicit(
          meta.auto_attributes,
          meta.attributes,
        )
        pending_sec_id = merged.get("id").unwrap_or("")
        @filter.Keep
      }
      @ast.Block::Heading(level~, children~, ..) => {
        toc.push((level, pending_sec_id, @ast.inlines_to_plain_text(children)))
        @filter.Keep
      }
      _ => @filter.Keep
    }
  })

  // 2. 拦截不可信链接（禁止 javascript: 等危险伪协议）
  let safe_link_filter = @filter.Filter::new(inline_exit=fn(i) {
    match i {
      @ast.Inline::Link(children~, destination=Some(dest), meta~, ..) =>
        if dest.has_prefix("javascript:") {
          @filter.Replace(@ast.Inline::Span(children~, meta~))
        } else {
          @filter.Keep
        }
      _ => @filter.Keep
    }
  })

  @djot.apply_filters(doc, [toc_collector, safe_link_filter])

  // 3. 使用 HTMLOverrides 将围栏容器渲染为带 role="note" 的语义化 <aside>
  let overrides = @html.HTMLOverrides::new(block=fn(b, ctx) {
    match b {
      @ast.Block::Div(children~, meta~) =>
        Some(
          ctx.render_open_tag("aside", meta, extra_attrs=[
            ("class", "callout"),
            ("role", "note"),
          ]) +
          "\n" +
          ctx.render_blocks(children) +
          "</aside>\n",
        )
      _ => None
    }
  })
  let html = @djot.render_html(doc, overrides~)

  assert_cond(toc.length() == 2, "expected 2 headings in TOC")
  assert_cond(
    toc[0] == (1, "guide", "快速上手"),
    "expected H1 section id=guide",
  )
  assert_cond(
    toc[1] == (2, "安装与编译", "安装与编译"),
    "expected H2 auto id=安装与编译",
  )
  assert_cond(
    !html.contains("javascript:"),
    "unsafe javascript: scheme must be stripped",
  )
  assert_cond(
    html.contains("<section id=\"guide\">") &&
    html.contains("<aside class=\"callout tip\" role=\"note\">") &&
    html.contains("role=\"doc-endnotes\""),
    "expected section, custom aside callout override, and endnotes in HTML5 output",
  )

  println(
    "ssg_outline OK: headings=\{toc.length()}, root_id=\{toc[0].1}, html_bytes=\{html.length()}",
  )
}
