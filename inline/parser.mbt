///|
priv struct Opener {
  mut match_index : Int32
  startpos : Int32
  endpos : Int32
  mut annot : String?
  mut sub_match_index : Int32
  mut substartpos : Int32?
  mut subendpos : Int32?
}

///|
priv struct PendingSpan {
  open_match_index : Int32
  close_match_index : Int32
}

///|
fn is_special_char(c : Int32) -> Bool {
  match c {
    10
    | 13
    | 34
    | 36
    | 39
    | 40
    | 41
    | 42
    | 43
    | 45
    | 46
    | 58
    | 60
    | 61
    | 91
    | 92
    | 93
    | 94
    | 95
    | 96
    | 123
    | 125
    | 126 => true
    _ => false
  }
}

///|
fn find_special(s : String, startpos : Int32, endpos : Int32) -> Int32? {
  let mut i = startpos
  while i <= endpos {
    let c = @ast.cu_at(s, i)
    if c >= 0 && c < 128 && is_special_char(c) {
      return Some(i)
    }
    i = i + 1
  }
  None
}

///|
fn is_nonspace_at(subject : String, pos : Int32) -> Bool {
  if pos < 0 || pos >= subject.length() {
    return false
  }
  let c = @ast.cu_at(subject, pos)
  c != 32 && c != 9 && c != 13 && c != 10
}

///|
fn is_delim_char(c : Int32) -> Bool {
  c == 42 || // *
  c == 43 || // +
  c == 45 || // -
  c == 61 || // =
  c == 94 || // ^
  c == 95 || // _
  c == 126 || // ~
  c == 39 || // '
  c == 34 // "
}

///|
fn is_ascii_punct(c : Int32) -> Bool {
  (c >= 33 && c <= 47) ||
  (c >= 58 && c <= 64) ||
  (c >= 91 && c <= 96) ||
  (c >= 123 && c <= 126)
}

///|
/// Matches `[ \t]*\r?\n` starting at `pos` within `..= endpos`, returning inclusive end index.
fn match_line_end(subject : String, pos : Int32, endpos : Int32) -> Int32? {
  let mut p = pos
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 32 || c == 9 {
      p = p + 1
    } else {
      break
    }
  }
  if p <= endpos && @ast.cu_at(subject, p) == 13 {
    p = p + 1
  }
  if p <= endpos && @ast.cu_at(subject, p) == 10 {
    Some(p)
  } else {
    None
  }
}

///|
/// Matches ``*` starting at `pos` within `..= endpos` (`pos` itself must be <= endpos).
fn match_backticks(
  subject : String,
  pos : Int32,
  endpos : Int32,
  min_one : Bool,
) -> Int32? {
  if pos > endpos {
    return None
  }
  let mut p = pos
  while p <= endpos && @ast.cu_at(subject, p) == 96 {
    p = p + 1
  }
  if min_one && p == pos {
    None
  } else {
    Some(p - 1)
  }
}

///|
/// Matches `\{=[^\s{}`]+\}` starting at `pos` within `..= endpos`.
fn match_raw_attribute(subject : String, pos : Int32, endpos : Int32) -> Int32? {
  if pos + 3 > endpos ||
    @ast.cu_at(subject, pos) != 123 ||
    @ast.cu_at(subject, pos + 1) != 61 {
    return None
  }
  let mut p = pos + 2
  let start_fmt = p
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 125 {
      return if p > start_fmt { Some(p) } else { None }
    }
    if @ast.is_unicode_space(c) || c == 123 || c == 96 || c < 0 {
      return None
    }
    p = p + 1
  }
  None
}

///|
/// Matches `<[^<>\s]+>` starting at `pos` within `..= endpos`.
fn match_autolink(subject : String, pos : Int32, endpos : Int32) -> Int32? {
  if pos + 2 > endpos || @ast.cu_at(subject, pos) != 60 {
    return None
  }
  let mut p = pos + 1
  let start_inner = p
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 62 {
      return if p > start_inner { Some(p) } else { None }
    }
    if c == 60 || @ast.is_unicode_space(c) || c < 0 {
      return None
    }
    p = p + 1
  }
  None
}

///|
/// Matches `[^:]+@` starting at `pos` within `..= endpos`.
fn match_email_prefix(subject : String, pos : Int32, endpos : Int32) -> Bool {
  let mut p = pos
  let mut has_char = false
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 64 {
      return has_char
    }
    if c == 58 || c < 0 {
      return false
    }
    has_char = true
    p = p + 1
  }
  false
}

///|
/// Matches `[a-zA-Z0-9+.-]+:` starting at `pos` within `..= endpos`.
fn match_url_scheme(subject : String, pos : Int32, endpos : Int32) -> Bool {
  let mut p = pos
  let mut has_char = false
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 58 {
      return has_char
    }
    let ok = (c >= 97 && c <= 122) ||
      (c >= 65 && c <= 90) ||
      (c >= 48 && c <= 57) ||
      c == 43 ||
      c == 46 ||
      c == 45
    if !ok {
      return false
    }
    has_char = true
    p = p + 1
  }
  false
}

///|
/// Matches `:[\w_+-]+:` starting at `pos` within `..= endpos`.
fn match_symbol(subject : String, pos : Int32, endpos : Int32) -> Int32? {
  if pos + 2 > endpos || @ast.cu_at(subject, pos) != 58 {
    return None
  }
  let mut p = pos + 1
  let start_inner = p
  while p <= endpos {
    let c = @ast.cu_at(subject, p)
    if c == 58 {
      return if p > start_inner { Some(p) } else { None }
    }
    let ok = (c >= 97 && c <= 122) ||
      (c >= 65 && c <= 90) ||
      (c >= 48 && c <= 57) ||
      c == 95 ||
      c == 43 ||
      c == 45
    if !ok {
      return None
    }
    p = p + 1
  }
  None
}

///|
/// Non-backtracking Djot inline event parser ported from upstream `inline.ts`.
pub struct InlineParser {
  warn : (@ast.Warning) -> Unit
  subject : String
  matches : Array[@ast.Event]
  priv openers : Map[String, Array[Opener]]
  mut verbatim : Int32
  mut verbatim_type : String
  mut destination : Bool
  mut firstpos : Int32
  mut last_pos : Int32
  mut allow_attributes : Bool
  priv mut attribute_parser : @attr.AttributeParser?
  mut attribute_start : Int32?
  priv mut attribute_slices : Array[(Int32, Int32)]?
  priv mut pending_span : PendingSpan?
}

///|
pub fn InlineParser::new(
  subject : String,
  warn~ : (@ast.Warning) -> Unit = fn(_w) { () },
) -> InlineParser {
  {
    warn,
    subject,
    matches: [],
    openers: Map([]),
    verbatim: 0,
    verbatim_type: "",
    destination: false,
    firstpos: -1,
    last_pos: 0,
    allow_attributes: true,
    attribute_parser: None,
    attribute_start: None,
    attribute_slices: None,
    pending_span: None,
  }
}

///|
pub fn InlineParser::in_verbatim(self : InlineParser) -> Bool {
  self.verbatim > 0
}

///|
pub fn InlineParser::lastpos(self : InlineParser) -> Int32 {
  self.last_pos
}

///|
pub fn InlineParser::set_attribute_slices(
  self : InlineParser,
  slices : Array[(Int32, Int32)],
) -> Unit {
  self.attribute_slices = Some(slices)
}

///|
fn InlineParser::add_match(
  self : InlineParser,
  startpos : Int32,
  endpos : Int32,
  annot : String,
) -> Unit {
  self.matches.push(@ast.Event::new(startpos, endpos, annot))
}

///|
fn InlineParser::replace_match(
  self : InlineParser,
  match_index : Int32,
  startpos : Int32,
  endpos : Int32,
  annot : String,
) -> Unit {
  if match_index >= 0 && match_index < self.matches.length() {
    self.matches[match_index] = @ast.Event::new(startpos, endpos, annot)
  }
}

///|
fn InlineParser::single_char(self : InlineParser, pos : Int32) -> Int32 {
  self.add_match(pos, pos, "str")
  pos + 1
}

///|
fn InlineParser::has_brace(self : InlineParser, pos : Int32) -> Bool {
  (pos > 0 && @ast.cu_at(self.subject, pos - 1) == 123) ||
  @ast.cu_at(self.subject, pos + 1) == 125
}

///|
fn InlineParser::add_opener(
  self : InlineParser,
  name : String,
  startpos : Int32,
  endpos : Int32,
  default_annot : String,
) -> Unit {
  let idx = self.matches.length()
  let entry : Opener = {
    match_index: idx,
    startpos,
    endpos,
    annot: None,
    sub_match_index: idx,
    substartpos: None,
    subendpos: None,
  }
  match self.openers.get(name) {
    Some(arr) => arr.push(entry)
    None => self.openers[name] = [entry]
  }
  self.add_match(startpos, endpos, default_annot)
}

///|
fn InlineParser::clear_openers(
  self : InlineParser,
  startpos : Int32,
  endpos : Int32,
) -> Unit {
  for _k, v in self.openers {
    let mut i = v.length() - 1
    while i >= 0 {
      let opener = v[i]
      if opener.startpos >= startpos && opener.endpos <= endpos {
        if i == v.length() - 1 {
          ignore(v.pop())
        } else {
          ignore(v.remove(i))
        }
      } else {
        match (opener.substartpos, opener.subendpos) {
          (Some(ssp), Some(sep)) if ssp >= startpos && sep <= endpos => {
            v[i].substartpos = None
            v[i].subendpos = None
            v[i].annot = None
          }
          _ => break
        }
      }
      i = i - 1
    }
  }
}

///|
fn InlineParser::str_matches(
  self : InlineParser,
  startpos : Int32,
  endpos : Int32,
) -> Unit {
  if self.matches.is_empty() {
    return
  }
  let mut i = self.matches.length() - 1
  while i > 0 && self.matches[i].startpos >= startpos {
    i = i - 1
  }
  if self.matches[i].startpos < startpos {
    i = i + 1
  }
  while i < self.matches.length() && self.matches[i].endpos <= endpos {
    let annot = self.matches[i].annot
    if annot != "escape" && annot != "str" && annot != "open_marker" {
      self.matches[i].annot = "str"
    }
    i = i + 1
  }
}

///|
fn InlineParser::add_image_marker(self : InlineParser, opener : Opener) -> Unit {
  let prev_idx = opener.match_index - 1
  if prev_idx >= 0 && prev_idx < self.matches.length() {
    let prev_match = self.matches[prev_idx]
    if prev_match.annot == "str" && prev_match.startpos < opener.startpos - 1 {
      self.matches[prev_idx].endpos = opener.startpos - 2
      self.matches.insert(
        prev_idx + 1,
        @ast.Event::new(
          opener.startpos - 1,
          opener.startpos - 1,
          "image_marker",
        ),
      )
      opener.match_index = opener.match_index + 1
      opener.sub_match_index = opener.sub_match_index + 1
    } else {
      self.replace_match(
        prev_idx,
        opener.startpos - 1,
        opener.startpos - 1,
        "image_marker",
      )
    }
  }
}

///|
pub fn InlineParser::reparse_attributes(self : InlineParser) -> Unit {
  let slices = match self.attribute_slices {
    Some(s) => s
    None => return
  }
  match self.pending_span {
    Some(ps) => {
      if ps.open_match_index >= 0 && ps.open_match_index < self.matches.length() {
        self.matches[ps.open_match_index].annot = "str"
      }
      if ps.close_match_index >= 0 &&
        ps.close_match_index < self.matches.length() {
        self.matches[ps.close_match_index].annot = "str"
      }
      self.pending_span = None
    }
    None => ()
  }
  self.allow_attributes = false
  self.attribute_parser = None
  self.attribute_start = None
  for slice in slices {
    self.feed(slice.0, slice.1)
  }
  self.allow_attributes = true
  self.attribute_slices = None
}

///|
pub fn InlineParser::get_matches(self : InlineParser) -> Array[@ast.Event] {
  let subject = self.subject
  if self.attribute_parser is Some(_) {
    self.reparse_attributes()
  }
  if !self.matches.is_empty() &&
    self.matches[self.matches.length() - 1].annot == "soft_break" {
    ignore(self.matches.pop())
    if !self.matches.is_empty() {
      let last_idx = self.matches.length() - 1
      if self.matches[last_idx].annot == "str" &&
        @ast.cu_at(subject, self.matches[last_idx].endpos) == 32 {
        while self.matches[last_idx].endpos >= self.matches[last_idx].startpos &&
              @ast.cu_at(subject, self.matches[last_idx].endpos) == 32 {
          self.matches[last_idx].endpos = self.matches[last_idx].endpos - 1
        }
        if self.matches[last_idx].endpos < self.matches[last_idx].startpos {
          ignore(self.matches.pop())
        }
      }
    }
  }
  if !self.matches.is_empty() && self.verbatim > 0 {
    let last = self.matches[self.matches.length() - 1]
    (self.warn)(@ast.Warning::at_offset("Unclosed verbatim", last.endpos))
    self.matches.push(
      @ast.Event::new(last.endpos, last.endpos, "-" + self.verbatim_type),
    )
  }
  self.matches
}

///|
fn InlineParser::between_matched(
  self : InlineParser,
  delim : String,
  annotation : String,
  default_match : String,
  open_ok : Bool,
  pos : Int32,
  endpos : Int32,
) -> Int32 {
  let subject = self.subject
  let mut can_open = is_nonspace_at(subject, pos + 1) && open_ok
  let mut can_close = is_nonspace_at(subject, if pos > 0 { pos - 1 } else { 0 })
  let has_open_marker = !self.matches.is_empty() &&
    self.matches[self.matches.length() - 1].annot == "open_marker"
  let has_close_marker = pos + 1 <= endpos &&
    @ast.cu_at(subject, pos + 1) == 125
  let mut endcloser = pos
  let mut startopener = pos

  if has_open_marker {
    can_open = true
    can_close = false
    startopener = pos - 1
  }
  if !has_open_marker && has_close_marker {
    can_close = true
    can_open = false
    endcloser = pos + 1
  }

  let mut match_annot = default_match
  if has_open_marker && match_annot == "right_single_quote" {
    match_annot = "left_single_quote"
  } else if has_close_marker && match_annot == "left_double_quote" {
    match_annot = "right_double_quote"
  }

  let d = if has_close_marker { "{" + delim } else { delim }
  if can_close {
    match self.openers.get(d) {
      Some(openers) if !openers.is_empty() => {
        let opener = openers[openers.length() - 1]
        if opener.endpos != pos - 1 {
          if self.destination {
            match self.openers.get("[") {
              Some(link_openers) if !link_openers.is_empty() => {
                let link_opener = link_openers[link_openers.length() - 1]
                if link_opener.annot == Some("explicit_link") &&
                  opener.startpos < link_opener.startpos {
                  self.add_match(pos, endcloser, match_annot)
                  return endcloser + 1
                }
              }
              _ => ()
            }
          }
          self.clear_openers(opener.startpos, pos)
          self.replace_match(
            opener.match_index,
            opener.startpos,
            opener.endpos,
            "+" + annotation,
          )
          self.add_match(pos, endcloser, "-" + annotation)
          return endcloser + 1
        }
      }
      _ => ()
    }
  }

  if can_open {
    let e = if has_open_marker { "{" + delim } else { delim }
    self.add_opener(e, startopener, pos, match_annot)
    pos + 1
  } else {
    self.add_match(pos, endcloser, match_annot)
    endcloser + 1
  }
}

///|
fn InlineParser::dispatch_char(
  self : InlineParser,
  c : Int32,
  pos : Int32,
  endpos : Int32,
) -> Int32? {
  let subject = self.subject
  match c {
    // '`'
    96 =>
      match match_backticks(subject, pos, endpos, false) {
        None => None
        Some(endchar) => {
          let dollar_escaped = self.matches.length() >= 2 &&
            self.matches[self.matches.length() - 2].annot == "escape" &&
            self.matches[self.matches.length() - 2].endpos == pos - 2
          if pos >= 2 &&
            @ast.cu_at(subject, pos - 2) == 36 &&
            @ast.cu_at(subject, pos - 1) == 36 &&
            !(pos >= 3 && @ast.cu_at(subject, pos - 3) == 92) {
            ignore(self.matches.pop())
            ignore(self.matches.pop())
            self.add_match(pos - 2, endchar, "+display_math")
            self.verbatim_type = "display_math"
          } else if pos >= 1 &&
            @ast.cu_at(subject, pos - 1) == 36 &&
            !dollar_escaped {
            ignore(self.matches.pop())
            self.add_match(pos - 1, endchar, "+inline_math")
            self.verbatim_type = "inline_math"
          } else {
            self.add_match(pos, endchar, "+verbatim")
            self.verbatim_type = "verbatim"
          }
          self.verbatim = endchar - pos + 1
          Some(endchar + 1)
        }
      }
    // '\\'
    92 =>
      match match_line_end(subject, pos + 1, endpos) {
        Some(line_end) => {
          if !self.matches.is_empty() {
            let last_idx = self.matches.length() - 1
            if self.matches[last_idx].annot == "str" {
              let mut ep = self.matches[last_idx].endpos
              let sp = self.matches[last_idx].startpos
              while ep >= sp &&
                    (
                      @ast.cu_at(subject, ep) == 32 ||
                      @ast.cu_at(subject, ep) == 9
                    ) {
                ep = ep - 1
              }
              if ep < sp {
                ignore(self.matches.pop())
              } else {
                self.matches[last_idx].endpos = ep
              }
            }
          }
          self.add_match(pos, pos, "escape")
          self.add_match(pos + 1, line_end, "hard_break")
          Some(line_end + 1)
        }
        None =>
          if pos + 1 <= endpos && is_ascii_punct(@ast.cu_at(subject, pos + 1)) {
            self.add_match(pos, pos, "escape")
            self.add_match(pos + 1, pos + 1, "str")
            Some(pos + 2)
          } else if pos + 1 <= endpos && @ast.cu_at(subject, pos + 1) == 32 {
            self.add_match(pos, pos, "escape")
            self.add_match(pos + 1, pos + 1, "non_breaking_space")
            Some(pos + 2)
          } else {
            self.add_match(pos, pos, "str")
            Some(pos + 1)
          }
      }
    // '<'
    60 =>
      match match_autolink(subject, pos, endpos) {
        None => None
        Some(endurl) => {
          let starturl = pos
          let is_email = match_email_prefix(subject, pos + 1, endurl)
          let is_url = match_url_scheme(subject, pos + 1, endurl)
          if is_email {
            self.add_match(starturl, starturl, "+email")
            self.add_match(starturl + 1, endurl - 1, "str")
            self.add_match(endurl, endurl, "-email")
            Some(endurl + 1)
          } else if is_url {
            self.add_match(starturl, starturl, "+url")
            self.add_match(starturl + 1, endurl - 1, "str")
            self.add_match(endurl, endurl, "-url")
            Some(endurl + 1)
          } else {
            None
          }
        }
      }
    // '~'
    126 =>
      Some(self.between_matched("~", "subscript", "str", true, pos, endpos))
    // '^'
    94 =>
      Some(self.between_matched("^", "superscript", "str", true, pos, endpos))
    // '_'
    95 => Some(self.between_matched("_", "emph", "str", true, pos, endpos))
    // '*'
    42 => Some(self.between_matched("*", "strong", "str", true, pos, endpos))
    // '+'
    43 =>
      Some(
        self.between_matched(
          "+",
          "insert",
          "str",
          self.has_brace(pos),
          pos,
          endpos,
        ),
      )
    // '='
    61 =>
      Some(
        self.between_matched(
          "=",
          "mark",
          "str",
          self.has_brace(pos),
          pos,
          endpos,
        ),
      )
    // '\''
    39 => {
      let open_ok = if pos == 0 {
        true
      } else {
        let cp = @ast.cu_at(subject, pos - 1)
        cp == 32 ||
        cp == 9 ||
        cp == 13 ||
        cp == 10 ||
        cp == 34 ||
        cp == 39 ||
        cp == 45 ||
        cp == 40 ||
        cp == 91
      }
      Some(
        self.between_matched(
          "'", "single_quoted", "right_single_quote", open_ok, pos, endpos,
        ),
      )
    }
    // '"'
    34 =>
      Some(
        self.between_matched(
          "\"", "double_quoted", "left_double_quote", true, pos, endpos,
        ),
      )
    // '{'
    123 =>
      if pos + 1 <= endpos && is_delim_char(@ast.cu_at(subject, pos + 1)) {
        self.add_match(pos, pos, "open_marker")
        Some(pos + 1)
      } else if self.allow_attributes {
        self.attribute_parser = Some(@attr.AttributeParser::new(subject))
        self.attribute_start = Some(pos)
        self.attribute_slices = Some([])
        Some(pos)
      } else {
        self.add_match(pos, pos, "str")
        Some(pos + 1)
      }
    // ':'
    58 =>
      match match_symbol(subject, pos, endpos) {
        Some(ep) => {
          self.add_match(pos, ep, "symb")
          Some(ep + 1)
        }
        None => {
          self.add_match(pos, pos, "str")
          Some(pos + 1)
        }
      }
    // '.'
    46 =>
      if pos + 2 <= endpos &&
        @ast.cu_at(subject, pos + 1) == 46 &&
        @ast.cu_at(subject, pos + 2) == 46 {
        self.add_match(pos, pos + 2, "ellipses")
        Some(pos + 3)
      } else {
        None
      }
    // '['
    91 => {
      self.add_opener("[", pos, pos, "str")
      Some(pos + 1)
    }
    // ']'
    93 =>
      match self.openers.get("[") {
        Some(openers) if !openers.is_empty() => {
          let opener = openers[openers.length() - 1]
          if @ast.cu_at(subject, opener.startpos + 1) == 94 {
            // Footnote reference [^...]
            let mut i = self.matches.length() - 1
            while i > 0 && self.matches[i].startpos > opener.startpos {
              ignore(self.matches.pop())
              i = i - 1
            }
            self.clear_openers(opener.startpos, pos)
            self.matches[i].annot = "footnote_reference"
            self.matches[i].endpos = pos
            Some(pos + 1)
          } else if opener.annot == Some("reference_link") {
            let sub_end = opener.subendpos.unwrap_or(opener.endpos)
            self.str_matches(sub_end + 1, pos - 1)
            let is_image = @ast.cu_at(subject, opener.startpos - 1) == 33 &&
              @ast.cu_at(subject, opener.startpos - 2) != 92
            let sub_start = opener.substartpos.unwrap_or(opener.startpos)
            if is_image {
              self.add_image_marker(opener)
              self.replace_match(
                opener.match_index,
                opener.startpos,
                opener.endpos,
                "+imagetext",
              )
              self.replace_match(
                opener.sub_match_index,
                sub_start,
                sub_start,
                "-imagetext",
              )
            } else {
              self.replace_match(
                opener.match_index,
                opener.startpos,
                opener.endpos,
                "+linktext",
              )
              self.replace_match(
                opener.sub_match_index,
                sub_start,
                sub_start,
                "-linktext",
              )
            }
            let ref_pos = opener.subendpos.unwrap_or(opener.endpos)
            self.replace_match(
              opener.sub_match_index + 1,
              ref_pos,
              ref_pos,
              "+reference",
            )
            self.add_match(pos, pos, "-reference")
            self.clear_openers(opener.startpos, pos)
            Some(pos + 1)
          } else if pos + 1 <= endpos && @ast.cu_at(subject, pos + 1) == 91 {
            opener.annot = Some("reference_link")
            self.add_match(pos, pos, "str")
            opener.sub_match_index = self.matches.length() - 1
            self.add_match(pos + 1, pos + 1, "str")
            opener.substartpos = Some(pos)
            opener.subendpos = Some(pos + 1)
            self.clear_openers(opener.startpos + 1, pos - 1)
            Some(pos + 2)
          } else if pos + 1 <= endpos && @ast.cu_at(subject, pos + 1) == 40 {
            self.openers["("] = []
            opener.annot = Some("explicit_link")
            self.add_match(pos, pos, "str")
            opener.sub_match_index = self.matches.length() - 1
            self.add_match(pos + 1, pos + 1, "str")
            opener.substartpos = Some(pos)
            opener.subendpos = Some(pos + 1)
            self.destination = true
            self.clear_openers(opener.startpos + 1, pos - 1)
            Some(pos + 2)
          } else if pos + 1 <= endpos && @ast.cu_at(subject, pos + 1) == 123 {
            self.replace_match(
              opener.match_index,
              opener.startpos,
              opener.endpos,
              "+span",
            )
            self.add_match(pos, pos, "-span")
            if self.allow_attributes {
              self.pending_span = Some({
                open_match_index: opener.match_index,
                close_match_index: self.matches.length() - 1,
              })
            }
            self.clear_openers(opener.startpos, pos)
            Some(pos + 1)
          } else {
            None
          }
        }
        _ => None
      }
    // '('
    40 =>
      if !self.destination {
        None
      } else {
        self.add_opener("(", pos, pos, "str")
        Some(pos + 1)
      }
    // ')'
    41 =>
      if !self.destination {
        None
      } else {
        let has_parens = match self.openers.get("(") {
          Some(parens) => !parens.is_empty()
          None => false
        }
        if has_parens {
          match self.openers.get("(") {
            Some(parens) => ignore(parens.pop())
            None => ()
          }
          self.add_match(pos, pos, "str")
          Some(pos + 1)
        } else {
          match self.openers.get("[") {
            Some(openers) if !openers.is_empty() &&
              openers[openers.length() - 1].annot == Some("explicit_link") => {
              let opener = openers[openers.length() - 1]
              let sub_end = opener.subendpos.unwrap_or(opener.endpos)
              self.str_matches(sub_end + 1, pos - 1)
              let is_image = @ast.cu_at(subject, opener.startpos - 1) == 33 &&
                @ast.cu_at(subject, opener.startpos - 2) != 92
              let sub_start = opener.substartpos.unwrap_or(opener.startpos)
              if is_image {
                self.add_image_marker(opener)
                self.replace_match(
                  opener.match_index,
                  opener.startpos,
                  opener.endpos,
                  "+imagetext",
                )
                self.replace_match(
                  opener.sub_match_index,
                  sub_start,
                  sub_start,
                  "-imagetext",
                )
              } else {
                self.replace_match(
                  opener.match_index,
                  opener.startpos,
                  opener.endpos,
                  "+linktext",
                )
                self.replace_match(
                  opener.sub_match_index,
                  sub_start,
                  sub_start,
                  "-linktext",
                )
              }
              let dest_pos = opener.subendpos.unwrap_or(opener.endpos)
              self.replace_match(
                opener.sub_match_index + 1,
                dest_pos,
                dest_pos,
                "+destination",
              )
              self.add_match(pos, pos, "-destination")
              self.destination = false
              self.clear_openers(opener.startpos, pos)
              Some(pos + 1)
            }
            _ => None
          }
        }
      }
    // '-'
    45 => {
      if @ast.cu_at(subject, pos - 1) == 123 ||
        @ast.cu_at(subject, pos + 1) == 125 {
        return Some(
          self.between_matched(
            "-",
            "delete",
            "str",
            self.has_brace(pos),
            pos,
            endpos,
          ),
        )
      }
      let mut ep = pos
      let mut hyphens = 0
      while ep <= endpos && @ast.cu_at(subject, ep) == 45 {
        ep = ep + 1
        hyphens = hyphens + 1
      }
      if @ast.cu_at(subject, ep) == 125 {
        hyphens = hyphens - 1
      }
      if hyphens == 0 {
        self.add_match(pos, pos + 1, "str")
        return Some(pos + 2)
      }
      let all_em = hyphens % 3 == 0
      let all_en = hyphens % 2 == 0
      let mut cur = pos
      while hyphens > 0 {
        if all_em {
          self.add_match(cur, cur + 2, "em_dash")
          cur = cur + 3
          hyphens = hyphens - 3
        } else if all_en {
          self.add_match(cur, cur + 1, "en_dash")
          cur = cur + 2
          hyphens = hyphens - 2
        } else if hyphens >= 3 && (hyphens % 2 != 0 || hyphens > 4) {
          self.add_match(cur, cur + 2, "em_dash")
          cur = cur + 3
          hyphens = hyphens - 3
        } else if hyphens >= 2 {
          self.add_match(cur, cur + 1, "en_dash")
          cur = cur + 2
          hyphens = hyphens - 2
        } else {
          self.add_match(cur, cur, "str")
          cur = cur + 1
          hyphens = hyphens - 1
        }
      }
      Some(cur)
    }
    _ => None
  }
}

///|
/// Feeds `subject[startpos ..= endpos]` into the inline parser.
pub fn InlineParser::feed(
  self : InlineParser,
  startpos : Int32,
  endpos : Int32,
) -> Unit {
  let subject = self.subject
  if self.firstpos == -1 || startpos < self.firstpos {
    self.firstpos = startpos
  }
  if self.last_pos == 0 || endpos > self.last_pos {
    self.last_pos = endpos
  }
  let mut pos = startpos
  while pos <= endpos {
    match self.attribute_parser {
      Some(ap) => {
        let sp = pos
        let ep2 = match find_special(subject, pos, endpos) {
          Some(ns) => ns
          None => endpos
        }
        let result = ap.feed(sp, ep2)
        let ep = result.position
        match result.status {
          @attr.Done => {
            match self.attribute_start {
              Some(attr_sp) => self.add_match(attr_sp, attr_sp, "+attributes")
              None => ()
            }
            for m in ap.get_matches() {
              self.add_match(m.startpos, m.endpos, m.annot)
            }
            self.add_match(ep, ep, "-attributes")
            self.attribute_parser = None
            self.attribute_start = None
            self.attribute_slices = None
            self.pending_span = None
            pos = ep + 1
          }
          @attr.Fail => {
            self.reparse_attributes()
            pos = sp
          }
          @attr.Continue => {
            match self.attribute_slices {
              Some(slices) => slices.push((sp, ep))
              None => self.attribute_slices = Some([(sp, ep)])
            }
            pos = ep + 1
          }
        }
      }
      None => {
        let newpos = match find_special(subject, pos, endpos) {
          Some(ns) => ns
          None => endpos + 1
        }
        if newpos > pos {
          self.add_match(pos, newpos - 1, "str")
          pos = newpos
          if pos > endpos {
            break
          }
        }
        let c = @ast.cu_at(subject, pos)
        if c == 13 || c == 10 {
          if c == 13 && pos + 1 <= endpos && @ast.cu_at(subject, pos + 1) == 10 {
            self.add_match(pos, pos + 1, "soft_break")
            pos = pos + 2
          } else {
            self.add_match(pos, pos, "soft_break")
            pos = pos + 1
          }
        } else if self.verbatim > 0 {
          if c == 96 {
            match match_backticks(subject, pos, endpos, true) {
              Some(endchar) =>
                if endchar - pos + 1 == self.verbatim {
                  match match_raw_attribute(subject, endchar + 1, endpos) {
                    Some(raw_ep) if self.verbatim_type == "verbatim" => {
                      self.add_match(pos, endchar, "-" + self.verbatim_type)
                      self.add_match(endchar + 1, raw_ep, "raw_format")
                      pos = raw_ep + 1
                    }
                    _ => {
                      self.add_match(pos, endchar, "-" + self.verbatim_type)
                      pos = endchar + 1
                    }
                  }
                  self.verbatim = 0
                  self.verbatim_type = "verbatim"
                } else {
                  self.add_match(pos, endchar, "str")
                  pos = endchar + 1
                }
              None => {
                self.add_match(pos, endpos, "str")
                pos = endpos + 1
              }
            }
          } else {
            self.add_match(pos, pos, "str")
            pos = pos + 1
          }
        } else {
          match self.dispatch_char(c, pos, endpos) {
            Some(next_pos) => pos = next_pos
            None => pos = self.single_char(pos)
          }
        }
      }
    }
  }
}
