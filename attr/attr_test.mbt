///|
test "upstream AttributeParser spec: multiline attributes with escapes" {
  let x = "{a=b #ident\n.class\nkey=val1\n.class key2=\"val two \\\" ok\"}abc"
  let parser = @attr.AttributeParser::new(x)
  let result = parser.feed(0, x.length() - 1)
  assert_eq(result.position, 55)
  assert_eq(result.status, @attr.Done)
  let expected : Array[@ast.Event] = [
    @ast.Event::new(1, 1, "key"),
    @ast.Event::new(2, 2, "attr_equal_marker"),
    @ast.Event::new(3, 3, "value"),
    @ast.Event::new(4, 4, "attr_space"),
    @ast.Event::new(5, 5, "attr_id_marker"),
    @ast.Event::new(6, 10, "id"),
    @ast.Event::new(12, 12, "attr_class_marker"),
    @ast.Event::new(13, 17, "class"),
    @ast.Event::new(19, 21, "key"),
    @ast.Event::new(22, 22, "attr_equal_marker"),
    @ast.Event::new(23, 26, "value"),
    @ast.Event::new(28, 28, "attr_class_marker"),
    @ast.Event::new(29, 33, "class"),
    @ast.Event::new(34, 34, "attr_space"),
    @ast.Event::new(35, 38, "key"),
    @ast.Event::new(39, 39, "attr_equal_marker"),
    @ast.Event::new(40, 40, "attr_quote_marker"),
    @ast.Event::new(41, 53, "value"),
    @ast.Event::new(54, 54, "attr_quote_marker"),
  ]
  assert_eq(parser.get_matches(), expected)
}

///|
test "attribute comments, unicode ids, empty quoted value, and failures" {
  let s = "{#中文标题 % a comment % empty=\"\"}"
  let p = @attr.AttributeParser::new(s)
  let r = p.feed(0, s.length() - 1)
  assert_eq(r.status, @attr.Done)
  let bad = @attr.AttributeParser::new("{bad!}")
  assert_eq(bad.feed(0, 5).status, @attr.Fail)
}
