///|
/// Bounds-safe UTF-16 code unit reader. Returns -1 when `pos` is out of bounds.
pub fn cu_at(s : String, pos : Int32) -> Int32 {
  if pos >= 0 && pos < s.length() {
    s.code_unit_at(pos).to_int()
  } else {
    -1
  }
}

///|
/// Extracts `s[startpos ..= endpos]` using 0-based inclusive UTF-16 indices.
/// Returns `""` when `endpos < startpos`.
pub fn slice_inclusive(s : String, startpos : Int32, endpos : Int32) -> String {
  let len = s.length()
  let sp = if startpos < 0 { 0 } else { startpos }
  let ep_excl = if endpos + 1 > len { len } else { endpos + 1 }
  if ep_excl <= sp {
    ""
  } else {
    s.unsafe_substring(start=sp, end=ep_excl)
  }
}

///|
/// Extracts `s[start ..< end_excl]` safely clamped to string bounds.
pub fn slice_range(s : String, start : Int32, end_excl : Int32) -> String {
  let len = s.length()
  let sp = if start < 0 { 0 } else { start }
  let ep = if end_excl > len { len } else { end_excl }
  if ep <= sp {
    ""
  } else {
    s.unsafe_substring(start=sp, end=ep)
  }
}

///|
/// Checks whether UTF-16 code unit `c` is Unicode/JS `\s` whitespace.
pub fn is_unicode_space(c : Int32) -> Bool {
  c == 32 ||
  (c >= 9 && c <= 13) ||
  c == 0x00A0 ||
  c == 0x1680 ||
  (c >= 0x2000 && c <= 0x200A) ||
  c == 0x2028 ||
  c == 0x2029 ||
  c == 0x202F ||
  c == 0x205F ||
  c == 0x3000 ||
  c == 0xFEFF
}

///|
/// Iteratively extracts plain text content from an array of inlines,
/// excluding `FootnoteReference` and turning soft/hard breaks into `"\n"`.
/// Uses an explicit stack so 20,000+ nested spans/emphasis never overflow the call stack.
pub fn inlines_to_plain_text(inlines : Array[Inline]) -> String {
  let buf = StringBuilder()
  let stack : Array[Inline] = []
  let mut i = inlines.length() - 1
  while i >= 0 {
    stack.push(inlines[i])
    i = i - 1
  }
  while stack.pop() is Some(cur) {
    match cur {
      FootnoteReference(..) => ()
      SoftBreak(..) | HardBreak(..) => buf.write_char('\n')
      NonBreakingSpace(..) | Symb(..) => ()
      Str(text~, ..)
      | Verbatim(text~, ..)
      | RawInline(text~, ..)
      | InlineMath(text~, ..)
      | DisplayMath(text~, ..)
      | Url(text~, ..)
      | Email(text~, ..)
      | SmartPunctuation(text~, ..) => buf.write_string(text)
      Emph(children~, ..)
      | Strong(children~, ..)
      | Link(children~, ..)
      | Image(children~, ..)
      | Span(children~, ..)
      | Mark(children~, ..)
      | Superscript(children~, ..)
      | Subscript(children~, ..)
      | Insert(children~, ..)
      | Delete(children~, ..)
      | DoubleQuoted(children~, ..)
      | SingleQuoted(children~, ..) => {
        let mut j = children.length() - 1
        while j >= 0 {
          stack.push(children[j])
          j = j - 1
        }
      }
    }
  }
  buf.to_string()
}

///|
/// Normalizes reference and footnote labels (`trim` + collapse `[ \t\r\n]+` to `" "`).
pub fn normalize_label(label : String) -> String {
  let buf = StringBuilder()
  let len = label.length()
  let mut start = 0
  while start < len {
    let c = cu_at(label, start)
    if c == 32 || c == 9 || c == 10 || c == 13 {
      start = start + 1
    } else {
      break
    }
  }
  let mut end = len - 1
  while end >= start {
    let c = cu_at(label, end)
    if c == 32 || c == 9 || c == 10 || c == 13 {
      end = end - 1
    } else {
      break
    }
  }
  let trimmed = slice_inclusive(label, start, end)
  let mut in_ws = false
  for ch in trimmed {
    let c = ch.to_int()
    if c == 32 || c == 9 || c == 10 || c == 13 {
      if !in_ws {
        buf.write_char(' ')
        in_ws = true
      }
    } else {
      buf.write_char(ch)
      in_ws = false
    }
  }
  buf.to_string()
}
