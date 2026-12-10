///|
fn ev(annot : String, startpos : Int32, endpos : Int32) -> @ast.Event {
  @ast.Event::new(startpos, endpos, annot)
}

///|
test "inline spec: basic slices, verbatim, and escapes" {
  let p1 = @inline.InlineParser::new("hello there")
  p1.feed(0, 6)
  p1.feed(8, 10)
  assert_eq(p1.get_matches(), [ev("str", 0, 6), ev("str", 8, 10)])

  let p2 = @inline.InlineParser::new("x ``` hello ``there ``` x")
  p2.feed(0, 24)
  assert_eq(p2.get_matches(), [
    ev("str", 0, 1),
    ev("+verbatim", 2, 4),
    ev("str", 5, 11),
    ev("str", 12, 13),
    ev("str", 14, 19),
    ev("-verbatim", 20, 22),
    ev("str", 23, 24),
  ])

  let p3 = @inline.InlineParser::new("\\\"\\*\\ \\a \\\n")
  p3.feed(0, 10)
  assert_eq(p3.get_matches(), [
    ev("escape", 0, 0),
    ev("str", 1, 1),
    ev("escape", 2, 2),
    ev("str", 3, 3),
    ev("escape", 4, 4),
    ev("non_breaking_space", 5, 5),
    ev("str", 6, 6),
    ev("str", 7, 7),
    ev("escape", 9, 9),
    ev("hard_break", 10, 10),
  ])
}

///|
test "inline spec: autolinks, super/sub, emphasis, mark, insert, quoted" {
  let u = @inline.InlineParser::new("<http://example.com?foo=bar&baz=&amp;x2>")
  u.feed(0, 39)
  assert_eq(u.get_matches(), [
    ev("+url", 0, 0),
    ev("str", 1, 38),
    ev("-url", 39, 39),
  ])

  let em = @inline.InlineParser::new("<me@example.com>")
  em.feed(0, 15)
  assert_eq(em.get_matches(), [
    ev("+email", 0, 0),
    ev("str", 1, 14),
    ev("-email", 15, 15),
  ])

  let ss = @inline.InlineParser::new("H~2~O e=mc^2^ test{^two words^}")
  ss.feed(0, 30)
  assert_eq(ss.get_matches(), [
    ev("str", 0, 0),
    ev("+subscript", 1, 1),
    ev("str", 2, 2),
    ev("-subscript", 3, 3),
    ev("str", 4, 6),
    ev("str", 7, 7),
    ev("str", 8, 9),
    ev("+superscript", 10, 10),
    ev("str", 11, 11),
    ev("-superscript", 12, 12),
    ev("str", 13, 17),
    ev("open_marker", 18, 18),
    ev("+superscript", 18, 19),
    ev("str", 20, 28),
    ev("-superscript", 29, 30),
  ])

  let emph = @inline.InlineParser::new("_hello *there*_ world")
  emph.feed(0, 20)
  assert_eq(emph.get_matches(), [
    ev("+emph", 0, 0),
    ev("str", 1, 6),
    ev("+strong", 7, 7),
    ev("str", 8, 12),
    ev("-strong", 13, 13),
    ev("-emph", 14, 14),
    ev("str", 15, 20),
  ])

  let mk = @inline.InlineParser::new("{=hello=}")
  mk.feed(0, 8)
  assert_eq(mk.get_matches(), [
    ev("open_marker", 0, 0),
    ev("+mark", 0, 1),
    ev("str", 2, 6),
    ev("-mark", 7, 8),
  ])

  let ins = @inline.InlineParser::new("{+hello+}")
  ins.feed(0, 8)
  assert_eq(ins.get_matches(), [
    ev("open_marker", 0, 0),
    ev("+insert", 0, 1),
    ev("str", 2, 6),
    ev("-insert", 7, 8),
  ])

  let q = @inline.InlineParser::new("\"dog's breakfast\"")
  q.feed(0, 16)
  assert_eq(q.get_matches(), [
    ev("+double_quoted", 0, 0),
    ev("str", 1, 3),
    ev("right_single_quote", 4, 4),
    ev("str", 5, 15),
    ev("-double_quoted", 16, 16),
  ])
}

///|
test "inline spec: spans, links, images, symbs, dashes, notes, line endings" {
  let sp = @inline.InlineParser::new("[hi]{#foo .bar baz=\"bim\"}")
  sp.feed(0, 24)
  assert_eq(sp.get_matches(), [
    ev("+span", 0, 0),
    ev("str", 1, 2),
    ev("-span", 3, 3),
    ev("+attributes", 4, 4),
    ev("attr_id_marker", 5, 5),
    ev("id", 6, 8),
    ev("attr_space", 9, 9),
    ev("attr_class_marker", 10, 10),
    ev("class", 11, 13),
    ev("attr_space", 14, 14),
    ev("key", 15, 17),
    ev("attr_equal_marker", 18, 18),
    ev("attr_quote_marker", 19, 19),
    ev("value", 20, 22),
    ev("attr_quote_marker", 23, 23),
    ev("-attributes", 24, 24),
  ])

  let img = @inline.InlineParser::new("![foobar](url)")
  img.feed(0, 13)
  assert_eq(img.get_matches(), [
    ev("image_marker", 0, 0),
    ev("+imagetext", 1, 1),
    ev("str", 2, 7),
    ev("-imagetext", 8, 8),
    ev("+destination", 9, 9),
    ev("str", 10, 12),
    ev("-destination", 13, 13),
  ])

  let dashes = @inline.InlineParser::new("a---b--c")
  dashes.feed(0, 7)
  assert_eq(dashes.get_matches(), [
    ev("str", 0, 0),
    ev("em_dash", 1, 3),
    ev("str", 4, 4),
    ev("en_dash", 5, 6),
    ev("str", 7, 7),
  ])

  let note = @inline.InlineParser::new("[^ref]")
  note.feed(0, 5)
  assert_eq(note.get_matches(), [ev("footnote_reference", 0, 5)])

  for eol in ["\n", "\r\n", "\r"] {
    let subject = "a*" + eol + "b*"
    let p = @inline.InlineParser::new(subject)
    p.feed(0, subject.length() - 1)
    let annots = p.get_matches().map(fn(m) { m.annot })
    assert_eq(annots, ["str", "str", "soft_break", "str", "str"])
  }
}
