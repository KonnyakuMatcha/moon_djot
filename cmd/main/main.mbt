///|
priv struct CliOutcome {
  stdout : String
  diagnostics : Array[String]
  status : Int32
}

///|
fn demo_document() -> String {
  let lines = [
    "{#overview}", "# Djot in MoonBit", "", "Djot is a modern light markup syntax created by [John MacFarlane][jgm].",
    "It supports {=highlighted text=}, {+insertions+}, {-deletions-}, H~2~O, x^2^,",
    "inline math $`\\sum_{i=1}^n i = \\frac{n(n+1)}{2}`, and footnotes[^1].", "",
    "::: warning", "Table separator rows start right after `|`, avoiding ambiguity with em-dashes.",
    ":::", "", "| Feature | Output |", "|:---|---:|", "| Attributes | `{#id .cls}` |",
    "| Task list | `[x]` |", "", "^ Core syntax summary", "", "- [x] Streaming event parser",
    "- [x] HTML5, AST, Djot & Pandoc renderers", "", "[jgm]: https://djot.net", "[^1]: Clean two-stage architecture without backtracking.",
    "",
  ]
  lines.join("\n")
}

///|
fn usage_text() -> String {
  let lines = [
    "moon_djot - MoonBit port of Djot (jgm/djot.js v0.3.2)", "", "Usage:", "  moon run cmd/main -- [OPTIONS] [FILE...]",
    "", "Options:", "  -e, --input TEXT     Convert inline Djot or Pandoc JSON text",
    "  -o, --output FILE    Write rendered output to FILE instead of stdout", "      --out-dir DIR    Batch-convert each input FILE into DIR/<stem>.<ext>",
    "  -t, --to FORMAT      Target format: html | astpretty | ast | events | djot | pandoc | toc | plain | chunks (default: html)",
    "  -f, --from FORMAT    Source format: djot | ast | pandoc (default: djot)",
    "  -p, --sourcepos      Include 1-based line:col:offset source positions", "  -w, --width NUMBER   Wrap width for Djot formatting (-1 = compact, 0 = preserve, default: 72)",
    "      --compact        Emit compact single-line JSON for ast / pandoc / chunks",
    "      --frontmatter    Strip leading YAML (---) or TOML (+++) frontmatter while keeping original line numbers",
    "      --sanitize       Strip raw HTML, on* attributes, and dangerous URL schemes before output",
    "      --check          Verify input is already formatted as canonical Djot (exit 1 if not)",
    "      --write          Format input Djot FILE(s) in place", "      --lint           Check input for syntax and broken-reference warnings (exit 1 on warnings)",
    "      --strict         Exit with status 1 if any warning is emitted during conversion",
    "  -q, --quiet          Suppress warning output", "      --demo           Run built-in Djot showcase document",
    "  -v, --version        Print version information", "  -h, --help           Print this help message",
    "", "Exit status:", "  0  Success (or --check / --lint passed)", "  1  Formatting diff (--check), lint/strict warnings, or invalid Pandoc JSON",
    "  2  Invalid CLI arguments or file I/O failure",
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
fn strip_bom_and_normalize_lf(s : String) -> String {
  let no_bom = if !s.is_empty() && @ast.cu_at(s, 0) == 0xFEFF {
    @ast.slice_range(s, 1, s.length())
  } else {
    s
  }
  let mut has_cr = false
  for i = 0; i < no_bom.length(); i = i + 1 {
    if @ast.cu_at(no_bom, i) == 13 {
      has_cr = true
      break
    }
  }
  if !has_cr {
    return no_bom
  }
  let buf = StringBuilder()
  let mut i = 0
  let len = no_bom.length()
  while i < len {
    let c = @ast.cu_at(no_bom, i)
    if c == 13 {
      if i + 1 < len && @ast.cu_at(no_bom, i + 1) == 10 {
        buf.write_char('\n')
        i = i + 2
      } else {
        buf.write_char('\n')
        i = i + 1
      }
    } else {
      buf.write_char(c.unsafe_to_char())
      i = i + 1
    }
  }
  buf.to_string()
}

///|
fn ext_for_format(to_fmt : String) -> String {
  match to_fmt {
    "html" => ".html"
    "djot" => ".dj"
    "pandoc" | "ast" => ".json"
    "astpretty" => ".ast"
    "events" => ".events"
    "toc" => ".toc.html"
    "plain" => ".txt"
    "chunks" => ".chunks.json"
    _ => ".out"
  }
}

///|
fn output_path_in_dir(
  dir : String,
  input_path : String,
  ext : String,
) -> String {
  let mut slash_idx = -1
  for i = 0; i < input_path.length(); i = i + 1 {
    let c = @ast.cu_at(input_path, i)
    if c == 47 || c == 92 {
      slash_idx = i
    }
  }
  let base = if slash_idx >= 0 {
    @ast.slice_range(input_path, slash_idx + 1, input_path.length())
  } else {
    input_path
  }
  let mut dot_idx = -1
  for i = 0; i < base.length(); i = i + 1 {
    if @ast.cu_at(base, i) == 46 {
      dot_idx = i
    }
  }
  let stem = if dot_idx > 0 { @ast.slice_range(base, 0, dot_idx) } else { base }
  let sep = if dir.is_empty() ||
    @ast.cu_at(dir, dir.length() - 1) == 47 ||
    @ast.cu_at(dir, dir.length() - 1) == 92 {
    ""
  } else {
    "/"
  }
  dir + sep + stem + ext
}

///|
fn cli_error(msg : String) -> CliOutcome {
  { stdout: "", diagnostics: ["error: " + msg], status: 2, }
}

///|
fn render_chunks_json(
  doc : @ast.Doc,
  fm_opt : @ast.Frontmatter?,
  compact : Bool,
) -> String {
  let chunks = @moon_djot.extract_chunks(doc)
  let root : Map[String, Json] = Map([])
  match fm_opt {
    Some(fm) => {
      let fm_m : Map[String, Json] = Map([])
      for pair in fm.entries {
        fm_m[pair.0] = Json::string(pair.1)
      }
      root["frontmatter"] = Json::object(fm_m)
    }
    None => root["frontmatter"] = Json::null()
  }
  root["chunks"] = Json::array(
    chunks.map(fn(c) {
      let cm : Map[String, Json] = Map([])
      cm["id"] = Json::string(c.id)
      cm["level"] = Json::number(c.level.to_double())
      cm["heading"] = Json::string(c.heading)
      cm["heading_path"] = Json::array(c.heading_path.map(Json::string))
      cm["text"] = Json::string(c.text)
      Json::object(cm)
    }),
  )
  let j = Json::object(root)
  if compact {
    j.stringify() + "\n"
  } else {
    j.stringify(indent=2) + "\n"
  }
}

///|
fn convert_single_source(
  input : String,
  from_fmt : String,
  to_fmt : String,
  source_pos : Bool,
  compact : Bool,
  frontmatter : Bool,
  sanitize : Bool,
  wrap_width : Int32,
  label : String,
  quiet : Bool,
  diagnostics : Array[String],
) -> Result[String, Int32] {
  let mut had_warn = false
  let warn_fn = fn(w : @ast.Warning) {
    had_warn = true
    if !quiet {
      let rendered = w.render()
      let prefix = if label.is_empty() {
        "[warn] "
      } else {
        "[warn] \{label}: "
      }
      diagnostics.push(prefix + rendered)
    }
  }

  if to_fmt == "events" {
    if from_fmt != "djot" {
      diagnostics.push("error: --to events requires --from djot")
      return Err(2)
    }
    let events = @moon_djot.parse_events(input, warn=warn_fn)
    ignore(had_warn)
    return Ok(@moon_djot.render_events(events))
  }

  let mut fm_opt : @ast.Frontmatter? = None
  let doc = if from_fmt == "pandoc" {
    match @moon_djot.from_pandoc_json(input) {
      Ok(d) => d
      Err(err_msg) => {
        diagnostics.push("error: \{err_msg}")
        return Err(1)
      }
    }
  } else if from_fmt == "ast" {
    match @moon_djot.from_ast_json(input) {
      Ok(d) => d
      Err(err_msg) => {
        diagnostics.push("error: \{err_msg}")
        return Err(1)
      }
    }
  } else if from_fmt == "djot" {
    if frontmatter {
      let (fm, d) = @moon_djot.parse_with_frontmatter(
        input,
        source_positions=source_pos,
        warn=warn_fn,
      )
      fm_opt = fm
      d
    } else {
      @moon_djot.parse(input, source_positions=source_pos, warn=warn_fn)
    }
  } else {
    diagnostics.push("error: unknown --from format '\{from_fmt}'")
    return Err(2)
  }

  if sanitize {
    @moon_djot.sanitize(doc)
  }

  match to_fmt {
    "html" => Ok(@moon_djot.render_html(doc, warn=warn_fn))
    "astpretty" => Ok(@moon_djot.render_ast(doc))
    "ast" => Ok(@moon_djot.render_ast_json(doc, compact~))
    "djot" => Ok(@moon_djot.render_djot(doc, wrap_width~))
    "pandoc" => Ok(@moon_djot.to_pandoc_json(doc, compact~, warn=warn_fn))
    "toc" => Ok(@moon_djot.render_toc_html(@moon_djot.extract_toc(doc)))
    "plain" => Ok(@moon_djot.to_plain_text(doc))
    "chunks" => Ok(render_chunks_json(doc, fm_opt, compact))
    _ => {
      diagnostics.push("error: unknown --to format '\{to_fmt}'")
      Err(2)
    }
  }
}

///|
fn run_cli(
  args : ArrayView[String],
  read_file~ : (String) -> Result[String, String],
  write_file~ : (String, String) -> Result[Unit, String],
) -> CliOutcome {
  let mut to_fmt = "html"
  let mut from_fmt = "djot"
  let mut source_pos = false
  let mut compact = false
  let mut frontmatter_mode = false
  let mut sanitize_mode = false
  let mut quiet = false
  let mut check_mode = false
  let mut write_mode = false
  let mut lint_mode = false
  let mut strict_mode = false
  let mut wrap_width = 72
  let mut custom_input : String? = None
  let mut output_file : String? = None
  let mut out_dir : String? = None
  let mut run_demo = false
  let input_files : Array[String] = []

  let mut i = 0
  let mut positional_only = false
  while i < args.length() {
    let arg = args[i]
    if positional_only {
      input_files.push(arg)
      i = i + 1
      continue
    }
    match arg {
      "--" => positional_only = true
      "-h" | "--help" =>
        return { stdout: usage_text() + "\n", diagnostics: [], status: 0, }
      "-v" | "--version" =>
        return {
          stdout: "moon_djot 0.4.0 (djot.js \{@moon_djot.version()} spec)\n",
          diagnostics: [],
          status: 0,
        }
      "--demo" => run_demo = true
      "-p" | "--sourcepos" => source_pos = true
      "--compact" => compact = true
      "--frontmatter" => frontmatter_mode = true
      "--sanitize" => sanitize_mode = true
      "-q" | "--quiet" => quiet = true
      "--check" => check_mode = true
      "--write" => write_mode = true
      "--lint" => lint_mode = true
      "--strict" => strict_mode = true
      "-t" | "--to" =>
        if i + 1 < args.length() {
          i = i + 1
          to_fmt = args[i]
        } else {
          return cli_error("missing value for " + arg)
        }
      "-f" | "--from" =>
        if i + 1 < args.length() {
          i = i + 1
          from_fmt = args[i]
        } else {
          return cli_error("missing value for " + arg)
        }
      "-w" | "--width" =>
        if i + 1 < args.length() {
          i = i + 1
          match parse_int_arg(args[i]) {
            Some(w) => wrap_width = w
            None => return cli_error("invalid integer for --width: " + args[i])
          }
        } else {
          return cli_error("missing value for " + arg)
        }
      "-e" | "--input" =>
        if i + 1 < args.length() {
          i = i + 1
          custom_input = Some(args[i])
        } else {
          return cli_error("missing value for " + arg)
        }
      "-o" | "--output" =>
        if i + 1 < args.length() {
          i = i + 1
          output_file = Some(args[i])
        } else {
          return cli_error("missing value for " + arg)
        }
      "--out-dir" =>
        if i + 1 < args.length() {
          i = i + 1
          out_dir = Some(args[i])
        } else {
          return cli_error("missing value for --out-dir")
        }
      _ =>
        if arg.has_prefix("-") && arg != "-" {
          return cli_error("unknown option: " + arg)
        } else {
          input_files.push(arg)
        }
    }
    i = i + 1
  }

  if check_mode && write_mode {
    return cli_error("--check and --write cannot be used together")
  }
  if write_mode && input_files.is_empty() {
    return cli_error("--write requires at least one input FILE")
  }
  if out_dir is Some(_) && output_file is Some(_) {
    return cli_error("--output and --out-dir cannot be used together")
  }
  if out_dir is Some(_) && input_files.is_empty() {
    return cli_error("--out-dir requires at least one input FILE")
  }
  if custom_input is Some(_) && !input_files.is_empty() {
    return cli_error("cannot combine --input/-e text with FILE arguments")
  }

  // Build list of (label, content) pairs
  let sources : Array[(String, String)] = []
  if !input_files.is_empty() {
    for path in input_files {
      match read_file(path) {
        Ok(raw) => sources.push((path, strip_bom_and_normalize_lf(raw)))
        Err(err) => return cli_error("cannot read '\{path}': \{err}")
      }
    }
  } else {
    match custom_input {
      Some(txt) => sources.push(("", strip_bom_and_normalize_lf(txt)))
      None => {
        run_demo = true
        sources.push(("", demo_document()))
      }
    }
  }

  let diagnostics : Array[String] = []

  // 1. Lint mode: parse + render HTML to collect all diagnostics without printing HTML
  if lint_mode {
    let mut total_issues = 0
    for pair in sources {
      let label = if pair.0.is_empty() { "<input>" } else { pair.0 }
      let src = pair.1
      let warn_fn = fn(w : @ast.Warning) {
        total_issues = total_issues + 1
        if !quiet {
          diagnostics.push("\{label}: \{w.render()}")
        }
      }
      let doc = @moon_djot.parse(src, source_positions=true, warn=warn_fn)
      ignore(@moon_djot.render_html(doc, warn=warn_fn))
    }
    if total_issues == 0 {
      return {
        stdout: if quiet {
          ""
        } else {
          "lint ok (\{sources.length()} checked)\n"
        },
        diagnostics,
        status: 0,
      }
    } else {
      return { stdout: "", diagnostics, status: 1, }
    }
  }

  // 2. Format --check / --write mode
  if check_mode || write_mode {
    let mut unformatted = 0
    let mut rewritten = 0
    for pair in sources {
      let label = if pair.0.is_empty() { "<input>" } else { pair.0 }
      let src = pair.1
      let doc = @moon_djot.parse(src, warn=fn(w) {
        if !quiet {
          diagnostics.push("[warn] \{label}: \{w.render()}")
        }
      })
      let formatted = @moon_djot.render_djot(doc, wrap_width~)
      if formatted != src {
        unformatted = unformatted + 1
        if check_mode {
          if !quiet {
            diagnostics.push("would reformat: \{label}")
          }
        } else {
          match write_file(pair.0, formatted) {
            Ok(_) => rewritten = rewritten + 1
            Err(err) => return cli_error("cannot write '\{pair.0}': \{err}")
          }
        }
      }
    }
    if check_mode {
      if unformatted == 0 {
        return {
          stdout: if quiet {
            ""
          } else {
            "format check ok (\{sources.length()} checked)\n"
          },
          diagnostics,
          status: 0,
        }
      } else {
        return { stdout: "", diagnostics, status: 1, }
      }
    } else {
      return {
        stdout: if quiet {
          ""
        } else {
          "formatted \{rewritten} of \{sources.length()} file(s)\n"
        },
        diagnostics,
        status: 0,
      }
    }
  }

  // 3. Demo mode (when no explicit input text or files were passed)
  if run_demo &&
    custom_input is None &&
    input_files.is_empty() &&
    to_fmt == "html" &&
    !source_pos &&
    !sanitize_mode &&
    output_file is None {
    let sample = sources[0].1
    let doc = @moon_djot.parse(sample)
    let short_doc = @moon_djot.parse("# Djot\n\nHello *MoonBit*!\n")
    let out = StringBuilder()
    out.write_string("=== Input Djot ===\n")
    out.write_string(sample)
    out.write_string("=== Rendered HTML5 ===\n")
    out.write_string(@moon_djot.render_html(doc))
    out.write_string("=== Pretty AST (excerpt) ===\n")
    out.write_string(@moon_djot.render_ast(short_doc))
    return { stdout: out.to_string(), diagnostics, status: 0, }
  }

  // 4. Batch directory conversion (--out-dir DIR)
  match out_dir {
    Some(dir) => {
      let ext = ext_for_format(to_fmt)
      for pair in sources {
        let warn_before = diagnostics.length()
        match
          convert_single_source(
            pair.1,
            from_fmt,
            to_fmt,
            source_pos,
            compact,
            frontmatter_mode,
            sanitize_mode,
            wrap_width,
            pair.0,
            quiet,
            diagnostics,
          ) {
          Ok(rendered) => {
            let dest = output_path_in_dir(dir, pair.0, ext)
            match write_file(dest, rendered) {
              Ok(_) => ()
              Err(err) => return cli_error("cannot write '\{dest}': \{err}")
            }
            ignore(warn_before)
          }
          Err(code) => return { stdout: "", diagnostics, status: code, }
        }
      }
      let exit_code = if strict_mode && !diagnostics.is_empty() { 1 } else { 0 }
      return {
        stdout: if quiet {
          ""
        } else {
          "wrote \{sources.length()} file(s) to \{dir}\n"
        },
        diagnostics,
        status: exit_code,
      }
    }
    None => ()
  }

  // 5. Standard single or concatenated multi-file conversion
  let mut strict_had_warning = false
  let combined = if sources.length() == 1 {
    sources[0]
  } else {
    let buf = StringBuilder()
    for idx = 0; idx < sources.length(); idx = idx + 1 {
      if idx > 0 && !sources[idx - 1].1.has_suffix("\n") {
        buf.write_char('\n')
      }
      buf.write_string(sources[idx].1)
    }
    ("", buf.to_string())
  }

  let mut saw_warning = false
  let warn_probe_diagnostics : Array[String] = []
  let warn_fn = fn(w : @ast.Warning) {
    saw_warning = true
    if !quiet {
      let prefix = if combined.0.is_empty() {
        "[warn] "
      } else {
        "[warn] \{combined.0}: "
      }
      warn_probe_diagnostics.push(prefix + w.render())
    }
  }

  let rendered = if to_fmt == "events" {
    if from_fmt != "djot" {
      return cli_error("--to events requires --from djot")
    }
    @moon_djot.render_events(@moon_djot.parse_events(combined.1, warn=warn_fn))
  } else {
    let mut fm_opt : @ast.Frontmatter? = None
    let doc = if from_fmt == "pandoc" {
      match @moon_djot.from_pandoc_json(combined.1) {
        Ok(d) => d
        Err(err_msg) =>
          return { stdout: "", diagnostics: ["error: " + err_msg], status: 1, }
      }
    } else if from_fmt == "ast" {
      match @moon_djot.from_ast_json(combined.1) {
        Ok(d) => d
        Err(err_msg) =>
          return { stdout: "", diagnostics: ["error: " + err_msg], status: 1, }
      }
    } else if from_fmt == "djot" {
      if frontmatter_mode {
        let (fm, d) = @moon_djot.parse_with_frontmatter(
          combined.1,
          source_positions=source_pos,
          warn=warn_fn,
        )
        fm_opt = fm
        d
      } else {
        @moon_djot.parse(combined.1, source_positions=source_pos, warn=warn_fn)
      }
    } else {
      return cli_error("unknown --from format: " + from_fmt)
    }
    if sanitize_mode {
      @moon_djot.sanitize(doc)
    }
    match to_fmt {
      "html" => @moon_djot.render_html(doc, warn=warn_fn)
      "astpretty" => @moon_djot.render_ast(doc)
      "ast" => @moon_djot.render_ast_json(doc, compact~)
      "djot" => @moon_djot.render_djot(doc, wrap_width~)
      "pandoc" => @moon_djot.to_pandoc_json(doc, compact~, warn=warn_fn)
      "toc" => @moon_djot.render_toc_html(@moon_djot.extract_toc(doc))
      "plain" => @moon_djot.to_plain_text(doc)
      "chunks" => render_chunks_json(doc, fm_opt, compact)
      _ => return cli_error("unknown --to format: " + to_fmt)
    }
  }

  for d in warn_probe_diagnostics {
    diagnostics.push(d)
  }
  if strict_mode && saw_warning {
    strict_had_warning = true
  }
  let final_status = if strict_had_warning { 1 } else { 0 }

  match output_file {
    Some(dest) =>
      match write_file(dest, rendered) {
        Ok(_) => { stdout: "", diagnostics, status: final_status, }
        Err(err) => cli_error("cannot write '\{dest}': \{err}")
      }
    None => { stdout: rendered, diagnostics, status: final_status, }
  }
}

///|
fn emit_text_trimmed_newline(s : String) -> Unit {
  if s.is_empty() {
    return
  }
  if @ast.cu_at(s, s.length() - 1) == 10 {
    println(@ast.slice_range(s, 0, s.length() - 1))
  } else {
    println(s)
  }
}

///|
fn fs_read_utf8(path : String) -> Result[String, String] {
  let content = @fs.read_file_to_string(path) catch {
    @fs.IOError(msg) => return Err(msg)
  }
  Ok(content)
}

///|
fn fs_write_utf8(path : String, content : String) -> Result[Unit, String] {
  @fs.write_string_to_file(path, content) catch {
    @fs.IOError(msg) => return Err(msg)
  }
  Ok(())
}

///|
#cfg(target="js")
let program_arguments : Int32 = 2

///|
#cfg(not(target="js"))
let program_arguments : Int32 = 1

///|
fn main {
  let raw_args = @env.args()
  let skip = if raw_args.length() < program_arguments {
    raw_args.length()
  } else {
    program_arguments
  }
  let outcome = run_cli(
    raw_args[skip:],
    read_file=fs_read_utf8,
    write_file=fs_write_utf8,
  )
  emit_text_trimmed_newline(outcome.stdout)
  for line in outcome.diagnostics {
    println(line)
  }
  if outcome.status != 0 {
    @env.exit(outcome.status)
  }
}
