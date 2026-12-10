///|
fn bench_fixture() -> String {
  let section = [
    "{#sec-intro .lead}", "# Djot Document Benchmark", "", "Djot combines clean delimiter rules with *strong*, _emphasis_, {=highlights=},",
    "`inline_code()`, math $`\\alpha^2 + \\beta^2 = \\gamma^2`, and [links][ref].",
    "", "| Parser Stage | Complexity | Output |", "|:---|:---:|---:|", "| EventParser | O(n) | Event stream |",
    "| AST Builder | O(n) | Typed Doc |", "| HTMLRenderer | O(n) | HTML5 |", "^ Pipeline summary",
    "", "- [x] Streaming block & inline scan", "- [x] Non-recursive HTML & filter walk",
    "", "[ref]: https://djot.net", "",
  ].join("\n")
  let buf = StringBuilder()
  for _i = 0; _i < 10; _i = _i + 1 {
    buf.write_string(section)
  }
  buf.to_string()
}

///|
test "bench_parse_and_render_html" (b : @bench.T) {
  let doc_text = bench_fixture()
  b.bench(fn() { b.keep(@moon_djot.to_html(doc_text)) })
}

///|
test "bench_format_djot_and_pandoc" (b : @bench.T) {
  let parsed = @moon_djot.parse(bench_fixture())
  b.bench(fn() {
    b.keep(@moon_djot.render_djot(parsed, wrap_width=72))
    b.keep(@moon_djot.to_pandoc_json(parsed, compact=true))
  })
}

///|
test "bench_non_backtracking_delimiters" (b : @bench.T) {
  let buf = StringBuilder()
  for _i = 0; _i < 1000; _i = _i + 1 {
    buf.write_string("_a *b [c ")
  }
  let stress = buf.to_string()
  b.bench(fn() { b.keep(@moon_djot.parse_events(stress).length()) })
}
