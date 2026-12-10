///|
#derive(Eq)
priv enum ContentType {
  NoneContent
  InlineContent
  BlockContent
  TextContent
  CellsContent
  AttributesContent
  ListItemContent
}

///|
#derive(Eq)
priv enum SpecKind {
  ParaSpec
  BlockQuoteSpec
  HeadingSpec
  CaptionSpec
  FootnoteSpec
  ReferenceDefSpec
  ThematicBreakSpec
  ListSpec
  ListItemSpec
  TableSpec
  AttributesSpec
  FencedDivSpec
  CodeBlockSpec
}

///|
priv struct BlockSpec {
  kind : SpecKind
  container_type : ContentType
  content : ContentType
}

///|
priv struct Container {
  kind : SpecKind
  container_type : ContentType
  content : ContentType
  mut indent : Int32
  mut inline_parser : @inline.InlineParser?
  mut attribute_parser : @attr.AttributeParser?
  // Spec-specific state fields
  mut level : Int32
  mut styles : Array[String]
  mut attr_status : @attr.AttrStatus
  mut startpos : Int32
  mut slices : Array[(Int32, Int32)]
  mut colons : Int32
  mut fence_char : Int32
  mut fence_len : Int32
  mut end_fence_sp : Int32?
  mut end_fence_ep : Int32?
}

///|
fn Container::new(spec : BlockSpec) -> Container {
  {
    kind: spec.kind,
    container_type: spec.container_type,
    content: spec.content,
    indent: 0,
    inline_parser: None,
    attribute_parser: None,
    level: 0,
    styles: [],
    attr_status: @attr.Continue,
    startpos: 0,
    slices: [],
    colons: 0,
    fence_char: 0,
    fence_len: 0,
    end_fence_sp: None,
    end_fence_ep: None,
  }
}

///|
fn is_space_or_tab(c : Int32) -> Bool {
  c == 32 || c == 9
}

///|
fn is_eol_char(c : Int32) -> Bool {
  c == 10 || c == 13
}

///|
fn is_whitespace(c : Int32) -> Bool {
  is_space_or_tab(c) || is_eol_char(c)
}

///|
fn is_word_char(c : Int32) -> Bool {
  (c >= 97 && c <= 122) ||
  (c >= 65 && c <= 90) ||
  (c >= 48 && c <= 57) ||
  c == 95
}

///|
fn starts_with_word(subject : String, pos : Int32) -> Bool {
  let mut i = pos
  let len = subject.length()
  while i < len && is_word_char(@ast.cu_at(subject, i)) {
    i = i + 1
  }
  if i == pos || i >= len {
    return false
  }
  let c = @ast.cu_at(subject, i)
  @ast.is_unicode_space(c)
}

///|
fn spec_can_start_with(kind : SpecKind, c : Int32) -> Bool {
  if c < 0 || c >= 128 {
    return false
  }
  match kind {
    BlockQuoteSpec => c == 62 // '>'
    HeadingSpec => c == 35 // '#'
    CaptionSpec => c == 94 // '^'
    FootnoteSpec | ReferenceDefSpec => c == 91 // '['
    ThematicBreakSpec => c == 45 || c == 42 // '-' or '*'
    ListSpec | ListItemSpec =>
      c == 45 ||
      c == 42 ||
      c == 43 ||
      c == 58 ||
      c == 40 ||
      (c >= 48 && c <= 57) ||
      (c >= 97 && c <= 122) ||
      (c >= 65 && c <= 90)
    TableSpec => c == 124 // '|'
    AttributesSpec => c == 123 // '{'
    FencedDivSpec => c == 58 // ':'
    CodeBlockSpec => c == 126 || c == 96 // '~' or '`'
    ParaSpec => true
  }
}

///|
fn is_lower_roman(c : Int32) -> Bool {
  c == 105 ||
  c == 118 ||
  c == 120 ||
  c == 108 ||
  c == 99 ||
  c == 100 ||
  c == 109
}

///|
fn is_upper_roman(c : Int32) -> Bool {
  c == 73 || c == 86 || c == 88 || c == 76 || c == 67 || c == 68 || c == 77
}

///|
fn get_list_styles(marker : String) -> Array[String] {
  if marker == "+" || marker == "-" || marker == "*" || marker == ":" {
    return [marker]
  }
  let len = marker.length()
  // Task list: `^[+*-] \[[Xx ]\]$`
  if len == 5 {
    let c0 = @ast.cu_at(marker, 0)
    let c3 = @ast.cu_at(marker, 3)
    if (c0 == 43 || c0 == 42 || c0 == 45) &&
      @ast.cu_at(marker, 1) == 32 &&
      @ast.cu_at(marker, 2) == 91 &&
      (c3 == 88 || c3 == 120 || c3 == 32) &&
      @ast.cu_at(marker, 4) == 93 {
      return [@ast.slice_range(marker, 0, 1) + "X"]
    }
  }
  if len < 2 {
    return []
  }
  let has_open_paren = @ast.cu_at(marker, 0) == 40
  let last_c = @ast.cu_at(marker, len - 1)
  if last_c != 46 && last_c != 41 {
    return []
  }
  if has_open_paren && last_c != 41 {
    return []
  }
  let body_start = if has_open_paren { 1 } else { 0 }
  let body_end = len - 1
  if body_end <= body_start {
    return []
  }
  let prefix = if has_open_paren { "(" } else { "" }
  let suffix = if last_c == 46 { "." } else { ")" }
  let body_len = body_end - body_start

  let mut all_digits = true
  let mut all_lower_roman = true
  let mut all_upper_roman = true
  let mut i = body_start
  while i < body_end {
    let c = @ast.cu_at(marker, i)
    if !(c >= 48 && c <= 57) {
      all_digits = false
    }
    if !is_lower_roman(c) {
      all_lower_roman = false
    }
    if !is_upper_roman(c) {
      all_upper_roman = false
    }
    i = i + 1
  }

  if all_digits {
    return [prefix + "1" + suffix]
  }
  if body_len == 1 && all_lower_roman {
    return [prefix + "i" + suffix, prefix + "a" + suffix]
  }
  if body_len == 1 && all_upper_roman {
    return [prefix + "I" + suffix, prefix + "A" + suffix]
  }
  if all_lower_roman {
    return [prefix + "i" + suffix]
  }
  if all_upper_roman {
    return [prefix + "I" + suffix]
  }
  if body_len == 1 {
    let c = @ast.cu_at(marker, body_start)
    if c >= 97 && c <= 122 {
      return [prefix + "a" + suffix]
    }
    if c >= 65 && c <= 90 {
      return [prefix + "A" + suffix]
    }
  }
  []
}

///|
/// Matches `[ \t]*\r?\n` starting at `pos`.
fn match_endline(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some(p)
  } else {
    None
  }
}

///|
/// Matches `[^ \t\r\n]+` starting at `pos`.
fn match_non_whitespace(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  while p < len && !is_whitespace(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p > pos {
    Some(p - 1)
  } else {
    None
  }
}

///|
/// Matches `#+` starting at `pos`.
fn match_bangs(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  while p < len && @ast.cu_at(subject, p) == 35 {
    p = p + 1
  }
  if p > pos {
    Some(p - 1)
  } else {
    None
  }
}

///|
/// Matches `\^[ \t]+` starting at `pos`.
fn match_caption_start(subject : String, pos : Int32) -> Int32? {
  if @ast.cu_at(subject, pos) != 94 {
    return None
  }
  let len = subject.length()
  let mut p = pos + 1
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p > pos + 1 {
    Some(p - 1)
  } else {
    None
  }
}

///|
/// Matches `\[\^([^\]\r\n]+)\]:[ \t\r\n]` starting at `pos`.
fn match_footnote_start(subject : String, pos : Int32) -> (Int32, String)? {
  if @ast.cu_at(subject, pos) != 91 || @ast.cu_at(subject, pos + 1) != 94 {
    return None
  }
  let len = subject.length()
  let mut p = pos + 2
  let label_start = p
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 93 || c == 13 || c == 10 {
      break
    }
    p = p + 1
  }
  if p == label_start ||
    @ast.cu_at(subject, p) != 93 ||
    @ast.cu_at(subject, p + 1) != 58 ||
    !is_whitespace(@ast.cu_at(subject, p + 2)) {
    return None
  }
  let label = @ast.slice_range(subject, label_start, p)
  Some((p + 2, label))
}

///|
/// Matches `\[([^\]\r\n]*)\]:([ \t]+[^ \t\r\n]*|)[\r\n]` starting at `pos`.
fn match_reference_def(subject : String, pos : Int32) -> (String, String)? {
  if @ast.cu_at(subject, pos) != 91 {
    return None
  }
  let len = subject.length()
  let mut p = pos + 1
  let label_start = p
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 93 || c == 13 || c == 10 {
      break
    }
    p = p + 1
  }
  if @ast.cu_at(subject, p) != 93 || @ast.cu_at(subject, p + 1) != 58 {
    return None
  }
  let label = @ast.slice_range(subject, label_start, p)
  p = p + 2
  if is_eol_char(@ast.cu_at(subject, p)) {
    return Some((label, ""))
  }
  let ws_start = p
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p == ws_start {
    return None
  }
  let val_start = p
  while p < len && !is_whitespace(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if is_eol_char(@ast.cu_at(subject, p)) {
    let val = @ast.slice_range(subject, val_start, p)
    Some((label, val))
  } else {
    None
  }
}

///|
/// Matches `[-*][ \t]*[-*][ \t]*[-*][-* \t]*\r?\n` starting at `pos`.
fn match_thematic_break(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  let mut count = 0
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 45 || c == 42 {
      count = count + 1
      p = p + 1
    } else if c == 32 || c == 9 {
      p = p + 1
    } else {
      break
    }
  }
  if count < 3 {
    return None
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some(p)
  } else {
    None
  }
}

///|
/// Matches `pattListMarker` starting at `pos`, returning inclusive end index (the trailing whitespace).
fn match_list_marker(subject : String, pos : Int32) -> Int32? {
  let c0 = @ast.cu_at(subject, pos)
  // Optional ':' before [-*+:]
  if c0 == 58 {
    let c1 = @ast.cu_at(subject, pos + 1)
    if (c1 == 45 || c1 == 42 || c1 == 43 || c1 == 58) &&
      is_whitespace(@ast.cu_at(subject, pos + 2)) {
      return Some(pos + 2)
    }
    if is_whitespace(c1) {
      return Some(pos + 1)
    }
    return None
  }
  if c0 == 45 || c0 == 42 || c0 == 43 {
    if is_whitespace(@ast.cu_at(subject, pos + 1)) {
      return Some(pos + 1)
    }
    return None
  }
  let len = subject.length()
  if c0 == 40 {
    // (digits), (roman), or (alpha)
    let mut p = pos + 1
    let body_start = p
    while p < len {
      let c = @ast.cu_at(subject, p)
      if c == 41 {
        break
      }
      if !((c >= 48 && c <= 57) || (c >= 97 && c <= 122) || (c >= 65 && c <= 90)) {
        return None
      }
      p = p + 1
    }
    if p > body_start &&
      @ast.cu_at(subject, p) == 41 &&
      is_whitespace(@ast.cu_at(subject, p + 1)) {
      let marker = @ast.slice_range(subject, pos, p + 1)
      if !get_list_styles(marker).is_empty() {
        return Some(p + 1)
      }
    }
    return None
  }
  // digits[.)] or roman[.)] or single-alpha[.)]
  let mut p = pos
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 46 || c == 41 {
      break
    }
    if !((c >= 48 && c <= 57) || (c >= 97 && c <= 122) || (c >= 65 && c <= 90)) {
      return None
    }
    p = p + 1
  }
  let delim = @ast.cu_at(subject, p)
  if p > pos &&
    (delim == 46 || delim == 41) &&
    is_whitespace(@ast.cu_at(subject, p + 1)) {
    let marker = @ast.slice_range(subject, pos, p + 1)
    if !get_list_styles(marker).is_empty() {
      return Some(p + 1)
    }
  }
  None
}

///|
/// Matches `[*+-] \[[Xx ]\]` followed by `[ \t\r\n]` at `pos`.
fn match_task_list_marker(subject : String, pos : Int32) -> Bool {
  let c0 = @ast.cu_at(subject, pos)
  let c3 = @ast.cu_at(subject, pos + 3)
  (c0 == 42 || c0 == 43 || c0 == 45) &&
  @ast.cu_at(subject, pos + 1) == 32 &&
  @ast.cu_at(subject, pos + 2) == 91 &&
  (c3 == 88 || c3 == 120 || c3 == 32) &&
  @ast.cu_at(subject, pos + 4) == 93 &&
  is_whitespace(@ast.cu_at(subject, pos + 5))
}

///|
/// Matches `(\|[^\r\n]*\|)[ \t]*\r?\n` at `pos`, returning inclusive end of the last `|`.
fn match_table_row(subject : String, pos : Int32) -> Int32? {
  if @ast.cu_at(subject, pos) != 124 {
    return None
  }
  let len = subject.length()
  let mut p = pos + 1
  let mut last_bar = -1
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 13 || c == 10 {
      break
    }
    if c == 124 {
      last_bar = p
    }
    p = p + 1
  }
  if last_bar <= pos {
    return None
  }
  // Between last_bar + 1 and line end, only spaces or tabs are allowed
  let mut q = last_bar + 1
  while q < p {
    if !is_space_or_tab(@ast.cu_at(subject, q)) {
      return None
    }
    q = q + 1
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some(last_bar)
  } else {
    None
  }
}

///|
/// Matches `(:?)--*(:?)([ \t]*\|[ \t]*)` at `pos`.
/// Returns `(sep_endpos, full_endpos, annot)`.
fn match_row_sep(subject : String, pos : Int32) -> (Int32, Int32, String)? {
  let len = subject.length()
  let mut p = pos
  let mut has_left = false
  if p < len && @ast.cu_at(subject, p) == 58 {
    has_left = true
    p = p + 1
  }
  let dash_start = p
  while p < len && @ast.cu_at(subject, p) == 45 {
    p = p + 1
  }
  if p == dash_start {
    return None
  }
  let mut has_right = false
  if p < len && @ast.cu_at(subject, p) == 58 {
    has_right = true
    p = p + 1
  }
  let sep_endpos = p - 1
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p >= len || @ast.cu_at(subject, p) != 124 {
    return None
  }
  p = p + 1
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  let st = if has_left && has_right {
    "separator_center"
  } else if has_right {
    "separator_right"
  } else if has_left {
    "separator_left"
  } else {
    "separator_default"
  }
  Some((sep_endpos, p - 1, st))
}

///|
/// Matches `[^`|\r\n]*(?:[|]|`+)` at `pos`, returning inclusive end index.
fn match_next_bar_or_ticks(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  while p < len {
    let c = @ast.cu_at(subject, p)
    if c == 13 || c == 10 {
      return None
    }
    if c == 124 {
      return Some(p)
    }
    if c == 96 {
      while p < len && @ast.cu_at(subject, p) == 96 {
        p = p + 1
      }
      return Some(p - 1)
    }
    p = p + 1
  }
  None
}

///|
/// Matches `(::::*)[ \t]*` at `pos`, returning `(endpos, colons_len)`.
fn match_div_fence_start(subject : String, pos : Int32) -> (Int32, Int32)? {
  let len = subject.length()
  let mut p = pos
  while p < len && @ast.cu_at(subject, p) == 58 {
    p = p + 1
  }
  let colons = p - pos
  if colons < 3 {
    return None
  }
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  Some((p - 1, colons))
}

///|
/// Matches `([\w_-]*)[ \t]*\r?\n` at `pos`, returning `(endpos_of_lf, lang)`.
fn match_div_fence_end(subject : String, pos : Int32) -> (Int32, String)? {
  let len = subject.length()
  let mut p = pos
  while p < len {
    let c = @ast.cu_at(subject, p)
    if is_word_char(c) || c == 45 {
      p = p + 1
    } else {
      break
    }
  }
  let lang = @ast.slice_range(subject, pos, p)
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some((p, lang))
  } else {
    None
  }
}

///|
/// Matches `(::::*)[ \t]*\r?\n` at `pos`, returning `colons_len`.
fn match_div_close_fence(subject : String, pos : Int32) -> Int32? {
  let len = subject.length()
  let mut p = pos
  while p < len && @ast.cu_at(subject, p) == 58 {
    p = p + 1
  }
  let colons = p - pos
  if colons < 3 {
    return None
  }
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some(colons)
  } else {
    None
  }
}

///|
/// Matches `(~~~~*|````*)([ \t]*)([^ \t\r\n`]*)[ \t]*\r?\n` at `pos`.
/// Returns `(fence_char, border_len, ws_len, lang, endpos_of_lf)`.
fn match_code_fence(
  subject : String,
  pos : Int32,
) -> (Int32, Int32, Int32, String, Int32)? {
  let fc = @ast.cu_at(subject, pos)
  if fc != 126 && fc != 96 {
    return None
  }
  let len = subject.length()
  let mut p = pos
  while p < len && @ast.cu_at(subject, p) == fc {
    p = p + 1
  }
  let border_len = p - pos
  if border_len < 3 {
    return None
  }
  let ws_start = p
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  let ws_len = p - ws_start
  let lang_start = p
  while p < len {
    let c = @ast.cu_at(subject, p)
    if is_whitespace(c) || c == 96 {
      break
    }
    p = p + 1
  }
  let lang = @ast.slice_range(subject, lang_start, p)
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p < len && @ast.cu_at(subject, p) == 10 {
    Some((fc, border_len, ws_len, lang, p))
  } else {
    None
  }
}

///|
/// Matches `(border + fence_char*)[ \t]*[\r\n]` at `pos`.
/// Returns `(close_fence_len, endpos_of_eol_char)`.
fn match_code_close_fence(
  subject : String,
  pos : Int32,
  fence_char : Int32,
  min_len : Int32,
) -> (Int32, Int32)? {
  let len = subject.length()
  let mut p = pos
  while p < len && @ast.cu_at(subject, p) == fence_char {
    p = p + 1
  }
  let close_len = p - pos
  if close_len < min_len {
    return None
  }
  while p < len && is_space_or_tab(@ast.cu_at(subject, p)) {
    p = p + 1
  }
  if p < len && is_eol_char(@ast.cu_at(subject, p)) {
    Some((close_len, p))
  } else {
    None
  }
}

///|
/// Streaming Djot block + inline event parser ported from upstream `block.ts`.
pub struct EventParser {
  warn : (@ast.Warning) -> Unit
  subject : String
  maxoffset : Int32
  mut indent : Int32
  mut startline : Int32
  mut starteol : Int32
  mut endeol : Int32
  matches : Array[@ast.Event]
  priv containers : Array[Container]
  mut pos : Int32
  mut last_matched_container : Int32
  mut finished_line : Bool
  mut returned : Int32
  priv specs : Array[BlockSpec]
  priv para_spec : BlockSpec
  priv list_styles_cache : Map[String, Array[String]]
}

///|
pub fn EventParser::new(
  raw_subject : String,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> EventParser {
  let subject = if raw_subject.is_empty() ||
    @ast.cu_at(raw_subject, raw_subject.length() - 1) != 10 {
    raw_subject + "\n"
  } else {
    raw_subject
  }
  let para_spec : BlockSpec = {
    kind: ParaSpec,
    container_type: BlockContent,
    content: InlineContent,
  }
  let specs : Array[BlockSpec] = [
    {
      kind: BlockQuoteSpec,
      container_type: BlockContent,
      content: BlockContent,
    },
    { kind: HeadingSpec, container_type: BlockContent, content: InlineContent, },
    { kind: CaptionSpec, container_type: BlockContent, content: InlineContent, },
    { kind: FootnoteSpec, container_type: BlockContent, content: BlockContent, },
    {
      kind: ReferenceDefSpec,
      container_type: BlockContent,
      content: NoneContent,
    },
    {
      kind: ThematicBreakSpec,
      container_type: BlockContent,
      content: NoneContent,
    },
    { kind: ListSpec, container_type: BlockContent, content: ListItemContent, },
    {
      kind: ListItemSpec,
      container_type: ListItemContent,
      content: BlockContent,
    },
    { kind: TableSpec, container_type: BlockContent, content: CellsContent, },
    {
      kind: AttributesSpec,
      container_type: BlockContent,
      content: AttributesContent,
    },
    {
      kind: FencedDivSpec,
      container_type: BlockContent,
      content: BlockContent,
    },
    { kind: CodeBlockSpec, container_type: BlockContent, content: TextContent, },
  ]
  {
    warn,
    subject,
    maxoffset: subject.length() - 1,
    indent: 0,
    startline: 0,
    starteol: 0,
    endeol: 0,
    matches: [],
    containers: [],
    pos: 0,
    last_matched_container: 0,
    finished_line: false,
    returned: 0,
    specs,
    para_spec,
    list_styles_cache: Map([]),
  }
}

///|
fn EventParser::list_styles(
  self : EventParser,
  marker : String,
) -> Array[String] {
  match self.list_styles_cache.get(marker) {
    Some(s) => s
    None => {
      let s = get_list_styles(marker)
      self.list_styles_cache[marker] = s
      s
    }
  }
}

///|
fn EventParser::tip_index(self : EventParser) -> Int32? {
  if self.containers.is_empty() {
    None
  } else {
    Some(self.containers.length() - 1)
  }
}

///|
fn EventParser::add_match(
  self : EventParser,
  startpos : Int32,
  endpos : Int32,
  annot : String,
) -> Unit {
  let sp = if startpos < self.maxoffset { startpos } else { self.maxoffset }
  let ep = if endpos < self.maxoffset { endpos } else { self.maxoffset }
  self.matches.push(@ast.Event::new(sp, ep, annot))
}

///|
fn EventParser::get_inline_matches(self : EventParser) -> Unit {
  if self.containers.is_empty() {
    return
  }
  match self.containers[self.containers.length() - 1].inline_parser {
    Some(ilparser) => {
      let mut last : @ast.Event? = None
      for m in ilparser.get_matches() {
        let merged = match last {
          Some(prev) =>
            prev.annot == "str" &&
            m.annot == "str" &&
            m.startpos == prev.endpos + 1
          None => false
        }
        if merged {
          self.matches[self.matches.length() - 1].endpos = m.endpos
        } else {
          self.matches.push(m)
        }
        last = Some(m)
      }
    }
    None => ()
  }
}

///|
fn EventParser::close_top_container(self : EventParser) -> Unit {
  if self.containers.is_empty() {
    return
  }
  let top_idx = self.containers.length() - 1
  let kind = self.containers[top_idx].kind
  match kind {
    ParaSpec => {
      self.get_inline_matches()
      ignore(self.containers.pop())
      let ep = if !self.matches.is_empty() {
        self.matches[self.matches.length() - 1].endpos + 1
      } else {
        self.pos
      }
      self.add_match(ep, ep, "-para")
    }
    BlockQuoteSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos, self.pos, "-block_quote")
    }
    HeadingSpec => {
      self.get_inline_matches()
      ignore(self.containers.pop())
      let ep = if !self.matches.is_empty() {
        self.matches[self.matches.length() - 1].endpos + 1
      } else {
        self.pos
      }
      self.add_match(ep, ep, "-heading")
    }
    CaptionSpec => {
      self.get_inline_matches()
      ignore(self.containers.pop())
      self.add_match(self.pos - 1, self.pos - 1, "-caption")
    }
    FootnoteSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos, self.pos, "-footnote")
    }
    ReferenceDefSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos, self.pos, "-reference_definition")
    }
    ThematicBreakSpec => ignore(self.containers.pop())
    ListSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos, self.pos, "-list")
    }
    ListItemSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos - 1, self.pos - 1, "-list_item")
    }
    TableSpec => {
      ignore(self.containers.pop())
      self.add_match(self.pos, self.pos, "-table")
    }
    AttributesSpec => {
      let container = match self.containers.pop() {
        Some(c) => c
        None => return
      }
      if container.attr_status == @attr.Continue {
        self.add_match(container.startpos, container.startpos, "+para")
        let para_idx = self.add_container(Container::new(self.para_spec), true)
        match self.containers[para_idx].inline_parser {
          Some(il) => {
            il.set_attribute_slices(container.slices)
            il.reparse_attributes()
          }
          None => ()
        }
        self.close_top_container()
      } else {
        self.add_match(
          container.startpos,
          container.startpos,
          "+block_attributes",
        )
        match container.attribute_parser {
          Some(ap) =>
            for m in ap.get_matches() {
              self.matches.push(m)
            }
          None => ()
        }
        self.add_match(self.pos, self.pos, "-block_attributes")
      }
    }
    FencedDivSpec => {
      let container = match self.containers.pop() {
        Some(c) => c
        None => return
      }
      let sp = match container.end_fence_sp {
        Some(v) if v != 0 => v
        _ => self.pos
      }
      let ep = match container.end_fence_ep {
        Some(v) if v != 0 => v
        _ => self.pos
      }
      self.add_match(sp, ep, "-div")
      if sp == ep {
        (self.warn)(@ast.Warning::at_offset("Unclosed div", self.pos))
      }
    }
    CodeBlockSpec => {
      let container = match self.containers.pop() {
        Some(c) => c
        None => return
      }
      let sp = match container.end_fence_sp {
        Some(v) if v != 0 => v
        _ => self.pos
      }
      let ep = match container.end_fence_ep {
        Some(v) if v != 0 => v
        _ => self.pos
      }
      self.add_match(sp, ep, "-code_block")
      if sp == ep {
        (self.warn)(@ast.Warning::at_offset("Unclosed code block", self.pos))
      }
    }
  }
}

///|
fn EventParser::close_unmatched_containers(self : EventParser) -> Unit {
  let last_matched = self.last_matched_container
  while self.containers.length() - 1 > last_matched {
    self.close_top_container()
  }
}

///|
fn EventParser::add_container(
  self : EventParser,
  container : Container,
  skip_close_unmatched : Bool,
) -> Int32 {
  if !skip_close_unmatched {
    self.close_unmatched_containers()
  }
  while !self.containers.is_empty() &&
        self.containers[self.containers.length() - 1].content !=
        container.container_type {
    self.close_top_container()
  }
  if container.content == InlineContent {
    container.inline_parser = Some(
      @inline.InlineParser::new(self.subject, warn=self.warn),
    )
  }
  self.containers.push(container)
  self.containers.length() - 1
}

///|
fn EventParser::skip_space(self : EventParser) -> Unit {
  let mut newpos = self.pos
  while is_space_or_tab(@ast.cu_at(self.subject, newpos)) {
    newpos = newpos + 1
  }
  self.indent = newpos - self.startline
  self.pos = newpos
}

///|
fn EventParser::get_eol(self : EventParser) -> Unit {
  let len = self.subject.length()
  let mut i = self.pos
  while i < len {
    let c = @ast.cu_at(self.subject, i)
    if c == 13 {
      self.starteol = i
      if @ast.cu_at(self.subject, i + 1) == 10 {
        self.endeol = i + 1
      } else {
        self.endeol = i
      }
      return
    } else if c == 10 {
      self.starteol = i
      self.endeol = i
      return
    }
    i = i + 1
  }
  self.starteol = len
  self.endeol = len
}

///|
fn EventParser::parse_table_cell(
  self : EventParser,
) -> (Int32, Int32, Array[@ast.Event])? {
  let inline_parser = @inline.InlineParser::new(self.subject, warn=self.warn)
  let mut cell_complete = false
  let sp = self.pos - 1
  let mut ep = sp
  self.skip_space()
  while !cell_complete {
    match match_next_bar_or_ticks(self.subject, self.pos) {
      None => break
      Some(nextbar) => {
        if @ast.cu_at(self.subject, nextbar) == 96 ||
          inline_parser.in_verbatim() {
          inline_parser.feed(self.pos, nextbar)
        } else if @ast.cu_at(self.subject, nextbar - 1) == 92 {
          inline_parser.feed(self.pos, nextbar)
        } else {
          inline_parser.feed(self.pos, nextbar - 1)
          ep = nextbar
          cell_complete = true
        }
        self.pos = nextbar + 1
      }
    }
  }
  if cell_complete {
    Some((sp, ep, inline_parser.get_matches()))
  } else {
    None
  }
}

///|
fn EventParser::parse_table_row(
  self : EventParser,
  sp : Int32,
  ep : Int32,
) -> Bool {
  let orig_matches = self.matches.length()
  let startpos = self.pos
  self.add_match(sp, sp, "+row")
  self.pos = self.pos + 1

  let seps : Array[@ast.Event] = []
  let mut p = self.pos
  let mut sepfound = false
  while !sepfound {
    match match_row_sep(self.subject, p) {
      Some((sep_ep, full_ep, st)) => {
        seps.push(@ast.Event::new(p, sep_ep, st))
        p = full_ep + 1
        if p == self.starteol {
          sepfound = true
          break
        }
      }
      None => break
    }
  }
  if sepfound {
    for sep in seps {
      self.add_match(sep.startpos, sep.endpos, sep.annot)
    }
    self.add_match(self.starteol - 1, self.starteol - 1, "-row")
    self.pos = self.starteol
    self.finished_line = true
    return true
  }

  while self.pos <= ep {
    match self.parse_table_cell() {
      Some((cell_sp, cell_ep, cell_matches)) => {
        self.add_match(cell_sp, cell_sp, "+cell")
        let num_cm = cell_matches.length()
        for i = 0; i < num_cm; i = i + 1 {
          let m = cell_matches[i]
          let s = m.startpos
          let mut e = m.endpos
          if i == num_cm - 1 && m.annot == "str" {
            while e >= s && is_space_or_tab(@ast.cu_at(self.subject, e)) {
              e = e - 1
            }
          }
          self.add_match(s, e, m.annot)
        }
        self.add_match(cell_ep, cell_ep, "-cell")
      }
      None => {
        self.pos = startpos
        while self.matches.length() > orig_matches {
          ignore(self.matches.pop())
        }
        return false
      }
    }
  }

  self.add_match(self.pos, self.pos, "-row")
  self.pos = self.starteol
  self.finished_line = true
  true
}

///|
fn EventParser::continue_container(self : EventParser, idx : Int32) -> Bool {
  let kind = self.containers[idx].kind
  match kind {
    ParaSpec => !is_whitespace(@ast.cu_at(self.subject, self.pos))
    BlockQuoteSpec =>
      if @ast.cu_at(self.subject, self.pos) == 62 &&
        is_whitespace(@ast.cu_at(self.subject, self.pos + 1)) {
        self.pos = self.pos + 1
        true
      } else {
        false
      }
    HeadingSpec =>
      match match_bangs(self.subject, self.pos) {
        Some(ep) =>
          if self.containers[idx].level == ep - self.pos + 1 &&
            is_whitespace(@ast.cu_at(self.subject, ep + 1)) {
            self.pos = ep + 1
            true
          } else {
            false
          }
        None => false
      }
    CaptionSpec => !is_whitespace(@ast.cu_at(self.subject, self.pos))
    FootnoteSpec =>
      self.indent > self.containers[idx].indent || self.pos == self.starteol
    ReferenceDefSpec => {
      if self.containers[idx].indent >= self.indent {
        return false
      }
      match match_non_whitespace(self.subject, self.pos) {
        Some(nws_ep) if self.pos < self.starteol && nws_ep == self.starteol - 1 => {
          self.add_match(self.pos, self.starteol - 1, "reference_value")
          self.pos = self.starteol
          true
        }
        _ => false
      }
    }
    ThematicBreakSpec => false
    ListSpec =>
      if self.indent > self.containers[idx].indent || self.pos == self.starteol {
        true
      } else {
        match match_list_marker(self.subject, self.pos) {
          None => false
          Some(ep) => {
            let mut marker = @ast.slice_range(self.subject, self.pos, ep)
            if match_task_list_marker(self.subject, self.pos) {
              marker = @ast.slice_range(self.subject, self.pos, self.pos + 5)
            }
            let styles = self.list_styles(marker)
            let newstyles : Array[String] = []
            for st in self.containers[idx].styles {
              if styles.contains(st) {
                newstyles.push(st)
              }
            }
            if !newstyles.is_empty() {
              self.containers[idx].styles = newstyles
              true
            } else {
              false
            }
          }
        }
      }
    ListItemSpec =>
      self.indent > self.containers[idx].indent || self.pos == self.starteol
    TableSpec =>
      match match_table_row(self.subject, self.pos) {
        Some(last_bar) => self.parse_table_row(self.pos, last_bar)
        None => false
      }
    AttributesSpec => {
      if self.containers[idx].attr_status == @attr.Done {
        return false
      }
      match self.containers[idx].attribute_parser {
        Some(ap) if self.indent > self.containers[idx].indent => {
          self.containers[idx].slices.push((self.pos, self.starteol))
          let res = ap.feed(self.pos, self.endeol)
          self.containers[idx].attr_status = res.status
          if res.status != @attr.Fail ||
            match_endline(self.subject, res.position + 1) is None {
            self.pos = self.starteol
            return true
          }
        }
        _ => ()
      }
      let startpos = self.containers[idx].startpos
      let slices = self.containers[idx].slices
      self.add_match(startpos, startpos, "+para")
      ignore(self.containers.pop())
      let para_idx = self.add_container(Container::new(self.para_spec), false)
      match self.containers[para_idx].inline_parser {
        Some(il) => {
          il.set_attribute_slices(slices)
          il.reparse_attributes()
          let next_p = il.lastpos() + 1
          if next_p > self.pos {
            self.pos = next_p
          }
        }
        None => ()
      }
      self.pos != self.starteol
    }
    FencedDivSpec => {
      if !self.containers.is_empty() &&
        self.containers[self.containers.length() - 1].kind == CodeBlockSpec {
        return true
      }
      match match_div_close_fence(self.subject, self.pos) {
        Some(colons) if self.containers[idx].colons > 0 &&
          colons >= self.containers[idx].colons => {
          self.containers[idx].end_fence_sp = Some(self.pos)
          self.containers[idx].end_fence_ep = Some(self.pos + colons - 1)
          self.pos = self.starteol
          false
        }
        _ => true
      }
    }
    CodeBlockSpec => {
      if @ast.cu_at(self.subject, self.pos) != self.containers[idx].fence_char {
        return true
      }
      match
        match_code_close_fence(
          self.subject,
          self.pos,
          self.containers[idx].fence_char,
          self.containers[idx].fence_len,
        ) {
        Some((close_len, eol_pos)) => {
          self.containers[idx].end_fence_sp = Some(self.pos)
          self.containers[idx].end_fence_ep = Some(self.pos + close_len - 1)
          self.pos = eol_pos
          self.finished_line = true
          false
        }
        None => true
      }
    }
  }
}

///|
fn EventParser::open_spec(self : EventParser, spec : BlockSpec) -> Bool {
  match spec.kind {
    ParaSpec => {
      ignore(self.add_container(Container::new(spec), false))
      self.add_match(self.pos, self.pos, "+para")
      true
    }
    BlockQuoteSpec =>
      if @ast.cu_at(self.subject, self.pos) == 62 &&
        is_whitespace(@ast.cu_at(self.subject, self.pos + 1)) {
        ignore(self.add_container(Container::new(spec), false))
        self.add_match(self.pos, self.pos, "+block_quote")
        self.pos = self.pos + 1
        true
      } else {
        false
      }
    HeadingSpec =>
      match match_bangs(self.subject, self.pos) {
        Some(ep) if is_whitespace(@ast.cu_at(self.subject, ep + 1)) => {
          let sp = self.pos
          let level = ep - sp + 1
          let c = Container::new(spec)
          c.level = level
          ignore(self.add_container(c, false))
          self.add_match(sp, ep, "+heading")
          self.pos = ep + 1
          true
        }
        _ => false
      }
    CaptionSpec =>
      match match_caption_start(self.subject, self.pos) {
        Some(ep) => {
          self.pos = ep + 1
          ignore(self.add_container(Container::new(spec), false))
          self.add_match(self.pos, self.pos, "+caption")
          true
        }
        None => false
      }
    FootnoteSpec =>
      match match_footnote_start(self.subject, self.pos) {
        Some((ep, _label)) => {
          let sp = self.pos
          let c = Container::new(spec)
          c.indent = self.indent
          ignore(self.add_container(c, false))
          self.add_match(sp, sp, "+footnote")
          self.add_match(sp + 2, ep - 3, "note_label")
          self.pos = ep
          true
        }
        None => false
      }
    ReferenceDefSpec =>
      match match_reference_def(self.subject, self.pos) {
        Some((label, value)) => {
          let sp = self.pos
          let c = Container::new(spec)
          c.indent = self.indent
          ignore(self.add_container(c, false))
          self.add_match(sp, sp, "+reference_definition")
          self.add_match(sp, sp + label.length() + 1, "reference_key")
          if !value.is_empty() {
            self.add_match(
              self.starteol - value.length(),
              self.starteol - 1,
              "reference_value",
            )
          }
          self.pos = self.starteol - 1
          true
        }
        None => false
      }
    ThematicBreakSpec =>
      match match_thematic_break(self.subject, self.pos) {
        Some(ep) => {
          let sp = self.pos
          ignore(self.add_container(Container::new(spec), false))
          self.add_match(sp, ep, "thematic_break")
          self.pos = ep
          true
        }
        None => false
      }
    ListSpec =>
      match match_list_marker(self.subject, self.pos) {
        None => false
        Some(ep) => {
          let sp = self.pos
          let mut marker = @ast.slice_range(self.subject, sp, ep)
          if match_task_list_marker(self.subject, sp) {
            marker = @ast.slice_range(self.subject, sp, sp + 5)
          }
          let styles = self.list_styles(marker)
          if styles.is_empty() {
            return false
          }
          let c = Container::new(spec)
          c.styles = styles
          c.indent = self.indent
          ignore(self.add_container(c, false))
          let buf = StringBuilder()
          buf.write_string("+list")
          for st in styles {
            buf.write_char('|')
            buf.write_string(st)
          }
          self.add_match(sp, ep - 1, buf.to_string())
          true
        }
      }
    ListItemSpec =>
      match match_list_marker(self.subject, self.pos) {
        None => false
        Some(ep) => {
          let sp = self.pos
          let mut marker = @ast.slice_range(self.subject, sp, ep)
          let mut checkbox : Int32? = None
          if match_task_list_marker(self.subject, sp) {
            marker = @ast.slice_range(self.subject, sp, sp + 5)
            checkbox = Some(@ast.cu_at(self.subject, sp + 3))
          }
          let styles = self.list_styles(marker)
          if styles.is_empty() {
            return false
          }
          let c = Container::new(spec)
          c.styles = styles
          c.indent = self.indent
          ignore(self.add_container(c, false))
          let buf = StringBuilder()
          buf.write_string("+list_item")
          for st in styles {
            buf.write_char('|')
            buf.write_string(st)
          }
          self.add_match(sp, ep - 1, buf.to_string())
          self.pos = ep
          match checkbox {
            Some(cb) => {
              if cb == 32 {
                self.add_match(sp + 2, sp + 4, "checkbox_unchecked")
              } else {
                self.add_match(sp + 2, sp + 4, "checkbox_checked")
              }
              self.pos = sp + 5
            }
            None => ()
          }
          true
        }
      }
    TableSpec =>
      match match_table_row(self.subject, self.pos) {
        Some(last_bar) => {
          let sp = self.pos
          ignore(self.add_container(Container::new(spec), false))
          self.add_match(sp, sp, "+table")
          if self.parse_table_row(sp, last_bar) {
            true
          } else {
            ignore(self.matches.pop())
            ignore(self.containers.pop())
            false
          }
        }
        None => false
      }
    AttributesSpec =>
      if @ast.cu_at(self.subject, self.pos) == 123 {
        let ap = @attr.AttributeParser::new(self.subject)
        let res = ap.feed(self.pos, self.starteol)
        if res.status == @attr.Fail {
          false
        } else if res.status == @attr.Done &&
          match_endline(self.subject, res.position + 1) is None {
          false
        } else {
          let c = Container::new(spec)
          c.attr_status = res.status
          c.indent = self.indent
          c.startpos = self.pos
          c.slices = [(self.pos, self.starteol)]
          c.attribute_parser = Some(ap)
          ignore(self.add_container(c, false))
          self.pos = self.starteol
          true
        }
      } else {
        false
      }
    FencedDivSpec =>
      match match_div_fence_start(self.subject, self.pos) {
        None => false
        Some((ep, colons)) =>
          match match_div_fence_end(self.subject, ep + 1) {
            None => false
            Some((end_lf, lang)) => {
              let sp = self.pos
              let clsp = ep + 1
              let c = Container::new(spec)
              c.colons = colons
              ignore(self.add_container(c, false))
              self.add_match(sp, ep, "+div")
              if !lang.is_empty() {
                self.add_match(clsp, clsp + lang.length() - 1, "class")
              }
              self.pos = end_lf + 1
              self.finished_line = true
              true
            }
          }
      }
    CodeBlockSpec =>
      match match_code_fence(self.subject, self.pos) {
        None => false
        Some((fc, border_len, ws_len, lang, end_lf)) => {
          let sp = self.pos
          let is_raw = !lang.is_empty() && @ast.cu_at(lang, 0) == 61
          let c = Container::new(spec)
          c.fence_char = fc
          c.fence_len = border_len
          c.indent = self.indent
          ignore(self.add_container(c, false))
          self.add_match(sp, sp + border_len - 1, "+code_block")
          if !lang.is_empty() {
            let langstart = sp + border_len + ws_len
            if is_raw {
              self.add_match(
                langstart,
                langstart + lang.length() - 1,
                "raw_format",
              )
            } else {
              self.add_match(
                langstart,
                langstart + lang.length() - 1,
                "code_language",
              )
            }
          }
          self.pos = end_lf
          self.finished_line = true
          true
        }
      }
  }
}

///|
/// Pulls the next parse event from the document, or `None` when complete.
pub fn EventParser::next_event(self : EventParser) -> @ast.Event? {
  let subjectlen = self.subject.length()
  let drain_threshold = 1024

  while self.pos < subjectlen {
    if !self.matches.is_empty() && self.returned < self.matches.length() {
      self.returned = self.returned + 1
      return Some(self.matches[self.returned - 1])
    }

    if self.matches.length() >= drain_threshold &&
      self.returned == self.matches.length() {
      let keep = self.matches[self.matches.length() - 1]
      self.matches.clear()
      self.matches.push(keep)
      self.returned = 1
    }

    self.indent = 0
    self.startline = self.pos
    self.finished_line = false
    self.get_eol()

    self.last_matched_container = -1
    let mut idx = 0
    while idx < self.containers.length() {
      self.skip_space()
      if self.continue_container(idx) {
        self.last_matched_container = idx
      } else {
        break
      }
      idx = idx + 1
    }

    if self.finished_line {
      while !self.containers.is_empty() &&
            self.last_matched_container < self.containers.length() - 1 {
        self.close_top_container()
      }
    }

    if !self.finished_line {
      self.skip_space()
      let mut is_blank = self.pos == self.starteol
      let mut new_starts = false
      let mut has_last_match = self.last_matched_container >= 0
      let mut last_match_content = if has_last_match {
        self.containers[self.last_matched_container].content
      } else {
        BlockContent
      }
      let mut check_starts = !is_blank &&
        (
          !has_last_match ||
          last_match_content == BlockContent ||
          last_match_content == ListItemContent
        ) &&
        !starts_with_word(self.subject, self.pos)

      while check_starts {
        check_starts = false
        let code = @ast.cu_at(self.subject, self.pos)
        for spec in self.specs {
          let type_ok = (!has_last_match && spec.container_type == BlockContent) ||
            (has_last_match && last_match_content == spec.container_type)
          if type_ok && spec_can_start_with(spec.kind, code) {
            if self.open_spec(spec) {
              self.last_matched_container = self.containers.length() - 1
              has_last_match = true
              last_match_content = self.containers[self.last_matched_container].content
              if self.finished_line {
                check_starts = false
              } else {
                self.skip_space()
                new_starts = true
                check_starts = spec.content == BlockContent ||
                  spec.content == ListItemContent
              }
              break
            }
          }
        }
      }

      if !self.finished_line {
        self.skip_space()
        is_blank = self.pos == self.starteol
        let is_lazy = !is_blank &&
          !new_starts &&
          self.last_matched_container < self.containers.length() - 1 &&
          !self.containers.is_empty() &&
          self.containers[self.containers.length() - 1].content == InlineContent

        if !is_lazy {
          self.close_unmatched_containers()
        }

        let tip_needs_para = self.containers.is_empty() ||
          self.containers[self.containers.length() - 1].content == BlockContent
        if tip_needs_para {
          if is_blank {
            if !new_starts {
              self.add_match(self.pos, self.endeol, "blankline")
            }
          } else {
            ignore(self.open_spec(self.para_spec))
          }
        }

        match self.tip_index() {
          Some(ti) =>
            if self.containers[ti].content == TextContent {
              let mut startpos = self.pos
              if self.indent > self.containers[ti].indent {
                startpos = startpos - (self.indent - self.containers[ti].indent)
              }
              self.add_match(startpos, self.endeol, "str")
            } else if self.containers[ti].content == InlineContent && !is_blank {
              match self.containers[ti].inline_parser {
                Some(il) => il.feed(self.pos, self.endeol)
                None => ()
              }
            }
          None => ()
        }
      }
    }

    self.pos = self.endeol + 1
  }

  self.last_matched_container = -1
  self.close_unmatched_containers()
  if !self.matches.is_empty() && self.returned < self.matches.length() {
    self.returned = self.returned + 1
    return Some(self.matches[self.returned - 1])
  }
  None
}

///|
/// Parses `input` into the complete ordered array of Djot parse events.
pub fn parse_events(
  input : String,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> Array[@ast.Event] {
  let parser = EventParser::new(input, warn~)
  let out : Array[@ast.Event] = []
  while parser.next_event() is Some(ev) {
    out.push(ev)
  }
  out
}
