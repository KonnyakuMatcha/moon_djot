///|
pub(all) enum FilterAction[T] {
  Keep
  Replace(T)
  Splice(Array[T])
  Stop
  StopWith(Array[T])
}

///|
/// Typed AST transformation filter supporting top-down (`enter`), bottom-up (`exit`),
/// node replacement, multi-node splicing, node deletion (`Splice([])`), and subtree pruning (`Stop`).
pub(all) struct Filter {
  inline_enter : (@ast.Inline) -> FilterAction[@ast.Inline]
  inline_exit : (@ast.Inline) -> FilterAction[@ast.Inline]
  block_enter : (@ast.Block) -> FilterAction[@ast.Block]
  block_exit : (@ast.Block) -> FilterAction[@ast.Block]
  footnote_enter : (@ast.Footnote) -> Bool
  footnote_exit : (@ast.Footnote) -> Unit
}

///|
pub fn Filter::new(
  inline_enter~ : (@ast.Inline) -> FilterAction[@ast.Inline] = fn(_n) { Keep },
  inline_exit~ : (@ast.Inline) -> FilterAction[@ast.Inline] = fn(_n) { Keep },
  block_enter~ : (@ast.Block) -> FilterAction[@ast.Block] = fn(_n) { Keep },
  block_exit~ : (@ast.Block) -> FilterAction[@ast.Block] = fn(_n) { Keep },
  footnote_enter~ : (@ast.Footnote) -> Bool = fn(_f) { true },
  footnote_exit~ : (@ast.Footnote) -> Unit = fn(_f) { () },
) -> Filter {
  {
    inline_enter,
    inline_exit,
    block_enter,
    block_exit,
    footnote_enter,
    footnote_exit,
  }
}

///|
fn[T] splice_at(arr : Array[T], idx : Int32, replacements : Array[T]) -> Unit {
  if replacements.is_empty() {
    ignore(arr.remove(idx))
  } else if replacements.length() == 1 {
    arr[idx] = replacements[0]
  } else {
    arr[idx] = replacements[0]
    for k = 1; k < replacements.length(); k = k + 1 {
      arr.insert(idx + k, replacements[k])
    }
  }
}

///|
fn inline_children_ref(node : @ast.Inline) -> Array[@ast.Inline]? {
  match node {
    @ast.Inline::Emph(children~, ..)
    | @ast.Inline::Strong(children~, ..)
    | @ast.Inline::Link(children~, ..)
    | @ast.Inline::Image(children~, ..)
    | @ast.Inline::Span(children~, ..)
    | @ast.Inline::Mark(children~, ..)
    | @ast.Inline::Superscript(children~, ..)
    | @ast.Inline::Subscript(children~, ..)
    | @ast.Inline::Insert(children~, ..)
    | @ast.Inline::Delete(children~, ..)
    | @ast.Inline::DoubleQuoted(children~, ..)
    | @ast.Inline::SingleQuoted(children~, ..) => Some(children)
    _ => None
  }
}

///|
priv struct InlineWalkFrame {
  arr : Array[@ast.Inline]
  mut index : Int32
  mut entered_current : Bool
}

///|
/// Iteratively walks and transforms an `Array[@ast.Inline]` in-place without recursion.
fn walk_inlines(root_arr : Array[@ast.Inline], filter : Filter) -> Unit {
  let stack : Array[InlineWalkFrame] = [
    { arr: root_arr, index: 0, entered_current: false, },
  ]
  while !stack.is_empty() {
    let top = stack.length() - 1
    let idx = stack[top].index
    if idx >= stack[top].arr.length() {
      ignore(stack.pop())
      continue
    }
    if !stack[top].entered_current {
      let cur = stack[top].arr[idx]
      match (filter.inline_enter)(cur) {
        Stop => {
          stack[top].index = idx + 1
          continue
        }
        StopWith(repl) | Splice(repl) => {
          splice_at(stack[top].arr, idx, repl)
          stack[top].index = idx + repl.length()
          continue
        }
        Replace(new_node) => {
          stack[top].arr[idx] = new_node
          stack[top].entered_current = true
          match inline_children_ref(new_node) {
            Some(ch) if !ch.is_empty() =>
              stack.push({ arr: ch, index: 0, entered_current: false, })
            _ => ()
          }
        }
        Keep => {
          stack[top].entered_current = true
          match inline_children_ref(cur) {
            Some(ch) if !ch.is_empty() =>
              stack.push({ arr: ch, index: 0, entered_current: false, })
            _ => ()
          }
        }
      }
    } else {
      stack[top].entered_current = false
      let cur = stack[top].arr[idx]
      match (filter.inline_exit)(cur) {
        Keep | Stop => stack[top].index = idx + 1
        Replace(new_node) => {
          stack[top].arr[idx] = new_node
          stack[top].index = idx + 1
        }
        Splice(repl) | StopWith(repl) => {
          splice_at(stack[top].arr, idx, repl)
          stack[top].index = idx + repl.length()
        }
      }
    }
  }
}

///|
priv struct BlockWalkFrame {
  arr : Array[@ast.Block]
  mut index : Int32
  mut entered_current : Bool
}

///|
fn push_child_block_arrays(
  stack : Array[BlockWalkFrame],
  node : @ast.Block,
  filter : Filter,
) -> Unit {
  match node {
    @ast.Block::Para(children~, ..) | @ast.Block::Heading(children~, ..) =>
      walk_inlines(children, filter)
    @ast.Block::Section(children~, ..)
    | @ast.Block::Div(children~, ..)
    | @ast.Block::BlockQuote(children~, ..) =>
      if !children.is_empty() {
        stack.push({ arr: children, index: 0, entered_current: false, })
      }
    @ast.Block::BulletList(items~, ..) | @ast.Block::OrderedList(items~, ..) => {
      let mut i = items.length() - 1
      while i >= 0 {
        if !items[i].children.is_empty() {
          stack.push({
            arr: items[i].children,
            index: 0,
            entered_current: false,
          })
        }
        i = i - 1
      }
    }
    @ast.Block::TaskList(items~, ..) => {
      let mut i = items.length() - 1
      while i >= 0 {
        if !items[i].children.is_empty() {
          stack.push({
            arr: items[i].children,
            index: 0,
            entered_current: false,
          })
        }
        i = i - 1
      }
    }
    @ast.Block::DefinitionList(items~, ..) => {
      let mut i = items.length() - 1
      while i >= 0 {
        walk_inlines(items[i].term.children, filter)
        if !items[i].definition.children.is_empty() {
          stack.push({
            arr: items[i].definition.children,
            index: 0,
            entered_current: false,
          })
        }
        i = i - 1
      }
    }
    @ast.Block::Table(caption~, rows~, ..) => {
      walk_inlines(caption.children, filter)
      for row in rows {
        for cell in row.cells {
          walk_inlines(cell.children, filter)
        }
      }
    }
    @ast.Block::ThematicBreak(..)
    | @ast.Block::CodeBlock(..)
    | @ast.Block::RawBlock(..) => ()
  }
}

///|
fn walk_blocks(root_arr : Array[@ast.Block], filter : Filter) -> Unit {
  let stack : Array[BlockWalkFrame] = [
    { arr: root_arr, index: 0, entered_current: false, },
  ]
  while !stack.is_empty() {
    let top = stack.length() - 1
    let idx = stack[top].index
    if idx >= stack[top].arr.length() {
      ignore(stack.pop())
      continue
    }
    if !stack[top].entered_current {
      let cur = stack[top].arr[idx]
      match (filter.block_enter)(cur) {
        Stop => {
          stack[top].index = idx + 1
          continue
        }
        StopWith(repl) | Splice(repl) => {
          splice_at(stack[top].arr, idx, repl)
          stack[top].index = idx + repl.length()
          continue
        }
        Replace(new_node) => {
          stack[top].arr[idx] = new_node
          stack[top].entered_current = true
          push_child_block_arrays(stack, new_node, filter)
        }
        Keep => {
          stack[top].entered_current = true
          push_child_block_arrays(stack, cur, filter)
        }
      }
    } else {
      stack[top].entered_current = false
      let cur = stack[top].arr[idx]
      match (filter.block_exit)(cur) {
        Keep | Stop => stack[top].index = idx + 1
        Replace(new_node) => {
          stack[top].arr[idx] = new_node
          stack[top].index = idx + 1
        }
        Splice(repl) | StopWith(repl) => {
          splice_at(stack[top].arr, idx, repl)
          stack[top].index = idx + repl.length()
        }
      }
    }
  }
}

///|
/// Applies one `Filter` in-place across `doc.children` and `doc.footnotes`.
pub fn apply_filter(doc : @ast.Doc, filter : Filter) -> Unit {
  walk_blocks(doc.children, filter)
  for _k, fn_node in doc.footnotes {
    if (filter.footnote_enter)(fn_node) {
      walk_blocks(fn_node.children, filter)
      (filter.footnote_exit)(fn_node)
    }
  }
}

///|
/// Applies a pipeline of `Filter` passes sequentially across `doc`.
pub fn apply_filters(doc : @ast.Doc, filters : Array[Filter]) -> Unit {
  for f in filters {
    apply_filter(doc, f)
  }
}
