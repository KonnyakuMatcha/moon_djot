///|
test "attributes insertion order and class merge" {
  let auto_a = @ast.Attributes::from_array([("id", "auto-id")])
  let exp_a = @ast.Attributes::new()
  exp_a.add_class("lead")
  exp_a.add_class("highlight")
  exp_a.set("id", "custom-id")
  exp_a.set("data-lang", "mbt")
  let merged = @ast.merge_auto_and_explicit(Some(auto_a), Some(exp_a))
  assert_eq(merged.entries, [
    ("id", "custom-id"),
    ("class", "lead highlight"),
    ("data-lang", "mbt"),
  ])
}

///|
test "plain text extraction skips footnote refs and handles deep nesting" {
  let mut node = @ast.Inline::Str(text="core", meta=@ast.NodeMeta::empty())
  for _i = 0; _i < 2000; _i = _i + 1 {
    node = @ast.Inline::Span(children=[node], meta=@ast.NodeMeta::empty())
  }
  let items = [
    node,
    @ast.Inline::FootnoteReference(text="1", meta=@ast.NodeMeta::empty()),
    @ast.Inline::SoftBreak(meta=@ast.NodeMeta::empty()),
    @ast.Inline::Str(text="end", meta=@ast.NodeMeta::empty()),
  ]
  assert_eq(@ast.inlines_to_plain_text(items), "core\nend")
}

///|
test "normalize_label collapses ascii whitespace" {
  assert_eq(@ast.normalize_label("  foo \t\r\n  bar  "), "foo bar")
  assert_eq(@ast.normalize_label("   "), "")
}
