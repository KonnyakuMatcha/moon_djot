///|
fn demo_document() -> String {
  let lines = [
    "{#overview}", "# Djot in MoonBit", "", "Djot is a modern light markup syntax created by [John MacFarlane][jgm].",
    "It supports {=highlighted text=}, {+insertions+}, {-deletions-}, H~2~O, x^2^,",
    "inline math $`\\sum_{i=1}^n i = \\frac{n(n+1)}{2}`, and footnotes[^1].", "",
    "::: warning", "Table separator rows start right after `|`, avoiding ambiguity with em-dashes.",
    ":::", "", "| Feature | Output |", "|:---|---:|", "| Attributes | `{#id .cls}` |",
    "| Task list | `[x]` |", "^ Core syntax summary", "", "- [x] Streaming event parser",
    "- [x] HTML5, AST, Djot & Pandoc renderers", "", "[jgm]: https://djot.net", "[^1]: Clean two-stage architecture without backtracking.",
    "",
  ]
  lines.join("\n")
}

///|
fn usage_text() -> String {
  let lines = [
    "moon_djot - MoonBit port of Djot (jgm/djot.js v0.3.2)", "", "Usage:", "  moon run cmd/main -- [OPTIONS]",
    "", "Options:", "  -e, --input TEXT     Djot or Pandoc JSON input text to convert",
    "  -t, --to FORMAT      Target format: html | astpretty | ast | events | djot | pandoc (default: html)",
    "  -f, --from FORMAT    Source format: djot | pandoc (default: djot)", "  -p, --sourcepos      Include 1-based line:col:offset source positions",
    "  -w, --width NUMBER   Wrap width for --to djot (-1 = compact, 0 = preserve breaks, default: 72)",
    "      --compact        Emit compact single-line JSON for ast / pandoc", "  -q, --quiet          Suppress parser and renderer warnings",
    "      --demo           Run built-in Djot showcase document", "  -v, --version        Print version information",
    "  -h, --help           Print this help message",
  ]
  lines.join("\n")
}

///|
fn parse_int_arg(s : String) -> Int32? {
  if s.is_empty() {
    return None
  }
  let mut idx = 0
  let mut neg = false
  if @ast.cu_at(s, 0) == 45 {
    neg = true
    idx = 1
  }
  if idx >= s.length() {
    return None
  }
  let mut acc = 0
  while idx < s.length() {
    let c = @ast.cu_at(s, idx)
    if c >= 48 && c <= 57 {
      acc = acc * 10 + (c - 48)
    } else {
      return None
    }
    idx = idx + 1
  }
  Some(if neg { -acc } else { acc })
}

///|
fn emit_output(s : String) -> Unit {
  if !s.is_empty() && @ast.cu_at(s, s.length() - 1) == 10 {
    println(@ast.slice_range(s, 0, s.length() - 1))
  } else {
    println(s)
  }
}

///|
fn main {
  let raw_args = @env.args()
  let mut to_fmt = "html"
  let mut from_fmt = "djot"
  let mut source_pos = false
  let mut compact = false
  let mut quiet = false
  let mut wrap_width = 72
  let mut custom_input : String? = None
  let mut run_demo = false

  // Skip program path (`raw_args[0]`) when present
  let mut i = if raw_args.length() > 0 { 1 } else { 0 }
  while i < raw_args.length() {
    let arg = raw_args[i]
    match arg {
      "-h" | "--help" => {
        println(usage_text())
        return
      }
      "-v" | "--version" => {
        println("moon_djot 0.1.0 (djot.js \{@moon_djot.version()} spec)")
        return
      }
      "--demo" => run_demo = true
      "-p" | "--sourcepos" => source_pos = true
      "--compact" => compact = true
      "-q" | "--quiet" => quiet = true
      "-t" | "--to" =>
        if i + 1 < raw_args.length() {
          i = i + 1
          to_fmt = raw_args[i]
        }
      "-f" | "--from" =>
        if i + 1 < raw_args.length() {
          i = i + 1
          from_fmt = raw_args[i]
        }
      "-w" | "--width" =>
        if i + 1 < raw_args.length() {
          i = i + 1
          match parse_int_arg(raw_args[i]) {
            Some(w) => wrap_width = w
            None => ()
          }
        }
      "-e" | "--input" =>
        if i + 1 < raw_args.length() {
          i = i + 1
          custom_input = Some(raw_args[i])
        }
      _ => ()
    }
    i = i + 1
  }

  let warnings : Array[String] = []
  let warn_fn = fn(w : @ast.Warning) { if !quiet { warnings.push(w.render()) } }

  let input = match custom_input {
    Some(txt) => txt
    None => {
      run_demo = true
      demo_document()
    }
  }

  if to_fmt == "events" {
    let events = @moon_djot.parse_events(input, warn=warn_fn)
    emit_output(@moon_djot.render_events(events))
    return
  }

  let doc = if from_fmt == "pandoc" {
    match @moon_djot.from_pandoc_json(input) {
      Ok(d) => d
      Err(err_msg) => {
        println("Error: \{err_msg}")
        return
      }
    }
  } else {
    @moon_djot.parse(input, source_positions=source_pos, warn=warn_fn)
  }

  if run_demo && custom_input is None && to_fmt == "html" && !source_pos {
    println("=== Input Djot ===")
    emit_output(input)
    println("=== Rendered HTML5 ===")
    emit_output(@moon_djot.render_html(doc, warn=warn_fn))
    println("=== Pretty AST (excerpt) ===")
    let short_doc = @moon_djot.parse("# Djot\n\nHello *MoonBit*!\n")
    emit_output(@moon_djot.render_ast(short_doc))
  } else {
    match to_fmt {
      "html" => emit_output(@moon_djot.render_html(doc, warn=warn_fn))
      "astpretty" => emit_output(@moon_djot.render_ast(doc))
      "ast" => emit_output(@moon_djot.render_ast_json(doc, compact~))
      "djot" => emit_output(@moon_djot.render_djot(doc, wrap_width~))
      "pandoc" =>
        emit_output(@moon_djot.to_pandoc_json(doc, compact~, warn=warn_fn))
      _ => println("Unknown --to format: \{to_fmt}")
    }
  }

  for w in warnings {
    println("[warn] \{w}")
  }
}
