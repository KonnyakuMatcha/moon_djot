///|
/// Formats a JSON-escaped string matching upstream `JSON.stringify(s)`.
pub fn json_quote(s : String) -> String {
  let buf = StringBuilder()
  buf.write_char('"')
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    match c {
      34 => buf.write_string("\\\"")
      92 => buf.write_string("\\\\")
      8 => buf.write_string("\\b")
      12 => buf.write_string("\\f")
      10 => buf.write_string("\\n")
      13 => buf.write_string("\\r")
      9 => buf.write_string("\\t")
      _ if c < 32 => {
        let hex = "0123456789abcdef"
        let hi = @ast.cu_at(hex, (c >> 4) & 0xF).unsafe_to_char()
        let lo = @ast.cu_at(hex, c & 0xF).unsafe_to_char()
        buf.write_string("\\u00")
        buf.write_char(hi)
        buf.write_char(lo)
      }
      _ => buf.write_char(c.unsafe_to_char())
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
fn write_indent(buf : StringBuilder, indent : Int32) -> Unit {
  for _i = 0; _i < indent; _i = _i + 1 {
    buf.write_char(' ')
  }
}

///|
fn write_pos_and_attrs(
  buf : StringBuilder,
  meta : @ast.NodeMeta,
  extra_props : Array[(String, String)],
) -> Unit {
  match meta.pos {
    Some(p) =>
      buf.write_string(
        " (\{p.start.line}:\{p.start.col}:\{p.start.offset}-\{p.end.line}:\{p.end.col}:\{p.end.offset})",
      )
    None => ()
  }
  for prop in extra_props {
    buf.write_char(' ')
    buf.write_string(prop.0)
    buf.write_char('=')
    buf.write_string(prop.1)
  }
  match meta.attributes {
    Some(attrs) =>
      for entry in attrs.entries {
        buf.write_char(' ')
        buf.write_string(entry.0)
        buf.write_char('=')
        buf.write_string(json_quote(entry.1))
      }
    None => ()
  }
}

///|
fn render_inline_pretty(
  node : @ast.Inline,
  buf : StringBuilder,
  indent : Int32,
) -> Unit {
  write_indent(buf, indent)
  if indent > 128 {
    buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
    return
  }
  buf.write_string(node.tag())
  match node {
    @ast.Inline::Str(text~, meta~)
    | @ast.Inline::Verbatim(text~, meta~)
    | @ast.Inline::InlineMath(text~, meta~)
    | @ast.Inline::DisplayMath(text~, meta~)
    | @ast.Inline::Url(text~, meta~)
    | @ast.Inline::Email(text~, meta~)
    | @ast.Inline::FootnoteReference(text~, meta~) => {
      write_pos_and_attrs(buf, meta, [("text", json_quote(text))])
      buf.write_char('\n')
    }
    @ast.Inline::Symb(symbol~, meta~) => {
      write_pos_and_attrs(buf, meta, [("alias", json_quote(symbol))])
      buf.write_char('\n')
    }
    @ast.Inline::RawInline(format~, text~, meta~) => {
      // Upstream mutates `verbatim` into `raw_inline`, so `text` precedes `format`
      write_pos_and_attrs(buf, meta, [
        ("text", json_quote(text)),
        ("format", json_quote(format)),
      ])
      buf.write_char('\n')
    }
    @ast.Inline::SmartPunctuation(punct_type~, text~, meta~) => {
      write_pos_and_attrs(buf, meta, [
        ("type", json_quote(punct_type.as_string())),
        ("text", json_quote(text)),
      ])
      buf.write_char('\n')
    }
    @ast.Inline::SoftBreak(meta~)
    | @ast.Inline::HardBreak(meta~)
    | @ast.Inline::NonBreakingSpace(meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
    }
    @ast.Inline::Link(destination~, reference~, children~, meta~)
    | @ast.Inline::Image(destination~, reference~, children~, meta~) => {
      let props : Array[(String, String)] = []
      match destination {
        Some(d) => props.push(("destination", json_quote(d)))
        None => ()
      }
      match reference {
        Some(r) => props.push(("reference", json_quote(r)))
        None => ()
      }
      write_pos_and_attrs(buf, meta, props)
      buf.write_char('\n')
      for ch in children {
        render_inline_pretty(ch, buf, indent + 2)
      }
    }
    @ast.Inline::Emph(children~, meta~)
    | @ast.Inline::Strong(children~, meta~)
    | @ast.Inline::Span(children~, meta~)
    | @ast.Inline::Mark(children~, meta~)
    | @ast.Inline::Superscript(children~, meta~)
    | @ast.Inline::Subscript(children~, meta~)
    | @ast.Inline::Insert(children~, meta~)
    | @ast.Inline::Delete(children~, meta~)
    | @ast.Inline::DoubleQuoted(children~, meta~)
    | @ast.Inline::SingleQuoted(children~, meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
      for ch in children {
        render_inline_pretty(ch, buf, indent + 2)
      }
    }
  }
}

///|
fn render_block_pretty(
  node : @ast.Block,
  buf : StringBuilder,
  indent : Int32,
) -> Unit {
  write_indent(buf, indent)
  if indent > 128 {
    buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
    return
  }
  buf.write_string(node.tag())
  match node {
    @ast.Block::Para(children~, meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
      for ch in children {
        render_inline_pretty(ch, buf, indent + 2)
      }
    }
    @ast.Block::Heading(level~, children~, meta~) => {
      write_pos_and_attrs(buf, meta, [("level", level.to_string())])
      buf.write_char('\n')
      for ch in children {
        render_inline_pretty(ch, buf, indent + 2)
      }
    }
    @ast.Block::ThematicBreak(meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
    }
    @ast.Block::Section(children~, meta~)
    | @ast.Block::Div(children~, meta~)
    | @ast.Block::BlockQuote(children~, meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
      for ch in children {
        render_block_pretty(ch, buf, indent + 2)
      }
    }
    @ast.Block::CodeBlock(lang~, text~, meta~) => {
      let props : Array[(String, String)] = [("text", json_quote(text))]
      match lang {
        Some(l) => props.push(("lang", json_quote(l)))
        None => ()
      }
      write_pos_and_attrs(buf, meta, props)
      buf.write_char('\n')
    }
    @ast.Block::RawBlock(format~, text~, meta~) => {
      write_pos_and_attrs(buf, meta, [
        ("format", json_quote(format)),
        ("text", json_quote(text)),
      ])
      buf.write_char('\n')
    }
    @ast.Block::BulletList(style~, tight~, items~, meta~) => {
      write_pos_and_attrs(buf, meta, [
        ("tight", if tight { "true" } else { "false" }),
        ("style", json_quote(style)),
      ])
      buf.write_char('\n')
      for item in items {
        write_indent(buf, indent + 2)
        if indent + 2 > 128 {
          buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
        } else {
          buf.write_string("list_item")
          write_pos_and_attrs(buf, item.meta, [])
          buf.write_char('\n')
          for b in item.children {
            render_block_pretty(b, buf, indent + 4)
          }
        }
      }
    }
    @ast.Block::OrderedList(style~, tight~, start~, items~, meta~) => {
      let props : Array[(String, String)] = [("style", json_quote(style))]
      match start {
        Some(st) => props.push(("start", st.to_string()))
        None => ()
      }
      props.push(("tight", if tight { "true" } else { "false" }))
      write_pos_and_attrs(buf, meta, props)
      buf.write_char('\n')
      for item in items {
        write_indent(buf, indent + 2)
        if indent + 2 > 128 {
          buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
        } else {
          buf.write_string("list_item")
          write_pos_and_attrs(buf, item.meta, [])
          buf.write_char('\n')
          for b in item.children {
            render_block_pretty(b, buf, indent + 4)
          }
        }
      }
    }
    @ast.Block::TaskList(tight~, items~, meta~) => {
      write_pos_and_attrs(buf, meta, [
        ("tight", if tight { "true" } else { "false" }),
      ])
      buf.write_char('\n')
      for item in items {
        write_indent(buf, indent + 2)
        if indent + 2 > 128 {
          buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
        } else {
          buf.write_string("task_list_item")
          write_pos_and_attrs(buf, item.meta, [
            ("checkbox", json_quote(item.checkbox.as_string())),
          ])
          buf.write_char('\n')
          for b in item.children {
            render_block_pretty(b, buf, indent + 4)
          }
        }
      }
    }
    @ast.Block::DefinitionList(items~, meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
      for item in items {
        write_indent(buf, indent + 2)
        if indent + 2 > 128 {
          buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
        } else {
          buf.write_string("definition_list_item")
          write_pos_and_attrs(buf, item.meta, [])
          buf.write_char('\n')
          write_indent(buf, indent + 4)
          if indent + 4 > 128 {
            buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
          } else {
            buf.write_string("term")
            write_pos_and_attrs(buf, item.term.meta, [])
            buf.write_char('\n')
            for ch in item.term.children {
              render_inline_pretty(ch, buf, indent + 6)
            }
            write_indent(buf, indent + 4)
            buf.write_string("definition")
            write_pos_and_attrs(buf, item.definition.meta, [])
            buf.write_char('\n')
            for b in item.definition.children {
              render_block_pretty(b, buf, indent + 6)
            }
          }
        }
      }
    }
    @ast.Block::Table(caption~, rows~, meta~) => {
      write_pos_and_attrs(buf, meta, [])
      buf.write_char('\n')
      write_indent(buf, indent + 2)
      if indent + 2 > 128 {
        buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
      } else {
        buf.write_string("caption")
        write_pos_and_attrs(buf, caption.meta, [])
        buf.write_char('\n')
        for ch in caption.children {
          render_inline_pretty(ch, buf, indent + 4)
        }
        for row in rows {
          write_indent(buf, indent + 2)
          buf.write_string("row")
          write_pos_and_attrs(buf, row.meta, [
            ("head", if row.head { "true" } else { "false" }),
          ])
          buf.write_char('\n')
          for cell in row.cells {
            write_indent(buf, indent + 4)
            if indent + 4 > 128 {
              buf.write_string("(((DEEPLY NESTED CONTENT OMITTED)))\n")
            } else {
              buf.write_string("cell")
              write_pos_and_attrs(buf, cell.meta, [
                ("head", if cell.head { "true" } else { "false" }),
                ("align", json_quote(cell.align.as_string())),
              ])
              buf.write_char('\n')
              for ch in cell.children {
                render_inline_pretty(ch, buf, indent + 6)
              }
            }
          }
        }
      }
    }
  }
}

///|
/// Renders `Doc` in upstream human-readable indented AST format (`renderAST`).
pub fn render_ast(doc : @ast.Doc) -> String {
  let buf = StringBuilder()
  buf.write_string("doc")
  write_pos_and_attrs(buf, doc.meta, [])
  buf.write_char('\n')
  for b in doc.children {
    render_block_pretty(b, buf, 2)
  }
  if !doc.references.is_empty() {
    buf.write_string("references\n")
    for k, r in doc.references {
      buf.write_string("  [\{json_quote(k)}] =\n")
      write_indent(buf, 4)
      buf.write_string("reference")
      write_pos_and_attrs(buf, r.meta, [
        ("label", json_quote(r.label)),
        ("destination", json_quote(r.destination)),
      ])
      buf.write_char('\n')
    }
  }
  if !doc.footnotes.is_empty() {
    buf.write_string("footnotes\n")
    for k, fn_node in doc.footnotes {
      buf.write_string("  [\{json_quote(k)}] =\n")
      write_indent(buf, 4)
      buf.write_string("footnote")
      write_pos_and_attrs(buf, fn_node.meta, [
        ("label", json_quote(fn_node.label)),
      ])
      buf.write_char('\n')
      for b in fn_node.children {
        render_block_pretty(b, buf, 6)
      }
    }
  }
  buf.to_string()
}

///|
fn attrs_to_json(attrs : @ast.Attributes) -> Json {
  let obj : Map[String, Json] = Map([])
  for entry in attrs.entries {
    obj[entry.0] = Json::string(entry.1)
  }
  Json::object(obj)
}

///|
fn add_meta_json(obj : Map[String, Json], meta : @ast.NodeMeta) -> Unit {
  match meta.attributes {
    Some(a) if !a.is_empty() => obj["attributes"] = attrs_to_json(a)
    _ => ()
  }
  match meta.auto_attributes {
    Some(a) if !a.is_empty() => obj["autoAttributes"] = attrs_to_json(a)
    _ => ()
  }
  match meta.pos {
    Some(p) => {
      let s_obj : Map[String, Json] = Map([])
      s_obj["line"] = Json::number(p.start.line.to_double())
      s_obj["col"] = Json::number(p.start.col.to_double())
      s_obj["offset"] = Json::number(p.start.offset.to_double())
      let e_obj : Map[String, Json] = Map([])
      e_obj["line"] = Json::number(p.end.line.to_double())
      e_obj["col"] = Json::number(p.end.col.to_double())
      e_obj["offset"] = Json::number(p.end.offset.to_double())
      let p_obj : Map[String, Json] = Map([])
      p_obj["start"] = Json::object(s_obj)
      p_obj["end"] = Json::object(e_obj)
      obj["pos"] = Json::object(p_obj)
    }
    None => ()
  }
}

///|
fn inline_to_json(node : @ast.Inline) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["tag"] = Json::string(node.tag())
  match node {
    @ast.Inline::Str(text~, meta~)
    | @ast.Inline::Verbatim(text~, meta~)
    | @ast.Inline::InlineMath(text~, meta~)
    | @ast.Inline::DisplayMath(text~, meta~)
    | @ast.Inline::Url(text~, meta~)
    | @ast.Inline::Email(text~, meta~)
    | @ast.Inline::FootnoteReference(text~, meta~) => {
      obj["text"] = Json::string(text)
      add_meta_json(obj, meta)
    }
    @ast.Inline::Symb(symbol~, meta~) => {
      obj["alias"] = Json::string(symbol)
      add_meta_json(obj, meta)
    }
    @ast.Inline::RawInline(format~, text~, meta~) => {
      obj["format"] = Json::string(format)
      obj["text"] = Json::string(text)
      add_meta_json(obj, meta)
    }
    @ast.Inline::SmartPunctuation(punct_type~, text~, meta~) => {
      obj["type"] = Json::string(punct_type.as_string())
      obj["text"] = Json::string(text)
      add_meta_json(obj, meta)
    }
    @ast.Inline::SoftBreak(meta~)
    | @ast.Inline::HardBreak(meta~)
    | @ast.Inline::NonBreakingSpace(meta~) => add_meta_json(obj, meta)
    @ast.Inline::Link(destination~, reference~, children~, meta~)
    | @ast.Inline::Image(destination~, reference~, children~, meta~) => {
      match destination {
        Some(d) => obj["destination"] = Json::string(d)
        None => ()
      }
      match reference {
        Some(r) => obj["reference"] = Json::string(r)
        None => ()
      }
      obj["children"] = Json::array(children.map(inline_to_json))
      add_meta_json(obj, meta)
    }
    @ast.Inline::Emph(children~, meta~)
    | @ast.Inline::Strong(children~, meta~)
    | @ast.Inline::Span(children~, meta~)
    | @ast.Inline::Mark(children~, meta~)
    | @ast.Inline::Superscript(children~, meta~)
    | @ast.Inline::Subscript(children~, meta~)
    | @ast.Inline::Insert(children~, meta~)
    | @ast.Inline::Delete(children~, meta~)
    | @ast.Inline::DoubleQuoted(children~, meta~)
    | @ast.Inline::SingleQuoted(children~, meta~) => {
      obj["children"] = Json::array(children.map(inline_to_json))
      add_meta_json(obj, meta)
    }
  }
  Json::object(obj)
}

///|
fn block_to_json(node : @ast.Block) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["tag"] = Json::string(node.tag())
  match node {
    @ast.Block::Para(children~, meta~) => {
      obj["children"] = Json::array(children.map(inline_to_json))
      add_meta_json(obj, meta)
    }
    @ast.Block::Heading(level~, children~, meta~) => {
      obj["level"] = Json::number(level.to_double())
      obj["children"] = Json::array(children.map(inline_to_json))
      add_meta_json(obj, meta)
    }
    @ast.Block::ThematicBreak(meta~) => add_meta_json(obj, meta)
    @ast.Block::Section(children~, meta~)
    | @ast.Block::Div(children~, meta~)
    | @ast.Block::BlockQuote(children~, meta~) => {
      obj["children"] = Json::array(children.map(block_to_json))
      add_meta_json(obj, meta)
    }
    @ast.Block::CodeBlock(lang~, text~, meta~) => {
      obj["text"] = Json::string(text)
      match lang {
        Some(l) => obj["lang"] = Json::string(l)
        None => ()
      }
      add_meta_json(obj, meta)
    }
    @ast.Block::RawBlock(format~, text~, meta~) => {
      obj["format"] = Json::string(format)
      obj["text"] = Json::string(text)
      add_meta_json(obj, meta)
    }
    @ast.Block::BulletList(style~, tight~, items~, meta~) => {
      obj["tight"] = Json::boolean(tight)
      obj["style"] = Json::string(style)
      obj["children"] = Json::array(
        items.map(fn(it) {
          let m : Map[String, Json] = Map([])
          m["tag"] = Json::string("list_item")
          m["children"] = Json::array(it.children.map(block_to_json))
          add_meta_json(m, it.meta)
          Json::object(m)
        }),
      )
      add_meta_json(obj, meta)
    }
    @ast.Block::OrderedList(style~, tight~, start~, items~, meta~) => {
      obj["style"] = Json::string(style)
      obj["tight"] = Json::boolean(tight)
      match start {
        Some(st) => obj["start"] = Json::number(st.to_double())
        None => ()
      }
      obj["children"] = Json::array(
        items.map(fn(it) {
          let m : Map[String, Json] = Map([])
          m["tag"] = Json::string("list_item")
          m["children"] = Json::array(it.children.map(block_to_json))
          add_meta_json(m, it.meta)
          Json::object(m)
        }),
      )
      add_meta_json(obj, meta)
    }
    @ast.Block::TaskList(tight~, items~, meta~) => {
      obj["tight"] = Json::boolean(tight)
      obj["children"] = Json::array(
        items.map(fn(it) {
          let m : Map[String, Json] = Map([])
          m["tag"] = Json::string("task_list_item")
          m["checkbox"] = Json::string(it.checkbox.as_string())
          m["children"] = Json::array(it.children.map(block_to_json))
          add_meta_json(m, it.meta)
          Json::object(m)
        }),
      )
      add_meta_json(obj, meta)
    }
    @ast.Block::DefinitionList(items~, meta~) => {
      obj["children"] = Json::array(
        items.map(fn(it) {
          let tm : Map[String, Json] = Map([])
          tm["tag"] = Json::string("term")
          tm["children"] = Json::array(it.term.children.map(inline_to_json))
          add_meta_json(tm, it.term.meta)
          let dm : Map[String, Json] = Map([])
          dm["tag"] = Json::string("definition")
          dm["children"] = Json::array(
            it.definition.children.map(block_to_json),
          )
          add_meta_json(dm, it.definition.meta)
          let m : Map[String, Json] = Map([])
          m["tag"] = Json::string("definition_list_item")
          m["children"] = Json::array([Json::object(tm), Json::object(dm)])
          add_meta_json(m, it.meta)
          Json::object(m)
        }),
      )
      add_meta_json(obj, meta)
    }
    @ast.Block::Table(caption~, rows~, meta~) => {
      let tbl_children : Array[Json] = []
      let cap_m : Map[String, Json] = Map([])
      cap_m["tag"] = Json::string("caption")
      cap_m["children"] = Json::array(caption.children.map(inline_to_json))
      add_meta_json(cap_m, caption.meta)
      tbl_children.push(Json::object(cap_m))
      for row in rows {
        let rm : Map[String, Json] = Map([])
        rm["tag"] = Json::string("row")
        rm["head"] = Json::boolean(row.head)
        rm["children"] = Json::array(
          row.cells.map(fn(cell) {
            let cm : Map[String, Json] = Map([])
            cm["tag"] = Json::string("cell")
            cm["head"] = Json::boolean(cell.head)
            cm["align"] = Json::string(cell.align.as_string())
            cm["children"] = Json::array(cell.children.map(inline_to_json))
            add_meta_json(cm, cell.meta)
            Json::object(cm)
          }),
        )
        add_meta_json(rm, row.meta)
        tbl_children.push(Json::object(rm))
      }
      obj["children"] = Json::array(tbl_children)
      add_meta_json(obj, meta)
    }
  }
  Json::object(obj)
}

///|
/// Converts `Doc` to its standard `@djot/djot` JSON representation.
pub fn doc_to_json(doc : @ast.Doc) -> Json {
  let obj : Map[String, Json] = Map([])
  obj["tag"] = Json::string("doc")
  let refs : Map[String, Json] = Map([])
  for k, r in doc.references {
    let rm : Map[String, Json] = Map([])
    rm["tag"] = Json::string("reference")
    rm["label"] = Json::string(r.label)
    rm["destination"] = Json::string(r.destination)
    add_meta_json(rm, r.meta)
    refs[k] = Json::object(rm)
  }
  obj["references"] = Json::object(refs)
  let auto_refs : Map[String, Json] = Map([])
  for k, r in doc.auto_references {
    let rm : Map[String, Json] = Map([])
    rm["tag"] = Json::string("reference")
    rm["label"] = Json::string(r.label)
    rm["destination"] = Json::string(r.destination)
    add_meta_json(rm, r.meta)
    auto_refs[k] = Json::object(rm)
  }
  obj["autoReferences"] = Json::object(auto_refs)
  let fns : Map[String, Json] = Map([])
  for k, fn_node in doc.footnotes {
    let fm : Map[String, Json] = Map([])
    fm["tag"] = Json::string("footnote")
    fm["label"] = Json::string(fn_node.label)
    fm["children"] = Json::array(fn_node.children.map(block_to_json))
    add_meta_json(fm, fn_node.meta)
    fns[k] = Json::object(fm)
  }
  obj["footnotes"] = Json::object(fns)
  obj["children"] = Json::array(doc.children.map(block_to_json))
  add_meta_json(obj, doc.meta)
  Json::object(obj)
}

///|
/// Serializes `Doc` as JSON string (`compact=true` or 2-space indented).
pub fn render_ast_json(doc : @ast.Doc, compact~ : Bool = false) -> String {
  let j = doc_to_json(doc)
  if compact {
    j.stringify() + "\n"
  } else {
    j.stringify(indent=2) + "\n"
  }
}
