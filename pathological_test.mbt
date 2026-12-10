///|
fn repeat_str(s : String, count : Int32) -> String {
  let buf = StringBuilder()
  for _i = 0; _i < count; _i = _i + 1 {
    buf.write_string(s)
  }
  buf.to_string()
}

///|
test "pathological spec: linear-time non-backtracking delimiter and bracket stress" {
  let n = 150
  let deeply_nested_lists = StringBuilder()
  for i = 0; i < n; i = i + 1 {
    deeply_nested_lists.write_string(repeat_str(" ", i + 1))
    deeply_nested_lists.write_string("* a\n")
  }
  let backticks = StringBuilder()
  for i = 0; i < 3 * n; i = i + 1 {
    backticks.write_char('e')
    backticks.write_string(repeat_str("`", i + 1))
  }

  let cases : Array[String] = [
    repeat_str("_a *a ", 20 * n) + "b" + repeat_str(" a* a_", 20 * n),
    repeat_str("a_ ", 30 * n),
    repeat_str("_a ", 30 * n),
    repeat_str("a]", 30 * n),
    repeat_str("[a", 30 * n),
    repeat_str("*a_ ", 30 * n),
    repeat_str("*a ", 15 * n) + repeat_str("_a*_ ", 15 * n),
    "a**b" + repeat_str("8* ", 30 * n),
    repeat_str("[ a_", 30 * n),
    repeat_str("[ (](", 40 * n),
    repeat_str("[", 30 * n) + "a" + repeat_str("]", 30 * n),
    repeat_str("> ", 20 * n) + "a",
    deeply_nested_lists.to_string(),
    backticks.to_string(),
    repeat_str("[a](<b", 20 * n),
    repeat_str("a{#id k=", 20 * n),
    repeat_str("[label](blah  ", 20 * n),
    repeat_str("[label)](foo ", 20 * n),
    repeat_str("[label](foo (bar (baz)) ", 20 * n),
    repeat_str("[^", 80 * n),
  ]

  for src in cases {
    let doc = @moon_djot.parse(src)
    let html = @moon_djot.render_html(doc)
    assert_true(html.length() > 0)
  }
}

///|
test "pathological spec: prototype-colliding reference, footnote, and heading labels" {
  let bad_labels = ["constructor", "toString", "hasOwnProperty", "__proto__"]
  for label in bad_labels {
    assert_eq(
      @moon_djot.to_html("hi[^\{label}]\n"),
      @moon_djot.to_html("hi[^zzz]\n"),
    )
    assert_eq(
      @moon_djot.to_html("[x][\{label}]\n"),
      @moon_djot.to_html("[x][zzz]\n"),
    )
    assert_eq(
      @moon_djot.to_html("[x][\{label}]\n\n[\{label}]: /url\n"),
      "<p><a href=\"/url\">x</a></p>\n",
    )
    assert_eq(
      @moon_djot.to_html("hi[^\{label}]\n\n[^\{label}]: note\n"),
      @moon_djot.to_html("hi[^zzz]\n\n[^zzz]: note\n"),
    )
  }
  assert_eq(
    @moon_djot.to_html("# constructor\n"),
    "<section id=\"constructor\">\n<h1>constructor</h1>\n</section>\n",
  )
}

///|
test "unicode and cjk parity: emoji surrogate pairs, HTML escaping, slugs, and multi-format roundtrip" {
  let src = "# 🚀 中文标题 & <Emoji>\n\n正文含 😀 表情、`a < b`、[高亮标签]{#tag .badge title=\"🚀 & \\\"ok\\\"\"} 与引用 [🚀 中文标题 & <Emoji>][]。\n"
  let doc = @moon_djot.parse(src)
  let html = @moon_djot.render_html(doc)
  assert_eq(
    html, "<section id=\"🚀-中文标题-Emoji\">\n<h1>🚀 中文标题 &amp; &lt;Emoji&gt;</h1>\n<p>正文含 😀 表情、<code>a &lt; b</code>、<span id=\"tag\" class=\"badge\" title=\"🚀 &amp; &quot;ok&quot;\">高亮标签</span> 与引用 <a href=\"#🚀-中文标题-Emoji\">🚀 中文标题 &amp; &lt;Emoji&gt;</a>。</p>\n</section>\n",
  )

  // Attribute after span with emoji & quotes
  let span_src = "[高亮 🚀]{#tag title=\"🚀 & \\\"ok\\\"\"}\n"
  assert_eq(
    @moon_djot.to_html(span_src),
    "<p><span id=\"tag\" title=\"🚀 &amp; &quot;ok&quot;\">高亮 🚀</span></p>\n",
  )

  // AST pretty print and JSON preserve emoji intact
  let ast_pretty = @moon_djot.render_ast(@moon_djot.parse(span_src))
  assert_true(ast_pretty.contains("text=\"高亮 🚀\""))
  assert_true(ast_pretty.contains("title=\"🚀 & \\\"ok\\\"\""))

  // Djot roundtrip preserves HTML semantics identically
  let roundtrip_dj = @moon_djot.render_djot(@moon_djot.parse(span_src))
  assert_eq(@moon_djot.to_html(roundtrip_dj), @moon_djot.to_html(span_src))

  // Pandoc JSON export & re-import preserves CJK and emoji text
  let pandoc_str = @moon_djot.to_pandoc_json(
    @moon_djot.parse("你好 *世界* 🚀\n"),
    compact=true,
  )
  match @moon_djot.from_pandoc_json(pandoc_str) {
    Ok(reimported) =>
      assert_eq(
        @moon_djot.render_html(reimported),
        "<p>你好 <strong>世界</strong> 🚀</p>\n",
      )
    Err(e) => fail(e)
  }
}
