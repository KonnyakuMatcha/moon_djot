///|
test "parser spec: source positions, renderAST, and sourcepos.test" {
  let ast = @parser.parse(
    "hi there\nfriend\n\nnew para\n",
    options=@parser.ParseOptions::new(source_positions=true),
  )
  assert_eq(
    @parser.render_ast(ast),
    "doc\n  para (1:1:0-3:0:15)\n    str (1:1:0-1:8:7) text=\"hi there\"\n    soft_break (2:0:8-2:0:8)\n    str (2:1:9-2:6:14) text=\"friend\"\n  para (4:1:17-5:0:25)\n    str (4:1:17-4:8:24) text=\"new para\"\n",
  )

  let sp_ast = @parser.parse(
    " - a\n - b\n",
    options=@parser.ParseOptions::new(source_positions=true),
  )
  assert_eq(
    @parser.render_ast(sp_ast),
    "doc\n  bullet_list (1:2:1-3:0:9) tight=true style=\"-\"\n    list_item (1:2:1-2:0:4)\n      para (1:4:3-2:0:4)\n        str (1:4:3-1:4:3) text=\"a\"\n    list_item (2:2:6-3:0:9)\n      para (2:4:8-3:0:9)\n        str (2:4:8-2:4:8) text=\"b\"\n",
  )
}

///|
test "parser spec: tightened lazy container positions and warnings" {
  let bq_doc = @parser.parse(
    "> q\n\nAfter.\n",
    options=@parser.ParseOptions::new(source_positions=true),
  )
  assert_eq(
    bq_doc.children[0].meta().pos,
    Some(
      @ast.Pos::new(@ast.SourceLoc::new(1, 1, 0), @ast.SourceLoc::new(2, 0, 3)),
    ),
  )
  assert_eq(
    bq_doc.children[1].meta().pos,
    Some(
      @ast.Pos::new(@ast.SourceLoc::new(3, 1, 5), @ast.SourceLoc::new(4, 0, 11)),
    ),
  )

  let warnings : Array[String] = []
  ignore(
    @parser.parse(
      "{.a} foo\n",
      options=@parser.ParseOptions::new(warn=fn(w) { warnings.push(w.render()) }),
    ),
  )
  assert_eq(warnings, ["Ignoring unattached attribute at offset 3"])
}

///|
test "parser spec: 400-paragraph drain preserves exact source positions" {
  let para = "alpha beta\ngamma delta\n\n"
  let buf = StringBuilder()
  for _i = 0; _i < 400; _i = _i + 1 {
    buf.write_string(para)
  }
  let ast = @parser.parse(
    buf.to_string(),
    options=@parser.ParseOptions::new(source_positions=true),
  )
  assert_eq(ast.children.length(), 400)
  for i = 0; i < 400; i = i + 1 {
    assert_eq(
      ast.children[i].meta().pos,
      Some(
        @ast.Pos::new(
          @ast.SourceLoc::new(3 * i + 1, 1, 24 * i),
          @ast.SourceLoc::new(3 * i + 3, 0, 24 * i + 22),
        ),
      ),
    )
  }
}

///|
test "parser spec: lossless native Djot JSON AST roundtrip with sourcepos" {
  let rich_src =
    #|{#sec-top}
    #|# Full AST Roundtrip
    #|
    #|Text with _emph_, *strong*, {=mark=}, {+ins+}, {-del-}, H~2~O, x^2^,
    #|`code`, `<b>`{=html}, $`a+b`, $$`c^2`, :smile:, "quotes" -- --- ...,
    #|<https://djot.net>, <hi@example.com>, [span]{.cls}, [link][ref],
    #|![img](pic.png), hard\
    #|break, non\ breaking, and footnote[^n1].
    #|
    #|> Quote
    #|
    #|***
    #|
    #|::: note
    #|Fenced div
    #|:::
    #|
    #|```mbt
    #|let x = 1
    #|```
    #|
    #|```=html
    #|<div>raw</div>
    #|```
    #|
    #|- bullet
    #|
    #|2) ordered
    #|
    #|- [x] done
    #|- [ ] todo
    #|
    #|: Term
    #|
    #|  Definition body
    #|
    #|| Col A | Col B |
    #||:---|---:|
    #|| 1 | 2 |
    #|
    #|^ Table caption
    #|
    #|[ref]: https://djot.net
    #|[^n1]: Footnote body.
    #|
  let original = @parser.parse(
    rich_src,
    options=@parser.ParseOptions::new(source_positions=true),
  )
  let json_compact = @parser.render_ast_json(original, compact=true)
  let restored = match @parser.from_ast_json(json_compact) {
    Ok(d) => d
    Err(e) => abort("from_ast_json failed: " + e)
  }
  assert_eq(restored, original)
  assert_eq(@parser.render_ast(restored), @parser.render_ast(original))

  assert_true(@parser.from_ast_json("{\"tag\":\"para\"}") is Err(_))
  assert_true(
    @parser.from_ast_json(
      "{\"tag\":\"doc\",\"children\":[{\"tag\":\"bogus\"}]}",
    )
    is Err(_),
  )
  assert_true(@parser.from_ast_json("{broken") is Err(_))
}
