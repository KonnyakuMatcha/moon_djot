///|
/// Upstream `@djot/djot` specification version implemented by `moon_djot`.
pub fn version() -> String {
  "0.3.2"
}

///|
/// Scans `input` into a linear stream of Djot block and inline `Event`s.
pub fn parse_events(
  input : String,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> Array[@ast.Event] {
  @block.parse_events(input, warn~)
}

///|
/// Formats an event array in the same representation as `djot -t events`.
pub fn render_events(events : Array[@ast.Event]) -> String {
  if events.is_empty() {
    return "[]\n"
  }
  let buf = StringBuilder()
  for i = 0; i < events.length(); i = i + 1 {
    if i == 0 {
      buf.write_char('[')
    } else {
      buf.write_string(",\n ")
    }
    let e = events[i]
    buf.write_string(
      "{ startpos: \{e.startpos}, endpos: \{e.endpos}, annot: \{@parser.json_quote(e.annot)} }",
    )
  }
  buf.write_string("]\n")
  buf.to_string()
}

///|
/// Parses a Djot document string into a typed `Doc` AST.
pub fn parse(
  input : String,
  source_positions~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> @ast.Doc {
  @parser.parse(
    input,
    options=@parser.ParseOptions::new(source_positions~, warn~),
  )
}

///|
/// Builds a typed `Doc` AST from pre-scanned `events` and the original `input`.
pub fn parse_from_events(
  events : Array[@ast.Event],
  input : String,
  source_positions~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> @ast.Doc {
  @parser.parse_from_events(
    events,
    input,
    options=@parser.ParseOptions::new(source_positions~, warn~),
  )
}

///|
/// Renders a parsed `Doc` AST to HTML5 matching upstream `renderHTML`,
/// with optional custom node or tag `overrides`.
pub fn render_html(
  doc : @ast.Doc,
  overrides~ : @html.HTMLOverrides = @html.HTMLOverrides::none(),
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> String {
  @html.render_html(
    doc,
    options=@html.HTMLRenderOptions::new(warn~, overrides~),
  )
}

///|
/// Convenience helper that parses Djot `input` and renders HTML5 in one call.
pub fn to_html(
  input : String,
  source_positions~ : Bool = false,
  overrides~ : @html.HTMLOverrides = @html.HTMLOverrides::none(),
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> String {
  let doc = parse(input, source_positions~, warn~)
  render_html(doc, overrides~, warn~)
}

///|
/// Renders a human-readable indented AST tree (`djot -t astpretty`).
pub fn render_ast(doc : @ast.Doc) -> String {
  @parser.render_ast(doc)
}

///|
/// Serializes `Doc` to `@djot/djot`-compatible JSON (`djot -t ast`).
pub fn render_ast_json(doc : @ast.Doc, compact~ : Bool = false) -> String {
  @parser.render_ast_json(doc, compact~)
}

///|
/// Decodes a `@djot/djot` JSON AST `Json` value back into a typed `Doc`.
pub fn from_ast(ast_json : Json) -> Result[@ast.Doc, String] {
  @parser.doc_from_json(ast_json)
}

///|
/// Parses a `@djot/djot` JSON AST string back into a typed `Doc` (`djot -f ast`).
pub fn from_ast_json(json_str : String) -> Result[@ast.Doc, String] {
  @parser.from_ast_json(json_str)
}

///|
/// Extracts leading YAML (`---`) or TOML (`+++`) frontmatter from `input`,
/// returning `(Some(frontmatter), remaining_body)` or `(None, input)`.
pub fn extract_frontmatter(input : String) -> (@ast.Frontmatter?, String) {
  @ast.extract_frontmatter(input)
}

///|
/// Parses `input` after extracting optional leading YAML (`---`) or TOML (`+++`)
/// frontmatter. When `source_positions=true`, body `SourceLoc` line numbers and
/// UTF-16 offsets are shifted to match the original file coordinates.
pub fn parse_with_frontmatter(
  input : String,
  source_positions~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> (@ast.Frontmatter?, @ast.Doc) {
  let (fm_opt, body) = @ast.extract_frontmatter(input)
  match fm_opt {
    Some(fm) => {
      let shifted_warn = fn(w : @ast.Warning) {
        let next_off = match w.offset {
          Some(off) => Some(off + fm.code_unit_offset)
          None => None
        }
        let next_loc = match w.source_loc {
          Some(loc) =>
            Some(
              @ast.SourceLoc::new(
                loc.line + fm.end_line,
                loc.col,
                loc.offset + fm.code_unit_offset,
              ),
            )
          None => None
        }
        warn({ message: w.message, offset: next_off, source_loc: next_loc, })
      }
      let doc = parse(body, source_positions~, warn=shifted_warn)
      if source_positions {
        @ast.shift_doc_positions(doc, fm.end_line, fm.code_unit_offset)
      }
      (Some(fm), doc)
    }
    None => (None, parse(input, source_positions~, warn~))
  }
}

///|
/// Extracts an ordered heading outline (`Array[@ast.TocEntry]`) from `doc`.
pub fn extract_toc(doc : @ast.Doc) -> Array[@ast.TocEntry] {
  @ast.extract_toc(doc)
}

///|
/// Renders an extracted `Array[@ast.TocEntry]` into a nested `<nav>` HTML outline.
pub fn render_toc_html(
  entries : Array[@ast.TocEntry],
  nav_class~ : String = "toc",
  ordered~ : Bool = false,
) -> String {
  @html.render_toc_html(entries, nav_class~, ordered~)
}

///|
/// Splits `doc` along its `<section>` hierarchy into RAG / search-index `DocChunk`s
/// carrying full ancestor `heading_path` breadcrumbs and plain-text content.
pub fn extract_chunks(doc : @ast.Doc) -> Array[@ast.DocChunk] {
  @ast.extract_chunks(doc)
}

///|
/// Extracts clean plain text across the entire `doc` (including tables and footnotes).
pub fn to_plain_text(doc : @ast.Doc) -> String {
  @ast.to_plain_text(doc)
}

///|
/// Collects all hyperlinks, images, autolinks, and email links across `doc`,
/// resolving reference definitions automatically.
pub fn collect_assets(doc : @ast.Doc) -> Array[@ast.DocAsset] {
  @ast.collect_assets(doc)
}

///|
/// Sanitizes `doc` in-place against HTML/XSS vectors (`=html` raw blocks/inlines,
/// `on*` event attributes, `srcdoc`, unsafe `style`, and `javascript:`/`vbscript:`/`data:` URLs).
pub fn sanitize(
  doc : @ast.Doc,
  allow_raw_html~ : Bool = false,
  allow_data_images~ : Bool = false,
) -> Unit {
  @filter.sanitize_doc(
    doc,
    options=@filter.SanitizeOptions::new(allow_raw_html~, allow_data_images~),
  )
}

///|
/// Formats a `Doc` AST back to canonical Djot markup (`djot -t djot`).
pub fn render_djot(doc : @ast.Doc, wrap_width~ : Int32 = 0) -> String {
  @renderer.render_djot(
    doc,
    options=@renderer.DjotRenderOptions::new(wrap_width~),
  )
}

///|
/// Applies a typed AST transformation `Filter` in-place across `doc`.
pub fn apply_filter(doc : @ast.Doc, filter : @filter.Filter) -> Unit {
  @filter.apply_filter(doc, filter)
}

///|
/// Applies an array of `Filter` passes sequentially across `doc`.
pub fn apply_filters(doc : @ast.Doc, filters : Array[@filter.Filter]) -> Unit {
  @filter.apply_filters(doc, filters)
}

///|
/// Exports `Doc` as a Pandoc JSON AST (`pandoc-api-version: [1, 23]`) `Json` value.
pub fn to_pandoc(
  doc : @ast.Doc,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> Json {
  @pandoc.to_pandoc(doc, warn~)
}

///|
/// Serializes `Doc` as a Pandoc JSON AST string (`djot -t pandoc`).
pub fn to_pandoc_json(
  doc : @ast.Doc,
  compact~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> String {
  @pandoc.to_pandoc_json(doc, compact~, warn~)
}

///|
/// Imports a Pandoc JSON `Json` value into a Djot `Doc`.
pub fn from_pandoc(pandoc : Json) -> Result[@ast.Doc, String] {
  @pandoc.from_pandoc(pandoc)
}

///|
/// Parses a Pandoc JSON string into a Djot `Doc` (`djot -f pandoc`).
pub fn from_pandoc_json(json_str : String) -> Result[@ast.Doc, String] {
  @pandoc.from_pandoc_json(json_str)
}
