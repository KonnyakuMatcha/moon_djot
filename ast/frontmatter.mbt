///|
/// Leading YAML (`---`) or TOML (`+++`) document frontmatter extracted before Djot parsing.
#derive(Eq, @debug.Debug)
pub(all) struct Frontmatter {
  format : String
  raw : String
  entries : Array[(String, String)]
  list_entries : Map[String, Array[String]]
  end_line : Int32
  code_unit_offset : Int32
}

///|
pub fn Frontmatter::get(self : Frontmatter, key : String) -> String? {
  for pair in self.entries {
    if pair.0 == key {
      return Some(pair.1)
    }
  }
  None
}

///|
pub fn Frontmatter::get_list(self : Frontmatter, key : String) -> Array[String] {
  match self.list_entries.get(key) {
    Some(arr) => arr
    None => []
  }
}

///|
fn trim_horiz_ws(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end {
    let c = cu_at(s, start)
    if c == 32 || c == 9 {
      start = start + 1
    } else {
      break
    }
  }
  while end > start {
    let c = cu_at(s, end - 1)
    if c == 32 || c == 9 {
      end = end - 1
    } else {
      break
    }
  }
  slice_range(s, start, end)
}

///|
fn unquote_scalar(s : String) -> String {
  let t = trim_horiz_ws(s)
  let len = t.length()
  if len >= 2 {
    let first = cu_at(t, 0)
    let last = cu_at(t, len - 1)
    if (first == 34 && last == 34) || (first == 39 && last == 39) {
      let inner = slice_range(t, 1, len - 1)
      if first == 34 {
        let buf = StringBuilder()
        let mut i = 0
        while i < inner.length() {
          let c = cu_at(inner, i)
          if c == 92 && i + 1 < inner.length() {
            let nxt = cu_at(inner, i + 1)
            match nxt {
              110 => buf.write_char('\n')
              116 => buf.write_char('\t')
              34 => buf.write_char('"')
              92 => buf.write_char('\\')
              _ => buf.write_char(nxt.unsafe_to_char())
            }
            i = i + 2
          } else {
            buf.write_char(c.unsafe_to_char())
            i = i + 1
          }
        }
        return buf.to_string()
      }
      return inner
    }
  }
  t
}

///|
fn parse_inline_bracket_list(val : String) -> Array[String]? {
  let t = trim_horiz_ws(val)
  let len = t.length()
  if len < 2 || cu_at(t, 0) != 91 || cu_at(t, len - 1) != 93 {
    return None
  }
  let inner = trim_horiz_ws(slice_range(t, 1, len - 1))
  if inner.is_empty() {
    return Some([])
  }
  let items : Array[String] = []
  let mut seg_start = 0
  let mut in_quote = 0
  let mut i = 0
  while i < inner.length() {
    let c = cu_at(inner, i)
    if in_quote != 0 {
      if c == 92 && i + 1 < inner.length() {
        i = i + 2
        continue
      }
      if c == in_quote {
        in_quote = 0
      }
    } else if c == 34 || c == 39 {
      in_quote = c
    } else if c == 44 {
      items.push(unquote_scalar(slice_range(inner, seg_start, i)))
      seg_start = i + 1
    }
    i = i + 1
  }
  items.push(unquote_scalar(slice_range(inner, seg_start, inner.length())))
  Some(items)
}

///|
fn is_valid_fm_key(k : String) -> Bool {
  if k.is_empty() {
    return false
  }
  for i = 0; i < k.length(); i = i + 1 {
    let c = cu_at(k, i)
    let ok = (c >= 97 && c <= 122) ||
      (c >= 65 && c <= 90) ||
      (c >= 48 && c <= 57) ||
      c == 95 ||
      c == 45 ||
      c == 46
    if !ok {
      return false
    }
  }
  true
}

///|
/// Extracts leading YAML (`---`) or TOML (`+++`) frontmatter from `input`,
/// returning `(Some(frontmatter), remaining_body)` when a valid metadata block
/// is present, or `(None, input)` otherwise.
pub fn extract_frontmatter(input : String) -> (Frontmatter?, String) {
  let len = input.length()
  let start0 = if len > 0 && cu_at(input, 0) == 0xFEFF { 1 } else { 0 }
  if len - start0 < 4 {
    return (None, input)
  }
  let f0 = cu_at(input, start0)
  if !(f0 == 45 || f0 == 43) {
    return (None, input)
  }
  if cu_at(input, start0 + 1) != f0 || cu_at(input, start0 + 2) != f0 {
    return (None, input)
  }
  let fence_str = if f0 == 45 { "---" } else { "+++" }
  let format = if f0 == 45 { "yaml" } else { "toml" }
  let sep_char = if f0 == 45 { 58 } else { 61 } // ':' for YAML, '=' for TOML

  // Verify rest of opening fence line is only horizontal whitespace + newline
  let mut pos = start0 + 3
  while pos < len && (cu_at(input, pos) == 32 || cu_at(input, pos) == 9) {
    pos = pos + 1
  }
  if pos >= len {
    return (None, input)
  }
  if cu_at(input, pos) == 13 && pos + 1 < len && cu_at(input, pos + 1) == 10 {
    pos = pos + 2
  } else if cu_at(input, pos) == 10 {
    pos = pos + 1
  } else {
    return (None, input)
  }

  let raw_start = pos
  let mut line_no = 1
  let lines : Array[String] = []
  let mut found_close = false
  let mut raw_end = pos
  let mut body_start = pos

  while pos <= len {
    let line_start = pos
    while pos < len && cu_at(input, pos) != 10 && cu_at(input, pos) != 13 {
      pos = pos + 1
    }
    let line_str = slice_range(input, line_start, pos)
    let next_pos = if pos < len {
      if cu_at(input, pos) == 13 && pos + 1 < len && cu_at(input, pos + 1) == 10 {
        pos + 2
      } else {
        pos + 1
      }
    } else {
      pos
    }
    line_no = line_no + 1
    if trim_horiz_ws(line_str) == fence_str {
      found_close = true
      raw_end = line_start
      body_start = next_pos
      break
    }
    if pos >= len {
      break
    }
    lines.push(line_str)
    pos = next_pos
  }

  if !found_close {
    return (None, input)
  }

  let entries : Array[(String, String)] = []
  let list_entries : Map[String, Array[String]] = Map([])
  let mut current_list_key : String? = None
  let mut saw_metadata_entry = false
  let mut section_prefix = ""

  for line in lines {
    let trimmed = trim_horiz_ws(line)
    if trimmed.is_empty() || cu_at(trimmed, 0) == 35 {
      continue
    }
    // TOML [section] header
    if format == "toml" &&
      trimmed.length() >= 3 &&
      cu_at(trimmed, 0) == 91 &&
      cu_at(trimmed, trimmed.length() - 1) == 93 {
      let sec = trim_horiz_ws(slice_range(trimmed, 1, trimmed.length() - 1))
      if is_valid_fm_key(sec) {
        section_prefix = sec + "."
        saw_metadata_entry = true
        continue
      } else {
        return (None, input)
      }
    }
    // YAML multiline `- item` list entry
    if format == "yaml" &&
      trimmed.length() >= 2 &&
      cu_at(trimmed, 0) == 45 &&
      (cu_at(trimmed, 1) == 32 || cu_at(trimmed, 1) == 9) {
      match current_list_key {
        Some(lk) => {
          let item_val = unquote_scalar(
            slice_range(trimmed, 2, trimmed.length()),
          )
          match list_entries.get(lk) {
            Some(arr) => arr.push(item_val)
            None => list_entries[lk] = [item_val]
          }
          continue
        }
        None => return (None, input)
      }
    }
    // Find key separator (`:` or `=`)
    let mut sep_idx = -1
    for j = 0; j < trimmed.length(); j = j + 1 {
      if cu_at(trimmed, j) == sep_char {
        sep_idx = j
        break
      }
    }
    if sep_idx <= 0 {
      return (None, input)
    }
    let raw_key = trim_horiz_ws(slice_range(trimmed, 0, sep_idx))
    if !is_valid_fm_key(raw_key) {
      return (None, input)
    }
    let full_key = section_prefix + raw_key
    let val_part = trim_horiz_ws(
      slice_range(trimmed, sep_idx + 1, trimmed.length()),
    )
    saw_metadata_entry = true
    if format == "yaml" && val_part.is_empty() {
      current_list_key = Some(full_key)
      list_entries[full_key] = []
    } else {
      current_list_key = None
      match parse_inline_bracket_list(val_part) {
        Some(arr) => {
          list_entries[full_key] = arr
          entries.push((full_key, arr.join(", ")))
        }
        None => entries.push((full_key, unquote_scalar(val_part)))
      }
    }
  }

  // Empty `---\n---` is valid empty frontmatter; non-empty without metadata keys is rejected
  if !lines.is_empty() && !saw_metadata_entry {
    for line in lines {
      let t = trim_horiz_ws(line)
      if !t.is_empty() && cu_at(t, 0) != 35 {
        return (None, input)
      }
    }
  }

  let raw = slice_range(input, raw_start, raw_end)
  let body = slice_range(input, body_start, len)
  (
    Some({
      format,
      raw,
      entries,
      list_entries,
      end_line: line_no,
      code_unit_offset: body_start,
    }),
    body,
  )
}

///|
fn shift_loc(
  loc : SourceLoc,
  line_delta : Int32,
  offset_delta : Int32,
) -> SourceLoc {
  {
    line: loc.line + line_delta,
    col: loc.col,
    offset: loc.offset + offset_delta,
  }
}

///|
fn shift_meta(
  meta : NodeMeta,
  line_delta : Int32,
  offset_delta : Int32,
) -> Unit {
  match meta.pos {
    Some(p) =>
      meta.pos = Some({
        start: shift_loc(p.start, line_delta, offset_delta),
        end: shift_loc(p.end, line_delta, offset_delta),
      })
    None => ()
  }
}

///|
fn shift_inlines_iter(
  root_inlines : Array[Inline],
  line_delta : Int32,
  offset_delta : Int32,
) -> Unit {
  let stack : Array[Array[Inline]] = [root_inlines]
  while stack.pop() is Some(arr) {
    for node in arr {
      shift_meta(node.meta(), line_delta, offset_delta)
      match node {
        Inline::Emph(children~, ..)
        | Inline::Strong(children~, ..)
        | Inline::Link(children~, ..)
        | Inline::Image(children~, ..)
        | Inline::Span(children~, ..)
        | Inline::Mark(children~, ..)
        | Inline::Superscript(children~, ..)
        | Inline::Subscript(children~, ..)
        | Inline::Insert(children~, ..)
        | Inline::Delete(children~, ..)
        | Inline::DoubleQuoted(children~, ..)
        | Inline::SingleQuoted(children~, ..) =>
          if !children.is_empty() {
            stack.push(children)
          }
        _ => ()
      }
    }
  }
}

///|
fn shift_blocks_iter(
  root_blocks : Array[Block],
  line_delta : Int32,
  offset_delta : Int32,
) -> Unit {
  let stack : Array[Array[Block]] = [root_blocks]
  while stack.pop() is Some(arr) {
    for b in arr {
      shift_meta(b.meta(), line_delta, offset_delta)
      match b {
        Block::Para(children~, ..) | Block::Heading(children~, ..) =>
          shift_inlines_iter(children, line_delta, offset_delta)
        Block::Section(children~, ..)
        | Block::Div(children~, ..)
        | Block::BlockQuote(children~, ..) =>
          if !children.is_empty() {
            stack.push(children)
          }
        Block::BulletList(items~, ..) | Block::OrderedList(items~, ..) =>
          for it in items {
            shift_meta(it.meta, line_delta, offset_delta)
            if !it.children.is_empty() {
              stack.push(it.children)
            }
          }
        Block::TaskList(items~, ..) =>
          for it in items {
            shift_meta(it.meta, line_delta, offset_delta)
            if !it.children.is_empty() {
              stack.push(it.children)
            }
          }
        Block::DefinitionList(items~, ..) =>
          for it in items {
            shift_meta(it.meta, line_delta, offset_delta)
            shift_meta(it.term.meta, line_delta, offset_delta)
            shift_inlines_iter(it.term.children, line_delta, offset_delta)
            shift_meta(it.definition.meta, line_delta, offset_delta)
            if !it.definition.children.is_empty() {
              stack.push(it.definition.children)
            }
          }
        Block::Table(caption~, rows~, ..) => {
          shift_meta(caption.meta, line_delta, offset_delta)
          shift_inlines_iter(caption.children, line_delta, offset_delta)
          for r in rows {
            shift_meta(r.meta, line_delta, offset_delta)
            for c in r.cells {
              shift_meta(c.meta, line_delta, offset_delta)
              shift_inlines_iter(c.children, line_delta, offset_delta)
            }
          }
        }
        Block::ThematicBreak(..) | Block::CodeBlock(..) | Block::RawBlock(..) =>
          ()
      }
    }
  }
}

///|
/// Shifts every `SourceLoc` in `doc` by `line_delta` lines and `offset_delta`
/// UTF-16 code units so stripped frontmatter preserves exact original file coordinates.
pub fn shift_doc_positions(
  doc : Doc,
  line_delta : Int32,
  offset_delta : Int32,
) -> Unit {
  if line_delta == 0 && offset_delta == 0 {
    return
  }
  shift_meta(doc.meta, line_delta, offset_delta)
  shift_blocks_iter(doc.children, line_delta, offset_delta)
  for _k, r in doc.references {
    shift_meta(r.meta, line_delta, offset_delta)
  }
  for _k, r in doc.auto_references {
    shift_meta(r.meta, line_delta, offset_delta)
  }
  for _k, fn_node in doc.footnotes {
    shift_meta(fn_node.meta, line_delta, offset_delta)
    shift_blocks_iter(fn_node.children, line_delta, offset_delta)
  }
}
