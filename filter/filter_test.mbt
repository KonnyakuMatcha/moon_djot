///|
fn to_ascii_upper(s : String) -> String {
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c >= 97 && c <= 122 {
      buf.write_char((c - 32).unsafe_to_char())
    } else {
      buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn uppercase_filter() -> @filter.Filter {
  @filter.Filter::new(inline_exit=fn(n) {
    match n {
      @ast.Inline::Str(text~, meta~) =>
        @filter.Replace(@ast.Inline::Str(text=to_ascii_upper(text), meta~))
      _ => @filter.Keep
    }
  })
}

///|
test "filter spec: capitalize, symbol splice, image replacement, sequenced filters" {
  let doc1 = @parser.parse("*Hello* world `code`")
  @filter.apply_filter(doc1, uppercase_filter())
  assert_eq(
    @html.render_html(doc1),
    "<p><strong>HELLO</strong> WORLD <code>code</code></p>\n",
  )

  let doc2 = @parser.parse("Hello:TM:")
  @filter.apply_filter(
    doc2,
    @filter.Filter::new(inline_exit=fn(n) {
      match n {
        @ast.Inline::Symb(symbol="TM", ..) =>
          @filter.Splice([
            @ast.Inline::Str(text="trade", meta=@ast.NodeMeta::empty()),
            @ast.Inline::Superscript(
              children=[
                @ast.Inline::Str(text="mark", meta=@ast.NodeMeta::empty()),
              ],
              meta=@ast.NodeMeta::empty(),
            ),
          ])
        _ => @filter.Keep
      }
    }),
  )
  assert_eq(
    @parser.render_ast(doc2),
    "doc\n  para\n    str text=\"Hello\"\n    str text=\"trade\"\n    superscript\n      str text=\"mark\"\n",
  )

  let doc3 = @parser.parse("![Hello *there* `code`](url.jpg)")
  @filter.apply_filter(
    doc3,
    @filter.Filter::new(inline_exit=fn(n) {
      match n {
        @ast.Inline::Image(children~, ..) => @filter.Splice(children)
        _ => @filter.Keep
      }
    }),
  )
  assert_eq(
    @parser.render_ast(doc3),
    "doc\n  para\n    str text=\"Hello \"\n    strong\n      str text=\"there\"\n    str text=\" \"\n    verbatim text=\"code\"\n",
  )
}

///|
test "filter spec: stateful enter/exit, footnote stop, deletion, non-looping" {
  let mut cap_depth = 0
  let fancy = @filter.Filter::new(
    inline_enter=fn(n) {
      if n is @ast.Inline::Emph(..) {
        cap_depth = cap_depth + 1
      }
      @filter.Keep
    },
    inline_exit=fn(n) {
      match n {
        @ast.Inline::Emph(..) => {
          cap_depth = cap_depth - 1
          @filter.Keep
        }
        @ast.Inline::Str(text~, meta~) if cap_depth > 0 =>
          @filter.Replace(@ast.Inline::Str(text=to_ascii_upper(text), meta~))
        _ => @filter.Keep
      }
    },
    footnote_enter=fn(_f) { false },
  )
  let doc = @parser.parse(
    "Hello _*there*_ `code`[^1] and _more_\n\n[^1]: _emph_",
  )
  @filter.apply_filter(doc, fancy)
  assert_eq(
    @parser.render_ast(doc),
    "doc\n  para\n    str text=\"Hello \"\n    emph\n      strong\n        str text=\"THERE\"\n    str text=\" \"\n    verbatim text=\"code\"\n    footnote_reference text=\"1\"\n    str text=\" and \"\n    emph\n      str text=\"MORE\"\nfootnotes\n  [\"1\"] =\n    footnote label=\"1\"\n      para\n        emph\n          str text=\"emph\"\n",
  )

  // Delete on enter and visit next sibling
  let del_enter = @filter.Filter::new(
    inline_enter=fn(n) {
      if n is @ast.Inline::Emph(..) {
        @filter.Splice([])
      } else {
        @filter.Keep
      }
    },
    inline_exit=fn(n) {
      match n {
        @ast.Inline::Str(text~, meta~) =>
          @filter.Replace(@ast.Inline::Str(text=to_ascii_upper(text), meta~))
        _ => @filter.Keep
      }
    },
  )
  let d_del = @parser.parse("Hello _x_ there _y_")
  @filter.apply_filter(d_del, del_enter)
  assert_eq(
    @parser.render_ast(d_del),
    "doc\n  para\n    str text=\"HELLO \"\n    str text=\" THERE \"\n",
  )

  // Self-splicing filter does not loop infinitely
  let loopy = @filter.Filter::new(inline_exit=fn(n) {
    match n {
      @ast.Inline::Emph(..) =>
        @filter.Splice([
          @ast.Inline::Str(text="hi", meta=@ast.NodeMeta::empty()),
          n,
        ])
      _ => @filter.Keep
    }
  })
  let d_loop = @parser.parse("Hello _there_ friend")
  @filter.apply_filter(d_loop, loopy)
  assert_eq(
    @parser.render_ast(d_loop),
    "doc\n  para\n    str text=\"Hello \"\n    str text=\"hi\"\n    emph\n      str text=\"there\"\n    str text=\" friend\"\n",
  )

  // Deeply nested 4000 levels without stack overflow
  let deep_buf = StringBuilder()
  for _i = 0; _i < 4000; _i = _i + 1 {
    deep_buf.write_string("*a _b ")
  }
  for _i = 0; _i < 4000; _i = _i + 1 {
    deep_buf.write_string(" _c d*")
  }
  let d_deep = @parser.parse(deep_buf.to_string())
  @filter.apply_filter(d_deep, uppercase_filter())
  assert_eq(d_deep.children.length(), 1)
}
