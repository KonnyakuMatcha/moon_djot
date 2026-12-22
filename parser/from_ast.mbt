///|
fn json_int_field(
  obj : Map[String, Json],
  key : String,
) -> Result[Int32, String] {
  match obj.get(key) {
    Some(Number(n, ..)) => Ok(n.to_int())
    _ => Err("Expected integer field '\{key}'")
  }
}

///|
fn json_opt_int_field(
  obj : Map[String, Json],
  key : String,
) -> Result[Int32?, String] {
  match obj.get(key) {
    Some(Number(n, ..)) => Ok(Some(n.to_int()))
    Some(Null) | None => Ok(None)
    _ => Err("Expected integer field '\{key}'")
  }
}

///|
fn json_string_field(
  obj : Map[String, Json],
  key : String,
) -> Result[String, String] {
  match obj.get(key) {
    Some(String(s)) => Ok(s)
    _ => Err("Expected string field '\{key}'")
  }
}

///|
fn json_opt_string_field(
  obj : Map[String, Json],
  key : String,
) -> Result[String?, String] {
  match obj.get(key) {
    Some(String(s)) => Ok(Some(s))
    Some(Null) | None => Ok(None)
    _ => Err("Expected string field '\{key}'")
  }
}

///|
fn json_bool_field(
  obj : Map[String, Json],
  key : String,
  default_val : Bool,
) -> Result[Bool, String] {
  match obj.get(key) {
    Some(True) => Ok(true)
    Some(False) => Ok(false)
    None => Ok(default_val)
    _ => Err("Expected boolean field '\{key}'")
  }
}

///|
fn parse_attrs_json(val : Json) -> Result[@ast.Attributes?, String] {
  match val {
    Object(m) => {
      let attrs = @ast.Attributes::new()
      for k, v in m {
        match v {
          String(s) => attrs.set(k, s)
          _ => return Err("Attribute '\{k}' value must be a string")
        }
      }
      if attrs.is_empty() {
        Ok(None)
      } else {
        Ok(Some(attrs))
      }
    }
    Null => Ok(None)
    _ => Err("Expected object for attributes")
  }
}

///|
fn parse_source_loc_json(val : Json) -> Result[@ast.SourceLoc, String] {
  match val {
    Object(m) => {
      let line = match json_int_field(m, "line") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let col = match json_int_field(m, "col") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let offset = match json_int_field(m, "offset") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      Ok(@ast.SourceLoc::new(line, col, offset))
    }
    _ => Err("Expected object for SourceLoc")
  }
}

///|
fn parse_meta_json(obj : Map[String, Json]) -> Result[@ast.NodeMeta, String] {
  let attributes = match obj.get("attributes") {
    Some(v) =>
      match parse_attrs_json(v) {
        Ok(a) => a
        Err(e) => return Err(e)
      }
    None => None
  }
  let auto_attributes = match obj.get("autoAttributes") {
    Some(v) =>
      match parse_attrs_json(v) {
        Ok(a) => a
        Err(e) => return Err(e)
      }
    None => None
  }
  let pos = match obj.get("pos") {
    Some(Object(pm)) => {
      let start_j = match pm.get("start") {
        Some(sj) => sj
        None => return Err("pos missing 'start'")
      }
      let end_j = match pm.get("end") {
        Some(ej) => ej
        None => return Err("pos missing 'end'")
      }
      let start = match parse_source_loc_json(start_j) {
        Ok(s) => s
        Err(e) => return Err(e)
      }
      let end = match parse_source_loc_json(end_j) {
        Ok(s) => s
        Err(e) => return Err(e)
      }
      Some(@ast.Pos::new(start, end))
    }
    Some(Null) | None => None
    _ => return Err("Expected object for 'pos'")
  }
  Ok(@ast.NodeMeta::new(attributes~, auto_attributes~, pos~))
}

///|
fn parse_smart_punct_type(s : String) -> Result[@ast.SmartPunctType, String] {
  match s {
    "left_single_quote" => Ok(@ast.SmartPunctType::LeftSingleQuote)
    "right_single_quote" => Ok(@ast.SmartPunctType::RightSingleQuote)
    "left_double_quote" => Ok(@ast.SmartPunctType::LeftDoubleQuote)
    "right_double_quote" => Ok(@ast.SmartPunctType::RightDoubleQuote)
    "ellipses" => Ok(@ast.SmartPunctType::Ellipses)
    "em_dash" => Ok(@ast.SmartPunctType::EmDash)
    "en_dash" => Ok(@ast.SmartPunctType::EnDash)
    _ => Err("Unknown smart_punctuation type '\{s}'")
  }
}

///|
fn parse_inlines_field(
  obj : Map[String, Json],
) -> Result[Array[@ast.Inline], String] {
  match obj.get("children") {
    Some(Array(arr)) => {
      let out : Array[@ast.Inline] = []
      for item in arr {
        match inline_from_json(item) {
          Ok(n) => out.push(n)
          Err(e) => return Err(e)
        }
      }
      Ok(out)
    }
    None => Ok([])
    _ => Err("Expected array for inline 'children'")
  }
}

///|
fn parse_blocks_field(
  obj : Map[String, Json],
) -> Result[Array[@ast.Block], String] {
  match obj.get("children") {
    Some(Array(arr)) => {
      let out : Array[@ast.Block] = []
      for item in arr {
        match block_from_json(item) {
          Ok(n) => out.push(n)
          Err(e) => return Err(e)
        }
      }
      Ok(out)
    }
    None => Ok([])
    _ => Err("Expected array for block 'children'")
  }
}

///|
fn inline_from_json(j : Json) -> Result[@ast.Inline, String] {
  let obj = match j {
    Object(m) => m
    _ => return Err("Inline AST node must be a JSON object")
  }
  let tag = match json_string_field(obj, "tag") {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  let meta = match parse_meta_json(obj) {
    Ok(m) => m
    Err(e) => return Err(e)
  }
  match tag {
    "str" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::Str(text~, meta~))
        Err(e) => Err(e)
      }
    "soft_break" => Ok(@ast.Inline::SoftBreak(meta~))
    "hard_break" => Ok(@ast.Inline::HardBreak(meta~))
    "non_breaking_space" => Ok(@ast.Inline::NonBreakingSpace(meta~))
    "symb" =>
      match json_string_field(obj, "alias") {
        Ok(symbol) => Ok(@ast.Inline::Symb(symbol~, meta~))
        Err(e) => Err(e)
      }
    "verbatim" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::Verbatim(text~, meta~))
        Err(e) => Err(e)
      }
    "raw_inline" => {
      let format = match json_string_field(obj, "format") {
        Ok(f) => f
        Err(e) => return Err(e)
      }
      let text = match json_string_field(obj, "text") {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      Ok(@ast.Inline::RawInline(format~, text~, meta~))
    }
    "inline_math" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::InlineMath(text~, meta~))
        Err(e) => Err(e)
      }
    "display_math" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::DisplayMath(text~, meta~))
        Err(e) => Err(e)
      }
    "url" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::Url(text~, meta~))
        Err(e) => Err(e)
      }
    "email" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::Email(text~, meta~))
        Err(e) => Err(e)
      }
    "footnote_reference" =>
      match json_string_field(obj, "text") {
        Ok(text) => Ok(@ast.Inline::FootnoteReference(text~, meta~))
        Err(e) => Err(e)
      }
    "smart_punctuation" => {
      let ty_str = match json_string_field(obj, "type") {
        Ok(s) => s
        Err(e) => return Err(e)
      }
      let punct_type = match parse_smart_punct_type(ty_str) {
        Ok(pt) => pt
        Err(e) => return Err(e)
      }
      let text = match json_string_field(obj, "text") {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      Ok(@ast.Inline::SmartPunctuation(punct_type~, text~, meta~))
    }
    "emph" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Emph(children~, meta~))
        Err(e) => Err(e)
      }
    "strong" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Strong(children~, meta~))
        Err(e) => Err(e)
      }
    "span" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Span(children~, meta~))
        Err(e) => Err(e)
      }
    "mark" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Mark(children~, meta~))
        Err(e) => Err(e)
      }
    "superscript" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Superscript(children~, meta~))
        Err(e) => Err(e)
      }
    "subscript" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Subscript(children~, meta~))
        Err(e) => Err(e)
      }
    "insert" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Insert(children~, meta~))
        Err(e) => Err(e)
      }
    "delete" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::Delete(children~, meta~))
        Err(e) => Err(e)
      }
    "double_quoted" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::DoubleQuoted(children~, meta~))
        Err(e) => Err(e)
      }
    "single_quoted" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Inline::SingleQuoted(children~, meta~))
        Err(e) => Err(e)
      }
    "link" | "image" => {
      let destination = match json_opt_string_field(obj, "destination") {
        Ok(d) => d
        Err(e) => return Err(e)
      }
      let reference = match json_opt_string_field(obj, "reference") {
        Ok(r) => r
        Err(e) => return Err(e)
      }
      let children = match parse_inlines_field(obj) {
        Ok(c) => c
        Err(e) => return Err(e)
      }
      if tag == "link" {
        Ok(@ast.Inline::Link(destination~, reference~, children~, meta~))
      } else {
        Ok(@ast.Inline::Image(destination~, reference~, children~, meta~))
      }
    }
    _ => Err("Unknown inline AST tag '\{tag}'")
  }
}

///|
fn parse_list_items_json(
  obj : Map[String, Json],
) -> Result[Array[@ast.ListItem], String] {
  match obj.get("children") {
    Some(Array(arr)) => {
      let items : Array[@ast.ListItem] = []
      for item_j in arr {
        match item_j {
          Object(im) => {
            match im.get("tag") {
              Some(String("list_item")) => ()
              _ => return Err("Expected 'list_item' child inside list")
            }
            let item_meta = match parse_meta_json(im) {
              Ok(m) => m
              Err(e) => return Err(e)
            }
            let children = match parse_blocks_field(im) {
              Ok(b) => b
              Err(e) => return Err(e)
            }
            items.push({ children, meta: item_meta, })
          }
          _ => return Err("List item must be a JSON object")
        }
      }
      Ok(items)
    }
    None => Ok([])
    _ => Err("Expected array for list 'children'")
  }
}

///|
fn block_from_json(j : Json) -> Result[@ast.Block, String] {
  let obj = match j {
    Object(m) => m
    _ => return Err("Block AST node must be a JSON object")
  }
  let tag = match json_string_field(obj, "tag") {
    Ok(t) => t
    Err(e) => return Err(e)
  }
  let meta = match parse_meta_json(obj) {
    Ok(m) => m
    Err(e) => return Err(e)
  }
  match tag {
    "para" =>
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Block::Para(children~, meta~))
        Err(e) => Err(e)
      }
    "heading" => {
      let level = match json_int_field(obj, "level") {
        Ok(l) => l
        Err(e) => return Err(e)
      }
      match parse_inlines_field(obj) {
        Ok(children) => Ok(@ast.Block::Heading(level~, children~, meta~))
        Err(e) => Err(e)
      }
    }
    "thematic_break" => Ok(@ast.Block::ThematicBreak(meta~))
    "section" =>
      match parse_blocks_field(obj) {
        Ok(children) => Ok(@ast.Block::Section(children~, meta~))
        Err(e) => Err(e)
      }
    "div" =>
      match parse_blocks_field(obj) {
        Ok(children) => Ok(@ast.Block::Div(children~, meta~))
        Err(e) => Err(e)
      }
    "block_quote" =>
      match parse_blocks_field(obj) {
        Ok(children) => Ok(@ast.Block::BlockQuote(children~, meta~))
        Err(e) => Err(e)
      }
    "code_block" => {
      let lang = match json_opt_string_field(obj, "lang") {
        Ok(l) => l
        Err(e) => return Err(e)
      }
      let text = match json_string_field(obj, "text") {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      Ok(@ast.Block::CodeBlock(lang~, text~, meta~))
    }
    "raw_block" => {
      let format = match json_string_field(obj, "format") {
        Ok(f) => f
        Err(e) => return Err(e)
      }
      let text = match json_string_field(obj, "text") {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      Ok(@ast.Block::RawBlock(format~, text~, meta~))
    }
    "bullet_list" => {
      let style = match json_opt_string_field(obj, "style") {
        Ok(Some(s)) => s
        Ok(None) => "-"
        Err(e) => return Err(e)
      }
      let tight = match json_bool_field(obj, "tight", true) {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      let items = match parse_list_items_json(obj) {
        Ok(it) => it
        Err(e) => return Err(e)
      }
      Ok(@ast.Block::BulletList(style~, tight~, items~, meta~))
    }
    "ordered_list" => {
      let style = match json_opt_string_field(obj, "style") {
        Ok(Some(s)) => s
        Ok(None) => "1."
        Err(e) => return Err(e)
      }
      let tight = match json_bool_field(obj, "tight", true) {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      let start = match json_opt_int_field(obj, "start") {
        Ok(st) => st
        Err(e) => return Err(e)
      }
      let items = match parse_list_items_json(obj) {
        Ok(it) => it
        Err(e) => return Err(e)
      }
      Ok(@ast.Block::OrderedList(style~, tight~, start~, items~, meta~))
    }
    "task_list" => {
      let tight = match json_bool_field(obj, "tight", true) {
        Ok(t) => t
        Err(e) => return Err(e)
      }
      let items : Array[@ast.TaskListItem] = []
      match obj.get("children") {
        Some(Array(arr)) =>
          for item_j in arr {
            match item_j {
              Object(im) => {
                match im.get("tag") {
                  Some(String("task_list_item")) => ()
                  _ =>
                    return Err(
                      "Expected 'task_list_item' child inside task_list",
                    )
                }
                let cb = match json_string_field(im, "checkbox") {
                  Ok("checked") => @ast.CheckboxStatus::Checked
                  Ok("unchecked") => @ast.CheckboxStatus::Unchecked
                  Ok(other) => return Err("Unknown checkbox status '\{other}'")
                  Err(e) => return Err(e)
                }
                let item_meta = match parse_meta_json(im) {
                  Ok(m) => m
                  Err(e) => return Err(e)
                }
                let children = match parse_blocks_field(im) {
                  Ok(b) => b
                  Err(e) => return Err(e)
                }
                items.push({ checkbox: cb, children, meta: item_meta, })
              }
              _ => return Err("Task list item must be a JSON object")
            }
          }
        None => ()
        _ => return Err("Expected array for task_list 'children'")
      }
      Ok(@ast.Block::TaskList(tight~, items~, meta~))
    }
    "definition_list" => {
      let items : Array[@ast.DefinitionListItem] = []
      match obj.get("children") {
        Some(Array(arr)) =>
          for item_j in arr {
            match item_j {
              Object(im) => {
                match im.get("tag") {
                  Some(String("definition_list_item")) => ()
                  _ =>
                    return Err(
                      "Expected 'definition_list_item' child inside definition_list",
                    )
                }
                let item_meta = match parse_meta_json(im) {
                  Ok(m) => m
                  Err(e) => return Err(e)
                }
                let pair_arr = match im.get("children") {
                  Some(Array(pa)) if pa.length() >= 2 => pa
                  _ =>
                    return Err(
                      "definition_list_item requires [term, definition] children",
                    )
                }
                let term : @ast.Term = match pair_arr[0] {
                  Object(tm) => {
                    match tm.get("tag") {
                      Some(String("term")) => ()
                      _ => return Err("Expected 'term' in definition_list_item")
                    }
                    let t_meta = match parse_meta_json(tm) {
                      Ok(m) => m
                      Err(e) => return Err(e)
                    }
                    let t_ch = match parse_inlines_field(tm) {
                      Ok(c) => c
                      Err(e) => return Err(e)
                    }
                    { children: t_ch, meta: t_meta, }
                  }
                  _ => return Err("term must be a JSON object")
                }
                let definition : @ast.Definition = match pair_arr[1] {
                  Object(dm) => {
                    match dm.get("tag") {
                      Some(String("definition")) => ()
                      _ =>
                        return Err(
                          "Expected 'definition' in definition_list_item",
                        )
                    }
                    let d_meta = match parse_meta_json(dm) {
                      Ok(m) => m
                      Err(e) => return Err(e)
                    }
                    let d_ch = match parse_blocks_field(dm) {
                      Ok(c) => c
                      Err(e) => return Err(e)
                    }
                    { children: d_ch, meta: d_meta, }
                  }
                  _ => return Err("definition must be a JSON object")
                }
                items.push({ term, definition, meta: item_meta, })
              }
              _ => return Err("Definition list item must be a JSON object")
            }
          }
        None => ()
        _ => return Err("Expected array for definition_list 'children'")
      }
      Ok(@ast.Block::DefinitionList(items~, meta~))
    }
    "table" => {
      let mut caption : @ast.Caption = {
        children: [],
        meta: @ast.NodeMeta::empty(),
      }
      let rows : Array[@ast.Row] = []
      match obj.get("children") {
        Some(Array(arr)) =>
          for child_j in arr {
            match child_j {
              Object(cm) =>
                match cm.get("tag") {
                  Some(String("caption")) => {
                    let cap_meta = match parse_meta_json(cm) {
                      Ok(m) => m
                      Err(e) => return Err(e)
                    }
                    let cap_ch = match parse_inlines_field(cm) {
                      Ok(c) => c
                      Err(e) => return Err(e)
                    }
                    caption = { children: cap_ch, meta: cap_meta, }
                  }
                  Some(String("row")) => {
                    let row_meta = match parse_meta_json(cm) {
                      Ok(m) => m
                      Err(e) => return Err(e)
                    }
                    let head = match json_bool_field(cm, "head", false) {
                      Ok(h) => h
                      Err(e) => return Err(e)
                    }
                    let cells : Array[@ast.Cell] = []
                    match cm.get("children") {
                      Some(Array(carr)) =>
                        for cell_j in carr {
                          match cell_j {
                            Object(cellm) => {
                              match cellm.get("tag") {
                                Some(String("cell")) => ()
                                _ =>
                                  return Err("Expected 'cell' inside table row")
                              }
                              let c_meta = match parse_meta_json(cellm) {
                                Ok(m) => m
                                Err(e) => return Err(e)
                              }
                              let c_head = match
                                json_bool_field(cellm, "head", head) {
                                Ok(h) => h
                                Err(e) => return Err(e)
                              }
                              let align = match
                                json_opt_string_field(cellm, "align") {
                                Ok(Some(a)) => @ast.Alignment::from_string(a)
                                Ok(None) => @ast.Alignment::DefaultAlign
                                Err(e) => return Err(e)
                              }
                              let c_ch = match parse_inlines_field(cellm) {
                                Ok(c) => c
                                Err(e) => return Err(e)
                              }
                              cells.push({
                                head: c_head,
                                align,
                                children: c_ch,
                                meta: c_meta,
                              })
                            }
                            _ => return Err("Table cell must be a JSON object")
                          }
                        }
                      None => ()
                      _ => return Err("Expected array for row 'children'")
                    }
                    rows.push({ head, cells, meta: row_meta, })
                  }
                  _ => return Err("Expected 'caption' or 'row' inside table")
                }
              _ => return Err("Table child must be a JSON object")
            }
          }
        None => ()
        _ => return Err("Expected array for table 'children'")
      }
      Ok(@ast.Block::Table(caption~, rows~, meta~))
    }
    _ => Err("Unknown block AST tag '\{tag}'")
  }
}

///|
fn parse_references_map(
  val : Json,
) -> Result[Map[String, @ast.Reference], String] {
  match val {
    Object(m) => {
      let out : Map[String, @ast.Reference] = Map([])
      for k, v in m {
        match v {
          Object(rm) => {
            let label = match json_opt_string_field(rm, "label") {
              Ok(Some(l)) => l
              Ok(None) => k
              Err(e) => return Err(e)
            }
            let destination = match json_string_field(rm, "destination") {
              Ok(d) => d
              Err(e) => return Err(e)
            }
            let r_meta = match parse_meta_json(rm) {
              Ok(mt) => mt
              Err(e) => return Err(e)
            }
            out[k] = { label, destination, meta: r_meta, }
          }
          _ => return Err("Reference entry '\{k}' must be a JSON object")
        }
      }
      Ok(out)
    }
    Null => Ok(Map([]))
    _ => Err("Expected JSON object for references map")
  }
}

///|
fn parse_footnotes_map(
  val : Json,
) -> Result[Map[String, @ast.Footnote], String] {
  match val {
    Object(m) => {
      let out : Map[String, @ast.Footnote] = Map([])
      for k, v in m {
        match v {
          Object(fm) => {
            let label = match json_opt_string_field(fm, "label") {
              Ok(Some(l)) => l
              Ok(None) => k
              Err(e) => return Err(e)
            }
            let f_meta = match parse_meta_json(fm) {
              Ok(mt) => mt
              Err(e) => return Err(e)
            }
            let children = match parse_blocks_field(fm) {
              Ok(ch) => ch
              Err(e) => return Err(e)
            }
            out[k] = { label, children, meta: f_meta, }
          }
          _ => return Err("Footnote entry '\{k}' must be a JSON object")
        }
      }
      Ok(out)
    }
    Null => Ok(Map([]))
    _ => Err("Expected JSON object for footnotes map")
  }
}

///|
/// Decodes a `@djot/djot` JSON AST object back into a typed MoonBit `Doc`.
pub fn doc_from_json(j : Json) -> Result[@ast.Doc, String] {
  let obj = match j {
    Object(m) => m
    _ => return Err("Djot AST root must be a JSON object")
  }
  match obj.get("tag") {
    Some(String("doc")) => ()
    _ => return Err("Djot AST root must have tag=\"doc\"")
  }
  let meta = match parse_meta_json(obj) {
    Ok(m) => m
    Err(e) => return Err(e)
  }
  let children = match parse_blocks_field(obj) {
    Ok(ch) => ch
    Err(e) => return Err(e)
  }
  let references = match obj.get("references") {
    Some(rv) =>
      match parse_references_map(rv) {
        Ok(rm) => rm
        Err(e) => return Err(e)
      }
    None => Map([])
  }
  let auto_references = match obj.get("autoReferences") {
    Some(arv) =>
      match parse_references_map(arv) {
        Ok(arm) => arm
        Err(e) => return Err(e)
      }
    None => Map([])
  }
  let footnotes = match obj.get("footnotes") {
    Some(fv) =>
      match parse_footnotes_map(fv) {
        Ok(fm) => fm
        Err(e) => return Err(e)
      }
    None => Map([])
  }
  Ok({ children, references, auto_references, footnotes, meta, })
}

///|
/// Parses a `@djot/djot` JSON AST string (`djot -t ast`) back into a `Doc` (`djot -f ast`).
pub fn from_ast_json(json_str : String) -> Result[@ast.Doc, String] {
  let parsed = Ok(@json.parse(json_str)) catch {
    err => Err("Invalid JSON: \{err}")
  }
  match parsed {
    Ok(j) => doc_from_json(j)
    Err(msg) => Err(msg)
  }
}
