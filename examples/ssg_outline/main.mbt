///|
/// 下游工作流 1：静态文档站点的目录（TOC）提取、内置 XSS 安全清洗与自定义 HTML5 节点渲染。
/// 仅调用公开接口并对关键输出执行断言。
fn assert_cond(ok : Bool, msg : String) -> Unit {
  if !ok {
    abort("example assertion failed: " + msg)
  }
}

///|
fn main {
  let source =
    #|{#guide onclick="evil()"}
    #|# 快速上手
    #|
    #|欢迎使用 *moon_djot*[^1]。支持行内公式 $`E = mc^2` 与 [外部文档](https://djot.net){.ext}。
    #|
    #|恶意片段 `<script>alert(1)</script>`{=html} 与链接 [点击这里](javascript:alert(1)) 会被内置 sanitize 清洗。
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

  // 1. 直接提取章节标题目录（level, id, plain title）
  let toc = @djot.extract_toc(doc)

  // 2. 内置 HTML/XSS 安全清洗（剥离 =html、on* 事件属性与危险伪协议）
  @djot.sanitize(doc)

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
    toc[0].level == 1 && toc[0].id == "guide" && toc[0].text == "快速上手",
    "expected H1 section id=guide",
  )
  assert_cond(
    toc[1].level == 2 &&
    toc[1].id == "安装与编译" &&
    toc[1].text == "安装与编译",
    "expected H2 auto id=安装与编译",
  )
  assert_cond(
    !html.contains("javascript:") &&
    !html.contains("<script") &&
    !html.contains("onclick"),
    "unsafe raw HTML, event handler, and javascript: scheme must be stripped",
  )
  assert_cond(
    html.contains("<section id=\"guide\">") &&
    html.contains("<aside class=\"callout tip\" role=\"note\">") &&
    html.contains("role=\"doc-endnotes\""),
    "expected section, custom aside callout override, and endnotes in HTML5 output",
  )

  println(
    "ssg_outline OK: headings=\{toc.length()}, root_id=\{toc[0].id}, html_bytes=\{html.length()}",
  )
}
