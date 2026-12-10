///|
pub(all) struct DjotRenderOptions {
  wrap_width : Int32
}

///|
pub fn DjotRenderOptions::default() -> DjotRenderOptions {
  { wrap_width: 0, }
}

///|
pub fn DjotRenderOptions::new(wrap_width~ : Int32 = 0) -> DjotRenderOptions {
  { wrap_width, }
}

///|
fn is_inline_ws(node : @ast.Inline) -> Bool {
  match node {
    @ast.Inline::SoftBreak(..) | @ast.Inline::HardBreak(..) => true
    _ => false
  }
}

///|
fn begins_with_ws(children : Array[@ast.Inline]) -> Bool {
  !children.is_empty() && is_inline_ws(children[0])
}

///|
fn ends_with_ws(children : Array[@ast.Inline]) -> Bool {
  !children.is_empty() && is_inline_ws(children[children.length() - 1])
}

///|
fn ends_with_word_char(s : String) -> Bool {
  if s.is_empty() {
    return false
  }
  let c = @ast.cu_at(s, s.length() - 1)
  (c >= 97 && c <= 122) ||
  (c >= 65 && c <= 90) ||
  (c >= 48 && c <= 57) ||
  c == 95
}

///|
fn verbatim_delim(text : String, minticks : Int32) -> String {
  let seen : Map[Int32, Bool] = Map([])
  let mut i = 0
  let len = text.length()
  while i < len {
    if @ast.cu_at(text, i) == 96 {
      let start = i
      while i < len && @ast.cu_at(text, i) == 96 {
        i = i + 1
      }
      seen[i - start] = true
    } else {
      i = i + 1
    }
  }
  let mut numticks = minticks
  while seen.get(numticks) == Some(true) {
    numticks = numticks + 1
  }
  let buf = StringBuilder()
  for _k = 0; _k < numticks; _k = _k + 1 {
    buf.write_char('`')
  }
  buf.to_string()
}

///|
fn to_roman(num : Int32) -> String {
  if num < 0 || num >= 4000 {
    return "?"
  }
  let mut x = num
  let rom = StringBuilder()
  while x > 0 {
    if x >= 1000 {
      rom.write_string("M")
      x = x - 1000
    } else if x >= 900 {
      rom.write_string("CM")
      x = x - 900
    } else if x >= 500 {
      rom.write_string("D")
      x = x - 500
    } else if x >= 400 {
      rom.write_string("CD")
      x = x - 400
    } else if x >= 100 {
      rom.write_string("C")
      x = x - 100
    } else if x >= 90 {
      rom.write_string("XC")
      x = x - 90
    } else if x >= 50 {
      rom.write_string("L")
      x = x - 50
    } else if x >= 40 {
      rom.write_string("XL")
      x = x - 40
    } else if x >= 10 {
      rom.write_string("X")
      x = x - 10
    } else if x == 9 {
      rom.write_string("IX")
      x = x - 9
    } else if x >= 5 {
      rom.write_string("V")
      x = x - 5
    } else if x == 4 {
      rom.write_string("IV")
      x = x - 4
    } else {
      rom.write_string("I")
      x = x - 1
    }
  }
  rom.to_string()
}

///|
fn to_ascii_lower(s : String) -> String {
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c >= 65 && c <= 90 {
      buf.write_char((c + 32).unsafe_to_char())
    } else {
      buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn format_list_number(num : Int32, style : String) -> String {
  let has_open = !style.is_empty() && @ast.cu_at(style, 0) == 40
  let suffix = if !style.is_empty() &&
    @ast.cu_at(style, style.length() - 1) == 46 {
    "."
  } else {
    ")"
  }
  let fmt_buf = StringBuilder()
  for i = 0; i < style.length(); i = i + 1 {
    let c = @ast.cu_at(style, i)
    if c != 40 && c != 41 && c != 46 {
      fmt_buf.write_char(c.unsafe_to_char())
    }
  }
  let num_format = fmt_buf.to_string()
  let num_str = match num_format {
    "1" => num.to_string()
    "a" => {
      let off = (num - 1) % 26
      let idx = if off < 0 { off + 26 } else { off }
      let b = StringBuilder()
      b.write_char((97 + idx).unsafe_to_char())
      b.to_string()
    }
    "A" => {
      let off = (num - 1) % 26
      let idx = if off < 0 { off + 26 } else { off }
      let b = StringBuilder()
      b.write_char((65 + idx).unsafe_to_char())
      b.to_string()
    }
    "i" => to_ascii_lower(to_roman(num))
    "I" => to_roman(num)
    _ => num.to_string()
  }
  (if has_open { "(" } else { "" }) + num_str + suffix
}

///|
fn split_on_space_runs(s : String) -> Array[String] {
  let parts : Array[String] = []
  let len = s.length()
  let mut i = 0
  let mut seg_start = 0
  while i < len {
    if @ast.cu_at(s, i) == 32 {
      parts.push(@ast.slice_range(s, seg_start, i))
      while i < len && @ast.cu_at(s, i) == 32 {
        i = i + 1
      }
      seg_start = i
    } else {
      i = i + 1
    }
  }
  parts.push(@ast.slice_range(s, seg_start, len))
  parts
}

///|
fn split_lines_trim_trailing_empty(s : String) -> Array[String] {
  let lines : Array[String] = []
  let len = s.length()
  let mut seg_start = 0
  let mut i = 0
  while i < len {
    let c = @ast.cu_at(s, i)
    if c == 13 && @ast.cu_at(s, i + 1) == 10 {
      lines.push(@ast.slice_range(s, seg_start, i))
      i = i + 2
      seg_start = i
    } else if c == 10 {
      lines.push(@ast.slice_range(s, seg_start, i))
      i = i + 1
      seg_start = i
    } else {
      i = i + 1
    }
  }
  lines.push(@ast.slice_range(s, seg_start, len))
  if !lines.is_empty() && lines[lines.length() - 1] == "" {
    ignore(lines.pop())
  }
  lines
}

///|
fn has_trailing_spaces_or_empty(s : String) -> Bool {
  s.is_empty() || @ast.cu_at(s, s.length() - 1) == 32
}

///|
fn strip_trailing_spaces(s : String) -> String {
  let mut end = s.length()
  while end > 0 && @ast.cu_at(s, end - 1) == 32 {
    end = end - 1
  }
  @ast.slice_range(s, 0, end)
}

///|
fn is_all_space_cr_lf(s : String) -> Bool {
  if s.is_empty() {
    return false
  }
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c != 32 && c != 13 && c != 10 {
      return false
    }
  }
  true
}

///|
fn repeat_char(ch : Char, n : Int32) -> String {
  let buf = StringBuilder()
  for _i = 0; _i < n; _i = _i + 1 {
    buf.write_char(ch)
  }
  buf.to_string()
}

///|
priv struct DjotWriter {
  mut wrap_width : Int32
  prefixes : Array[String]
  buffer : Array[String]
  mut start_of_line : Bool
  mut end_of_prefix : Int32
  mut column : Int32
  mut needs_blank_line : Bool
}

///|
fn DjotWriter::new(wrap_width : Int32) -> DjotWriter {
  {
    wrap_width,
    prefixes: [],
    buffer: [],
    start_of_line: true,
    end_of_prefix: 0,
    column: 0,
    needs_blank_line: false,
  }
}

///|
fn DjotWriter::escape_text(self : DjotWriter, s : String) -> String {
  let buf = StringBuilder()
  let len = s.length()
  let mut i = 0
  while i < len {
    let c = @ast.cu_at(s, i)
    let next_c = @ast.cu_at(s, i + 1)
    if c >= 0xD800 && c <= 0xDBFF && next_c >= 0xDC00 && next_c <= 0xDFFF {
      buf.write_string(@ast.slice_range(s, i, i + 2))
      i = i + 2
      continue
    }
    let should_esc = match c {
      // ~ ` ' " $ { } [ ] ^ < > \ * _ |
      126
      | 96
      | 39
      | 34
      | 36
      | 123
      | 125
      | 91
      | 93
      | 94
      | 60
      | 62
      | 92
      | 42
      | 95
      | 124 => true
      45 => next_c == 45 // --
      33 => next_c == 91 // ![
      46 => next_c == 46 // ..
      _ => false
    }
    if should_esc {
      buf.write_char('\\')
    }
    buf.write_char(c.unsafe_to_char())
    i = i + 1
  }
  let escaped = buf.to_string()
  if (self.column == 0 || self.column == self.end_of_prefix) &&
    !escaped.is_empty() &&
    @ast.cu_at(escaped, 0) == 35 {
    "\\" + escaped
  } else {
    escaped
  }
}

///|
fn DjotWriter::lit(self : DjotWriter, s : String) -> Unit {
  self.buffer.push(s)
  self.column = self.column + s.length()
  self.start_of_line = false
}

///|
fn DjotWriter::out(self : DjotWriter, s : String) -> Unit {
  self.lit(self.escape_text(s))
}

///|
fn DjotWriter::blankline(self : DjotWriter) -> Unit {
  self.needs_blank_line = true
}

///|
fn DjotWriter::newline(self : DjotWriter) -> Unit {
  if self.end_of_prefix == self.column {
    while !self.buffer.is_empty() &&
          has_trailing_spaces_or_empty(self.buffer[self.buffer.length() - 1]) {
      let trimmed = strip_trailing_spaces(self.buffer[self.buffer.length() - 1])
      self.buffer[self.buffer.length() - 1] = trimmed
      if trimmed == "" {
        ignore(self.buffer.pop())
      }
    }
  }
  self.end_of_prefix = 0
  self.column = 0
  self.buffer.push("\n")
  if !self.prefixes.is_empty() {
    for p in self.prefixes {
      self.buffer.push(p)
      self.column = self.column + p.length()
    }
    self.end_of_prefix = self.column
  }
  self.start_of_line = true
}

///|
fn DjotWriter::cr(self : DjotWriter) -> Unit {
  if !self.start_of_line {
    self.newline()
  }
}

///|
fn DjotWriter::do_blank_lines(self : DjotWriter) -> Unit {
  if self.needs_blank_line {
    self.cr()
    self.newline()
    self.needs_blank_line = false
  }
}

///|
fn DjotWriter::wrap(self : DjotWriter) -> Unit {
  if self.wrap_width <= 0 {
    return
  }
  let mut idx = self.buffer.length() - 1
  if !self.start_of_line &&
    !self.buffer.is_empty() &&
    self.column > self.wrap_width {
    while idx >= 0 {
      let lastbuff = self.buffer[idx]
      if lastbuff == " " {
        break
      } else if is_all_space_cr_lf(lastbuff) {
        return
      }
      idx = idx - 1
    }
    if idx < 0 {
      return
    }
  }
  if idx < self.buffer.length() - 1 {
    let excess : Array[String] = []
    for k = idx + 1; k < self.buffer.length(); k = k + 1 {
      excess.push(self.buffer[k])
    }
    while self.buffer.length() > idx + 1 {
      ignore(self.buffer.pop())
    }
    if !self.buffer.is_empty() && self.buffer[self.buffer.length() - 1] == " " {
      ignore(self.buffer.pop())
    }
    self.newline()
    self.start_of_line = true
    for item in excess {
      self.buffer.push(item)
      self.column = self.column + item.length()
      self.start_of_line = false
    }
  }
}

///|
fn DjotWriter::space(self : DjotWriter) -> Unit {
  self.wrap()
  self.lit(" ")
}

///|
fn DjotWriter::soft_break(self : DjotWriter) -> Unit {
  if self.wrap_width == 0 {
    self.newline()
  } else {
    self.space()
  }
}

///|
fn DjotWriter::needs_braces(
  self : DjotWriter,
  children : Array[@ast.Inline],
) -> Bool {
  begins_with_ws(children) ||
  ends_with_ws(children) ||
  (
    !self.buffer.is_empty() &&
    ends_with_word_char(self.buffer[self.buffer.length() - 1])
  )
}

///|
fn DjotWriter::verbatim_node(self : DjotWriter, text : String) -> Unit {
  let ticks = verbatim_delim(text, 1)
  self.lit(ticks)
  if !text.is_empty() && @ast.cu_at(text, 0) == 96 {
    self.lit(" ")
  }
  self.lit(text)
  if !text.is_empty() && @ast.cu_at(text, text.length() - 1) == 96 {
    self.lit(" ")
  }
  self.lit(ticks)
}

///|
fn DjotWriter::litlines(self : DjotWriter, s : String) -> Unit {
  for ln in split_lines_trim_trailing_empty(s) {
    self.lit(ln)
    self.cr()
  }
}

///|
fn DjotWriter::render_attributes(
  self : DjotWriter,
  attrs_opt : @ast.Attributes?,
  is_block : Bool,
) -> Unit {
  let attrs = match attrs_opt {
    Some(a) if !a.is_empty() => a
    _ => return
  }
  self.lit("{")
  let mut isfirst = true
  if is_block {
    self.prefixes.push(" ")
  }
  for entry in attrs.entries {
    if !isfirst {
      self.space()
    }
    let k = entry.0
    let v = entry.1
    if k == "id" {
      self.lit("#")
      self.lit(v)
    } else if k == "class" {
      let classes = split_on_space_runs(v)
      let mut first_cls = true
      for cls in classes {
        if !cls.is_empty() {
          if !first_cls {
            self.space()
          }
          self.lit(".")
          self.lit(cls)
          first_cls = false
        }
      }
    } else {
      self.lit(k)
      self.lit("=\"")
      self.out(v)
      self.lit("\"")
    }
    isfirst = false
  }
  if is_block {
    ignore(self.prefixes.pop())
  }
  self.lit("}")
}

///|
fn DjotWriter::render_inlines(
  self : DjotWriter,
  children : Array[@ast.Inline],
) -> Unit {
  for ch in children {
    self.render_inline(ch)
  }
  if !children.is_empty() {
    self.wrap()
  }
}

///|
fn DjotWriter::render_inline_container(
  self : DjotWriter,
  delim : String,
  force_braces : Bool,
  children : Array[@ast.Inline],
) -> Unit {
  let use_braces = force_braces || self.needs_braces(children)
  if use_braces {
    self.lit("{")
  }
  self.lit(delim)
  self.render_inlines(children)
  self.lit(delim)
  if use_braces {
    self.lit("}")
  }
}

///|
fn DjotWriter::render_inline(self : DjotWriter, node : @ast.Inline) -> Unit {
  self.do_blank_lines()
  match node {
    @ast.Inline::Str(text~, ..) => {
      let parts = split_on_space_runs(text)
      for i = 0; i < parts.length(); i = i + 1 {
        if i > 0 {
          self.space()
        }
        self.out(parts[i])
      }
    }
    @ast.Inline::SoftBreak(..) => self.soft_break()
    @ast.Inline::HardBreak(..) => {
      self.lit("\\")
      self.wrap()
      self.newline()
    }
    @ast.Inline::SmartPunctuation(text~, ..) => self.lit(text)
    @ast.Inline::NonBreakingSpace(..) => self.lit("\\ ")
    @ast.Inline::SingleQuoted(children~, ..) =>
      self.render_inline_container("'", false, children)
    @ast.Inline::DoubleQuoted(children~, ..) =>
      self.render_inline_container("\"", false, children)
    @ast.Inline::Emph(children~, ..) =>
      self.render_inline_container("_", false, children)
    @ast.Inline::Strong(children~, ..) =>
      self.render_inline_container("*", false, children)
    @ast.Inline::Superscript(children~, ..) =>
      self.render_inline_container("^", false, children)
    @ast.Inline::Subscript(children~, ..) =>
      self.render_inline_container("~", false, children)
    @ast.Inline::Mark(children~, ..) =>
      self.render_inline_container("=", true, children)
    @ast.Inline::Delete(children~, ..) =>
      self.render_inline_container("-", true, children)
    @ast.Inline::Insert(children~, ..) =>
      self.render_inline_container("+", true, children)
    @ast.Inline::FootnoteReference(text~, ..) => self.lit("[^" + text + "]")
    @ast.Inline::Symb(symbol~, ..) => self.lit(":" + symbol + ":")
    @ast.Inline::Email(text~, ..) => self.lit("<" + text + ">")
    @ast.Inline::Url(text~, ..) => self.lit("<" + text + ">")
    @ast.Inline::Span(children~, ..) => {
      self.lit("[")
      self.render_inlines(children)
      self.lit("]")
    }
    @ast.Inline::Link(destination~, reference~, children~, ..) => {
      self.lit("[")
      self.render_inlines(children)
      self.lit("]")
      match reference {
        Some(r) => {
          self.lit("[")
          if r != @ast.inlines_to_plain_text(children) {
            self.lit(r)
          }
          self.lit("]")
        }
        None =>
          match destination {
            Some(d) if !d.is_empty() => {
              self.lit("(")
              self.lit(d)
              self.lit(")")
            }
            _ => self.lit("()")
          }
      }
    }
    @ast.Inline::Image(destination~, reference~, children~, ..) => {
      self.lit("![")
      self.render_inlines(children)
      self.lit("]")
      match reference {
        Some(r) => {
          self.lit("[")
          if r != @ast.inlines_to_plain_text(children) {
            self.lit(r)
          }
          self.lit("]")
        }
        None =>
          match destination {
            Some(d) if !d.is_empty() => {
              self.lit("(")
              self.lit(d)
              self.lit(")")
            }
            _ => self.lit("()")
          }
      }
    }
    @ast.Inline::RawInline(format~, text~, ..) => {
      self.verbatim_node(text)
      self.lit("{=" + format + "}")
    }
    @ast.Inline::Verbatim(text~, ..) => self.verbatim_node(text)
    @ast.Inline::InlineMath(text~, ..) => {
      self.lit("$")
      self.verbatim_node(text)
    }
    @ast.Inline::DisplayMath(text~, ..) => {
      self.lit("$$")
      self.verbatim_node(text)
    }
  }
  self.render_attributes(node.meta().attributes, false)
}

///|
fn DjotWriter::render_blocks(
  self : DjotWriter,
  blocks : Array[@ast.Block],
) -> Unit {
  for b in blocks {
    self.render_block(b)
  }
}

///|
fn DjotWriter::render_block(self : DjotWriter, node : @ast.Block) -> Unit {
  self.do_blank_lines()
  if node.meta().attributes is Some(a) && !a.is_empty() {
    self.render_attributes(Some(a), true)
    self.cr()
  }
  match node {
    @ast.Block::Para(children~, ..) => {
      self.render_inlines(children)
      self.blankline()
    }
    @ast.Block::ThematicBreak(..) => {
      self.lit("* * * * *")
      self.blankline()
    }
    @ast.Block::Div(children~, ..) => {
      self.lit(":::")
      self.cr()
      self.render_blocks(children)
      self.cr()
      self.lit(":::")
      self.blankline()
    }
    @ast.Block::Heading(level~, children~, ..) => {
      let hashes = repeat_char('#', level) + " "
      self.lit(hashes)
      self.prefixes.push(hashes)
      self.render_inlines(children)
      ignore(self.prefixes.pop())
      self.blankline()
    }
    @ast.Block::BlockQuote(children~, ..) => {
      self.prefixes.push("> ")
      self.lit("> ")
      self.render_blocks(children)
      ignore(self.prefixes.pop())
      self.blankline()
    }
    @ast.Block::Section(children~, ..) => self.render_blocks(children)
    @ast.Block::CodeBlock(lang~, text~, ..) => {
      let ticks = verbatim_delim(text, 3)
      self.lit(ticks)
      match lang {
        Some(l) if !l.is_empty() => self.lit(" " + l)
        _ => ()
      }
      self.cr()
      self.litlines(text)
      self.cr()
      self.lit(ticks)
      self.blankline()
    }
    @ast.Block::RawBlock(format~, text~, ..) => {
      let ticks = verbatim_delim(text, 3)
      self.lit(ticks)
      self.lit(" =" + format)
      self.cr()
      self.litlines(text)
      self.cr()
      self.lit(ticks)
      self.blankline()
    }
    @ast.Block::DefinitionList(items~, ..) =>
      for i = 0; i < items.length(); i = i + 1 {
        let item = items[i]
        if i > 0 {
          self.newline()
        }
        self.lit(":")
        self.needs_blank_line = false
        self.space()
        self.prefixes.push("  ")
        self.do_blank_lines()
        self.render_inlines(item.term.children)
        self.blankline()
        self.do_blank_lines()
        self.render_blocks(item.definition.children)
        ignore(self.prefixes.pop())
      }
    @ast.Block::OrderedList(style~, tight~, start~, items~, ..) => {
      let st = start.unwrap_or(1)
      for i = 0; i < items.length(); i = i + 1 {
        if i > 0 {
          self.cr()
          if !tight {
            self.newline()
          }
        }
        let marker = format_list_number(st + i, style)
        self.lit(marker)
        self.needs_blank_line = false
        self.space()
        self.prefixes.push(repeat_char(' ', marker.length() + 1))
        self.render_blocks(items[i].children)
        ignore(self.prefixes.pop())
      }
      if tight {
        self.blankline()
      }
    }
    @ast.Block::BulletList(style~, tight~, items~, ..) => {
      for i = 0; i < items.length(); i = i + 1 {
        if i > 0 {
          self.cr()
          if !tight {
            self.newline()
          }
        }
        self.lit(style)
        self.needs_blank_line = false
        self.space()
        self.prefixes.push(repeat_char(' ', style.length() + 1))
        self.render_blocks(items[i].children)
        ignore(self.prefixes.pop())
      }
      if tight {
        self.blankline()
      }
    }
    @ast.Block::TaskList(tight~, items~, ..) => {
      for i = 0; i < items.length(); i = i + 1 {
        if i > 0 {
          self.cr()
          if !tight {
            self.newline()
          }
        }
        self.needs_blank_line = false
        let box = match items[i].checkbox {
          @ast.CheckboxStatus::Checked => "X"
          @ast.CheckboxStatus::Unchecked => " "
        }
        self.lit("- [\{box}]")
        self.space()
        self.prefixes.push("      ")
        self.render_blocks(items[i].children)
        ignore(self.prefixes.pop())
      }
      if tight {
        self.blankline()
      }
    }
    @ast.Block::Table(caption~, rows~, ..) => {
      let render_sep = fn(head_row : @ast.Row) {
        for j = 0; j < head_row.cells.length(); j = j + 1 {
          if j == 0 {
            self.lit("|")
          }
          match head_row.cells[j].align {
            @ast.Alignment::Left => self.lit(":--")
            @ast.Alignment::Right => self.lit("--:")
            @ast.Alignment::Center => self.lit(":-:")
            @ast.Alignment::DefaultAlign => self.lit("---")
          }
          self.lit("|")
        }
        self.cr()
      }
      for i = 0; i < rows.length(); i = i + 1 {
        let row = rows[i]
        if !row.head && i > 0 && rows[i - 1].head {
          render_sep(rows[i - 1])
        }
        for j = 0; j < row.cells.length(); j = j + 1 {
          if j == 0 {
            self.lit("|")
          }
          let old_w = self.wrap_width
          self.wrap_width = -1
          self.render_inlines(row.cells[j].children)
          self.wrap_width = old_w
          self.lit("|")
        }
        self.cr()
      }
      if !rows.is_empty() && rows[rows.length() - 1].head {
        render_sep(rows[rows.length() - 1])
      }
      if !caption.children.is_empty() {
        self.newline()
        self.lit("^ ")
        self.needs_blank_line = false
        self.prefixes.push("  ")
        self.render_inlines(caption.children)
        ignore(self.prefixes.pop())
        self.blankline()
      }
      self.blankline()
    }
  }
}

///|
fn DjotWriter::render_reference(self : DjotWriter, r : @ast.Reference) -> Unit {
  self.do_blank_lines()
  if r.meta.attributes is Some(a) && !a.is_empty() {
    self.render_attributes(Some(a), true)
    self.cr()
  }
  self.lit("[")
  self.lit(r.label)
  self.lit("]:")
  self.prefixes.push("  ")
  self.space()
  self.lit(r.destination)
  self.wrap()
  ignore(self.prefixes.pop())
  self.blankline()
}

///|
fn DjotWriter::render_footnote(self : DjotWriter, f : @ast.Footnote) -> Unit {
  self.do_blank_lines()
  if f.meta.attributes is Some(a) && !a.is_empty() {
    self.render_attributes(Some(a), true)
    self.cr()
  }
  self.lit("[^" + f.label + "]:")
  self.space()
  self.needs_blank_line = false
  self.prefixes.push("  ")
  self.render_blocks(f.children)
  ignore(self.prefixes.pop())
  self.blankline()
}

///|
/// Formats a parsed Djot `Doc` back to canonical Djot markup (`renderDjot`).
pub fn render_djot(
  doc : @ast.Doc,
  options~ : DjotRenderOptions = DjotRenderOptions::default(),
) -> String {
  let w = DjotWriter::new(options.wrap_width)
  w.do_blank_lines()
  if doc.meta.attributes is Some(a) && !a.is_empty() {
    w.render_attributes(Some(a), true)
    w.cr()
  }
  w.render_blocks(doc.children)
  w.prefixes.clear()
  w.cr()
  if !doc.references.is_empty() {
    w.cr()
    w.newline()
  }
  for _k, r in doc.references {
    w.render_reference(r)
  }
  for _k, f in doc.footnotes {
    w.render_footnote(f)
  }
  w.prefixes.clear()
  w.cr()

  let out = StringBuilder()
  for piece in w.buffer {
    out.write_string(piece)
  }
  out.to_string()
}
