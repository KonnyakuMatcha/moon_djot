///|
/// Context passed to custom HTML override callbacks during `render_html`.
/// Shares the active renderer state (tight-list mode, reference table,
/// footnote numbering, and warning sink) so nested calls preserve endnotes
/// and link resolution.
pub struct HTMLRenderContext {
  priv state : RenderState
}

///|
/// Custom node renderers matching upstream `@djot/djot` `HTMLRenderOptions.overrides`,
/// adapted for MoonBit with both typed ADT hooks (`block`, `inline`, `doc`)
/// and AST-tag lookup maps (`block_tags`, `inline_tags`).
///
/// For `block`, `inline`, and `doc`, returning `Some(html)` replaces the node's
/// output with `html`, while returning `None` falls through to `block_tags` /
/// `inline_tags` and then the built-in HTML5 renderer.
pub(all) struct HTMLOverrides {
  doc : ((@ast.Doc, HTMLRenderContext) -> String?)?
  block : ((@ast.Block, HTMLRenderContext) -> String?)?
  inline : ((@ast.Inline, HTMLRenderContext) -> String?)?
  block_tags : Map[String, (@ast.Block, HTMLRenderContext) -> String]
  inline_tags : Map[String, (@ast.Inline, HTMLRenderContext) -> String]
}

///|
pub fn HTMLOverrides::none() -> HTMLOverrides {
  {
    doc: None,
    block: None,
    inline: None,
    block_tags: Map([]),
    inline_tags: Map([]),
  }
}

///|
pub fn HTMLOverrides::new(
  doc? : (@ast.Doc, HTMLRenderContext) -> String?,
  block? : (@ast.Block, HTMLRenderContext) -> String?,
  inline? : (@ast.Inline, HTMLRenderContext) -> String?,
  block_tags~ : Map[String, (@ast.Block, HTMLRenderContext) -> String] = Map([]),
  inline_tags~ : Map[String, (@ast.Inline, HTMLRenderContext) -> String] = Map([]),
) -> HTMLOverrides {
  { doc, block, inline, block_tags, inline_tags, }
}

///|
pub(all) struct HTMLRenderOptions {
  warn : (@ast.Warning) -> Unit
  overrides : HTMLOverrides
}

///|
pub fn HTMLRenderOptions::default() -> HTMLRenderOptions {
  { warn: fn(_w) { () }, overrides: HTMLOverrides::none(), }
}

///|
pub fn HTMLRenderOptions::new(
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
  overrides~ : HTMLOverrides = HTMLOverrides::none(),
) -> HTMLRenderOptions {
  { warn, overrides, }
}

///|
priv enum RenderWork {
  EnterBlock(@ast.Block)
  EnterBlockDefault(@ast.Block)
  EnterInline(@ast.Inline)
  EnterInlineDefault(@ast.Inline)
  EnterListItem(@ast.ListItem)
  EnterTaskItem(@ast.TaskListItem)
  EnterDefItem(@ast.DefinitionListItem)
  EnterRow(@ast.Row)
  EnterCell(@ast.Cell)
  EmitClose(String, Bool?)
}

///|
/// Escapes HTML text content (`&`, `<`, `>`).
pub fn escape_html(s : String) -> String {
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
  for ch in s {
    match ch {
      '&' => buf.write_string("&amp;")
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      _ => buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
/// Escapes HTML double-quoted attribute values (`&`, `<`, `>`, `"`).
pub fn escape_attr(s : String) -> String {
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
  for ch in s {
    match ch {
      '&' => buf.write_string("&amp;")
      '<' => buf.write_string("&lt;")
      '>' => buf.write_string("&gt;")
      '"' => buf.write_string("&quot;")
      _ => buf.write_char(ch)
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
  overrides : HTMLOverrides
  has_block_override : Bool
  has_inline_override : Bool
  mut tight : Bool
  footnote_index : Map[String, Int32]
  ordered_footnote_labels : Array[String]
  mut next_footnote_index : Int32
  fnref_id_emitted : Map[String, Bool]
  references : Map[String, @ast.Reference]
  auto_references : Map[String, @ast.Reference]
}

///|
/// Escapes HTML text (`&`, `<`, `>`).
pub fn HTMLRenderContext::escape(
  self : HTMLRenderContext,
  s : String,
) -> String {
  ignore(self)
  escape_html(s)
}

///|
/// Escapes HTML attribute text (`&`, `<`, `>`, `"`).
pub fn HTMLRenderContext::escape_attribute(
  self : HTMLRenderContext,
  s : String,
) -> String {
  ignore(self)
  escape_attr(s)
}

///|
/// Returns whether the renderer is currently inside a tight list item.
pub fn HTMLRenderContext::is_tight(self : HTMLRenderContext) -> Bool {
  self.state.tight
}

///|
/// Emits a warning to the active `HTMLRenderOptions.warn` callback.
pub fn HTMLRenderContext::emit_warning(
  self : HTMLRenderContext,
  warning : @ast.Warning,
) -> Unit {
  (self.state.warn)(warning)
}

///|
/// Renders an opening HTML tag (`<tag ...>`) merging `extra_attrs`, node attributes,
/// auto attributes, and `data-startpos`/`data-endpos` when present.
pub fn HTMLRenderContext::render_open_tag(
  self : HTMLRenderContext,
  tag : String,
  meta : @ast.NodeMeta,
  extra_attrs~ : Array[(String, String)] = [],
) -> String {
  ignore(self)
  let buf = StringBuilder()
  write_open_tag(buf, tag, meta, extra_attrs)
  buf.to_string()
}

///|
/// Resolves link or image destination and inherited reference attributes,
/// emitting a render-time warning if a reference label is undefined.
pub fn HTMLRenderContext::resolve_link_or_image_attrs(
  self : HTMLRenderContext,
  is_image : Bool,
  destination : String?,
  reference : String?,
  children : Array[@ast.Inline],
  meta : @ast.NodeMeta,
) -> Array[(String, String)] {
  self.state.resolve_link_or_image_attrs(
    is_image, destination, reference, children, meta,
  )
}

///|
/// Renders an array of `Block` nodes through the active renderer (applying overrides).
pub fn HTMLRenderContext::render_blocks(
  self : HTMLRenderContext,
  blocks : Array[@ast.Block],
) -> String {
  let stack : Array[RenderWork] = []
  push_blocks_rev(stack, blocks)
  self.state.run_work_stack(stack)
}

///|
/// Renders an array of `Inline` nodes through the active renderer (applying overrides).
pub fn HTMLRenderContext::render_inlines(
  self : HTMLRenderContext,
  inlines : Array[@ast.Inline],
) -> String {
  let stack : Array[RenderWork] = []
  push_inlines_rev(stack, inlines)
  self.state.run_work_stack(stack)
}

///|
/// Renders `block` using the built-in HTML5 rule for `block` itself while still
/// applying active overrides to any nested child blocks or inlines.
pub fn HTMLRenderContext::render_block_default(
  self : HTMLRenderContext,
  block : @ast.Block,
) -> String {
  self.state.run_work_stack([EnterBlockDefault(block)])
}

///|
/// Renders `inline` using the built-in HTML5 rule for `inline` itself while still
/// applying active overrides to any nested child inlines.
pub fn HTMLRenderContext::render_inline_default(
  self : HTMLRenderContext,
  inline : @ast.Inline,
) -> String {
  self.state.run_work_stack([EnterInlineDefault(inline)])
}

///|
/// Renders the full document body and endnotes section using the built-in `doc` layout
/// while still applying block and inline overrides inside the document.
pub fn HTMLRenderContext::render_doc_default(
  self : HTMLRenderContext,
  doc : @ast.Doc,
) -> String {
  self.state.render_doc_body_and_endnotes(doc)
}

///|
fn RenderState::try_block_override(
  self : RenderState,
  block : @ast.Block,
) -> String? {
  if !self.has_block_override {
    return None
  }
  let ctx : HTMLRenderContext = { state: self, }
  match self.overrides.block {
    Some(hook) =>
      match hook(block, ctx) {
        Some(rendered) => return Some(rendered)
        None => ()
      }
    None => ()
  }
  match self.overrides.block_tags.get(block.tag()) {
    Some(tag_hook) => Some(tag_hook(block, ctx))
    None => None
  }
}

///|
fn RenderState::try_inline_override(
  self : RenderState,
  inline : @ast.Inline,
) -> String? {
  if !self.has_inline_override {
    return None
  }
  let ctx : HTMLRenderContext = { state: self, }
  match self.overrides.inline {
    Some(hook) =>
      match hook(inline, ctx) {
        Some(rendered) => return Some(rendered)
        None => ()
      }
    None => ()
  }
  match self.overrides.inline_tags.get(inline.tag()) {
    Some(tag_hook) => Some(tag_hook(inline, ctx))
    None => None
  }
}

///|
fn RenderState::emit_block_default(
  self : RenderState,
  out : StringBuilder,
  stack : Array[RenderWork],
  block : @ast.Block,
) -> Unit {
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
}

///|
fn RenderState::emit_inline_default(
  self : RenderState,
  out : StringBuilder,
  stack : Array[RenderWork],
  inline : @ast.Inline,
) -> Unit {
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
        @ast.SmartPunctType::RightSingleQuote => out.write_string("\u{2019}")
        @ast.SmartPunctType::LeftSingleQuote => out.write_string("\u{2018}")
        @ast.SmartPunctType::RightDoubleQuote => out.write_string("\u{201D}")
        @ast.SmartPunctType::LeftDoubleQuote => out.write_string("\u{201C}")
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

///|
fn RenderState::run_work_stack(
  self : RenderState,
  stack : Array[RenderWork],
) -> String {
  let out = StringBuilder()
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
        match self.try_block_override(block) {
          Some(custom) => out.write_string(custom)
          None => self.emit_block_default(out, stack, block)
        }
      EnterBlockDefault(block) => self.emit_block_default(out, stack, block)
      EnterInline(inline) =>
        match self.try_inline_override(inline) {
          Some(custom) => out.write_string(custom)
          None => self.emit_inline_default(out, stack, inline)
        }
      EnterInlineDefault(inline) => self.emit_inline_default(out, stack, inline)
    }
  }
  out.to_string()
}

///|
fn RenderState::render_blocks_to_string(
  self : RenderState,
  blocks : Array[@ast.Block],
) -> String {
  let stack : Array[RenderWork] = []
  push_blocks_rev(stack, blocks)
  self.run_work_stack(stack)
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
fn RenderState::render_doc_body_and_endnotes(
  self : RenderState,
  doc : @ast.Doc,
) -> String {
  let body = self.render_blocks_to_string(doc.children)
  if self.next_footnote_index <= 1 {
    return body
  }

  let rendered_notes : Array[String] = []
  let mut idx = 0
  while idx < self.ordered_footnote_labels.length() {
    let label = self.ordered_footnote_labels[idx]
    let note_html = match doc.footnotes.get(label) {
      Some(fn_node) => {
        let old_t = self.tight
        self.tight = false
        let h = self.render_blocks_to_string(fn_node.children)
        self.tight = old_t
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

///|
/// Renders a parsed Djot `Doc` to HTML5 matching upstream `renderHTML`,
/// with optional per-node or per-tag custom `overrides`.
/// Uses an explicit iterative work stack so arbitrarily deep nesting (20,000+ levels) cannot overflow the call stack.
pub fn render_html(
  doc : @ast.Doc,
  options~ : HTMLRenderOptions = HTMLRenderOptions::default(),
) -> String {
  let ov = options.overrides
  let state : RenderState = {
    warn: options.warn,
    overrides: ov,
    has_block_override: ov.block is Some(_) || !ov.block_tags.is_empty(),
    has_inline_override: ov.inline is Some(_) || !ov.inline_tags.is_empty(),
    tight: false,
    footnote_index: Map([]),
    ordered_footnote_labels: [],
    next_footnote_index: 1,
    fnref_id_emitted: Map([]),
    references: doc.references,
    auto_references: doc.auto_references,
  }
  match ov.doc {
    Some(doc_hook) => {
      let ctx : HTMLRenderContext = { state, }
      match doc_hook(doc, ctx) {
        Some(custom) => custom
        None => state.render_doc_body_and_endnotes(doc)
      }
    }
    None => state.render_doc_body_and_endnotes(doc)
  }
}
