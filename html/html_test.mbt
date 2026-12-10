///|
fn to_html(s : String) -> String {
  @html.render_html(@parser.parse(s))
}

///|
test "html spec: paragraphs, auto section ids, inline images, CRLF divs" {
  assert_eq(
    to_html("hi there\nfriend\n\nnew para"),
    "<p>hi there\nfriend</p>\n<p>new para</p>\n",
  )

  let readme = "# djot.js\n\nA library and command-line tool for parsing and\nrendering the light markup format [djot](https://djot.net)."
  assert_eq(
    to_html(readme),
    "<section id=\"djot-js\">\n<h1>djot.js</h1>\n<p>A library and command-line tool for parsing and\nrendering the light markup format <a href=\"https://djot.net\">djot</a>.</p>\n</section>\n",
  )

  assert_eq(
    to_html("hello ![alt](img.png) world"),
    "<p>hello <img alt=\"alt\" src=\"img.png\"> world</p>\n",
  )

  let expected_div = "<div>\n<p>hello</p>\n</div>\n<p>after</p>\n"
  assert_eq(to_html(":::\r\nhello\r\n:::\r\nafter\r\n"), expected_div)
  assert_eq(to_html(":::\nhello\n:::\nafter\n"), expected_div)
}

///|
test "html spec: paragraphs in tight lists with nested quotes and divs" {
  assert_eq(
    to_html("- > a\n  >\n  > b\n- c\n"),
    "<ul>\n<li>\n<blockquote>\n<p>a</p>\n<p>b</p>\n</blockquote>\n</li>\n<li>\nc\n</li>\n</ul>\n",
  )
  assert_eq(
    to_html("- ::: d\n  a\n  :::\n"),
    "<ul>\n<li>\n<div class=\"d\">\n<p>a</p>\n</div>\n</li>\n</ul>\n",
  )
  assert_eq(
    to_html("- > a\n  >\n  > - b\n  > - c\n- d\n"),
    "<ul>\n<li>\n<blockquote>\n<p>a</p>\n<ul>\n<li>\nb\n</li>\n<li>\nc\n</li>\n</ul>\n</blockquote>\n</li>\n<li>\nd\n</li>\n</ul>\n",
  )
  assert_eq(
    to_html("- > a\n  >\n  > b\n\n- c\n"),
    "<ul>\n<li>\n<blockquote>\n<p>a</p>\n<p>b</p>\n</blockquote>\n</li>\n<li>\n<p>c</p>\n</li>\n</ul>\n",
  )
}

///|
test "html spec: 5000-level deep nesting stack safety" {
  let depth = 5000
  let q_in = StringBuilder()
  let q_open = StringBuilder()
  let q_close = StringBuilder()
  for _i = 0; _i < depth; _i = _i + 1 {
    q_in.write_string("> ")
    q_open.write_string("<blockquote>\n")
    q_close.write_string("</blockquote>\n")
  }
  q_in.write_string("a\n")
  assert_eq(
    to_html(q_in.to_string()),
    q_open.to_string() + "<p>a</p>\n" + q_close.to_string(),
  )

  let em_in = StringBuilder()
  let em_open = StringBuilder()
  let em_close = StringBuilder()
  for _i = 0; _i < depth; _i = _i + 1 {
    em_in.write_char('_')
    em_open.write_string("<em>")
    em_close.write_string("</em>")
  }
  em_in.write_char('a')
  for _i = 0; _i < depth; _i = _i + 1 {
    em_in.write_char('_')
  }
  em_in.write_char('\n')
  assert_eq(
    to_html(em_in.to_string()),
    "<p>" + em_open.to_string() + "a" + em_close.to_string() + "</p>\n",
  )
}
