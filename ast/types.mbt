///|
/// Streaming parse event emitted by the Djot block and inline scanners.
/// Offsets are 0-based inclusive UTF-16 code unit indices in the normalized input.
#derive(Eq, @debug.Debug)
pub(all) struct Event {
  mut startpos : Int32
  mut endpos : Int32
  mut annot : String
}

///|
pub fn Event::new(startpos : Int32, endpos : Int32, annot : String) -> Event {
  { startpos, endpos, annot, }
}

///|
/// 1-based line and column plus 0-based UTF-16 code-unit offset.
#derive(Eq, @debug.Debug)
pub(all) struct SourceLoc {
  line : Int32
  col : Int32
  offset : Int32
}

///|
pub fn SourceLoc::new(line : Int32, col : Int32, offset : Int32) -> SourceLoc {
  { line, col, offset, }
}

///|
/// Inclusive start and end source locations attached when `source_positions` is enabled.
#derive(Eq, @debug.Debug)
pub(all) struct Pos {
  start : SourceLoc
  end : SourceLoc
}

///|
pub fn Pos::new(start : SourceLoc, end : SourceLoc) -> Pos {
  { start, end, }
}

///|
/// Non-fatal diagnostic emitted during parsing or rendering.
#derive(Eq, @debug.Debug)
pub(all) struct Warning {
  message : String
  offset : Int32?
  source_loc : SourceLoc?
}

///|
pub fn Warning::at_offset(message : String, offset : Int32) -> Warning {
  { message, offset: Some(offset), source_loc: None, }
}

///|
pub fn Warning::at_loc(message : String, loc : SourceLoc) -> Warning {
  { message, offset: Some(loc.offset), source_loc: Some(loc), }
}

///|
pub fn Warning::plain(message : String) -> Warning {
  { message, offset: None, source_loc: None, }
}

///|
/// Formats warning matching upstream `Warning.render()`.
pub fn Warning::render(self : Warning) -> String {
  match self.source_loc {
    Some(loc) => "\{self.message} at line \{loc.line}, col \{loc.col}"
    None =>
      match self.offset {
        Some(off) if off != 0 => "\{self.message} at offset \{off}"
        _ => self.message
      }
  }
}

///|
/// Common metadata carried by every AST node.
#derive(Eq, @debug.Debug)
pub(all) struct NodeMeta {
  mut attributes : Attributes?
  mut auto_attributes : Attributes?
  mut pos : Pos?
}

///|
pub fn NodeMeta::empty() -> NodeMeta {
  { attributes: None, auto_attributes: None, pos: None, }
}

///|
pub fn NodeMeta::new(
  attributes~ : Attributes? = None,
  auto_attributes~ : Attributes? = None,
  pos~ : Pos? = None,
) -> NodeMeta {
  let clean_attrs = match attributes {
    Some(a) if !a.is_empty() => Some(a)
    _ => None
  }
  let clean_auto = match auto_attributes {
    Some(a) if !a.is_empty() => Some(a)
    _ => None
  }
  { attributes: clean_attrs, auto_attributes: clean_auto, pos, }
}

///|
#derive(Eq, @debug.Debug)
pub(all) enum CheckboxStatus {
  Checked
  Unchecked
}

///|
pub fn CheckboxStatus::as_string(self : CheckboxStatus) -> String {
  match self {
    Checked => "checked"
    Unchecked => "unchecked"
  }
}

///|
#derive(Eq, @debug.Debug)
pub(all) enum Alignment {
  DefaultAlign
  Left
  Right
  Center
}

///|
pub fn Alignment::as_string(self : Alignment) -> String {
  match self {
    DefaultAlign => "default"
    Left => "left"
    Right => "right"
    Center => "center"
  }
}

///|
pub fn Alignment::from_string(s : String) -> Alignment {
  match s {
    "left" => Left
    "right" => Right
    "center" => Center
    _ => DefaultAlign
  }
}

///|
#derive(Eq, @debug.Debug)
pub(all) enum SmartPunctType {
  LeftSingleQuote
  RightSingleQuote
  LeftDoubleQuote
  RightDoubleQuote
  Ellipses
  EmDash
  EnDash
}

///|
pub fn SmartPunctType::as_string(self : SmartPunctType) -> String {
  match self {
    LeftSingleQuote => "left_single_quote"
    RightSingleQuote => "right_single_quote"
    LeftDoubleQuote => "left_double_quote"
    RightDoubleQuote => "right_double_quote"
    Ellipses => "ellipses"
    EmDash => "em_dash"
    EnDash => "en_dash"
  }
}

///|
/// Inline-level Djot AST nodes.
#derive(Eq, @debug.Debug)
pub(all) enum Inline {
  Str(text~ : String, meta~ : NodeMeta)
  SoftBreak(meta~ : NodeMeta)
  HardBreak(meta~ : NodeMeta)
  NonBreakingSpace(meta~ : NodeMeta)
  Symb(symbol~ : String, meta~ : NodeMeta)
  Verbatim(text~ : String, meta~ : NodeMeta)
  RawInline(format~ : String, text~ : String, meta~ : NodeMeta)
  InlineMath(text~ : String, meta~ : NodeMeta)
  DisplayMath(text~ : String, meta~ : NodeMeta)
  Url(text~ : String, meta~ : NodeMeta)
  Email(text~ : String, meta~ : NodeMeta)
  FootnoteReference(text~ : String, meta~ : NodeMeta)
  SmartPunctuation(
    punct_type~ : SmartPunctType,
    text~ : String,
    meta~ : NodeMeta,
  )
  Emph(children~ : Array[Inline], meta~ : NodeMeta)
  Strong(children~ : Array[Inline], meta~ : NodeMeta)
  Link(
    destination~ : String?,
    reference~ : String?,
    children~ : Array[Inline],
    meta~ : NodeMeta,
  )
  Image(
    destination~ : String?,
    reference~ : String?,
    children~ : Array[Inline],
    meta~ : NodeMeta,
  )
  Span(children~ : Array[Inline], meta~ : NodeMeta)
  Mark(children~ : Array[Inline], meta~ : NodeMeta)
  Superscript(children~ : Array[Inline], meta~ : NodeMeta)
  Subscript(children~ : Array[Inline], meta~ : NodeMeta)
  Insert(children~ : Array[Inline], meta~ : NodeMeta)
  Delete(children~ : Array[Inline], meta~ : NodeMeta)
  DoubleQuoted(children~ : Array[Inline], meta~ : NodeMeta)
  SingleQuoted(children~ : Array[Inline], meta~ : NodeMeta)
}

///|
pub fn Inline::tag(self : Inline) -> String {
  match self {
    Str(..) => "str"
    SoftBreak(..) => "soft_break"
    HardBreak(..) => "hard_break"
    NonBreakingSpace(..) => "non_breaking_space"
    Symb(..) => "symb"
    Verbatim(..) => "verbatim"
    RawInline(..) => "raw_inline"
    InlineMath(..) => "inline_math"
    DisplayMath(..) => "display_math"
    Url(..) => "url"
    Email(..) => "email"
    FootnoteReference(..) => "footnote_reference"
    SmartPunctuation(..) => "smart_punctuation"
    Emph(..) => "emph"
    Strong(..) => "strong"
    Link(..) => "link"
    Image(..) => "image"
    Span(..) => "span"
    Mark(..) => "mark"
    Superscript(..) => "superscript"
    Subscript(..) => "subscript"
    Insert(..) => "insert"
    Delete(..) => "delete"
    DoubleQuoted(..) => "double_quoted"
    SingleQuoted(..) => "single_quoted"
  }
}

///|
pub fn Inline::meta(self : Inline) -> NodeMeta {
  match self {
    Str(meta~, ..)
    | SoftBreak(meta~)
    | HardBreak(meta~)
    | NonBreakingSpace(meta~)
    | Symb(meta~, ..)
    | Verbatim(meta~, ..)
    | RawInline(meta~, ..)
    | InlineMath(meta~, ..)
    | DisplayMath(meta~, ..)
    | Url(meta~, ..)
    | Email(meta~, ..)
    | FootnoteReference(meta~, ..)
    | SmartPunctuation(meta~, ..)
    | Emph(meta~, ..)
    | Strong(meta~, ..)
    | Link(meta~, ..)
    | Image(meta~, ..)
    | Span(meta~, ..)
    | Mark(meta~, ..)
    | Superscript(meta~, ..)
    | Subscript(meta~, ..)
    | Insert(meta~, ..)
    | Delete(meta~, ..)
    | DoubleQuoted(meta~, ..)
    | SingleQuoted(meta~, ..) => meta
  }
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct ListItem {
  children : Array[Block]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct TaskListItem {
  checkbox : CheckboxStatus
  children : Array[Block]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Term {
  children : Array[Inline]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Definition {
  children : Array[Block]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct DefinitionListItem {
  term : Term
  definition : Definition
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Caption {
  children : Array[Inline]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Cell {
  mut head : Bool
  mut align : Alignment
  children : Array[Inline]
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Row {
  mut head : Bool
  cells : Array[Cell]
  meta : NodeMeta
}

///|
/// Block-level Djot AST nodes.
#derive(Eq, @debug.Debug)
pub(all) enum Block {
  Para(children~ : Array[Inline], meta~ : NodeMeta)
  Heading(level~ : Int32, children~ : Array[Inline], meta~ : NodeMeta)
  ThematicBreak(meta~ : NodeMeta)
  Section(children~ : Array[Block], meta~ : NodeMeta)
  Div(children~ : Array[Block], meta~ : NodeMeta)
  BlockQuote(children~ : Array[Block], meta~ : NodeMeta)
  CodeBlock(lang~ : String?, text~ : String, meta~ : NodeMeta)
  RawBlock(format~ : String, text~ : String, meta~ : NodeMeta)
  BulletList(
    style~ : String,
    tight~ : Bool,
    items~ : Array[ListItem],
    meta~ : NodeMeta,
  )
  OrderedList(
    style~ : String,
    tight~ : Bool,
    start~ : Int32?,
    items~ : Array[ListItem],
    meta~ : NodeMeta,
  )
  TaskList(tight~ : Bool, items~ : Array[TaskListItem], meta~ : NodeMeta)
  DefinitionList(items~ : Array[DefinitionListItem], meta~ : NodeMeta)
  Table(caption~ : Caption, rows~ : Array[Row], meta~ : NodeMeta)
}

///|
pub fn Block::tag(self : Block) -> String {
  match self {
    Para(..) => "para"
    Heading(..) => "heading"
    ThematicBreak(..) => "thematic_break"
    Section(..) => "section"
    Div(..) => "div"
    BlockQuote(..) => "block_quote"
    CodeBlock(..) => "code_block"
    RawBlock(..) => "raw_block"
    BulletList(..) => "bullet_list"
    OrderedList(..) => "ordered_list"
    TaskList(..) => "task_list"
    DefinitionList(..) => "definition_list"
    Table(..) => "table"
  }
}

///|
pub fn Block::meta(self : Block) -> NodeMeta {
  match self {
    Para(meta~, ..)
    | Heading(meta~, ..)
    | ThematicBreak(meta~)
    | Section(meta~, ..)
    | Div(meta~, ..)
    | BlockQuote(meta~, ..)
    | CodeBlock(meta~, ..)
    | RawBlock(meta~, ..)
    | BulletList(meta~, ..)
    | OrderedList(meta~, ..)
    | TaskList(meta~, ..)
    | DefinitionList(meta~, ..)
    | Table(meta~, ..) => meta
  }
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Reference {
  label : String
  destination : String
  meta : NodeMeta
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct Footnote {
  label : String
  children : Array[Block]
  meta : NodeMeta
}

///|
/// Top-level parsed Djot document.
#derive(Eq, @debug.Debug)
pub(all) struct Doc {
  children : Array[Block]
  references : Map[String, Reference]
  auto_references : Map[String, Reference]
  footnotes : Map[String, Footnote]
  meta : NodeMeta
}
