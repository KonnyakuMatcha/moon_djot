///|
/// One section-aligned knowledge-base / search-index chunk extracted from a Djot `Doc`.
#derive(Eq, @debug.Debug)
pub(all) struct DocChunk {
  id : String
  level : Int32
  heading : String
  heading_path : Array[String]
  text : String
  pos : Pos?
}

///|
/// Kind of external or internal URL referenced in a Djot `Doc`.
#derive(Eq, @debug.Debug)
pub(all) enum AssetKind {
  Hyperlink
  ImageAsset
  Autolink
  EmailLink
}

///|
pub fn AssetKind::as_string(self : AssetKind) -> String {
  match self {
    Hyperlink => "link"
    ImageAsset => "image"
    Autolink => "url"
    EmailLink => "email"
  }
}

///|
/// Resolved link or image asset discovered in a Djot `Doc`.
#derive(Eq, @debug.Debug)
pub(all) struct DocAsset {
  kind : AssetKind
  url : String
  reference : String?
  text : String
  pos : Pos?
}

///|
fn trim_trailing_blank_lines(s : String) -> String {
  let mut end = s.length()
  while end > 0 {
    let c = cu_at(s, end - 1)
    if c == 10 || c == 13 || c == 32 || c == 9 {
      end = end - 1
    } else {
      break
    }
  }
  slice_range(s, 0, end)
}

///|
fn append_non_section_blocks_plain(
  buf : StringBuilder,
  root_blocks : Array[Block],
  include_headings : Bool,
) -> Unit {
  let stack : Array[Block] = []
  let mut i = root_blocks.length() - 1
  while i >= 0 {
    stack.push(root_blocks[i])
    i = i - 1
  }
  while stack.pop() is Some(b) {
    match b {
      Block::Section(children~, ..) =>
        if include_headings {
          let mut k = children.length() - 1
          while k >= 0 {
            stack.push(children[k])
            k = k - 1
          }
        }
      Block::Heading(children~, ..) =>
        if include_headings {
          let t = inlines_to_plain_text(children)
          if !t.is_empty() {
            buf.write_string(t)
            buf.write_string("\n\n")
          }
        }
      Block::Para(children~, ..) => {
        let t = inlines_to_plain_text(children)
        if !t.is_empty() {
          buf.write_string(t)
          buf.write_string("\n\n")
        }
      }
      Block::CodeBlock(text~, ..) =>
        if !text.is_empty() {
          buf.write_string(text)
          if cu_at(text, text.length() - 1) != 10 {
            buf.write_char('\n')
          }
          buf.write_char('\n')
        }
      Block::Div(children~, ..) | Block::BlockQuote(children~, ..) => {
        let mut k = children.length() - 1
        while k >= 0 {
          stack.push(children[k])
          k = k - 1
        }
      }
      Block::BulletList(items~, ..) | Block::OrderedList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].children.length() - 1
          while m >= 0 {
            stack.push(items[k].children[m])
            m = m - 1
          }
          k = k - 1
        }
      }
      Block::TaskList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].children.length() - 1
          while m >= 0 {
            stack.push(items[k].children[m])
            m = m - 1
          }
          k = k - 1
        }
      }
      Block::DefinitionList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].definition.children.length() - 1
          while m >= 0 {
            stack.push(items[k].definition.children[m])
            m = m - 1
          }
          let term_t = inlines_to_plain_text(items[k].term.children)
          if !term_t.is_empty() {
            stack.push(
              Block::Para(
                children=[Inline::Str(text=term_t, meta=NodeMeta::empty())],
                meta=NodeMeta::empty(),
              ),
            )
          }
          k = k - 1
        }
      }
      Block::Table(caption~, rows~, ..) => {
        let cap_t = inlines_to_plain_text(caption.children)
        if !cap_t.is_empty() {
          buf.write_string(cap_t)
          buf.write_char('\n')
        }
        for row in rows {
          for ci = 0; ci < row.cells.length(); ci = ci + 1 {
            if ci > 0 {
              buf.write_char('\t')
            }
            buf.write_string(inlines_to_plain_text(row.cells[ci].children))
          }
          buf.write_char('\n')
        }
        buf.write_char('\n')
      }
      Block::ThematicBreak(..) | Block::RawBlock(..) => ()
    }
  }
}

///|
/// Extracts clean plain text across the entire `Doc` (including headings, paragraphs,
/// code blocks, lists, definition lists, tables, and footnote definitions).
pub fn to_plain_text(doc : Doc) -> String {
  let buf = StringBuilder()
  append_non_section_blocks_plain(buf, doc.children, true)
  for _k, fn_node in doc.footnotes {
    append_non_section_blocks_plain(buf, fn_node.children, true)
  }
  let trimmed = trim_trailing_blank_lines(buf.to_string())
  if trimmed.is_empty() {
    ""
  } else {
    trimmed + "\n"
  }
}

///|
priv struct SectionChunkWork {
  block : Block
  ancestors : Array[String]
}

///|
/// Splits `doc` along its `<section>` hierarchy into `Array[DocChunk]` with full
/// ancestor `heading_path` breadcrumbs, anchor `id`, plain-text body, and `Pos`.
/// Suitable for RAG vector chunking and static-site search index generation.
pub fn extract_chunks(doc : Doc) -> Array[DocChunk] {
  let chunks : Array[DocChunk] = []
  let preamble_blocks : Array[Block] = []
  let work_stack : Array[SectionChunkWork] = []

  // Collect any top-level blocks that appear before the first Section
  let trailing_sections : Array[Block] = []
  for b in doc.children {
    match b {
      Block::Section(..) => trailing_sections.push(b)
      _ =>
        if trailing_sections.is_empty() {
          preamble_blocks.push(b)
        } else {
          trailing_sections.push(b)
        }
    }
  }

  if !preamble_blocks.is_empty() {
    let p_buf = StringBuilder()
    append_non_section_blocks_plain(p_buf, preamble_blocks, true)
    let p_txt = trim_trailing_blank_lines(p_buf.to_string())
    if !p_txt.is_empty() {
      chunks.push({
        id: "",
        level: 0,
        heading: "",
        heading_path: [],
        text: p_txt,
        pos: preamble_blocks[0].meta().pos,
      })
    }
  }

  let mut i = trailing_sections.length() - 1
  while i >= 0 {
    work_stack.push({ block: trailing_sections[i], ancestors: [], })
    i = i - 1
  }

  while work_stack.pop() is Some(item) {
    match item.block {
      Block::Section(children~, meta~) => {
        let merged = merge_auto_and_explicit(
          meta.auto_attributes,
          meta.attributes,
        )
        let sec_id = merged.get("id").unwrap_or("")
        let mut level = 1
        let mut heading_txt = ""
        let direct_blocks : Array[Block] = []
        let child_sections : Array[Block] = []

        for idx = 0; idx < children.length(); idx = idx + 1 {
          match children[idx] {
            Block::Heading(level=lvl, children=h_ch, ..) if idx == 0 => {
              level = lvl
              heading_txt = inlines_to_plain_text(h_ch)
            }
            Block::Section(..) => child_sections.push(children[idx])
            other => direct_blocks.push(other)
          }
        }

        let path : Array[String] = []
        for a in item.ancestors {
          path.push(a)
        }
        if !heading_txt.is_empty() {
          path.push(heading_txt)
        }

        let body_buf = StringBuilder()
        append_non_section_blocks_plain(body_buf, direct_blocks, true)
        let body_txt = trim_trailing_blank_lines(body_buf.to_string())

        if !heading_txt.is_empty() || !body_txt.is_empty() {
          chunks.push({
            id: sec_id,
            level,
            heading: heading_txt,
            heading_path: path,
            text: body_txt,
            pos: meta.pos,
          })
        }

        let mut k = child_sections.length() - 1
        while k >= 0 {
          work_stack.push({ block: child_sections[k], ancestors: path, })
          k = k - 1
        }
      }
      other => {
        let b_buf = StringBuilder()
        append_non_section_blocks_plain(b_buf, [other], true)
        let b_txt = trim_trailing_blank_lines(b_buf.to_string())
        if !b_txt.is_empty() {
          chunks.push({
            id: "",
            level: 0,
            heading: "",
            heading_path: item.ancestors,
            text: b_txt,
            pos: other.meta().pos,
          })
        }
      }
    }
  }
  chunks
}

///|
fn resolve_asset_url(
  doc : Doc,
  destination : String?,
  reference : String?,
) -> String {
  match destination {
    Some(d) => d
    None =>
      match reference {
        Some(ref_key) =>
          match doc.references.get(ref_key) {
            Some(r) => r.destination
            None =>
              match doc.auto_references.get(ref_key) {
                Some(r) => r.destination
                None => ""
              }
          }
        None => ""
      }
  }
}

///|
fn collect_inlines_assets(
  doc : Doc,
  root_inlines : Array[Inline],
  out : Array[DocAsset],
) -> Unit {
  let stack : Array[Inline] = []
  let mut i = root_inlines.length() - 1
  while i >= 0 {
    stack.push(root_inlines[i])
    i = i - 1
  }
  while stack.pop() is Some(node) {
    match node {
      Inline::Link(destination~, reference~, children~, meta~) => {
        out.push({
          kind: Hyperlink,
          url: resolve_asset_url(doc, destination, reference),
          reference,
          text: inlines_to_plain_text(children),
          pos: meta.pos,
        })
        let mut k = children.length() - 1
        while k >= 0 {
          stack.push(children[k])
          k = k - 1
        }
      }
      Inline::Image(destination~, reference~, children~, meta~) =>
        out.push({
          kind: ImageAsset,
          url: resolve_asset_url(doc, destination, reference),
          reference,
          text: inlines_to_plain_text(children),
          pos: meta.pos,
        })
      Inline::Url(text~, meta~) =>
        out.push({
          kind: Autolink,
          url: text,
          reference: None,
          text,
          pos: meta.pos,
        })
      Inline::Email(text~, meta~) =>
        out.push({
          kind: EmailLink,
          url: "mailto:" + text,
          reference: None,
          text,
          pos: meta.pos,
        })
      Inline::Emph(children~, ..)
      | Inline::Strong(children~, ..)
      | Inline::Span(children~, ..)
      | Inline::Mark(children~, ..)
      | Inline::Superscript(children~, ..)
      | Inline::Subscript(children~, ..)
      | Inline::Insert(children~, ..)
      | Inline::Delete(children~, ..)
      | Inline::DoubleQuoted(children~, ..)
      | Inline::SingleQuoted(children~, ..) => {
        let mut k = children.length() - 1
        while k >= 0 {
          stack.push(children[k])
          k = k - 1
        }
      }
      _ => ()
    }
  }
}

///|
fn collect_blocks_assets(
  doc : Doc,
  root_blocks : Array[Block],
  out : Array[DocAsset],
) -> Unit {
  let stack : Array[Block] = []
  let mut i = root_blocks.length() - 1
  while i >= 0 {
    stack.push(root_blocks[i])
    i = i - 1
  }
  while stack.pop() is Some(b) {
    match b {
      Block::Para(children~, ..) | Block::Heading(children~, ..) =>
        collect_inlines_assets(doc, children, out)
      Block::Section(children~, ..)
      | Block::Div(children~, ..)
      | Block::BlockQuote(children~, ..) => {
        let mut k = children.length() - 1
        while k >= 0 {
          stack.push(children[k])
          k = k - 1
        }
      }
      Block::BulletList(items~, ..) | Block::OrderedList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].children.length() - 1
          while m >= 0 {
            stack.push(items[k].children[m])
            m = m - 1
          }
          k = k - 1
        }
      }
      Block::TaskList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].children.length() - 1
          while m >= 0 {
            stack.push(items[k].children[m])
            m = m - 1
          }
          k = k - 1
        }
      }
      Block::DefinitionList(items~, ..) => {
        let mut k = items.length() - 1
        while k >= 0 {
          let mut m = items[k].definition.children.length() - 1
          while m >= 0 {
            stack.push(items[k].definition.children[m])
            m = m - 1
          }
          collect_inlines_assets(doc, items[k].term.children, out)
          k = k - 1
        }
      }
      Block::Table(caption~, rows~, ..) => {
        collect_inlines_assets(doc, caption.children, out)
        for row in rows {
          for cell in row.cells {
            collect_inlines_assets(doc, cell.children, out)
          }
        }
      }
      Block::ThematicBreak(..) | Block::CodeBlock(..) | Block::RawBlock(..) =>
        ()
    }
  }
}

///|
/// Collects all hyperlinks, images, autolinks, and email links across `doc`
/// (including footnote bodies), resolving reference links against `doc.references`
/// and `doc.auto_references`.
pub fn collect_assets(doc : Doc) -> Array[DocAsset] {
  let out : Array[DocAsset] = []
  collect_blocks_assets(doc, doc.children, out)
  for _k, fn_node in doc.footnotes {
    collect_blocks_assets(doc, fn_node.children, out)
  }
  out
}
