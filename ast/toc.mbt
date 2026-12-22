///|
/// One heading entry extracted from a Djot `Doc` outline.
#derive(Eq, @debug.Debug)
pub(all) struct TocEntry {
  level : Int32
  id : String
  text : String
  pos : Pos?
}

///|
pub fn TocEntry::new(
  level : Int32,
  id : String,
  text : String,
  pos~ : Pos? = None,
) -> TocEntry {
  { level, id, text, pos, }
}

///|
priv enum TocWork {
  VisitBlock(Block, String)
}

///|
fn push_toc_blocks_rev(
  stack : Array[TocWork],
  blocks : Array[Block],
  inherited_id : String,
) -> Unit {
  let mut i = blocks.length() - 1
  while i >= 0 {
    stack.push(VisitBlock(blocks[i], inherited_id))
    i = i - 1
  }
}

///|
/// Extracts an ordered table of contents (`Array[TocEntry]`) from `doc` using an
/// explicit work stack. Resolves both explicit `{#id}` and auto-generated heading/section IDs.
pub fn extract_toc(doc : Doc) -> Array[TocEntry] {
  let entries : Array[TocEntry] = []
  let stack : Array[TocWork] = []
  push_toc_blocks_rev(stack, doc.children, "")

  while stack.pop() is Some(VisitBlock(block, section_id)) {
    match block {
      Block::Section(children~, meta~) => {
        let merged = merge_auto_and_explicit(
          meta.auto_attributes,
          meta.attributes,
        )
        let sec_id = merged.get("id").unwrap_or("")
        let mut i = children.length() - 1
        while i >= 0 {
          // Only the leading heading of this section inherits `sec_id`
          let child_sec_id = if i == 0 { sec_id } else { "" }
          stack.push(VisitBlock(children[i], child_sec_id))
          i = i - 1
        }
      }
      Block::Heading(level~, children~, meta~) => {
        let merged = merge_auto_and_explicit(
          meta.auto_attributes,
          meta.attributes,
        )
        let id = match merged.get("id") {
          Some(own_id) if !own_id.is_empty() => own_id
          _ => section_id
        }
        entries.push({
          level,
          id,
          text: inlines_to_plain_text(children),
          pos: meta.pos,
        })
      }
      Block::Div(children~, ..) | Block::BlockQuote(children~, ..) =>
        push_toc_blocks_rev(stack, children, "")
      Block::BulletList(items~, ..) | Block::OrderedList(items~, ..) => {
        let mut i = items.length() - 1
        while i >= 0 {
          push_toc_blocks_rev(stack, items[i].children, "")
          i = i - 1
        }
      }
      Block::TaskList(items~, ..) => {
        let mut i = items.length() - 1
        while i >= 0 {
          push_toc_blocks_rev(stack, items[i].children, "")
          i = i - 1
        }
      }
      Block::DefinitionList(items~, ..) => {
        let mut i = items.length() - 1
        while i >= 0 {
          push_toc_blocks_rev(stack, items[i].definition.children, "")
          i = i - 1
        }
      }
      Block::Para(..)
      | Block::ThematicBreak(..)
      | Block::CodeBlock(..)
      | Block::RawBlock(..)
      | Block::Table(..) => ()
    }
  }
  entries
}
