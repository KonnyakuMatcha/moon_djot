///|
pub(all) struct ParseOptions {
  source_positions : Bool
  warn : (@ast.Warning) -> Unit
}

///|
pub fn ParseOptions::default() -> ParseOptions {
  { source_positions: false, warn: fn(_w) { () }, }
}

///|
pub fn ParseOptions::new(
  source_positions~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> ParseOptions {
  { source_positions, warn, }
}

///|
#derive(Eq)
priv enum Context {
  Normal
  Verbatim
  Literal
}

///|
priv struct BuildContainer {
  blocks : Array[@ast.Block]
  inlines : Array[@ast.Inline]
  list_items : Array[@ast.ListItem]
  task_items : Array[@ast.TaskListItem]
  def_items : Array[@ast.DefinitionListItem]
  rows : Array[@ast.Row]
  cells : Array[@ast.Cell]
  table_caption : @ast.Caption?
  mut attributes : @ast.Attributes?
  mut auto_attributes : @ast.Attributes?
  mut pos : @ast.Pos?
  // Auxiliary builder metadata
  mut key : String?
  mut value : String
  mut is_image : Bool
  mut format : String?
  mut lang : String?
  mut label : String?
  mut level : Int32
  mut heading_level : Int32?
  mut styles : Array[String]
  mut first_marker : String?
  mut has_tight : Bool
  mut tight : Bool
  mut blanklines : Bool
  mut definition_list : Bool
  mut checkbox : @ast.CheckboxStatus?
  mut aligns : Array[@ast.Alignment]
}

///|
fn BuildContainer::new(pos : @ast.Pos?) -> BuildContainer {
  {
    blocks: [],
    inlines: [],
    list_items: [],
    task_items: [],
    def_items: [],
    rows: [],
    cells: [],
    table_caption: None,
    attributes: None,
    auto_attributes: None,
    pos,
    key: None,
    value: "",
    is_image: false,
    format: None,
    lang: None,
    label: None,
    level: 0,
    heading_level: None,
    styles: [],
    first_marker: None,
    has_tight: false,
    tight: true,
    blanklines: false,
    definition_list: false,
    checkbox: None,
    aligns: [],
  }
}

///|
fn trim_verbatim(s : String) -> String {
  let len = s.length()
  let start = if len >= 2 && @ast.cu_at(s, 0) == 32 && @ast.cu_at(s, 1) == 96 {
    1
  } else {
    0
  }
  let end = if len - start >= 2 &&
    @ast.cu_at(s, len - 2) == 96 &&
    @ast.cu_at(s, len - 1) == 32 {
    len - 1
  } else {
    len
  }
  if start == 0 && end == len {
    s
  } else {
    @ast.slice_range(s, start, end)
  }
}

///|
fn roman_digit_val(c : Int32) -> Int32 {
  match c {
    105 | 73 => 1 // i I
    118 | 86 => 5 // v V
    120 | 88 => 10 // x X
    108 | 76 => 50 // l L
    99 | 67 => 100 // c C
    100 | 68 => 500 // d D
    109 | 77 => 1000 // m M
    _ => 0
  }
}

///|
fn roman_to_number(s : String) -> Int32 {
  let mut total = 0
  let mut prev = 0
  let mut i = s.length() - 1
  while i >= 0 {
    let n = roman_digit_val(@ast.cu_at(s, i))
    if n < prev {
      total = total - n
    } else {
      total = total + n
    }
    prev = n
    i = i - 1
  }
  total
}

///|
fn strip_parens_and_dots(s : String) -> String {
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c != 40 && c != 41 && c != 46 {
      buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn parse_decimal_int(s : String) -> Int32 {
  let mut acc = 0
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c >= 48 && c <= 57 {
      acc = acc * 10 + (c - 48)
    }
  }
  acc
}

///|
fn get_list_start(marker : String?, style : String) -> Int32? {
  let m = match marker {
    Some(v) => v
    None => return None
  }
  let numtype = strip_parens_and_dots(style)
  let s = strip_parens_and_dots(m)
  if s.is_empty() {
    return None
  }
  match numtype {
    "1" => Some(parse_decimal_int(s))
    "A" => Some(@ast.cu_at(s, 0) - 65 + 1)
    "a" => Some(@ast.cu_at(s, 0) - 97 + 1)
    "I" | "i" => Some(roman_to_number(s))
    _ => None
  }
}

///|
fn is_id_strip_char(c : Int32) -> Bool {
  if @ast.is_unicode_space(c) {
    return true
  }
  match c {
    // ][~!@#$%^&*(){}`,.<>\|=+/?
    93
    | 91
    | 126
    | 33
    | 64
    | 35
    | 36
    | 37
    | 94
    | 38
    | 42
    | 40
    | 41
    | 123
    | 125
    | 96
    | 44
    | 46
    | 60
    | 62
    | 92
    | 124
    | 61
    | 43
    | 47
    | 63 => true
    _ => false
  }
}

///|
fn get_unique_identifier(s : String, identifiers : Map[String, Bool]) -> String {
  let words : Array[String] = []
  let cur = StringBuilder()
  let mut has_chars = false
  for ch in s {
    let c = ch.to_int()
    if is_id_strip_char(c) {
      if has_chars {
        words.push(cur.to_string())
        cur.reset()
        has_chars = false
      }
    } else {
      cur.write_char(ch)
      has_chars = true
    }
  }
  if has_chars {
    words.push(cur.to_string())
  }
  let base_buf = StringBuilder()
  for i = 0; i < words.length(); i = i + 1 {
    if i > 0 {
      base_buf.write_char('-')
    }
    base_buf.write_string(words[i])
  }
  let base = base_buf.to_string()
  let mut idx = 0
  let mut ident = base
  while ident.is_empty() || identifiers.get(ident) == Some(true) {
    idx = idx + 1
    let prefix = if base.is_empty() { "s" } else { base }
    ident = "\{prefix}-\{idx}"
  }
  ident
}

///|
fn is_attr_escapable(c : Int32) -> Bool {
  // .,\/#!$%^&*;:{}=-_`~+[]()'"?|
  match c {
    46
    | 44
    | 92
    | 47
    | 35
    | 33
    | 36
    | 37
    | 94
    | 38
    | 42
    | 59
    | 58
    | 123
    | 125
    | 61
    | 45
    | 95
    | 96
    | 126
    | 43
    | 91
    | 93
    | 40
    | 41
    | 39
    | 34
    | 63
    | 124 => true
    _ => false
  }
}

///|
fn unescape_attr_value(raw : String) -> String {
  // Step 1: collapse `[ \r\n]+` to `" "`
  let step1 = StringBuilder()
  let mut in_ws = false
  for ch in raw {
    let c = ch.to_int()
    if c == 32 || c == 13 || c == 10 {
      if !in_ws {
        step1.write_char(' ')
        in_ws = true
      }
    } else {
      step1.write_char(ch)
      in_ws = false
    }
  }
  let collapsed = step1.to_string()
  // Step 2: resolve backslash escapes while keeping surrogate pairs intact
  let out = StringBuilder()
  let mut i = 0
  let len = collapsed.length()
  while i < len {
    let c = @ast.cu_at(collapsed, i)
    if c == 92 && i + 1 < len && is_attr_escapable(@ast.cu_at(collapsed, i + 1)) {
      out.write_char(@ast.cu_at(collapsed, i + 1).unsafe_to_char())
      i = i + 2
    } else if c >= 0xD800 &&
      c <= 0xDBFF &&
      i + 1 < len &&
      @ast.cu_at(collapsed, i + 1) >= 0xDC00 &&
      @ast.cu_at(collapsed, i + 1) <= 0xDFFF {
      out.write_string(@ast.slice_range(collapsed, i, i + 2))
      i = i + 2
    } else {
      out.write_char(c.unsafe_to_char())
      i = i + 1
    }
  }
  out.to_string()
}

///|
fn strip_cr_lf(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    let c = ch.to_int()
    if c != 13 && c != 10 {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn trim_unicode_ws(s : String) -> String {
  let len = s.length()
  let mut start = 0
  while start < len && @ast.is_unicode_space(@ast.cu_at(s, start)) {
    start = start + 1
  }
  let mut end = len
  while end > start && @ast.is_unicode_space(@ast.cu_at(s, end - 1)) {
    end = end - 1
  }
  @ast.slice_range(s, start, end)
}

///|
fn parse_raw_format(raw : String) -> String {
  let mut start = 0
  let mut end = raw.length()
  if start < end && @ast.cu_at(raw, start) == 123 {
    start = start + 1
  }
  if start < end && @ast.cu_at(raw, start) == 61 {
    start = start + 1
  }
  if end > start && @ast.cu_at(raw, end - 1) == 125 {
    end = end - 1
  }
  @ast.slice_range(raw, start, end)
}

///|
fn split_annot(full_annot : String) -> (String, Array[String]) {
  let mut bar_idx = -1
  for i = 0; i < full_annot.length(); i = i + 1 {
    if @ast.cu_at(full_annot, i) == 124 {
      bar_idx = i
      break
    }
  }
  if bar_idx < 0 {
    return (full_annot, [])
  }
  let base = @ast.slice_range(full_annot, 0, bar_idx)
  let suffixes : Array[String] = []
  let mut seg_start = bar_idx + 1
  for i = bar_idx + 1; i <= full_annot.length(); i = i + 1 {
    if i == full_annot.length() || @ast.cu_at(full_annot, i) == 124 {
      suffixes.push(@ast.slice_range(full_annot, seg_start, i))
      seg_start = i + 1
    }
  }
  (base, suffixes)
}

///|
fn get_source_loc(linestarts : Array[Int32], pos : Int32) -> @ast.SourceLoc {
  let mut bottom = 0
  let mut top = linestarts.length() - 1
  let mut line = 0
  let mut col = 0
  while line == 0 {
    let mid = bottom + (top - bottom) / 2
    if linestarts[mid] > pos {
      top = mid
    } else if mid == top || linestarts[mid + 1] > pos {
      line = mid + 1
      col = pos - linestarts[mid]
    } else if bottom == mid && bottom < top {
      bottom = mid + 1
    } else {
      bottom = mid
    }
  }
  @ast.SourceLoc::new(line, col, pos)
}

///|
fn tighten_end_from_last_pos(
  node : BuildContainer,
  last_child_pos : @ast.Pos?,
) -> Unit {
  match (node.pos, last_child_pos) {
    (Some(np), Some(cp)) => node.pos = Some(@ast.Pos::new(np.start, cp.end))
    _ => ()
  }
}

///|
fn last_child_pos_of(node : BuildContainer) -> @ast.Pos? {
  if !node.blocks.is_empty() {
    node.blocks[node.blocks.length() - 1].meta().pos
  } else if !node.list_items.is_empty() {
    node.list_items[node.list_items.length() - 1].meta.pos
  } else if !node.task_items.is_empty() {
    node.task_items[node.task_items.length() - 1].meta.pos
  } else if !node.def_items.is_empty() {
    node.def_items[node.def_items.length() - 1].meta.pos
  } else if !node.rows.is_empty() {
    node.rows[node.rows.length() - 1].meta.pos
  } else {
    match node.table_caption {
      Some(cap) => cap.meta.pos
      None => None
    }
  }
}

///|
/// Builds a typed `Doc` AST from an array of events and original `input`.
pub fn parse_from_events(
  events : Array[@ast.Event],
  input : String,
  options~ : ParseOptions = ParseOptions::default(),
) -> @ast.Doc {
  let parser = @block.EventParser::new(input, warn=options.warn)
  ignore(parser)
  build_ast_from_iter(events, input, options)
}

///|
fn build_ast_from_iter(
  events : Array[@ast.Event],
  input : String,
  options : ParseOptions,
) -> @ast.Doc {
  let linestarts : Array[Int32] = [-1]
  if options.source_positions {
    for i = 0; i < input.length(); i = i + 1 {
      if @ast.cu_at(input, i) == 10 {
        linestarts.push(i)
      }
    }
  }

  let mut context = Normal
  let accum = StringBuilder()
  let references : Map[String, @ast.Reference] = Map([])
  let auto_references : Map[String, @ast.Reference] = Map([])
  let footnotes : Map[String, @ast.Footnote] = Map([])
  let identifiers : Map[String, Bool] = Map([])
  let block_attributes = @ast.Attributes::new()
  let mut list_depth = 0
  let warn = options.warn

  let root = BuildContainer::new(
    Some(
      @ast.Pos::new(@ast.SourceLoc::new(0, 0, 0), @ast.SourceLoc::new(0, 0, 0)),
    ),
  )
  root.heading_level = Some(0)
  let containers : Array[BuildContainer] = [root]

  fn consume_block_attrs() -> @ast.Attributes? {
    if block_attributes.is_empty() {
      None
    } else {
      let cloned = block_attributes.clone()
      block_attributes.clear()
      Some(cloned)
    }
  }

  fn push_container(pos : @ast.Pos?) -> Unit {
    let c = BuildContainer::new(pos)
    c.attributes = consume_block_attrs()
    containers.push(c)
  }

  fn pop_container(pos : @ast.Pos?) -> BuildContainer {
    let node = match containers.pop() {
      Some(c) => c
      None => BuildContainer::new(pos)
    }
    match (pos, node.pos) {
      (Some(p), Some(np)) => node.pos = Some(@ast.Pos::new(np.start, p.end))
      _ => ()
    }
    node
  }

  fn top_idx() -> Int32 {
    containers.length() - 1
  }

  fn add_inline(child : @ast.Inline) -> Unit {
    if !containers.is_empty() {
      containers[containers.length() - 1].inlines.push(child)
    }
  }

  fn add_block(child : @ast.Block) -> Unit {
    if !containers.is_empty() {
      containers[containers.length() - 1].blocks.push(child)
    }
  }

  let mut lastpos = 0
  for event in events {
    lastpos = event.endpos
    let pos : @ast.Pos? = if options.source_positions {
      Some(
        @ast.Pos::new(
          get_source_loc(linestarts, event.startpos),
          get_source_loc(linestarts, event.endpos),
        ),
      )
    } else {
      None
    }
    let (annot, suffixes) = split_annot(event.annot)
    let is_blankline = annot == "blankline"
    let is_list_event = annot == "+list" ||
      annot == "-list" ||
      annot == "+list_item" ||
      annot == "-list_item"
    let is_list_item_event = annot == "+list_item" || annot == "-list_item"

    if is_blankline {
      block_attributes.clear()
    }

    if list_depth > 0 && !is_blankline {
      let ln_idx : Int32? = if containers[top_idx()].has_tight {
        Some(top_idx())
      } else if containers.length() >= 2 &&
        containers[containers.length() - 2].has_tight {
        Some(containers.length() - 2)
      } else {
        None
      }
      match ln_idx {
        Some(li) => {
          if !is_list_event && containers[li].blanklines {
            containers[li].tight = false
          }
          if !is_list_item_event {
            containers[li].blanklines = false
          }
        }
        None => ()
      }
    }

    let startpos = event.startpos
    let endpos = event.endpos

    match annot {
      "str" => {
        let txt = @ast.slice_inclusive(input, startpos, endpos)
        if context == Normal {
          add_inline(@ast.Inline::Str(text=txt, meta=@ast.NodeMeta::new(pos~)))
        } else {
          accum.write_string(txt)
        }
      }
      "soft_break" =>
        if context == Normal {
          add_inline(@ast.Inline::SoftBreak(meta=@ast.NodeMeta::new(pos~)))
        } else {
          accum.write_char('\n')
        }
      "escape" => if context == Verbatim { accum.write_char('\\') }
      "hard_break" =>
        if context == Normal {
          add_inline(@ast.Inline::HardBreak(meta=@ast.NodeMeta::new(pos~)))
        } else {
          accum.write_char('\n')
        }
      "non_breaking_space" =>
        if context == Verbatim {
          accum.write_string("\\ ")
        } else {
          add_inline(
            @ast.Inline::NonBreakingSpace(meta=@ast.NodeMeta::new(pos~)),
          )
        }
      "symb" =>
        if context == Normal {
          let sym = @ast.slice_range(input, startpos + 1, endpos)
          add_inline(
            @ast.Inline::Symb(symbol=sym, meta=@ast.NodeMeta::new(pos~)),
          )
        } else {
          accum.write_string(@ast.slice_inclusive(input, startpos, endpos))
        }
      "footnote_reference" => {
        let fnref = @ast.slice_range(input, startpos + 2, endpos)
        add_inline(
          @ast.Inline::FootnoteReference(
            text=@ast.normalize_label(fnref),
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      }
      "+reference_definition" => push_container(pos)
      "-reference_definition" => {
        let node = pop_container(pos)
        match node.key {
          Some(k) if !k.is_empty() => {
            let lab = @ast.normalize_label(k)
            references[lab] = {
              label: lab,
              destination: node.value,
              meta: @ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
            }
          }
          _ => ()
        }
      }
      "reference_key" => {
        let ti = top_idx()
        containers[ti].key = Some(@ast.slice_range(input, startpos + 1, endpos))
        containers[ti].value = ""
      }
      "reference_value" => {
        let ti = top_idx()
        containers[ti].value = containers[ti].value +
          @ast.slice_inclusive(input, startpos, endpos)
      }
      "+emph"
      | "+strong"
      | "+span"
      | "+mark"
      | "+superscript"
      | "+subscript"
      | "+delete"
      | "+insert"
      | "+double_quoted"
      | "+single_quoted" => push_container(pos)
      "-emph" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Emph(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-strong" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Strong(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-span" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Span(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-mark" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Mark(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-superscript" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Superscript(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-subscript" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Subscript(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-delete" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Delete(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-insert" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Insert(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-double_quoted" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::DoubleQuoted(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "-single_quoted" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::SingleQuoted(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "+attributes" => push_container(pos)
      "-attributes" => {
        let node = pop_container(pos)
        match node.attributes {
          Some(attr_map) if !attr_map.is_empty() && !containers.is_empty() => {
            match attr_map.get("id") {
              Some(id_val) if !id_val.is_empty() => identifiers[id_val] = true
              _ => ()
            }
            let warn_unattached = fn() {
              if options.source_positions {
                warn(
                  @ast.Warning::at_loc(
                    "Ignoring unattached attribute",
                    get_source_loc(linestarts, startpos),
                  ),
                )
              } else {
                warn(
                  @ast.Warning::at_offset(
                    "Ignoring unattached attribute", startpos,
                  ),
                )
              }
            }
            let ti = top_idx()
            if containers[ti].inlines.is_empty() {
              warn_unattached()
            } else {
              let mut ends_with_space = false
              let last_il_idx = containers[ti].inlines.length() - 1
              match containers[ti].inlines[last_il_idx] {
                @ast.Inline::Str(text~, meta~) => {
                  let mut word_start = text.length()
                  while word_start > 0 &&
                        !@ast.is_unicode_space(@ast.cu_at(text, word_start - 1)) {
                    word_start = word_start - 1
                  }
                  if word_start == text.length() {
                    ends_with_space = true
                  } else if word_start > 0 {
                    let word_len = text.length() - word_start
                    let prefix_txt = @ast.slice_range(text, 0, word_start)
                    let word_txt = @ast.slice_range(
                      text,
                      word_start,
                      text.length(),
                    )
                    let mut word_pos : @ast.Pos? = None
                    match meta.pos {
                      Some(orig_pos) => {
                        let origend = orig_pos.end
                        meta.pos = Some(
                          @ast.Pos::new(
                            orig_pos.start,
                            @ast.SourceLoc::new(
                              origend.line,
                              origend.col - word_len,
                              origend.offset - word_len,
                            ),
                          ),
                        )
                        word_pos = Some(
                          @ast.Pos::new(
                            @ast.SourceLoc::new(
                              origend.line,
                              origend.col - word_len + 1,
                              origend.offset - word_len + 1,
                            ),
                            origend,
                          ),
                        )
                      }
                      None => ()
                    }
                    containers[ti].inlines[last_il_idx] = @ast.Inline::Str(
                      text=prefix_txt,
                      meta~,
                    )
                    containers[ti].inlines.push(
                      @ast.Inline::Str(
                        text=word_txt,
                        meta=@ast.NodeMeta::new(pos=word_pos),
                      ),
                    )
                  }
                }
                _ => ()
              }
              if ends_with_space {
                warn_unattached()
              } else {
                let target_meta = containers[ti].inlines[containers[ti].inlines.length() -
                1].meta()
                match target_meta.attributes {
                  Some(existing) => existing.merge_from(attr_map)
                  None => target_meta.attributes = Some(attr_map)
                }
              }
            }
          }
          _ => ()
        }
      }
      "+block_attributes" => push_container(pos)
      "-block_attributes" => {
        let node = pop_container(pos)
        match node.attributes {
          Some(attr_map) if !containers.is_empty() => {
            match attr_map.get("id") {
              Some(id_val) if !id_val.is_empty() => identifiers[id_val] = true
              _ => ()
            }
            block_attributes.merge_from(attr_map)
          }
          _ => ()
        }
      }
      "class" => {
        let ti = top_idx()
        let cl = @ast.slice_inclusive(input, startpos, endpos)
        match containers[ti].attributes {
          Some(attrs) => attrs.add_class(cl)
          None => {
            let attrs = @ast.Attributes::new()
            attrs.add_class(cl)
            containers[ti].attributes = Some(attrs)
          }
        }
      }
      "id" => {
        let ti = top_idx()
        let id_val = @ast.slice_inclusive(input, startpos, endpos)
        match containers[ti].attributes {
          Some(attrs) => attrs.set("id", id_val)
          None =>
            containers[ti].attributes = Some(
              @ast.Attributes::from_array([("id", id_val)]),
            )
        }
      }
      "key" => {
        let ti = top_idx()
        let k = @ast.slice_inclusive(input, startpos, endpos)
        containers[ti].key = Some(k)
        match containers[ti].attributes {
          Some(attrs) => attrs.set(k, "")
          None =>
            containers[ti].attributes = Some(
              @ast.Attributes::from_array([(k, "")]),
            )
        }
      }
      "value" => {
        let ti = top_idx()
        let val = unescape_attr_value(
          @ast.slice_inclusive(input, startpos, endpos),
        )
        match containers[ti].key {
          Some(k) =>
            match containers[ti].attributes {
              Some(attrs) => attrs.append_value(k, val)
              None =>
                containers[ti].attributes = Some(
                  @ast.Attributes::from_array([(k, val)]),
                )
            }
          None => ()
        }
      }
      "+linktext" => {
        push_container(pos)
        containers[top_idx()].is_image = false
      }
      "-linktext" => ()
      "+imagetext" => {
        push_container(pos)
        containers[top_idx()].is_image = true
      }
      "-imagetext" => ()
      "+destination" => context = Literal
      "-destination" => {
        let node = pop_container(pos)
        let dest = strip_cr_lf(accum.to_string())
        let meta = @ast.NodeMeta::new(attributes=node.attributes, pos=node.pos)
        if node.is_image {
          add_inline(
            @ast.Inline::Image(
              destination=Some(dest),
              reference=None,
              children=node.inlines,
              meta~,
            ),
          )
        } else {
          add_inline(
            @ast.Inline::Link(
              destination=Some(dest),
              reference=None,
              children=node.inlines,
              meta~,
            ),
          )
        }
        context = Normal
        accum.reset()
      }
      "+reference" => context = Literal
      "-reference" => {
        let node = pop_container(pos)
        let raw_ref = accum.to_string()
        let resolved_ref = if raw_ref.is_empty() {
          @ast.inlines_to_plain_text(node.inlines)
        } else {
          raw_ref
        }
        let norm_ref = @ast.normalize_label(resolved_ref)
        let meta = @ast.NodeMeta::new(attributes=node.attributes, pos=node.pos)
        if node.is_image {
          add_inline(
            @ast.Inline::Image(
              destination=None,
              reference=Some(norm_ref),
              children=node.inlines,
              meta~,
            ),
          )
        } else {
          add_inline(
            @ast.Inline::Link(
              destination=None,
              reference=Some(norm_ref),
              children=node.inlines,
              meta~,
            ),
          )
        }
        context = Normal
        accum.reset()
      }
      "+verbatim" => {
        context = Verbatim
        push_container(pos)
      }
      "-verbatim" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Verbatim(
            text=trim_verbatim(accum.to_string()),
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
        context = Normal
        accum.reset()
      }
      "raw_format" => {
        let format = parse_raw_format(
          @ast.slice_inclusive(input, startpos, endpos),
        )
        let ti = top_idx()
        if context == Verbatim {
          containers[ti].format = Some(format)
        } else if !containers[ti].inlines.is_empty() {
          let last_idx = containers[ti].inlines.length() - 1
          match containers[ti].inlines[last_idx] {
            @ast.Inline::Verbatim(text~, meta~) =>
              containers[ti].inlines[last_idx] = @ast.Inline::RawInline(
                format~,
                text~,
                meta~,
              )
            _ => ()
          }
        }
      }
      "+display_math" | "+inline_math" => {
        context = Verbatim
        push_container(pos)
      }
      "-display_math" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::DisplayMath(
            text=trim_verbatim(accum.to_string()),
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
        context = Normal
        accum.reset()
      }
      "-inline_math" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::InlineMath(
            text=trim_verbatim(accum.to_string()),
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
        context = Normal
        accum.reset()
      }
      "+url" | "+email" => {
        context = Literal
        push_container(pos)
      }
      "-url" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Url(
            text=strip_cr_lf(accum.to_string()),
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
        context = Normal
        accum.reset()
      }
      "-email" => {
        let node = pop_container(pos)
        add_inline(
          @ast.Inline::Email(
            text=strip_cr_lf(accum.to_string()),
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
        context = Normal
        accum.reset()
      }
      "+para" => push_container(pos)
      "-para" => {
        let node = pop_container(pos)
        add_block(
          @ast.Block::Para(
            children=node.inlines,
            meta=@ast.NodeMeta::new(attributes=node.attributes, pos=node.pos),
          ),
        )
      }
      "+heading" => {
        push_container(pos)
        containers[top_idx()].level = 1 + endpos - startpos
      }
      "-heading" => {
        let node = pop_container(pos)
        let heading_str = trim_unicode_ws(
          @ast.inlines_to_plain_text(node.inlines),
        )
        let explicit_id = match node.attributes {
          Some(a) => a.get("id")
          None => None
        }
        let has_explicit_id = match explicit_id {
          Some(id_v) => !id_v.is_empty()
          None => false
        }
        if !has_explicit_id {
          let auto_id = get_unique_identifier(heading_str, identifiers)
          identifiers[auto_id] = true
          node.auto_attributes = Some(
            @ast.Attributes::from_array([("id", auto_id)]),
          )
        }
        let resolved_id = match explicit_id {
          Some(id_v) if !id_v.is_empty() => id_v
          _ =>
            match node.auto_attributes {
              Some(aa) => aa.get("id").unwrap_or("")
              None => ""
            }
        }
        let lab = @ast.normalize_label(heading_str)
        if !references.contains(lab) && !auto_references.contains(lab) {
          auto_references[lab] = {
            label: lab,
            destination: "#" + resolved_id,
            meta: @ast.NodeMeta::empty(),
          }
        }

        let mut h_attrs = node.attributes
        let mut h_auto_attrs = node.auto_attributes
        if containers[top_idx()].heading_level is Some(_) {
          while containers[top_idx()].heading_level is Some(cur_hl) &&
                cur_hl >= node.level {
            let pnode = pop_container(pos)
            add_block(
              @ast.Block::Section(
                children=pnode.blocks,
                meta=@ast.NodeMeta::new(
                  attributes=pnode.attributes,
                  auto_attributes=pnode.auto_attributes,
                  pos=pnode.pos,
                ),
              ),
            )
          }
          push_container(node.pos)
          let sec_idx = top_idx()
          containers[sec_idx].heading_level = Some(node.level)
          match h_auto_attrs {
            Some(aa) if aa.get("id") is Some(_) => {
              containers[sec_idx].auto_attributes = Some(aa)
              h_auto_attrs = None
            }
            _ => ()
          }
          match h_attrs {
            Some(a) if a.get("id") is Some(_) => {
              containers[sec_idx].attributes = Some(a)
              h_attrs = None
            }
            _ => ()
          }
        }
        add_block(
          @ast.Block::Heading(
            level=node.level,
            children=node.inlines,
            meta=@ast.NodeMeta::new(
              attributes=h_attrs,
              auto_attributes=h_auto_attrs,
              pos=node.pos,
            ),
          ),
        )
      }
      "+list" => {
        push_container(pos)
        let ti = top_idx()
        containers[ti].styles = suffixes
        containers[ti].blanklines = false
        containers[ti].has_tight = true
        containers[ti].tight = true
        list_depth = list_depth + 1
      }
      "-list" => {
        let node = pop_container(pos)
        let list_style = if !node.styles.is_empty() {
          node.styles[0]
        } else {
          "-"
        }
        tighten_end_from_last_pos(node, last_child_pos_of(node))
        let list_start = get_list_start(node.first_marker, list_style)
        let meta = @ast.NodeMeta::new(
          attributes=node.attributes,
          auto_attributes=node.auto_attributes,
          pos=node.pos,
        )
        if list_style == ":" {
          add_block(@ast.Block::DefinitionList(items=node.def_items, meta~))
        } else if list_style.has_suffix("X") {
          add_block(
            @ast.Block::TaskList(tight=node.tight, items=node.task_items, meta~),
          )
        } else if list_style == "+" || list_style == "*" || list_style == "-" {
          add_block(
            @ast.Block::BulletList(
              style=list_style,
              tight=node.tight,
              items=node.list_items,
              meta~,
            ),
          )
        } else {
          add_block(
            @ast.Block::OrderedList(
              style=list_style,
              tight=node.tight,
              start=list_start,
              items=node.list_items,
              meta~,
            ),
          )
        }
        list_depth = list_depth - 1
      }
      "+list_item" => {
        let parent_idx = top_idx()
        if suffixes.length() < containers[parent_idx].styles.length() {
          containers[parent_idx].styles = suffixes
        }
        if containers[parent_idx].first_marker is None {
          containers[parent_idx].first_marker = Some(
            @ast.slice_inclusive(input, startpos, endpos),
          )
        }
        push_container(pos)
        if suffixes.length() == 1 && suffixes[0] == ":" {
          containers[top_idx()].definition_list = true
        }
      }
      "-list_item" => {
        let node = pop_container(pos)
        tighten_end_from_last_pos(node, last_child_pos_of(node))
        let meta = @ast.NodeMeta::new(
          attributes=node.attributes,
          auto_attributes=node.auto_attributes,
          pos=node.pos,
        )
        let parent_idx = top_idx()
        if node.definition_list {
          if !node.blocks.is_empty() && node.blocks[0] is @ast.Block::Para(..) {
            let term_inlines = match node.blocks[0] {
              @ast.Block::Para(children~, ..) => children
              _ => []
            }
            let def_blocks : Array[@ast.Block] = []
            for i = 1; i < node.blocks.length(); i = i + 1 {
              def_blocks.push(node.blocks[i])
            }
            containers[parent_idx].def_items.push({
              term: { children: term_inlines, meta: @ast.NodeMeta::empty(), },
              definition: {
                children: def_blocks,
                meta: @ast.NodeMeta::empty(),
              },
              meta,
            })
          } else {
            containers[parent_idx].def_items.push({
              term: { children: [], meta: @ast.NodeMeta::empty(), },
              definition: {
                children: node.blocks,
                meta: @ast.NodeMeta::empty(),
              },
              meta,
            })
          }
        } else {
          match node.checkbox {
            Some(cb) =>
              containers[parent_idx].task_items.push({
                checkbox: cb,
                children: node.blocks,
                meta,
              })
            None =>
              containers[parent_idx].list_items.push({
                children: node.blocks,
                meta,
              })
          }
        }
      }
      "checkbox_checked" =>
        containers[top_idx()].checkbox = Some(@ast.CheckboxStatus::Checked)
      "checkbox_unchecked" =>
        containers[top_idx()].checkbox = Some(@ast.CheckboxStatus::Unchecked)
      "+block_quote" => push_container(pos)
      "-block_quote" => {
        let node = pop_container(pos)
        tighten_end_from_last_pos(node, last_child_pos_of(node))
        add_block(
          @ast.Block::BlockQuote(
            children=node.blocks,
            meta=@ast.NodeMeta::new(
              attributes=node.attributes,
              auto_attributes=node.auto_attributes,
              pos=node.pos,
            ),
          ),
        )
      }
      "+table" => {
        push_container(pos)
        containers[top_idx()].aligns = []
      }
      "-table" => {
        let node = pop_container(pos)
        tighten_end_from_last_pos(node, last_child_pos_of(node))
        let caption = match node.table_caption {
          Some(c) => c
          None => { children: [], meta: @ast.NodeMeta::empty(), }
        }
        add_block(
          @ast.Block::Table(
            caption~,
            rows=node.rows,
            meta=@ast.NodeMeta::new(
              attributes=node.attributes,
              auto_attributes=node.auto_attributes,
              pos=node.pos,
            ),
          ),
        )
      }
      "+row" => {
        push_container(pos)
        containers[top_idx()].aligns = []
      }
      "-row" => {
        let node = pop_container(pos)
        let tbl_idx = top_idx()
        if node.cells.is_empty() {
          containers[tbl_idx].aligns = node.aligns
          if !containers[tbl_idx].rows.is_empty() {
            let prev_row_idx = containers[tbl_idx].rows.length() - 1
            containers[tbl_idx].rows[prev_row_idx].head = true
            let ncells = containers[tbl_idx].rows[prev_row_idx].cells.length()
            for i = 0; i < ncells; i = i + 1 {
              containers[tbl_idx].rows[prev_row_idx].cells[i].head = true
              let al = if i < node.aligns.length() {
                node.aligns[i]
              } else {
                @ast.Alignment::DefaultAlign
              }
              containers[tbl_idx].rows[prev_row_idx].cells[i].align = al
            }
          }
        } else {
          for i = 0; i < node.cells.length(); i = i + 1 {
            let al = if i < containers[tbl_idx].aligns.length() {
              containers[tbl_idx].aligns[i]
            } else {
              @ast.Alignment::DefaultAlign
            }
            node.cells[i].align = al
          }
          containers[tbl_idx].rows.push({
            head: false,
            cells: node.cells,
            meta: @ast.NodeMeta::new(
              attributes=node.attributes,
              auto_attributes=node.auto_attributes,
              pos=node.pos,
            ),
          })
        }
      }
      "separator_default" =>
        containers[top_idx()].aligns.push(@ast.Alignment::DefaultAlign)
      "separator_left" =>
        containers[top_idx()].aligns.push(@ast.Alignment::Left)
      "separator_right" =>
        containers[top_idx()].aligns.push(@ast.Alignment::Right)
      "separator_center" =>
        containers[top_idx()].aligns.push(@ast.Alignment::Center)
      "+cell" => push_container(pos)
      "-cell" => {
        let node = pop_container(pos)
        containers[top_idx()].cells.push({
          head: false,
          align: @ast.Alignment::DefaultAlign,
          children: node.inlines,
          meta: @ast.NodeMeta::new(
            attributes=node.attributes,
            auto_attributes=node.auto_attributes,
            pos=node.pos,
          ),
        })
      }
      "+caption" => push_container(pos)
      "-caption" => {
        let node = pop_container(pos)
        let parent_idx = top_idx()
        if !containers[parent_idx].blocks.is_empty() {
          let last_b_idx = containers[parent_idx].blocks.length() - 1
          match containers[parent_idx].blocks[last_b_idx] {
            @ast.Block::Table(rows~, meta~, ..) => {
              let capt : @ast.Caption = {
                children: node.inlines,
                meta: @ast.NodeMeta::new(
                  attributes=node.attributes,
                  auto_attributes=node.auto_attributes,
                  pos=node.pos,
                ),
              }
              containers[parent_idx].blocks[last_b_idx] = @ast.Block::Table(
                caption=capt,
                rows~,
                meta~,
              )
            }
            _ => ()
          }
        }
      }
      "+footnote" => push_container(pos)
      "-footnote" => {
        let node = pop_container(pos)
        tighten_end_from_last_pos(node, last_child_pos_of(node))
        match node.label {
          Some(raw_lab) if !raw_lab.is_empty() => {
            let lab = @ast.normalize_label(raw_lab)
            footnotes[lab] = {
              label: lab,
              children: node.blocks,
              meta: @ast.NodeMeta::new(
                attributes=node.attributes,
                auto_attributes=node.auto_attributes,
                pos=node.pos,
              ),
            }
          }
          _ =>
            if options.source_positions {
              warn(
                @ast.Warning::at_loc(
                  "Ignoring footnote without a label.",
                  get_source_loc(linestarts, endpos),
                ),
              )
            } else {
              warn(
                @ast.Warning::at_offset(
                  "Ignoring footnote without a label.", endpos,
                ),
              )
            }
        }
      }
      "note_label" =>
        containers[top_idx()].label = Some(
          @ast.slice_inclusive(input, startpos, endpos),
        )
      "+code_block" => {
        push_container(pos)
        context = Verbatim
      }
      "-code_block" => {
        let node = pop_container(pos)
        let meta = @ast.NodeMeta::new(
          attributes=node.attributes,
          auto_attributes=node.auto_attributes,
          pos=node.pos,
        )
        match node.format {
          Some(fmt) =>
            add_block(
              @ast.Block::RawBlock(format=fmt, text=accum.to_string(), meta~),
            )
          None =>
            add_block(
              @ast.Block::CodeBlock(
                lang=node.lang,
                text=accum.to_string(),
                meta~,
              ),
            )
        }
        context = Normal
        accum.reset()
      }
      "code_language" =>
        containers[top_idx()].lang = Some(
          @ast.slice_inclusive(input, startpos, endpos),
        )
      "+div" => push_container(pos)
      "-div" => {
        let node = pop_container(pos)
        add_block(
          @ast.Block::Div(
            children=node.blocks,
            meta=@ast.NodeMeta::new(
              attributes=node.attributes,
              auto_attributes=node.auto_attributes,
              pos=node.pos,
            ),
          ),
        )
      }
      "thematic_break" => {
        let attrs = consume_block_attrs()
        add_block(
          @ast.Block::ThematicBreak(
            meta=@ast.NodeMeta::new(attributes=attrs, pos~),
          ),
        )
      }
      "left_single_quote" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::LeftSingleQuote,
            text="'",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "right_single_quote" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::RightSingleQuote,
            text="'",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "left_double_quote" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::LeftDoubleQuote,
            text="\"",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "right_double_quote" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::RightDoubleQuote,
            text="\"",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "ellipses" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::Ellipses,
            text="...",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "en_dash" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::EnDash,
            text="--",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "em_dash" =>
        add_inline(
          @ast.Inline::SmartPunctuation(
            punct_type=@ast.SmartPunctType::EmDash,
            text="---",
            meta=@ast.NodeMeta::new(pos~),
          ),
        )
      "blankline" =>
        if containers[top_idx()].has_tight {
          containers[top_idx()].blanklines = true
        } else if containers.length() >= 2 &&
          containers[containers.length() - 2].has_tight {
          containers[containers.length() - 2].blanklines = true
        }
      _ => ()
    }
  }

  let end_pos : @ast.Pos? = if options.source_positions {
    let lastloc = get_source_loc(linestarts, lastpos)
    Some(@ast.Pos::new(lastloc, lastloc))
  } else {
    None
  }

  while containers[top_idx()].heading_level is Some(hl) && hl > 0 {
    let pnode = pop_container(end_pos)
    add_block(
      @ast.Block::Section(
        children=pnode.blocks,
        meta=@ast.NodeMeta::new(
          attributes=pnode.attributes,
          auto_attributes=pnode.auto_attributes,
          pos=pnode.pos,
        ),
      ),
    )
  }

  {
    children: containers[0].blocks,
    references,
    auto_references,
    footnotes,
    meta: @ast.NodeMeta::new(
      attributes=containers[0].attributes,
      auto_attributes=containers[0].auto_attributes,
    ),
  }
}

///|
/// Parses a Djot source string into a typed `Doc` AST.
pub fn parse(
  input : String,
  options~ : ParseOptions = ParseOptions::default(),
) -> @ast.Doc {
  let events = @block.parse_events(input, warn=options.warn)
  build_ast_from_iter(events, input, options)
}
