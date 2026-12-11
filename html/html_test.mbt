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

///|
test "html overrides: typed block and inline callbacks with default fallback" {
  let src =
    #|```mermaid
    #|A -> B
    #|```
    #|
    #|```mbt
    #|let x = 1 < 2
    #|```
    #|
    #|公式 $`x < y` 与图标 :check:。
    #|
  let doc = @parser.parse(src)
  let overrides = @html.HTMLOverrides::new(
    block=fn(b, ctx) {
      match b {
        @ast.Block::CodeBlock(lang=Some("mermaid"), text~, meta~) =>
          Some(
            ctx.render_open_tag("pre", meta, extra_attrs=[("class", "mermaid")]) +
            ctx.escape(text) +
            "</pre>\n",
          )
        _ => None
      }
    },
    inline=fn(i, ctx) {
      match i {
        @ast.Inline::InlineMath(text~, ..) =>
          Some(
            "<code class=\"katex-math\" data-expr=\"" +
            ctx.escape_attribute(text) +
            "\">" +
            ctx.escape(text) +
            "</code>",
          )
        @ast.Inline::Symb(symbol~, ..) =>
          Some("<i class=\"icon-" + ctx.escape_attribute(symbol) + "\"></i>")
        _ => None
      }
    },
  )
  let out = @html.render_html(
    doc,
    options=@html.HTMLRenderOptions::new(overrides~),
  )
  assert_eq(
    out,
    "<pre class=\"mermaid\">A -&gt; B\n</pre>\n" +
    "<pre><code class=\"language-mbt\">let x = 1 &lt; 2\n</code></pre>\n" +
    "<p>公式 <code class=\"katex-math\" data-expr=\"x &lt; y\">x &lt; y</code> 与图标 <i class=\"icon-check\"></i>。</p>\n",
  )
}

///|
test "html overrides: upstream tag-map lookup (block_tags and inline_tags)" {
  let doc = @parser.parse("# Title\n\n_hello_ *world*\n")
  let block_tags : Map[String, (@ast.Block, @html.HTMLRenderContext) -> String] = Map([
      (
        "heading",
        fn(b, ctx) {
          match b {
            @ast.Block::Heading(level~, children~, ..) =>
              "<h\{level} class=\"custom-h\">" +
              ctx.render_inlines(children) +
              "</h\{level}>\n"
            _ => ""
          }
        },
      ),
    ],
  )
  let inline_tags : Map[
    String,
    (@ast.Inline, @html.HTMLRenderContext) -> String,
  ] = Map([
    (
      "emph",
      fn(i, ctx) {
        match i {
          @ast.Inline::Emph(children~, ..) =>
            "<i>" + ctx.render_inlines(children) + "</i>"
          _ => ""
        }
      },
    ),
  ])
  let overrides = @html.HTMLOverrides::new(block_tags~, inline_tags~)
  let out = @html.render_html(
    doc,
    options=@html.HTMLRenderOptions::new(overrides~),
  )
  assert_eq(
    out, "<section id=\"Title\">\n<h1 class=\"custom-h\">Title</h1>\n<p><i>hello</i> <strong>world</strong></p>\n</section>\n",
  )
}

///|
test "html overrides: render_block_default, render_inline_default, footnotes, references, and doc wrapper" {
  let src =
    #|::: warning
    #|请查阅 [指南][ref_doc] 与 [断链][missing] 并留意说明[^fn1]。
    #|:::
    #|
    #|[ref_doc]: https://djot.net
    #|
    #|[^fn1]: 脚注内也支持 *强调*。
    #|
  let doc = @parser.parse(src)
  let warnings : Array[@ast.Warning] = []
  let overrides = @html.HTMLOverrides::new(
    doc=fn(d, ctx) {
      Some(
        "<article class=\"djot-body\">\n" +
        ctx.render_doc_default(d) +
        "</article>\n",
      )
    },
    block=fn(b, ctx) {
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
    },
    inline=fn(i, ctx) {
      match i {
        @ast.Inline::Link(destination~, reference~, children~, meta~) => {
          let mut extra = ctx.resolve_link_or_image_attrs(
            false, destination, reference, children, meta,
          )
          // 为成功解析的外部 https 链接自动补充 target="_blank"
          let mut is_ext = false
          for pair in extra {
            if pair.0 == "href" && pair.1.has_prefix("https://") {
              is_ext = true
            }
          }
          if is_ext {
            extra = extra + [("target", "_blank"), ("rel", "noopener")]
            Some(
              ctx.render_open_tag("a", meta, extra_attrs=extra) +
              ctx.render_inlines(children) +
              "</a>",
            )
          } else {
            Some(ctx.render_inline_default(i))
          }
        }
        @ast.Inline::Strong(..) =>
          Some(
            "<span class=\"strong-wrap\">" +
            ctx.render_inline_default(i) +
            "</span>",
          )
        _ => None
      }
    },
  )
  let out = @html.render_html(
    doc,
    options=@html.HTMLRenderOptions::new(
      warn=fn(w) { warnings.push(w) },
      overrides~,
    ),
  )
  assert_true(out.has_prefix("<article class=\"djot-body\">\n"))
  assert_true(out.has_suffix("</article>\n"))
  assert_true(out.contains("<aside role=\"note\" class=\"warning\">"))
  assert_true(
    out.contains(
      "<a href=\"https://djot.net\" target=\"_blank\" rel=\"noopener\">指南</a>",
    ),
  )
  assert_true(out.contains("<a>断链</a>"))
  assert_true(warnings.length() >= 1 && warnings[0].message.contains("missing"))
  // 校验在自定义 Div override 内部渲染的脚注仍然触发了顶层尾注区域，且脚注内部的 Strong 也应用了 override
  assert_true(out.contains("role=\"doc-endnotes\""))
  assert_true(
    out.contains("<span class=\"strong-wrap\"><strong>强调</strong></span>"),
  )
}

///|
test "html overrides: 3000-level deep nesting stays stack-safe with overrides active" {
  let depth = 3000
  let q_in = StringBuilder()
  for _i = 0; _i < depth; _i = _i + 1 {
    q_in.write_string("> ")
  }
  q_in.write_string("*ok*\n")
  let overrides = @html.HTMLOverrides::new(inline=fn(i, _ctx) {
    match i {
      @ast.Inline::Strong(..) => Some("<b>ok</b>")
      _ => None
    }
  })
  let out = @html.render_html(
    @parser.parse(q_in.to_string()),
    options=@html.HTMLRenderOptions::new(overrides~),
  )
  assert_true(out.contains("<p><b>ok</b></p>"))
}
