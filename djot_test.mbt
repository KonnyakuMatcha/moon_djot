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
