///|
pub(all) struct HTMLRenderOptions {
  warn : (@ast.Warning) -> Unit
}

///|
pub fn HTMLRenderOptions::default() -> HTMLRenderOptions {
  { warn: fn(_w) { () }, }
}

///|
pub fn HTMLRenderOptions::new(
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> HTMLRenderOptions {
  { warn, }
}

///|
priv enum RenderWork {
  EnterBlock(@ast.Block)
  EnterInline(@ast.Inline)
  EnterListItem(@ast.ListItem)
  EnterTaskItem(@ast.TaskListItem)
  EnterDefItem(@ast.DefinitionListItem)
  EnterRow(@ast.Row)
  EnterCell(@ast.Cell)
  EmitClose(String, Bool?)
}

///|
fn escape_html(s : String) -> String {
  let mut needs = false
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c == 38 || c == 60 || c == 62 {
      needs = true
      break
    }
  }
  if !needs {
    return s
  }
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    match c {
      38 => buf.write_string("&amp;")
      60 => buf.write_string("&lt;")
      62 => buf.write_string("&gt;")
      _ => buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn escape_attr(s : String) -> String {
  let mut needs = false
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c == 38 || c == 60 || c == 62 || c == 34 {
      needs = true
      break
    }
  }
  if !needs {
    return s
  }
  let buf = StringBuilder()
  for i = 0; i < s.length(); i = i + 1 {
    let c = @ast.cu_at(s, i)
    match c {
      38 => buf.write_string("&amp;")
      60 => buf.write_string("&lt;")
      62 => buf.write_string("&gt;")
      34 => buf.write_string("&quot;")
      _ => buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn write_attributes(
  buf : StringBuilder,
  meta : @ast.NodeMeta,
  extra_attrs : Array[(String, String)],
) -> Unit {
  let mut extra_has_class = false
  let node_class = match meta.attributes {
    Some(a) => a.get("class")
    None => None
  }
  for pair in extra_attrs {
    let k = pair.0
    let v = pair.1
    if k == "class" {
      extra_has_class = true
      let merged_cls = match node_class {
        Some(nc) if !nc.is_empty() => v + " " + nc
        _ => v
      }
      buf.write_char(' ')
      buf.write_string(k)
      buf.write_string("=\"")
      buf.write_string(escape_attr(merged_cls))
      buf.write_char('"')
    } else {
      buf.write_char(' ')
      buf.write_string(k)
      buf.write_string("=\"")
      buf.write_string(escape_attr(v))
      buf.write_char('"')
    }
  }
  if meta.auto_attributes is Some(_) || meta.attributes is Some(_) {
    let merged = @ast.merge_auto_and_explicit(
      meta.auto_attributes,
      meta.attributes,
    )
    for entry in merged.entries {
      if !(entry.0 == "class" && extra_has_class) {
        buf.write_char(' ')
        buf.write_string(entry.0)
        buf.write_string("=\"")
        buf.write_string(escape_attr(entry.1))
        buf.write_char('"')
      }
    }
  }
  match meta.pos {
    Some(p) => {
      buf.write_string(
        " data-startpos=\"\{p.start.line}:\{p.start.col}:\{p.start.offset}\"",
      )
      buf.write_string(
        " data-endpos=\"\{p.end.line}:\{p.end.col}:\{p.end.offset}\"",
      )
    }
    None => ()
  }
}

///|
fn write_open_tag(
  buf : StringBuilder,
  tag : String,
  meta : @ast.NodeMeta,
  extra_attrs : Array[(String, String)],
) -> Unit {
  buf.write_char('<')
  buf.write_string(tag)
  if !extra_attrs.is_empty() ||
    meta.attributes is Some(_) ||
    meta.auto_attributes is Some(_) ||
    meta.pos is Some(_) {
    write_attributes(buf, meta, extra_attrs)
  }
  buf.write_char('>')
}

///|
fn strip_list_delims(style : String) -> String {
  let buf = StringBuilder()
  for i = 0; i < style.length(); i = i + 1 {
    let c = @ast.cu_at(style, i)
    if c != 40 && c != 41 && c != 46 {
      buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn add_backlink(note_html : String, ident : Int32) -> String {
  let backlink = "<a href=\"#fnref\{ident}\" role=\"doc-backlink\">\u{21A9}\u{FE0E}</a>"
  let mut end = note_html.length()
  while end > 0 {
    let c = @ast.cu_at(note_html, end - 1)
    if c == 10 || c == 13 {
      end = end - 1
    } else {
      break
    }
  }
  if end >= 4 && @ast.slice_range(note_html, end - 4, end) == "</p>" {
    let prefix = @ast.slice_range(note_html, 0, end - 4)
    let trailing = @ast.slice_range(note_html, end, note_html.length())
    prefix + backlink + "</p>" + trailing
  } else {
    note_html + "<p>" + backlink + "</p>\n"
  }
}

///|
fn push_inlines_rev(
  stack : Array[RenderWork],
  children : Array[@ast.Inline],
) -> Unit {
  let mut i = children.length() - 1
  while i >= 0 {
    stack.push(EnterInline(children[i]))
    i = i - 1
  }
}

///|
fn push_blocks_rev(
  stack : Array[RenderWork],
  children : Array[@ast.Block],
) -> Unit {
  let mut i = children.length() - 1
  while i >= 0 {
    stack.push(EnterBlock(children[i]))
    i = i - 1
  }
}

///|
priv struct RenderState {
  warn : (@ast.Warning) -> Unit
  mut tight : Bool
  footnote_index : Map[String, Int32]
  ordered_footnote_labels : Array[String]
  mut next_footnote_index : Int32
  fnref_id_emitted : Map[String, Bool]
  references : Map[String, @ast.Reference]
  auto_references : Map[String, @ast.Reference]
}

///|
fn RenderState::render_blocks_to_string(
  self : RenderState,
  blocks : Array[@ast.Block],
) -> String {
  let out = StringBuilder()
  let stack : Array[RenderWork] = []
  push_blocks_rev(stack, blocks)

  while stack.pop() is Some(work) {
    match work {
      EmitClose(close_str, restore_tight) => {
        out.write_string(close_str)
        match restore_tight {
          Some(old_t) => self.tight = old_t
          None => ()
        }
      }
      EnterListItem(item) => {
        write_open_tag(out, "li", item.meta, [])
        out.write_char('\n')
        stack.push(EmitClose("</li>\n", None))
        push_blocks_rev(stack, item.children)
      }
      EnterTaskItem(item) => {
        out.write_string("<li>\n")
        match item.checkbox {
          @ast.CheckboxStatus::Checked =>
            out.write_string(
              "<input disabled=\"\" type=\"checkbox\" checked=\"\"/>\n",
            )
          @ast.CheckboxStatus::Unchecked =>
            out.write_string("<input disabled=\"\" type=\"checkbox\"/>\n")
        }
        stack.push(EmitClose("</li>\n", None))
        push_blocks_rev(stack, item.children)
      }
      EnterDefItem(item) => {
        stack.push(EmitClose("</dd>\n", None))
        push_blocks_rev(stack, item.definition.children)
        let dd_open = StringBuilder()
        write_open_tag(dd_open, "dd", item.definition.meta, [])
        dd_open.write_char('\n')
        stack.push(EmitClose(dd_open.to_string(), None))
        stack.push(EmitClose("</dt>\n", None))
        push_inlines_rev(stack, item.term.children)
        write_open_tag(out, "dt", item.term.meta, [])
      }
      EnterRow(row) => {
        write_open_tag(out, "tr", row.meta, [])
        out.write_char('\n')
        stack.push(EmitClose("</tr>\n", None))
        let mut i = row.cells.length() - 1
        while i >= 0 {
          stack.push(EnterCell(row.cells[i]))
          i = i - 1
        }
      }
      EnterCell(cell) => {
        let extra : Array[(String, String)] = []
        if cell.align != @ast.Alignment::DefaultAlign {
          extra.push(("style", "text-align: \{cell.align.as_string()};"))
        }
        let tag = if cell.head { "th" } else { "td" }
        write_open_tag(out, tag, cell.meta, extra)
        stack.push(EmitClose("</\{tag}>\n", None))
        push_inlines_rev(stack, cell.children)
      }
      EnterBlock(block) =>
        match block {
          @ast.Block::Para(children~, meta~) =>
            if self.tight {
              stack.push(EmitClose("\n", None))
              push_inlines_rev(stack, children)
            } else {
              write_open_tag(out, "p", meta, [])
              stack.push(EmitClose("</p>\n", None))
              push_inlines_rev(stack, children)
            }
          @ast.Block::BlockQuote(children~, meta~) => {
            let old_t = self.tight
            self.tight = false
            write_open_tag(out, "blockquote", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</blockquote>\n", Some(old_t)))
            push_blocks_rev(stack, children)
          }
          @ast.Block::Div(children~, meta~) => {
            let old_t = self.tight
            self.tight = false
            write_open_tag(out, "div", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</div>\n", Some(old_t)))
            push_blocks_rev(stack, children)
          }
          @ast.Block::Section(children~, meta~) => {
            write_open_tag(out, "section", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</section>\n", None))
            push_blocks_rev(stack, children)
          }
          @ast.Block::Heading(level~, children~, meta~) => {
            let tag = "h\{level}"
            write_open_tag(out, tag, meta, [])
            stack.push(EmitClose("</\{tag}>\n", None))
            push_inlines_rev(stack, children)
          }
          @ast.Block::ThematicBreak(meta~) => {
            write_open_tag(out, "hr", meta, [])
            out.write_char('\n')
          }
          @ast.Block::CodeBlock(lang~, text~, meta~) => {
            write_open_tag(out, "pre", meta, [])
            out.write_string("<code")
            match lang {
              Some(l) if !l.is_empty() => {
                out.write_string(" class=\"language-")
                out.write_string(escape_attr(l))
                out.write_char('"')
              }
              _ => ()
            }
            out.write_char('>')
            out.write_string(escape_html(text))
            out.write_string("</code></pre>\n")
          }
          @ast.Block::RawBlock(format~, text~, ..) =>
            if format == "html" {
              out.write_string(text)
            }
          @ast.Block::BulletList(tight~, items~, meta~, ..) => {
            let old_t = self.tight
            self.tight = tight
            write_open_tag(out, "ul", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</ul>\n", Some(old_t)))
            let mut i = items.length() - 1
            while i >= 0 {
              stack.push(EnterListItem(items[i]))
              i = i - 1
            }
          }
          @ast.Block::TaskList(tight~, items~, meta~) => {
            let old_t = self.tight
            self.tight = tight
            write_open_tag(out, "ul", meta, [("class", "task-list")])
            out.write_char('\n')
            stack.push(EmitClose("</ul>\n", Some(old_t)))
            let mut i = items.length() - 1
            while i >= 0 {
              stack.push(EnterTaskItem(items[i]))
              i = i - 1
            }
          }
          @ast.Block::OrderedList(style~, tight~, start~, items~, meta~) => {
            let old_t = self.tight
            self.tight = tight
            let extra : Array[(String, String)] = []
            match start {
              Some(st) if st != 1 => extra.push(("start", st.to_string()))
              _ => ()
            }
            if !style.contains("1") {
              extra.push(("type", strip_list_delims(style)))
            }
            write_open_tag(out, "ol", meta, extra)
            out.write_char('\n')
            stack.push(EmitClose("</ol>\n", Some(old_t)))
            let mut i = items.length() - 1
            while i >= 0 {
              stack.push(EnterListItem(items[i]))
              i = i - 1
            }
          }
          @ast.Block::DefinitionList(items~, meta~) => {
            write_open_tag(out, "dl", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</dl>\n", None))
            let mut i = items.length() - 1
            while i >= 0 {
              stack.push(EnterDefItem(items[i]))
              i = i - 1
            }
          }
          @ast.Block::Table(caption~, rows~, meta~) => {
            write_open_tag(out, "table", meta, [])
            out.write_char('\n')
            stack.push(EmitClose("</table>\n", None))
            let mut i = rows.length() - 1
            while i >= 0 {
              stack.push(EnterRow(rows[i]))
              i = i - 1
            }
            if !caption.children.is_empty() {
              stack.push(EmitClose("</caption>\n", None))
              push_inlines_rev(stack, caption.children)
              let cap_open = StringBuilder()
              write_open_tag(cap_open, "caption", caption.meta, [])
              out.write_string(cap_open.to_string())
            }
          }
        }
      EnterInline(inline) =>
        match inline {
          @ast.Inline::Str(text~, meta~) =>
            if meta.attributes is Some(_) || meta.auto_attributes is Some(_) {
              write_open_tag(out, "span", meta, [])
              out.write_string(escape_html(text))
              out.write_string("</span>")
            } else {
              out.write_string(escape_html(text))
            }
          @ast.Inline::SoftBreak(..) => out.write_char('\n')
          @ast.Inline::HardBreak(..) => out.write_string("<br>\n")
          @ast.Inline::NonBreakingSpace(..) => out.write_string("&nbsp;")
          @ast.Inline::Symb(symbol~, ..) => {
            out.write_char(':')
            out.write_string(escape_html(symbol))
            out.write_char(':')
          }
          @ast.Inline::Verbatim(text~, meta~) => {
            write_open_tag(out, "code", meta, [])
            out.write_string(escape_html(text))
            out.write_string("</code>")
          }
          @ast.Inline::RawInline(format~, text~, ..) =>
            if format == "html" {
              out.write_string(text)
            }
          @ast.Inline::InlineMath(text~, meta~) => {
            write_open_tag(out, "span", meta, [("class", "math inline")])
            out.write_string("\\(")
            out.write_string(escape_html(text))
            out.write_string("\\)</span>")
          }
          @ast.Inline::DisplayMath(text~, meta~) => {
            write_open_tag(out, "span", meta, [("class", "math display")])
            out.write_string("\\[")
            out.write_string(escape_html(text))
            out.write_string("\\]</span>")
          }
          @ast.Inline::Url(text~, meta~) => {
            write_open_tag(out, "a", meta, [("href", text)])
            out.write_string(escape_html(text))
            out.write_string("</a>")
          }
          @ast.Inline::Email(text~, meta~) => {
            write_open_tag(out, "a", meta, [("href", "mailto:" + text)])
            out.write_string(escape_html(text))
            out.write_string("</a>")
          }
          @ast.Inline::SmartPunctuation(punct_type~, ..) =>
            match punct_type {
              @ast.SmartPunctType::RightSingleQuote =>
                out.write_string("\u{2019}")
              @ast.SmartPunctType::LeftSingleQuote =>
                out.write_string("\u{2018}")
              @ast.SmartPunctType::RightDoubleQuote =>
                out.write_string("\u{201D}")
              @ast.SmartPunctType::LeftDoubleQuote =>
                out.write_string("\u{201C}")
              @ast.SmartPunctType::Ellipses => out.write_string("\u{2026}")
              @ast.SmartPunctType::EmDash => out.write_string("\u{2014}")
              @ast.SmartPunctType::EnDash => out.write_string("\u{2013}")
            }
          @ast.Inline::DoubleQuoted(children~, ..) => {
            out.write_string("\u{201C}")
            stack.push(EmitClose("\u{201D}", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::SingleQuoted(children~, ..) => {
            out.write_string("\u{2018}")
            stack.push(EmitClose("\u{2019}", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Emph(children~, meta~) => {
            write_open_tag(out, "em", meta, [])
            stack.push(EmitClose("</em>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Strong(children~, meta~) => {
            write_open_tag(out, "strong", meta, [])
            stack.push(EmitClose("</strong>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Span(children~, meta~) => {
            write_open_tag(out, "span", meta, [])
            stack.push(EmitClose("</span>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Mark(children~, meta~) => {
            write_open_tag(out, "mark", meta, [])
            stack.push(EmitClose("</mark>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Insert(children~, meta~) => {
            write_open_tag(out, "ins", meta, [])
            stack.push(EmitClose("</ins>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Delete(children~, meta~) => {
            write_open_tag(out, "del", meta, [])
            stack.push(EmitClose("</del>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Superscript(children~, meta~) => {
            write_open_tag(out, "sup", meta, [])
            stack.push(EmitClose("</sup>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Subscript(children~, meta~) => {
            write_open_tag(out, "sub", meta, [])
            stack.push(EmitClose("</sub>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::FootnoteReference(text=label, meta~) => {
            let index = match self.footnote_index.get(label) {
              Some(idx) => idx
              None => {
                let idx = self.next_footnote_index
                self.footnote_index[label] = idx
                self.ordered_footnote_labels.push(label)
                self.next_footnote_index = self.next_footnote_index + 1
                idx
              }
            }
            let extra : Array[(String, String)] = []
            if self.fnref_id_emitted.get(label) != Some(true) {
              extra.push(("id", "fnref\{index}"))
              self.fnref_id_emitted[label] = true
            }
            extra.push(("href", "#fn\{index}"))
            extra.push(("role", "doc-noteref"))
            write_open_tag(out, "a", meta, extra)
            out.write_string("<sup>\{index}</sup></a>")
          }
          @ast.Inline::Link(destination~, reference~, children~, meta~) => {
            let extra = self.resolve_link_or_image_attrs(
              false, destination, reference, children, meta,
            )
            write_open_tag(out, "a", meta, extra)
            stack.push(EmitClose("</a>", None))
            push_inlines_rev(stack, children)
          }
          @ast.Inline::Image(destination~, reference~, children~, meta~) => {
            let extra = self.resolve_link_or_image_attrs(
              true, destination, reference, children, meta,
            )
            write_open_tag(out, "img", meta, extra)
          }
        }
    }
  }
  out.to_string()
}

///|
fn RenderState::resolve_link_or_image_attrs(
  self : RenderState,
  is_image : Bool,
  destination : String?,
  reference : String?,
  children : Array[@ast.Inline],
  meta : @ast.NodeMeta,
) -> Array[(String, String)] {
  let extra = @ast.Attributes::new()
  match reference {
    Some(ref_label) => {
      let found = match self.references.get(ref_label) {
        Some(r) => Some(r)
        None => self.auto_references.get(ref_label)
      }
      match found {
        Some(r) => {
          if is_image {
            extra.set("alt", @ast.inlines_to_plain_text(children))
            extra.set("src", r.destination)
          } else {
            extra.set("href", r.destination)
          }
          let node_attrs = meta.attributes
          match r.meta.attributes {
            Some(ra) =>
              for entry in ra.entries {
                let overridden = match node_attrs {
                  Some(na) => na.contains(entry.0)
                  None => false
                }
                if !overridden {
                  extra.set(entry.0, entry.1)
                }
              }
            None => ()
          }
          let node_auto = meta.auto_attributes
          match r.meta.auto_attributes {
            Some(raa) =>
              for entry in raa.entries {
                let overridden = match node_auto {
                  Some(na) => na.contains(entry.0)
                  None => false
                }
                if !overridden {
                  extra.set(entry.0, entry.1)
                }
              }
            None => ()
          }
        }
        None => {
          let msg = "Reference \{@parser.json_quote(ref_label)} not found"
          match meta.pos {
            Some(p) => (self.warn)(@ast.Warning::at_loc(msg, p.end))
            None => (self.warn)(@ast.Warning::plain(msg))
          }
        }
      }
    }
    None =>
      if is_image {
        extra.set("alt", @ast.inlines_to_plain_text(children))
        match destination {
          Some(d) => extra.set("src", d)
          None => ()
        }
      } else {
        match destination {
          Some(d) => extra.set("href", d)
          None => ()
        }
      }
  }
  extra.entries
}

///|
/// Renders a parsed Djot `Doc` to HTML5 matching upstream `renderHTML`.
/// Uses an explicit iterative work stack so arbitrarily deep nesting (20,000+ levels) cannot overflow the call stack.
pub fn render_html(
  doc : @ast.Doc,
  options~ : HTMLRenderOptions = HTMLRenderOptions::default(),
) -> String {
  let state : RenderState = {
    warn: options.warn,
    tight: false,
    footnote_index: Map([]),
    ordered_footnote_labels: [],
    next_footnote_index: 1,
    fnref_id_emitted: Map([]),
    references: doc.references,
    auto_references: doc.auto_references,
  }
  let body = state.render_blocks_to_string(doc.children)
  if state.next_footnote_index <= 1 {
    return body
  }

  let rendered_notes : Array[String] = []
  let mut idx = 0
  while idx < state.ordered_footnote_labels.length() {
    let label = state.ordered_footnote_labels[idx]
    let note_html = match doc.footnotes.get(label) {
      Some(fn_node) => {
        let old_t = state.tight
        state.tight = false
        let h = state.render_blocks_to_string(fn_node.children)
        state.tight = old_t
        h
      }
      None => ""
    }
    rendered_notes.push(note_html)
    idx = idx + 1
  }

  let out = StringBuilder()
  out.write_string(body)
  out.write_string("<section role=\"doc-endnotes\">\n<hr>\n<ol>\n")
  for i = 0; i < rendered_notes.length(); i = i + 1 {
    let ident = i + 1
    out.write_string("<li id=\"fn\{ident}\">\n")
    out.write_string(add_backlink(rendered_notes[i], ident))
    out.write_string("</li>\n")
  }
  out.write_string("</ol>\n</section>\n")
  out.to_string()
}
