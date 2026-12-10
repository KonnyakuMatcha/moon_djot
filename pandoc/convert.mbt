///|
fn elt_tag_only(t : String) -> Json {
  let m : Map[String, Json] = Map([])
  m["t"] = Json::string(t)
  Json::object(m)
}

///|
fn elt_with_c(t : String, c : Json) -> Json {
  let m : Map[String, Json] = Map([])
  m["t"] = Json::string(t)
  m["c"] = c
  Json::object(m)
}

///|
fn split_spaces(s : String) -> Array[String] {
  let out : Array[String] = []
  let len = s.length()
  let mut i = 0
  let mut seg_start = 0
  while i < len {
    if @ast.cu_at(s, i) == 32 {
      out.push(@ast.slice_range(s, seg_start, i))
      while i < len && @ast.cu_at(s, i) == 32 {
        i = i + 1
      }
      seg_start = i
    } else {
      i = i + 1
    }
  }
  out.push(@ast.slice_range(s, seg_start, len))
  out
}

///|
fn to_pandoc_attr(
  meta : @ast.NodeMeta,
  prepend_classes : Array[String],
  omit_title : Bool,
) -> Json {
  let merged = @ast.merge_auto_and_explicit(
    meta.auto_attributes,
    meta.attributes,
  )
  let id_str = merged.get("id").unwrap_or("")
  let cls_list : Array[Json] = []
  for pc in prepend_classes {
    cls_list.push(Json::string(pc))
  }
  match merged.get("class") {
    Some(cls_val) if !cls_val.is_empty() =>
      for c in split_spaces(cls_val) {
        if !c.is_empty() {
          cls_list.push(Json::string(c))
        }
      }
    _ => ()
  }
  let kvs : Array[Json] = []
  for entry in merged.entries {
    let k = entry.0
    if k != "id" && k != "class" && !(omit_title && k == "title") {
      kvs.push(Json::array([Json::string(k), Json::string(entry.1)]))
    }
  }
  Json::array([Json::string(id_str), Json::array(cls_list), Json::array(kvs)])
}

///|
fn null_pandoc_attr() -> Json {
  Json::array([Json::string(""), Json::array([]), Json::array([])])
}

///|
fn ordered_style_to_pandoc(style : String) -> (String, String) {
  match style {
    "1." => ("Decimal", "Period")
    "1)" => ("Decimal", "OneParen")
    "(1)" => ("Decimal", "TwoParens")
    "a." => ("LowerAlpha", "Period")
    "a)" => ("LowerAlpha", "OneParen")
    "(a)" => ("LowerAlpha", "TwoParens")
    "A." => ("UpperAlpha", "Period")
    "A)" => ("UpperAlpha", "OneParen")
    "(A)" => ("UpperAlpha", "TwoParens")
    "i." => ("LowerRoman", "Period")
    "i)" => ("LowerRoman", "OneParen")
    "(i)" => ("LowerRoman", "TwoParens")
    "I." => ("UpperRoman", "Period")
    "I)" => ("UpperRoman", "OneParen")
    "(I)" => ("UpperRoman", "TwoParens")
    _ => ("Decimal", "Period")
  }
}

///|
fn pandoc_to_ordered_style(p_style : String, p_delim : String) -> String {
  let base = match p_style {
    "LowerAlpha" => "a"
    "UpperAlpha" => "A"
    "LowerRoman" => "i"
    "UpperRoman" => "I"
    _ => "1"
  }
  match p_delim {
    "OneParen" => base + ")"
    "TwoParens" => "(" + base + ")"
    _ => base + "."
  }
}

///|
fn para_to_plain(elt : Json) -> Json {
  match elt {
    Object(m) =>
      match m.get("t") {
        Some(String("Para")) =>
          match m.get("c") {
            Some(c) => elt_with_c("Plain", c)
            None => elt_tag_only("Plain")
          }
        _ => elt
      }
    _ => elt
  }
}

///|
fn align_to_pandoc_tag(align : @ast.Alignment) -> String {
  match align {
    @ast.Alignment::Left => "AlignLeft"
    @ast.Alignment::Right => "AlignRight"
    @ast.Alignment::Center => "AlignCenter"
    @ast.Alignment::DefaultAlign => "AlignDefault"
  }
}

///|
priv struct PandocExportCtx {
  references : Map[String, @ast.Reference]
  auto_references : Map[String, @ast.Reference]
  footnotes : Map[String, @ast.Footnote]
  warn : (@ast.Warning) -> Unit
}

///|
fn PandocExportCtx::inlines_to_pandoc(
  self : PandocExportCtx,
  inlines : Array[@ast.Inline],
) -> Array[Json] {
  let elts : Array[Json] = []
  for node in inlines {
    self.add_inline_elt(elts, node)
  }
  elts
}

///|
fn PandocExportCtx::blocks_to_pandoc(
  self : PandocExportCtx,
  blocks : Array[@ast.Block],
) -> Array[Json] {
  let elts : Array[Json] = []
  for node in blocks {
    self.add_block_elt(elts, node)
  }
  elts
}

///|
fn PandocExportCtx::add_inline_elt(
  self : PandocExportCtx,
  elts : Array[Json],
  node : @ast.Inline,
) -> Unit {
  match node {
    @ast.Inline::RawInline(format~, text~, ..) =>
      elts.push(
        elt_with_c(
          "RawInline",
          Json::array([Json::string(format), Json::string(text)]),
        ),
      )
    @ast.Inline::SoftBreak(..) => elts.push(elt_tag_only("SoftBreak"))
    @ast.Inline::HardBreak(..) => elts.push(elt_tag_only("LineBreak"))
    @ast.Inline::Str(text~, ..) => {
      let parts = split_spaces(text)
      for i = 0; i < parts.length(); i = i + 1 {
        if i > 0 {
          elts.push(elt_tag_only("Space"))
        }
        if !parts[i].is_empty() {
          elts.push(elt_with_c("Str", Json::string(parts[i])))
        }
      }
    }
    @ast.Inline::Verbatim(text~, meta~) =>
      elts.push(
        elt_with_c(
          "Code",
          Json::array([to_pandoc_attr(meta, [], false), Json::string(text)]),
        ),
      )
    @ast.Inline::InlineMath(text~, ..) =>
      elts.push(
        elt_with_c(
          "Math",
          Json::array([elt_tag_only("InlineMath"), Json::string(text)]),
        ),
      )
    @ast.Inline::DisplayMath(text~, ..) =>
      elts.push(
        elt_with_c(
          "Math",
          Json::array([elt_tag_only("DisplayMath"), Json::string(text)]),
        ),
      )
    @ast.Inline::NonBreakingSpace(..) =>
      elts.push(elt_with_c("Str", Json::string("\u{00A0}")))
    @ast.Inline::SmartPunctuation(punct_type~, ..) => {
      let s = match punct_type {
        @ast.SmartPunctType::RightSingleQuote => "\u{2019}"
        @ast.SmartPunctType::LeftSingleQuote => "\u{2018}"
        @ast.SmartPunctType::RightDoubleQuote => "\u{201D}"
        @ast.SmartPunctType::LeftDoubleQuote => "\u{201C}"
        @ast.SmartPunctType::Ellipses => "\u{2026}"
        @ast.SmartPunctType::EmDash => "\u{2014}"
        @ast.SmartPunctType::EnDash => "\u{2013}"
      }
      elts.push(elt_with_c("Str", Json::string(s)))
    }
    @ast.Inline::Symb(symbol~, ..) => {
      let sym_attr = Json::array([
        Json::string(""),
        Json::array([Json::string("symbol")]),
        Json::array([Json::array([Json::string("alias"), Json::string(symbol)])]),
      ])
      elts.push(
        elt_with_c(
          "Span",
          Json::array([
            sym_attr,
            Json::array([elt_with_c("Str", Json::string(":" + symbol + ":"))]),
          ]),
        ),
      )
    }
    @ast.Inline::SingleQuoted(children~, ..) =>
      elts.push(
        elt_with_c(
          "Quoted",
          Json::array([
            elt_tag_only("SingleQuote"),
            Json::array(self.inlines_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Inline::DoubleQuoted(children~, ..) =>
      elts.push(
        elt_with_c(
          "Quoted",
          Json::array([
            elt_tag_only("DoubleQuote"),
            Json::array(self.inlines_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Inline::Email(text~, meta~) =>
      elts.push(
        elt_with_c(
          "Link",
          Json::array([
            to_pandoc_attr(meta, ["email"], false),
            Json::array([elt_with_c("Str", Json::string(text))]),
            Json::array([Json::string("mailto:" + text), Json::string("")]),
          ]),
        ),
      )
    @ast.Inline::Url(text~, meta~) =>
      elts.push(
        elt_with_c(
          "Link",
          Json::array([
            to_pandoc_attr(meta, ["uri"], false),
            Json::array([elt_with_c("Str", Json::string(text))]),
            Json::array([Json::string(text), Json::string("")]),
          ]),
        ),
      )
    @ast.Inline::Link(destination~, reference~, children~, meta~)
    | @ast.Inline::Image(destination~, reference~, children~, meta~) => {
      let is_link = node is @ast.Inline::Link(..)
      let mut dest = destination.unwrap_or("")
      let merged_attrs = @ast.Attributes::new()
      match reference {
        Some(ref_label) => {
          let found = match self.references.get(ref_label) {
            Some(r) => Some(r)
            None => self.auto_references.get(ref_label)
          }
          match found {
            Some(r) => {
              dest = r.destination
              let ref_merged = @ast.merge_auto_and_explicit(
                r.meta.auto_attributes,
                r.meta.attributes,
              )
              for entry in ref_merged.entries {
                merged_attrs.set(entry.0, entry.1)
              }
            }
            None =>
              (self.warn)(
                @ast.Warning::plain("Reference \{ref_label} not found."),
              )
          }
        }
        None => ()
      }
      let node_merged = @ast.merge_auto_and_explicit(
        meta.auto_attributes,
        meta.attributes,
      )
      for entry in node_merged.entries {
        if entry.0 == "class" && merged_attrs.contains("class") {
          merged_attrs.add_class(entry.1)
        } else if !merged_attrs.contains(entry.0) {
          merged_attrs.set(entry.0, entry.1)
        }
      }
      let title = node_merged.get("title").unwrap_or("")
      let combined_meta = @ast.NodeMeta::new(attributes=Some(merged_attrs))
      let pattr = to_pandoc_attr(combined_meta, [], !title.is_empty())
      elts.push(
        elt_with_c(
          if is_link {
            "Link"
          } else {
            "Image"
          },
          Json::array([
            pattr,
            Json::array(self.inlines_to_pandoc(children)),
            Json::array([Json::string(dest), Json::string(title)]),
          ]),
        ),
      )
    }
    @ast.Inline::Emph(children~, ..) =>
      elts.push(
        elt_with_c("Emph", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::Strong(children~, ..) =>
      elts.push(
        elt_with_c("Strong", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::Superscript(children~, ..) =>
      elts.push(
        elt_with_c("Superscript", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::Subscript(children~, ..) =>
      elts.push(
        elt_with_c("Subscript", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::Span(children~, meta~) =>
      elts.push(
        elt_with_c(
          "Span",
          Json::array([
            to_pandoc_attr(meta, [], false),
            Json::array(self.inlines_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Inline::Mark(children~, ..) => {
      let mark_attr = Json::array([
        Json::string(""),
        Json::array([Json::string("mark")]),
        Json::array([]),
      ])
      elts.push(
        elt_with_c(
          "Span",
          Json::array([mark_attr, Json::array(self.inlines_to_pandoc(children))]),
        ),
      )
    }
    @ast.Inline::Insert(children~, ..) =>
      elts.push(
        elt_with_c("Underline", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::Delete(children~, ..) =>
      elts.push(
        elt_with_c("Strikeout", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Inline::FootnoteReference(text~, ..) =>
      match self.footnotes.get(text) {
        Some(note) =>
          elts.push(
            elt_with_c(
              "Note",
              Json::array(self.blocks_to_pandoc(note.children)),
            ),
          )
        None =>
          elts.push(
            elt_with_c(
              "Superscript",
              Json::array([elt_with_c("Str", Json::string(text))]),
            ),
          )
      }
  }
}

///|
fn PandocExportCtx::list_item_to_pandoc(
  self : PandocExportCtx,
  blocks : Array[@ast.Block],
  tight : Bool,
  checkbox : @ast.CheckboxStatus?,
) -> Json {
  let mut elts = self.blocks_to_pandoc(blocks)
  match checkbox {
    Some(cb) => {
      let box = elt_with_c(
        "Str",
        Json::string(
          match cb {
            @ast.CheckboxStatus::Checked => "\u{2612}"
            @ast.CheckboxStatus::Unchecked => "\u{2610}"
          },
        ),
      )
      if !elts.is_empty() {
        match elts[0] {
          Object(m) if m.get("t") == Some(Json::string("Para")) =>
            match m.get("c") {
              Some(Array(inls)) => {
                let next_inls : Array[Json] = [box, elt_tag_only("Space")]
                for x in inls {
                  next_inls.push(x)
                }
                elts[0] = elt_with_c("Para", Json::array(next_inls))
              }
              _ => ()
            }
          _ => {
            let next_elts : Array[Json] = [
              elt_with_c("Para", Json::array([box])),
            ]
            for x in elts {
              next_elts.push(x)
            }
            elts = next_elts
          }
        }
      } else {
        elts = [elt_with_c("Para", Json::array([box]))]
      }
    }
    None => ()
  }
  if tight {
    elts = elts.map(para_to_plain)
  }
  Json::array(elts)
}

///|
fn PandocExportCtx::add_block_elt(
  self : PandocExportCtx,
  elts : Array[Json],
  node : @ast.Block,
) -> Unit {
  match node {
    @ast.Block::Section(children~, meta~) =>
      elts.push(
        elt_with_c(
          "Div",
          Json::array([
            to_pandoc_attr(meta, ["section"], false),
            Json::array(self.blocks_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Block::Div(children~, meta~) =>
      elts.push(
        elt_with_c(
          "Div",
          Json::array([
            to_pandoc_attr(meta, [], false),
            Json::array(self.blocks_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Block::BlockQuote(children~, ..) =>
      elts.push(
        elt_with_c("BlockQuote", Json::array(self.blocks_to_pandoc(children))),
      )
    @ast.Block::DefinitionList(items~, ..) => {
      let p_items : Array[Json] = []
      for it in items {
        p_items.push(
          Json::array([
            Json::array(self.inlines_to_pandoc(it.term.children)),
            Json::array([
              Json::array(self.blocks_to_pandoc(it.definition.children)),
            ]),
          ]),
        )
      }
      elts.push(elt_with_c("DefinitionList", Json::array(p_items)))
    }
    @ast.Block::BulletList(tight~, items~, ..) => {
      let p_items = items.map(fn(it) {
        self.list_item_to_pandoc(it.children, tight, None)
      })
      elts.push(elt_with_c("BulletList", Json::array(p_items)))
    }
    @ast.Block::TaskList(tight~, items~, ..) => {
      let p_items = items.map(fn(it) {
        self.list_item_to_pandoc(it.children, tight, Some(it.checkbox))
      })
      elts.push(elt_with_c("BulletList", Json::array(p_items)))
    }
    @ast.Block::OrderedList(style~, tight~, start~, items~, ..) => {
      let p_items = items.map(fn(it) {
        self.list_item_to_pandoc(it.children, tight, None)
      })
      let (p_style, p_delim) = ordered_style_to_pandoc(style)
      let st = start.unwrap_or(1)
      let list_attrs = Json::array([
        Json::number(st.to_double()),
        elt_tag_only(p_style),
        elt_tag_only(p_delim),
      ])
      elts.push(
        elt_with_c(
          "OrderedList",
          Json::array([list_attrs, Json::array(p_items)]),
        ),
      )
    }
    @ast.Block::Para(children~, ..) =>
      elts.push(
        elt_with_c("Para", Json::array(self.inlines_to_pandoc(children))),
      )
    @ast.Block::Heading(level~, children~, meta~) =>
      elts.push(
        elt_with_c(
          "Header",
          Json::array([
            Json::number(level.to_double()),
            to_pandoc_attr(meta, [], false),
            Json::array(self.inlines_to_pandoc(children)),
          ]),
        ),
      )
    @ast.Block::CodeBlock(lang~, text~, meta~) => {
      let extra_cls : Array[String] = match lang {
        Some(l) if !l.is_empty() => [l]
        _ => []
      }
      elts.push(
        elt_with_c(
          "CodeBlock",
          Json::array([
            to_pandoc_attr(meta, extra_cls, false),
            Json::string(text),
          ]),
        ),
      )
    }
    @ast.Block::RawBlock(format~, text~, ..) =>
      elts.push(
        elt_with_c(
          "RawBlock",
          Json::array([Json::string(format), Json::string(text)]),
        ),
      )
    @ast.Block::ThematicBreak(..) => elts.push(elt_tag_only("HorizontalRule"))
    @ast.Block::Table(caption~, rows~, meta~) => {
      let attrs = to_pandoc_attr(meta, [], false)
      let cap_inls = if !caption.children.is_empty() {
        self.inlines_to_pandoc(caption.children)
      } else {
        []
      }
      let colspecs : Array[Json] = []
      if !rows.is_empty() {
        for cell in rows[0].cells {
          colspecs.push(
            Json::array([
              elt_tag_only(align_to_pandoc_tag(cell.align)),
              elt_tag_only("ColWidthDefault"),
            ]),
          )
        }
      }
      let row_to_p = fn(row : @ast.Row) -> Json {
        let p_cells = row.cells.map(fn(cell) {
          Json::array([
            to_pandoc_attr(cell.meta, [], false),
            elt_tag_only(align_to_pandoc_tag(cell.align)),
            Json::number(1.0),
            Json::number(1.0),
            Json::array([
              elt_with_c(
                "Plain",
                Json::array(self.inlines_to_pandoc(cell.children)),
              ),
            ]),
          ])
        })
        Json::array([to_pandoc_attr(row.meta, [], false), Json::array(p_cells)])
      }

      let mut theadrows : Array[Json] = []
      let tbodies : Array[Json] = []
      let mut curheads : Array[Json] = []
      let mut currows : Array[Json] = []
      for row in rows {
        if row.head {
          if currows.is_empty() {
            curheads.push(row_to_p(row))
          } else {
            tbodies.push(
              Json::array([
                null_pandoc_attr(),
                Json::number(0.0),
                Json::array(curheads),
                Json::array(currows),
              ]),
            )
            currows = []
            curheads = [row_to_p(row)]
          }
        } else {
          if tbodies.is_empty() && currows.is_empty() {
            theadrows = curheads
            curheads = []
          }
          currows.push(row_to_p(row))
        }
      }
      if !curheads.is_empty() || !currows.is_empty() {
        tbodies.push(
          Json::array([
            null_pandoc_attr(),
            Json::number(0.0),
            Json::array(curheads),
            Json::array(currows),
          ]),
        )
      }
      let tfoot = Json::array([null_pandoc_attr(), Json::array([])])
      elts.push(
        elt_with_c(
          "Table",
          Json::array([
            attrs,
            Json::array([
              Json::null(),
              Json::array([elt_with_c("Plain", Json::array(cap_inls))]),
            ]),
            Json::array(colspecs),
            Json::array([null_pandoc_attr(), Json::array(theadrows)]),
            Json::array(tbodies),
            tfoot,
          ]),
        ),
      )
    }
  }
}

///|
/// Exports a Djot `Doc` to Pandoc JSON AST (`pandoc-api-version: [1, 23]`).
pub fn to_pandoc(
  doc : @ast.Doc,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> Json {
  let ctx : PandocExportCtx = {
    references: doc.references,
    auto_references: doc.auto_references,
    footnotes: doc.footnotes,
    warn,
  }
  let top : Map[String, Json] = Map([])
  top["pandoc-api-version"] = Json::array([
    Json::number(1.0),
    Json::number(23.0),
  ])
  top["meta"] = Json::object(Map([]))
  top["blocks"] = Json::array(ctx.blocks_to_pandoc(doc.children))
  Json::object(top)
}

///|
/// Serializes a Djot `Doc` into a Pandoc JSON AST string.
pub fn to_pandoc_json(
  doc : @ast.Doc,
  compact~ : Bool = false,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> String {
  let j = to_pandoc(doc, warn~)
  if compact {
    j.stringify() + "\n"
  } else {
    j.stringify(indent=2) + "\n"
  }
}

///|
fn parse_pandoc_attr(j : Json) -> @ast.Attributes? {
  match j {
    Array(arr) if arr.length() >= 3 => {
      let attrs = @ast.Attributes::new()
      match arr[0] {
        String(id_s) if !id_s.is_empty() => attrs.set("id", id_s)
        _ => ()
      }
      match arr[1] {
        Array(classes) if !classes.is_empty() => {
          let buf = StringBuilder()
          let mut first = true
          for cl in classes {
            if cl is String(cs) && !cs.is_empty() {
              if !first {
                buf.write_char(' ')
              }
              buf.write_string(cs)
              first = false
            }
          }
          let joined = buf.to_string()
          if !joined.is_empty() {
            attrs.set("class", joined)
          }
        }
        _ => ()
      }
      match arr[2] {
        Array(kvs) =>
          for kv in kvs {
            match kv {
              Array(pair) if pair.length() >= 2 =>
                match (pair[0], pair[1]) {
                  (String(k), String(v)) => attrs.set(k, v)
                  _ => ()
                }
              _ => ()
            }
          }
        _ => ()
      }
      if attrs.is_empty() {
        None
      } else {
        Some(attrs)
      }
    }
    _ => None
  }
}

///|
fn detect_pandoc_checkbox(raw_item : Json) -> @ast.CheckboxStatus? {
  match raw_item {
    Array(bs) if !bs.is_empty() =>
      match bs[0] {
        Object(bm) => {
          let t_ok = bm.get("t") == Some(Json::string("Plain")) ||
            bm.get("t") == Some(Json::string("Para"))
          if !t_ok {
            return None
          }
          match bm.get("c") {
            Some(Array(inls)) if !inls.is_empty() => {
              let next_is_space = inls.length() == 1 ||
                (
                  inls[1] is Object(sm) &&
                  sm.get("t") == Some(Json::string("Space"))
                )
              if !next_is_space {
                return None
              }
              match inls[0] {
                Object(im) if im.get("t") == Some(Json::string("Str")) =>
                  match im.get("c") {
                    Some(String("\u{2612}")) =>
                      Some(@ast.CheckboxStatus::Checked)
                    Some(String("\u{2610}")) =>
                      Some(@ast.CheckboxStatus::Unchecked)
                    _ => None
                  }
                _ => None
              }
            }
            _ => None
          }
        }
        _ => None
      }
    _ => None
  }
}

///|
fn strip_pandoc_checkbox(raw_item : Json) -> Array[Json] {
  match raw_item {
    Array(bs) if !bs.is_empty() =>
      match bs[0] {
        Object(bm) =>
          match (bm.get("t"), bm.get("c")) {
            (Some(String(t_name)), Some(Array(inls))) => {
              let skip = if inls.length() > 1 &&
                inls[1] is Object(sm) &&
                sm.get("t") == Some(Json::string("Space")) {
                2
              } else {
                1
              }
              let rest_inls : Array[Json] = []
              for k = skip; k < inls.length(); k = k + 1 {
                rest_inls.push(inls[k])
              }
              let out : Array[Json] = []
              if !rest_inls.is_empty() {
                out.push(elt_with_c(t_name, Json::array(rest_inls)))
              }
              for k = 1; k < bs.length(); k = k + 1 {
                out.push(bs[k])
              }
              out
            }
            _ => bs
          }
        _ => bs
      }
    _ => []
  }
}

///|
fn parse_pandoc_align(elt : Json, fallback : @ast.Alignment) -> @ast.Alignment {
  match elt {
    Object(m) =>
      match m.get("t") {
        Some(String("AlignLeft")) => @ast.Alignment::Left
        Some(String("AlignRight")) => @ast.Alignment::Right
        Some(String("AlignCenter")) => @ast.Alignment::Center
        _ => fallback
      }
    _ => fallback
  }
}

///|
priv struct PandocImportCtx {
  footnotes : Map[String, @ast.Footnote]
  mut footnote_index : Int32
}

///|
fn PandocImportCtx::import_inlines(
  self : PandocImportCtx,
  elts : Array[Json],
) -> Array[@ast.Inline] {
  let inlines : Array[@ast.Inline] = []
  let accum = StringBuilder()
  let mut has_accum = false
  let flush = fn() {
    if has_accum {
      inlines.push(
        @ast.Inline::Str(text=accum.to_string(), meta=@ast.NodeMeta::empty()),
      )
      accum.reset()
      has_accum = false
    }
  }
  for elt in elts {
    match elt {
      Object(m) =>
        match m.get("t") {
          Some(String("Str")) =>
            if m.get("c") is Some(String(s)) {
              accum.write_string(s)
              has_accum = true
            }
          Some(String("Space")) => {
            accum.write_char(' ')
            has_accum = true
          }
          Some(String(tag)) => {
            flush()
            let c_opt = m.get("c")
            match tag {
              "SoftBreak" =>
                inlines.push(
                  @ast.Inline::SoftBreak(meta=@ast.NodeMeta::empty()),
                )
              "LineBreak" =>
                inlines.push(
                  @ast.Inline::HardBreak(meta=@ast.NodeMeta::empty()),
                )
              "Emph" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Emph(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Strong" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Strong(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Superscript" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Superscript(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Subscript" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Subscript(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Strikeout" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Delete(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Underline" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Span(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::new(
                        attributes=Some(
                          @ast.Attributes::from_array([("class", "underline")]),
                        ),
                      ),
                    ),
                  )
                }
              "SmallCaps" =>
                if c_opt is Some(Array(ch)) {
                  inlines.push(
                    @ast.Inline::Span(
                      children=self.import_inlines(ch),
                      meta=@ast.NodeMeta::new(
                        attributes=Some(
                          @ast.Attributes::from_array([("class", "smallcaps")]),
                        ),
                      ),
                    ),
                  )
                }
              "Span" =>
                if c_opt is Some(Array(args)) && args.length() >= 2 {
                  let attr = parse_pandoc_attr(args[0])
                  let ch = match args[1] {
                    Array(a) => self.import_inlines(a)
                    _ => []
                  }
                  inlines.push(
                    @ast.Inline::Span(
                      children=ch,
                      meta=@ast.NodeMeta::new(attributes=attr),
                    ),
                  )
                }
              "Code" =>
                if c_opt is Some(Array(args)) && args.length() >= 2 {
                  let attr = parse_pandoc_attr(args[0])
                  let txt = match args[1] {
                    String(s) => s
                    _ => ""
                  }
                  inlines.push(
                    @ast.Inline::Verbatim(
                      text=txt,
                      meta=@ast.NodeMeta::new(attributes=attr),
                    ),
                  )
                }
              "Math" =>
                if c_opt is Some(Array(args)) && args.length() >= 2 {
                  let txt = match args[1] {
                    String(s) => s
                    _ => ""
                  }
                  let is_disp = match args[0] {
                    Object(mm) =>
                      mm.get("t") == Some(Json::string("DisplayMath"))
                    _ => false
                  }
                  if is_disp {
                    inlines.push(
                      @ast.Inline::DisplayMath(
                        text=txt,
                        meta=@ast.NodeMeta::empty(),
                      ),
                    )
                  } else {
                    inlines.push(
                      @ast.Inline::InlineMath(
                        text=txt,
                        meta=@ast.NodeMeta::empty(),
                      ),
                    )
                  }
                }
              "Quoted" =>
                if c_opt is Some(Array(args)) && args.length() >= 2 {
                  let is_single = match args[0] {
                    Object(qm) =>
                      qm.get("t") == Some(Json::string("SingleQuote"))
                    _ => false
                  }
                  let ch = match args[1] {
                    Array(a) => self.import_inlines(a)
                    _ => []
                  }
                  if is_single {
                    inlines.push(
                      @ast.Inline::SingleQuoted(
                        children=ch,
                        meta=@ast.NodeMeta::empty(),
                      ),
                    )
                  } else {
                    inlines.push(
                      @ast.Inline::DoubleQuoted(
                        children=ch,
                        meta=@ast.NodeMeta::empty(),
                      ),
                    )
                  }
                }
              "RawInline" =>
                if c_opt is Some(Array(args)) && args.length() >= 2 {
                  let fmt = match args[0] {
                    String(s) => s
                    _ => ""
                  }
                  let txt = match args[1] {
                    String(s) => s
                    _ => ""
                  }
                  inlines.push(
                    @ast.Inline::RawInline(
                      format=fmt,
                      text=txt,
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              "Link" | "Image" =>
                if c_opt is Some(Array(args)) && args.length() >= 3 {
                  let mut attr = parse_pandoc_attr(args[0])
                  let ch = match args[1] {
                    Array(a) => self.import_inlines(a)
                    _ => []
                  }
                  let (dest, title) = match args[2] {
                    Array(t_arr) if t_arr.length() >= 2 => {
                      let d = match t_arr[0] {
                        String(s) => s
                        _ => ""
                      }
                      let ttl = match t_arr[1] {
                        String(s) => s
                        _ => ""
                      }
                      (d, ttl)
                    }
                    _ => ("", "")
                  }
                  if !title.is_empty() {
                    let a = match attr {
                      Some(existing) => existing
                      None => @ast.Attributes::new()
                    }
                    a.set("title", title)
                    attr = Some(a)
                  }
                  let meta = @ast.NodeMeta::new(attributes=attr)
                  if tag == "Image" {
                    inlines.push(
                      @ast.Inline::Image(
                        destination=Some(dest),
                        reference=None,
                        children=ch,
                        meta~,
                      ),
                    )
                  } else {
                    inlines.push(
                      @ast.Inline::Link(
                        destination=Some(dest),
                        reference=None,
                        children=ch,
                        meta~,
                      ),
                    )
                  }
                }
              "Note" =>
                if c_opt is Some(Array(blks)) {
                  self.footnote_index = self.footnote_index + 1
                  let label = self.footnote_index.to_string()
                  let note_blocks = blks.map(fn(b) { self.import_block(b) })
                  self.footnotes[label] = {
                    label,
                    children: note_blocks,
                    meta: @ast.NodeMeta::empty(),
                  }
                  inlines.push(
                    @ast.Inline::FootnoteReference(
                      text=label,
                      meta=@ast.NodeMeta::empty(),
                    ),
                  )
                }
              _ => ()
            }
          }
          _ => ()
        }
      _ => ()
    }
  }
  flush()
  inlines
}

///|
fn PandocImportCtx::import_block(
  self : PandocImportCtx,
  block : Json,
) -> @ast.Block {
  match block {
    Object(m) =>
      match m.get("t") {
        Some(String(tag)) => {
          let c_opt = m.get("c")
          match tag {
            "Plain" | "Para" => {
              let ch = match c_opt {
                Some(Array(a)) => self.import_inlines(a)
                _ => []
              }
              @ast.Block::Para(children=ch, meta=@ast.NodeMeta::empty())
            }
            "BlockQuote" => {
              let ch = match c_opt {
                Some(Array(a)) => a.map(fn(b) { self.import_block(b) })
                _ => []
              }
              @ast.Block::BlockQuote(children=ch, meta=@ast.NodeMeta::empty())
            }
            "HorizontalRule" =>
              @ast.Block::ThematicBreak(meta=@ast.NodeMeta::empty())
            "RawBlock" =>
              if c_opt is Some(Array(args)) && args.length() >= 2 {
                let fmt = match args[0] {
                  String(s) => s
                  _ => ""
                }
                let txt = match args[1] {
                  String(s) => s
                  _ => ""
                }
                @ast.Block::RawBlock(
                  format=fmt,
                  text=txt,
                  meta=@ast.NodeMeta::empty(),
                )
              } else {
                @ast.Block::RawBlock(
                  format="none",
                  text="",
                  meta=@ast.NodeMeta::empty(),
                )
              }
            "Header" =>
              if c_opt is Some(Array(args)) && args.length() >= 3 {
                let lvl = match args[0] {
                  Number(n, ..) => n.to_int()
                  _ => 1
                }
                let attr = parse_pandoc_attr(args[1])
                let ch = match args[2] {
                  Array(a) => self.import_inlines(a)
                  _ => []
                }
                @ast.Block::Heading(
                  level=lvl,
                  children=ch,
                  meta=@ast.NodeMeta::new(attributes=attr),
                )
              } else {
                @ast.Block::Heading(
                  level=1,
                  children=[],
                  meta=@ast.NodeMeta::empty(),
                )
              }
            "CodeBlock" =>
              if c_opt is Some(Array(args)) && args.length() >= 2 {
                let attr = parse_pandoc_attr(args[0])
                let mut lang : String? = None
                match attr {
                  Some(a) =>
                    match a.get("class") {
                      Some(cls_str) if !cls_str.is_empty() => {
                        let parts = split_spaces(cls_str).filter(fn(x) {
                          !x.is_empty()
                        })
                        if !parts.is_empty() {
                          lang = Some(parts[0])
                          if parts.length() > 1 {
                            let rest_buf = StringBuilder()
                            for k = 1; k < parts.length(); k = k + 1 {
                              if k > 1 {
                                rest_buf.write_char(' ')
                              }
                              rest_buf.write_string(parts[k])
                            }
                            a.set("class", rest_buf.to_string())
                          } else {
                            ignore(a.remove("class"))
                          }
                        }
                      }
                      _ => ()
                    }
                  None => ()
                }
                let txt = match args[1] {
                  String(s) => s
                  _ => ""
                }
                @ast.Block::CodeBlock(
                  lang~,
                  text=txt,
                  meta=@ast.NodeMeta::new(attributes=attr),
                )
              } else {
                @ast.Block::CodeBlock(
                  lang=None,
                  text="",
                  meta=@ast.NodeMeta::empty(),
                )
              }
            "Div" =>
              if c_opt is Some(Array(args)) && args.length() >= 2 {
                let attr = parse_pandoc_attr(args[0])
                let blks = match args[1] {
                  Array(a) => a.map(fn(b) { self.import_block(b) })
                  _ => []
                }
                let mut is_sec = false
                match attr {
                  Some(a) =>
                    match a.get("class") {
                      Some(cls_str) => {
                        let parts = split_spaces(cls_str).filter(fn(x) {
                          !x.is_empty()
                        })
                        if parts.contains("section") {
                          is_sec = true
                          let rest = parts.filter(fn(x) { x != "section" })
                          if !rest.is_empty() {
                            let rb = StringBuilder()
                            for k = 0; k < rest.length(); k = k + 1 {
                              if k > 0 {
                                rb.write_char(' ')
                              }
                              rb.write_string(rest[k])
                            }
                            a.set("class", rb.to_string())
                          } else {
                            ignore(a.remove("class"))
                          }
                        }
                      }
                      None => ()
                    }
                  None => ()
                }
                if is_sec {
                  @ast.Block::Section(
                    children=blks,
                    meta=@ast.NodeMeta::new(attributes=attr),
                  )
                } else {
                  @ast.Block::Div(
                    children=blks,
                    meta=@ast.NodeMeta::new(attributes=attr),
                  )
                }
              } else {
                @ast.Block::Div(children=[], meta=@ast.NodeMeta::empty())
              }
            "BulletList" | "OrderedList" => {
              let (rawitems, ord_info) : (Array[Json], (Int32, String)?) = if tag ==
                "BulletList" {
                match c_opt {
                  Some(Array(a)) => (a, None)
                  _ => ([], None)
                }
              } else {
                match c_opt {
                  Some(Array(args)) if args.length() >= 2 => {
                    let info = match args[0] {
                      Array(la) if la.length() >= 3 => {
                        let st = match la[0] {
                          Number(n, ..) => n.to_int()
                          _ => 1
                        }
                        let pst = match la[1] {
                          Object(om) =>
                            match om.get("t") {
                              Some(String(s)) => s
                              _ => "Decimal"
                            }
                          _ => "Decimal"
                        }
                        let pdl = match la[2] {
                          Object(om) =>
                            match om.get("t") {
                              Some(String(s)) => s
                              _ => "Period"
                            }
                          _ => "Period"
                        }
                        (st, pandoc_to_ordered_style(pst, pdl))
                      }
                      _ => (1, "1.")
                    }
                    let items_arr = match args[1] {
                      Array(a) => a
                      _ => []
                    }
                    (items_arr, Some(info))
                  }
                  _ => ([], Some((1, "1.")))
                }
              }
              let checkboxes = rawitems.map(detect_pandoc_checkbox)
              let mut all_task = tag == "BulletList" && !rawitems.is_empty()
              for cb in checkboxes {
                if cb is None {
                  all_task = false
                }
              }
              let mut tight = false
              if all_task {
                let task_items : Array[@ast.TaskListItem] = []
                for idx = 0; idx < rawitems.length(); idx = idx + 1 {
                  let bs = strip_pandoc_checkbox(rawitems[idx])
                  let it_blks : Array[@ast.Block] = []
                  for b in bs {
                    if b is Object(bm) {
                      if bm.get("t") == Some(Json::string("Plain")) {
                        tight = true
                      } else if bm.get("t") == Some(Json::string("Para")) {
                        tight = false
                      }
                    }
                    it_blks.push(self.import_block(b))
                  }
                  let cb = checkboxes[idx].unwrap_or(
                    @ast.CheckboxStatus::Unchecked,
                  )
                  task_items.push({
                    checkbox: cb,
                    children: it_blks,
                    meta: @ast.NodeMeta::empty(),
                  })
                }
                @ast.Block::TaskList(
                  tight~,
                  items=task_items,
                  meta=@ast.NodeMeta::empty(),
                )
              } else {
                let items : Array[@ast.ListItem] = []
                for raw_it in rawitems {
                  let it_blks : Array[@ast.Block] = []
                  if raw_it is Array(bs) {
                    for b in bs {
                      if b is Object(bm) {
                        if bm.get("t") == Some(Json::string("Plain")) {
                          tight = true
                        } else if bm.get("t") == Some(Json::string("Para")) {
                          tight = false
                        }
                      }
                      it_blks.push(self.import_block(b))
                    }
                  }
                  items.push({
                    children: it_blks,
                    meta: @ast.NodeMeta::empty(),
                  })
                }
                match ord_info {
                  None =>
                    @ast.Block::BulletList(
                      style="-",
                      tight~,
                      items~,
                      meta=@ast.NodeMeta::empty(),
                    )
                  Some((st, st_str)) =>
                    @ast.Block::OrderedList(
                      style=st_str,
                      tight~,
                      start=Some(st),
                      items~,
                      meta=@ast.NodeMeta::empty(),
                    )
                }
              }
            }
            "DefinitionList" => {
              let items : Array[@ast.DefinitionListItem] = []
              if c_opt is Some(Array(raw_items)) {
                for raw_it in raw_items {
                  if raw_it is Array(pair) && pair.length() >= 2 {
                    let term_inls = match pair[0] {
                      Array(a) => self.import_inlines(a)
                      _ => []
                    }
                    let def_blks : Array[@ast.Block] = []
                    if pair[1] is Array(defs) {
                      for d in defs {
                        if d is Array(bs) {
                          for b in bs {
                            def_blks.push(self.import_block(b))
                          }
                        }
                      }
                    }
                    items.push({
                      term: {
                        children: term_inls,
                        meta: @ast.NodeMeta::empty(),
                      },
                      definition: {
                        children: def_blks,
                        meta: @ast.NodeMeta::empty(),
                      },
                      meta: @ast.NodeMeta::empty(),
                    })
                  }
                }
              }
              @ast.Block::DefinitionList(items~, meta=@ast.NodeMeta::empty())
            }
            "Table" =>
              if c_opt is Some(Array(args)) && args.length() >= 6 {
                let attr = parse_pandoc_attr(args[0])
                let mut cap_inls : Array[@ast.Inline] = []
                if args[1] is Array(cap_arr) &&
                  cap_arr.length() >= 2 &&
                  cap_arr[1] is Array(cap_blks) &&
                  cap_blks.length() == 1 &&
                  cap_blks[0] is Object(cbm) &&
                  (
                    cbm.get("t") == Some(Json::string("Plain")) ||
                    cbm.get("t") == Some(Json::string("Para"))
                  ) &&
                  cbm.get("c") is Some(Array(cinls)) {
                  cap_inls = self.import_inlines(cinls)
                }
                let col_aligns : Array[@ast.Alignment] = []
                if args[2] is Array(specs) {
                  for sp in specs {
                    if sp is Array(sp_pair) && !sp_pair.is_empty() {
                      col_aligns.push(
                        parse_pandoc_align(
                          sp_pair[0],
                          @ast.Alignment::DefaultAlign,
                        ),
                      )
                    }
                  }
                }
                let import_row = fn(
                  raw_row : Json,
                  is_head : Bool,
                  row_head_cols : Int32,
                ) -> @ast.Row? {
                  if raw_row is Array(rp) &&
                    rp.length() >= 2 &&
                    rp[1] is Array(rcells) {
                    let r_attr = parse_pandoc_attr(rp[0])
                    let cells : Array[@ast.Cell] = []
                    for ci = 0; ci < rcells.length(); ci = ci + 1 {
                      if rcells[ci] is Array(ca) && ca.length() >= 5 {
                        let c_attr = parse_pandoc_attr(ca[0])
                        let def_al = if ci < col_aligns.length() {
                          col_aligns[ci]
                        } else {
                          @ast.Alignment::DefaultAlign
                        }
                        let c_al = parse_pandoc_align(ca[1], def_al)
                        let c_inls : Array[@ast.Inline] = match ca[4] {
                          Array(cblks) if cblks.is_empty() => []
                          Array(cblks) if cblks.length() == 1 &&
                            cblks[0] is Object(cbm) &&
                            (
                              cbm.get("t") == Some(Json::string("Plain")) ||
                              cbm.get("t") == Some(Json::string("Para"))
                            ) &&
                            cbm.get("c") is Some(Array(cin)) =>
                            self.import_inlines(cin)
                          _ =>
                            [
                              @ast.Inline::Str(
                                text="((content omitted))",
                                meta=@ast.NodeMeta::empty(),
                              ),
                            ]
                        }
                        cells.push({
                          head: is_head || ci < row_head_cols,
                          align: c_al,
                          children: c_inls,
                          meta: @ast.NodeMeta::new(attributes=c_attr),
                        })
                      }
                    }
                    Some({
                      head: is_head,
                      cells,
                      meta: @ast.NodeMeta::new(attributes=r_attr),
                    })
                  } else {
                    None
                  }
                }
                let rows : Array[@ast.Row] = []
                if args[3] is Array(thead) &&
                  thead.length() >= 2 &&
                  thead[1] is Array(hrows) {
                  for hr in hrows {
                    if import_row(hr, true, 0) is Some(r) {
                      rows.push(r)
                    }
                  }
                }
                if args[4] is Array(tbodies) {
                  for tb in tbodies {
                    if tb is Array(tba) && tba.length() >= 4 {
                      let rhc = match tba[1] {
                        Number(n, ..) => n.to_int()
                        _ => 0
                      }
                      if tba[2] is Array(subheads) {
                        for sh in subheads {
                          if import_row(sh, true, rhc) is Some(r) {
                            rows.push(r)
                          }
                        }
                      }
                      if tba[3] is Array(brows) {
                        for br in brows {
                          if import_row(br, false, rhc) is Some(r) {
                            rows.push(r)
                          }
                        }
                      }
                    }
                  }
                }
                if args[5] is Array(tfoot) &&
                  tfoot.length() >= 2 &&
                  tfoot[1] is Array(frows) {
                  for fr in frows {
                    if import_row(fr, false, 0) is Some(r) {
                      rows.push(r)
                    }
                  }
                }
                @ast.Block::Table(
                  caption={ children: cap_inls, meta: @ast.NodeMeta::empty(), },
                  rows~,
                  meta=@ast.NodeMeta::new(attributes=attr),
                )
              } else {
                @ast.Block::Table(
                  caption={ children: [], meta: @ast.NodeMeta::empty(), },
                  rows=[],
                  meta=@ast.NodeMeta::empty(),
                )
              }
            "Figure" =>
              if c_opt is Some(Array(args)) && args.length() >= 3 {
                let attr = parse_pandoc_attr(args[0])
                let blks : Array[@ast.Block] = []
                if args[2] is Array(body_blks) {
                  for b in body_blks {
                    blks.push(self.import_block(b))
                  }
                }
                if args[1] is Array(cap_arr) &&
                  cap_arr.length() >= 2 &&
                  cap_arr[1] is Array(cap_blks) {
                  for b in cap_blks {
                    blks.push(self.import_block(b))
                  }
                }
                @ast.Block::Div(
                  children=blks,
                  meta=@ast.NodeMeta::new(attributes=attr),
                )
              } else {
                @ast.Block::Div(children=[], meta=@ast.NodeMeta::empty())
              }
            "LineBlock" => {
              let ils : Array[@ast.Inline] = []
              if c_opt is Some(Array(lines)) {
                for li = 0; li < lines.length(); li = li + 1 {
                  if li > 0 {
                    ils.push(
                      @ast.Inline::HardBreak(meta=@ast.NodeMeta::empty()),
                    )
                  }
                  if lines[li] is Array(line_inls) {
                    for x in self.import_inlines(line_inls) {
                      ils.push(x)
                    }
                  }
                }
              }
              @ast.Block::Para(children=ils, meta=@ast.NodeMeta::empty())
            }
            "Null" =>
              @ast.Block::RawBlock(
                format="none",
                text="",
                meta=@ast.NodeMeta::empty(),
              )
            _ =>
              @ast.Block::RawBlock(
                format="error",
                text="Could not convert " + tag,
                meta=@ast.NodeMeta::empty(),
              )
          }
        }
        _ =>
          @ast.Block::RawBlock(
            format="error",
            text="Invalid Pandoc block",
            meta=@ast.NodeMeta::empty(),
          )
      }
    _ =>
      @ast.Block::RawBlock(
        format="error",
        text="Invalid Pandoc block",
        meta=@ast.NodeMeta::empty(),
      )
  }
}

///|
/// Imports a Pandoc JSON `Json` value into a Djot `Doc`.
pub fn from_pandoc(pandoc : Json) -> Result[@ast.Doc, String] {
  match pandoc {
    Object(m) => {
      if !m.contains("pandoc-api-version") {
        return Err("Pandoc document lacks pandoc-api-version")
      }
      if !m.contains("meta") {
        return Err("Pandoc document lacks meta")
      }
      let blocks_json = match m.get("blocks") {
        Some(Array(b)) => b
        _ => return Err("Pandoc document lacks blocks")
      }
      let ctx : PandocImportCtx = { footnotes: Map([]), footnote_index: 0, }
      let doc_blocks = blocks_json.map(fn(b) { ctx.import_block(b) })
      Ok({
        children: doc_blocks,
        references: Map([]),
        auto_references: Map([]),
        footnotes: ctx.footnotes,
        meta: @ast.NodeMeta::empty(),
      })
    }
    _ => Err("Pandoc document must be an object")
  }
}

///|
/// Parses a Pandoc JSON string and converts it into a Djot `Doc`.
pub fn from_pandoc_json(json_str : String) -> Result[@ast.Doc, String] {
  let parsed = Ok(@json.parse(json_str)) catch {
    err => Err("Invalid JSON: \{err}")
  }
  match parsed {
    Ok(j) => from_pandoc(j)
    Err(msg) => Err(msg)
  }
}
