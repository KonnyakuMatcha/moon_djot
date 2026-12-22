///|
test "facade end-to-end conversion pipeline" {
  assert_eq(@moon_djot.version(), "0.3.2")
  let sample = "{#intro}\n# MoonBit Djot\n\nSupports *strong*, _emph_, {=highlight=}, $`E = mc^2`, and [spans]{.tag}.\n"
  let html = @moon_djot.to_html(sample)
  assert_eq(
    html, "<section id=\"intro\">\n<h1>MoonBit Djot</h1>\n<p>Supports <strong>strong</strong>, <em>emph</em>, <mark>highlight</mark>, <span class=\"math inline\">\\(E = mc^2\\)</span>, and <span class=\"tag\">spans</span>.</p>\n</section>\n",
  )
  let doc = @moon_djot.parse(sample)
  assert_eq(@moon_djot.render_djot(doc), sample)
  let ev_text = @moon_djot.render_events(@moon_djot.parse_events("hi"))
  assert_true(ev_text.contains("annot: \"+para\""))
}

///|
test "facade to_html with custom HTMLOverrides" {
  let overrides = @html.HTMLOverrides::new(inline=fn(node, ctx) {
    match node {
      @ast.Inline::Mark(children~, ..) =>
        Some("<mark class=\"hl\">" + ctx.render_inlines(children) + "</mark>")
      _ => None
    }
  })
  assert_eq(
    @moon_djot.to_html("Hello {=MoonBit=}!", overrides~),
    "<p>Hello <mark class=\"hl\">MoonBit</mark>!</p>\n",
  )
}

///|
test "facade extract_toc, from_ast_json, and sanitize" {
  let src =
    #|{#custom-top}
    #|# 第一章
    #|
    #|## 小节 *A*
    #|
    #|[安全](https://djot.net) 与 [危险](javascript:void(0)){onclick="bad()"}
    #|
  let doc = @moon_djot.parse(src, source_positions=true)
  let toc = @moon_djot.extract_toc(doc)
  assert_eq(toc.length(), 2)
  assert_eq(toc[0].level, 1)
  assert_eq(toc[0].id, "custom-top")
  assert_eq(toc[0].text, "第一章")
  assert_eq(toc[1].level, 2)
  assert_eq(toc[1].id, "小节-A")
  assert_eq(toc[1].text, "小节 A")

  let ast_json = @moon_djot.render_ast_json(doc, compact=true)
  let roundtripped = match @moon_djot.from_ast_json(ast_json) {
    Ok(d) => d
    Err(e) => abort(e)
  }
  assert_eq(roundtripped, doc)

  @moon_djot.sanitize(roundtripped)
  let safe_html = @moon_djot.render_html(roundtripped)
  assert_true(!safe_html.contains("javascript:"))
  assert_true(!safe_html.contains("onclick"))
  assert_true(safe_html.contains(">危险</span>"))
}
