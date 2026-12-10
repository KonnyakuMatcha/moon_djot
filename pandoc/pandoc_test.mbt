///|
test "pandoc spec: empty task items, table colspecs, missing ref warning, roundtrip" {
  let task_doc = @parser.parse("- [x]\n- [ ] done\n")
  let p_json = @pandoc.to_pandoc(task_doc)
  let expected_str = "{\"pandoc-api-version\":[1,23],\"meta\":{},\"blocks\":[{\"t\":\"BulletList\",\"c\":[[{\"t\":\"Plain\",\"c\":[{\"t\":\"Str\",\"c\":\"☒\"}]}],[{\"t\":\"Plain\",\"c\":[{\"t\":\"Str\",\"c\":\"☐\"},{\"t\":\"Space\"},{\"t\":\"Str\",\"c\":\"done\"}]}]]}]}"
  assert_eq(p_json.stringify(), expected_str)

  let tbl_doc = @parser.parse("|a|b|\n^ my table caption\n")
  let tbl_p = @pandoc.to_pandoc(tbl_doc)
  match tbl_p {
    Object(m) =>
      match m.get("blocks") {
        Some(Array(blks)) =>
          match blks[0] {
            Object(tm) =>
              match tm.get("c") {
                Some(Array(c_arr)) =>
                  assert_eq(
                    c_arr[2].stringify(),
                    "[[{\"t\":\"AlignDefault\"},{\"t\":\"ColWidthDefault\"}],[{\"t\":\"AlignDefault\"},{\"t\":\"ColWidthDefault\"}]]",
                  )
                _ => fail("expected table c array")
              }
            _ => fail("expected table object")
          }
        _ => fail("expected blocks array")
      }
    _ => fail("expected root object")
  }

  let warnings : Array[String] = []
  ignore(
    @pandoc.to_pandoc(@parser.parse("[a][missing]\n"), warn=fn(w) {
      warnings.push(w.message)
    }),
  )
  assert_eq(warnings, ["Reference missing not found."])

  // Roundtrip Djot -> Pandoc JSON -> Djot Doc -> Djot text across headings, tables, task lists, and definition lists
  let src = "# Heading\n\n*bold* and [a link](https://djot.net){.ext}\n\n|a|b|\n|:--|--:|\n|1|2|\n^ cap\n\n- [X] done\n- [ ] todo\n\n: term\n\n  definition\n"
  let exported = @pandoc.to_pandoc_json(@parser.parse(src), compact=true)
  match @pandoc.from_pandoc_json(exported) {
    Ok(reimported) =>
      assert_eq(
        @renderer.render_djot(reimported),
        "{#Heading}\n# Heading\n\n*bold* and [a link](https://djot.net){.ext}\n\n|a|b|\n|:--|--:|\n|1|2|\n\n^ cap\n\n- [X] done\n- [ ] todo\n\n: term\n\n  definition\n",
      )
    Err(e) => fail(e)
  }
}
