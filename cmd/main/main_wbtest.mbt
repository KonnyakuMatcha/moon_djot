///|
fn make_mem_fs(
  initial : Array[(String, String)],
) -> (
  Map[String, String],
  (String) -> Result[String, String],
  (String, String) -> Result[Unit, String],
) {
  let store : Map[String, String] = Map(initial)
  let reader = fn(path : String) -> Result[String, String] {
    match store.get(path) {
      Some(v) => Ok(v)
      None => Err("no such file")
    }
  }
  let writer = fn(path : String, content : String) -> Result[Unit, String] {
    store[path] = content
    Ok(())
  }
  (store, reader, writer)
}

///|
test "cli wb: file read, UTF-8 BOM/CRLF normalization, and -o output file" {
  let (store, reader, writer) = make_mem_fs([
    ("notes.dj", "\u{FEFF}# 标题\r\n\r\n你好 *Djot*。\r\n"),
  ])
  let res = run_cli(
    ["notes.dj", "-o", "notes.html"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(res.status, 0)
  assert_eq(res.stdout, "")
  assert_eq(
    store.get("notes.html"),
    Some(
      "<section id=\"标题\">\n<h1>标题</h1>\n<p>你好 <strong>Djot</strong>。</p>\n</section>\n",
    ),
  )
}

///|
test "cli wb: batch --out-dir conversion across multiple input files" {
  let (store, reader, writer) = make_mem_fs([
    ("docs/a.dj", "# A\n"),
    ("docs/b.dj", "# B\n"),
  ])
  let res = run_cli(
    ["--out-dir", "dist", "-t", "html", "docs/a.dj", "docs/b.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(res.status, 0)
  assert_true(res.stdout.contains("wrote 2 file(s) to dist"))
  assert_eq(
    store.get("dist/a.html"),
    Some("<section id=\"A\">\n<h1>A</h1>\n</section>\n"),
  )
  assert_eq(
    store.get("dist/b.html"),
    Some("<section id=\"B\">\n<h1>B</h1>\n</section>\n"),
  )
}

///|
test "cli wb: --check and --write formatting lifecycle" {
  let (_store, reader, writer) = make_mem_fs([
    (
      "doc.dj", "# Title\n\nA paragraph with more than thirty columns that needs wrapping.\n",
    ),
  ])
  let check_before = run_cli(
    ["--check", "-w", "30", "doc.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(check_before.status, 1)
  assert_eq(check_before.diagnostics, ["would reformat: doc.dj"])

  let write_res = run_cli(
    ["--write", "-w", "30", "doc.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(write_res.status, 0)
  assert_true(write_res.stdout.contains("formatted 1 of 1"))

  let check_after = run_cli(
    ["--check", "-w", "30", "doc.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(check_after.status, 0)
  assert_true(check_after.stdout.contains("format check ok"))
}

///|
test "cli wb: --lint and --strict exit codes on warnings" {
  let (_store, reader, writer) = make_mem_fs([
    ("bad.dj", "{.orphan} 文本与 [断链][missing]\n"),
    ("good.dj", "# 正常文档\n\n[链接](https://djot.net)\n"),
  ])
  let bad_lint = run_cli(
    ["--lint", "bad.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(bad_lint.status, 1)
  assert_eq(bad_lint.diagnostics.length(), 2)
  assert_true(bad_lint.diagnostics[0].has_prefix("bad.dj: "))

  let good_lint = run_cli(
    ["--lint", "good.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(good_lint.status, 0)
  assert_eq(good_lint.diagnostics.length(), 0)

  let strict_conv = run_cli(
    ["--strict", "bad.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(strict_conv.status, 1)
  assert_true(strict_conv.stdout.contains("<a>断链</a>"))
}

///|
test "cli wb: error exit codes for missing file, bad flags, and invalid pandoc json" {
  let (_store, reader, writer) = make_mem_fs([])
  let missing = run_cli(["nope.dj"][:], read_file=reader, write_file=writer)
  assert_eq(missing.status, 2)

  let unknown_flag = run_cli(
    ["--bogus"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(unknown_flag.status, 2)

  let bad_pandoc = run_cli(
    ["-f", "pandoc", "-e", "{not json}"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(bad_pandoc.status, 1)
}

///|
test "cli wb: --from ast roundtrip and --sanitize XSS filtering" {
  let (store, reader, writer) = make_mem_fs([
    (
      "dirty.dj", "{onclick=\"bad()\" #top}\n# Title\n\n`<script>x()</script>`{=html}[click](javascript:void(0))\n",
    ),
  ])
  let to_ast = run_cli(
    ["-t", "ast", "--compact", "dirty.dj", "-o", "dirty.ast.json"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(to_ast.status, 0)
  assert_true(store.get("dirty.ast.json") is Some(_))

  let sanitized_from_ast = run_cli(
    ["-f", "ast", "-t", "html", "--sanitize", "dirty.ast.json"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(sanitized_from_ast.status, 0)
  assert_true(!sanitized_from_ast.stdout.contains("<script"))
  assert_true(!sanitized_from_ast.stdout.contains("onclick"))
  assert_true(!sanitized_from_ast.stdout.contains("javascript:"))
  assert_true(sanitized_from_ast.stdout.contains("<section id=\"top\">"))
  assert_true(sanitized_from_ast.stdout.contains("<span>click</span>"))
}

///|
test "cli wb: --frontmatter with -t toc, -t plain, and -t chunks" {
  let (_store, reader, writer) = make_mem_fs([
    (
      "post.dj", "---\ntitle: \"Hello RAG\"\n---\n{#s1}\n# Intro\n\nBody *text*.\n\n## Sub\n\nMore.\n",
    ),
  ])
  let toc_res = run_cli(
    ["--frontmatter", "-t", "toc", "post.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(toc_res.status, 0)
  assert_true(toc_res.stdout.contains("<nav class=\"toc\">"))
  assert_true(toc_res.stdout.contains("<a href=\"#s1\">Intro</a>"))

  let chunks_res = run_cli(
    ["--frontmatter", "-t", "chunks", "--compact", "post.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(chunks_res.status, 0)
  assert_true(chunks_res.stdout.contains("\"title\":\"Hello RAG\""))
  assert_true(
    chunks_res.stdout.contains("\"heading_path\":[\"Intro\",\"Sub\"]"),
  )

  let plain_res = run_cli(
    ["--frontmatter", "-t", "plain", "post.dj"][:],
    read_file=reader,
    write_file=writer,
  )
  assert_eq(plain_res.status, 0)
  assert_true(!plain_res.stdout.contains("title:"))
  assert_true(plain_res.stdout.contains("Body text."))
}
