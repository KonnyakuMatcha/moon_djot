///|
fn ev(startpos : Int32, endpos : Int32, annot : String) -> @ast.Event {
  @ast.Event::new(startpos, endpos, annot)
}

///|
test "block spec: paragraphs, block quotes, headings, references" {
  assert_eq(@block.parse_events("hello *world*\n\nfoo"), [
    ev(0, 0, "+para"),
    ev(0, 5, "str"),
    ev(6, 6, "+strong"),
    ev(7, 11, "str"),
    ev(12, 12, "-strong"),
    ev(13, 13, "-para"),
    ev(14, 14, "blankline"),
    ev(15, 15, "+para"),
    ev(15, 17, "str"),
    ev(18, 18, "-para"),
  ])

  assert_eq(@block.parse_events("> hello\n> there\nlazy\n>\n> hi\n"), [
    ev(0, 0, "+block_quote"),
    ev(2, 2, "+para"),
    ev(2, 6, "str"),
    ev(7, 7, "soft_break"),
    ev(10, 14, "str"),
    ev(15, 15, "soft_break"),
    ev(16, 19, "str"),
    ev(20, 20, "-para"),
    ev(22, 22, "blankline"),
    ev(25, 25, "+para"),
    ev(25, 26, "str"),
    ev(27, 27, "-para"),
    ev(27, 27, "-block_quote"),
  ])

  assert_eq(@block.parse_events("## hello\n## there\nlazy\n"), [
    ev(0, 1, "+heading"),
    ev(3, 7, "str"),
    ev(8, 8, "soft_break"),
    ev(12, 16, "str"),
    ev(17, 17, "soft_break"),
    ev(18, 21, "str"),
    ev(22, 22, "-heading"),
  ])

  assert_eq(@block.parse_events("[foo]: bar\n baz\n"), [
    ev(0, 0, "+reference_definition"),
    ev(0, 4, "reference_key"),
    ev(7, 9, "reference_value"),
    ev(12, 14, "reference_value"),
    ev(15, 15, "-reference_definition"),
  ])

  assert_eq(@block.parse_events("[foo]:\n bar"), [
    ev(0, 0, "+reference_definition"),
    ev(0, 4, "reference_key"),
    ev(8, 10, "reference_value"),
    ev(11, 11, "-reference_definition"),
  ])

  assert_eq(@block.parse_events("[foo]:bar"), [
    ev(0, 0, "+para"),
    ev(0, 8, "str"),
    ev(9, 9, "-para"),
  ])
}

///|
test "block spec: tables, code blocks, lists, captions, divs, footnotes" {
  assert_eq(@block.parse_events("| a | b |\n|--|--:|\n|33|2| "), [
    ev(0, 0, "+table"),
    ev(0, 0, "+row"),
    ev(0, 0, "+cell"),
    ev(2, 2, "str"),
    ev(4, 4, "-cell"),
    ev(4, 4, "+cell"),
    ev(6, 6, "str"),
    ev(8, 8, "-cell"),
    ev(9, 9, "-row"),
    ev(10, 10, "+row"),
    ev(11, 12, "separator_default"),
    ev(14, 16, "separator_right"),
    ev(17, 17, "-row"),
    ev(19, 19, "+row"),
    ev(19, 19, "+cell"),
    ev(20, 21, "str"),
    ev(22, 22, "-cell"),
    ev(22, 22, "+cell"),
    ev(23, 23, "str"),
    ev(24, 24, "-cell"),
    ev(25, 25, "-row"),
    ev(26, 26, "-table"),
  ])

  assert_eq(@block.parse_events("```` python\nif x == 3:\n  y = 4\n````\n"), [
    ev(0, 3, "+code_block"),
    ev(5, 10, "code_language"),
    ev(12, 22, "str"),
    ev(23, 30, "str"),
    ev(31, 34, "-code_block"),
  ])

  assert_eq(@block.parse_events(":::: foo \nhello\n\nhi\n::::"), [
    ev(0, 4, "+div"),
    ev(5, 7, "class"),
    ev(10, 10, "+para"),
    ev(10, 14, "str"),
    ev(15, 15, "-para"),
    ev(16, 16, "blankline"),
    ev(17, 17, "+para"),
    ev(17, 18, "str"),
    ev(19, 19, "-para"),
    ev(20, 23, "-div"),
    ev(24, 24, "blankline"),
  ])

  assert_eq(
    @block.parse_events(
      "[^note]: This is a\nnote\n\n  second par\n\nafter note\n",
    ),
    [
      ev(0, 0, "+footnote"),
      ev(2, 5, "note_label"),
      ev(9, 9, "+para"),
      ev(9, 17, "str"),
      ev(18, 18, "soft_break"),
      ev(19, 22, "str"),
      ev(23, 23, "-para"),
      ev(24, 24, "blankline"),
      ev(27, 27, "+para"),
      ev(27, 36, "str"),
      ev(37, 37, "-para"),
      ev(38, 38, "blankline"),
      ev(39, 39, "-footnote"),
      ev(39, 39, "+para"),
      ev(39, 48, "str"),
      ev(49, 49, "-para"),
    ],
  )
}

///|
test "block spec: block attributes and rejected multiline fallback in quotes" {
  assert_eq(@block.parse_events("{.foo}\n{#bar\n .baz}\nHello"), [
    ev(0, 0, "+block_attributes"),
    ev(1, 1, "attr_class_marker"),
    ev(2, 4, "class"),
    ev(7, 7, "-block_attributes"),
    ev(7, 7, "+block_attributes"),
    ev(8, 8, "attr_id_marker"),
    ev(9, 11, "id"),
    ev(14, 14, "attr_class_marker"),
    ev(15, 17, "class"),
    ev(20, 20, "-block_attributes"),
    ev(20, 20, "+para"),
    ev(20, 24, "str"),
    ev(25, 25, "-para"),
  ])

  assert_eq(@block.parse_events("{.foo\nbar *baz*\n\n"), [
    ev(0, 0, "+para"),
    ev(0, 4, "str"),
    ev(5, 5, "soft_break"),
    ev(6, 9, "str"),
    ev(10, 10, "+strong"),
    ev(11, 13, "str"),
    ev(14, 14, "-strong"),
    ev(15, 15, "-para"),
    ev(16, 16, "blankline"),
  ])

  for
    case_item in [
      ("> {%\n> c\n> %}\n", ["{%", "c", "%}"]),
      ("> > {%\n> > c\n", ["{%", "c"]),
      ("> {%\r\n> c\r\n", ["{%", "c"]),
    ] {
    let input = case_item.0
    let events = @block.parse_events(input)
    let strings : Array[String] = []
    for e in events {
      if e.annot == "str" {
        strings.push(@ast.slice_inclusive(input, e.startpos, e.endpos))
      }
    }
    assert_eq(strings, case_item.1)
  }

  for input in ["{%\n\nc\n", "{%\r\n\r\nc\r\n", "> {%\n>\n> c\n"] {
    let annots = @block.parse_events(input).map(fn(e) { e.annot })
    let mut paras = 0
    let mut blanks = 0
    for a in annots {
      if a == "+para" {
        paras = paras + 1
      } else if a == "blankline" {
        blanks = blanks + 1
      }
    }
    assert_eq(paras, 2)
    assert_eq(blanks, 1)
  }
}
