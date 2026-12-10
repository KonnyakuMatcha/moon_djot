///|
test "djot renderer spec: hard breaks, line wrapping, quotes, footnotes, lists" {
  let cicero = "Sed ut perspiciatis unde omnis iste natus error sit voluptatem accusantium doloremque laudantium, totam rem aperiam, eaque ipsa quae ab illo inventore veritatis superlongunbreakablewordthatwontfitononeline."
  for ww in [-1, 0, 8, 80] {
    for src in ["one\\\ntwo\n", "> one\\\n> two\n", "- one\\\n  two\n"] {
      let doc = @parser.parse(src)
      let rendered = @renderer.render_djot(
        doc,
        options=@renderer.DjotRenderOptions::new(wrap_width=ww),
      )
      assert_eq(rendered, src)
      assert_eq(@parser.parse(rendered), doc)
    }
  }

  assert_eq(
    @renderer.render_djot(
      @parser.parse(cicero),
      options=@renderer.DjotRenderOptions::new(wrap_width=30),
    ),
    "Sed ut perspiciatis unde omnis\niste natus error sit\nvoluptatem accusantium\ndoloremque laudantium, totam\nrem aperiam, eaque ipsa quae\nab illo inventore veritatis\nsuperlongunbreakablewordthatwontfitononeline.\n",
  )

  assert_eq(
    @renderer.render_djot(
      @parser.parse("aaaa bbbb\\\ncccc\n"),
      options=@renderer.DjotRenderOptions::new(wrap_width=6),
    ),
    "aaaa\nbbbb\\\ncccc\n",
  )
  assert_eq(
    @renderer.render_djot(
      @parser.parse("> aaaa bbbb\\\n> cccc\n"),
      options=@renderer.DjotRenderOptions::new(wrap_width=8),
    ),
    "> aaaa\n> bbbb\\\n> cccc\n",
  )

  let fn_src = "hi[^1]\n\n[^1]: This is the note.\n\n  Par 2.\n"
  assert_eq(
    @renderer.render_djot(
      @parser.parse(fn_src),
      options=@renderer.DjotRenderOptions::new(wrap_width=30),
    ),
    fn_src,
  )
}

///|
test "djot renderer spec: tables, zero start list, alpha markers, attributes" {
  let tbl_src = "|a|b|\n|:--|--:|\n|c|d|\n|cc|dd|\n|--:|:-:|\n|e|f|\n|g|h|\n"
  assert_eq(
    @renderer.render_djot(
      @parser.parse(tbl_src),
      options=@renderer.DjotRenderOptions::new(wrap_width=30),
    ),
    tbl_src,
  )

  // Head row at end of table still emits separator
  assert_eq(
    @renderer.render_djot(@parser.parse("|a|b|\n|:--|--:|\n")),
    "|a|b|\n|:--|--:|\n",
  )

  // Zero start preserved
  assert_eq(@renderer.render_djot(@parser.parse("0) zero\n")), "0) zero\n")

  // Unbreakable first word
  assert_eq(
    @renderer.render_djot(
      @parser.parse("averyverylongword"),
      options=@renderer.DjotRenderOptions::new(wrap_width=5),
    ),
    "averyverylongword\n",
  )

  // Omit auto attributes/references, keep explicit ones
  let readme = "# djot.js\n\nA library and command-line tool for parsing and\nrendering the light markup format [djot](https://djot.net).\n"
  assert_eq(@renderer.render_djot(@parser.parse(readme)), readme)
  let with_explicit = "{#djot-js}\n" + readme + "\n\n[djot.js]: #djot-js\n"
  assert_eq(@renderer.render_djot(@parser.parse(with_explicit)), with_explicit)
}
