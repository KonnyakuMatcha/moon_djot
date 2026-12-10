///|
#derive(Eq, @debug.Debug)
pub(all) enum AttrStatus {
  Done
  Fail
  Continue
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct FeedResult {
  status : AttrStatus
  position : Int32
}

///|
pub enum AttrState {
  Scanning
  ScanningId
  ScanningClass
  ScanningKey
  ScanningValue
  ScanningBareValue
  ScanningQuotedValue
  ScanningQuotedValueContinuation
  ScanningEscaped
  ScanningEscapedInContinuation
  ScanningComment
  FailState
  DoneState
  Start
}

///|
fn is_key_char(c : Int32) -> Bool {
  (c >= 97 && c <= 122) ||
  (c >= 65 && c <= 90) ||
  (c >= 48 && c <= 57) ||
  c == 95 ||
  c == 58 ||
  c == 45
}

///|
fn is_id_char(c : Int32) -> Bool {
  if c < 0 || @ast.is_unicode_space(c) {
    return false
  }
  match c {
    // ][~!@#$%^&*(){}`,.<>\|=+/?
    93
    | 91
    | 126
    | 33
    | 64
    | 35
    | 36
    | 37
    | 94
    | 38
    | 42
    | 40
    | 41
    | 123
    | 125
    | 96
    | 44
    | 46
    | 60
    | 62
    | 92
    | 124
    | 61
    | 43
    | 47
    | 63 => false
    _ => true
  }
}

///|
/// Deterministic 14-state Djot attribute block/inline scanner (`{#id .cls k="v" %comment%}`).
pub struct AttributeParser {
  subject : String
  mut state : AttrState
  mut begin : Int32?
  mut lastpos : Int32?
  matches : Array[@ast.Event]
}

///|
pub fn AttributeParser::new(subject : String) -> AttributeParser {
  { subject, state: Start, begin: None, lastpos: None, matches: [], }
}

///|
pub fn AttributeParser::get_matches(
  self : AttributeParser,
) -> Array[@ast.Event] {
  self.matches
}

///|
fn AttributeParser::add_event(
  self : AttributeParser,
  startpos : Int32,
  endpos : Int32,
  annot : String,
) -> Unit {
  self.matches.push(@ast.Event::new(startpos, endpos, annot))
}

///|
fn AttributeParser::step(self : AttributeParser, pos : Int32) -> AttrState {
  let c = @ast.cu_at(self.subject, pos)
  match self.state {
    Start => if c == 123 { Scanning } else { FailState } // '{'
    FailState => FailState
    DoneState => DoneState
    Scanning =>
      if c == 10 || c == 13 {
        Scanning
      } else if c == 32 || c == 9 {
        self.add_event(pos, pos, "attr_space")
        Scanning
      } else if c == 125 {
        // '}'
        DoneState
      } else if c == 35 {
        // '#'
        self.begin = Some(pos)
        self.add_event(pos, pos, "attr_id_marker")
        ScanningId
      } else if c == 37 {
        // '%'
        self.begin = Some(pos)
        ScanningComment
      } else if c == 46 {
        // '.'
        self.begin = Some(pos)
        self.add_event(pos, pos, "attr_class_marker")
        ScanningClass
      } else if is_key_char(c) {
        self.begin = Some(pos)
        ScanningKey
      } else {
        FailState
      }
    ScanningComment =>
      if c == 37 {
        match self.begin {
          Some(b) if pos > b => self.add_event(b, pos, "comment")
          _ => ()
        }
        Scanning
      } else if c == 125 {
        DoneState
      } else {
        ScanningComment
      }
    ScanningId =>
      if is_id_char(c) {
        ScanningId
      } else if c == 125 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) if lp > b => self.add_event(b + 1, lp, "id")
          _ => ()
        }
        self.begin = None
        DoneState
      } else if @ast.is_unicode_space(c) {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) if lp > b => self.add_event(b + 1, lp, "id")
          _ => ()
        }
        if !(c == 13 || c == 10) {
          self.add_event(pos, pos, "attr_space")
        }
        self.begin = None
        Scanning
      } else {
        FailState
      }
    ScanningClass =>
      if is_key_char(c) {
        ScanningClass
      } else if c == 125 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) if lp > b => self.add_event(b + 1, lp, "class")
          _ => ()
        }
        self.begin = None
        DoneState
      } else if @ast.is_unicode_space(c) {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) if lp > b => self.add_event(b + 1, lp, "class")
          _ => ()
        }
        if !(c == 13 || c == 10) {
          self.add_event(pos, pos, "attr_space")
        }
        self.begin = None
        Scanning
      } else {
        FailState
      }
    ScanningKey =>
      if c == 61 {
        // '='
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) => {
            self.add_event(b, lp, "key")
            self.add_event(pos, pos, "attr_equal_marker")
            self.begin = None
            ScanningValue
          }
          _ => FailState
        }
      } else if is_key_char(c) {
        ScanningKey
      } else {
        FailState
      }
    ScanningValue =>
      if c == 34 {
        // '"'
        self.begin = Some(pos)
        self.add_event(pos, pos, "attr_quote_marker")
        ScanningQuotedValue
      } else if is_key_char(c) {
        self.begin = Some(pos)
        ScanningBareValue
      } else {
        FailState
      }
    ScanningBareValue =>
      if is_key_char(c) {
        ScanningBareValue
      } else if c == 125 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) => {
            self.add_event(b, lp, "value")
            self.begin = None
            DoneState
          }
          _ => FailState
        }
      } else if @ast.is_unicode_space(c) {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) => {
            self.add_event(b, lp, "value")
            if !(c == 13 || c == 10) {
              self.add_event(pos, pos, "attr_space")
            }
            self.begin = None
            Scanning
          }
          _ => FailState
        }
      } else {
        FailState
      }
    ScanningEscaped => ScanningQuotedValue
    ScanningEscapedInContinuation => ScanningQuotedValueContinuation
    ScanningQuotedValue =>
      if c == 34 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) => {
            self.add_event(b + 1, lp, "value")
            self.add_event(pos, pos, "attr_quote_marker")
            self.begin = None
            Scanning
          }
          _ => ScanningQuotedValue
        }
      } else if c == 10 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(_lp)) => {
            self.add_event(b + 1, pos, "value")
            self.begin = None
            ScanningQuotedValueContinuation
          }
          _ => ScanningQuotedValue
        }
      } else if c == 92 {
        // '\\'
        ScanningEscaped
      } else {
        ScanningQuotedValue
      }
    ScanningQuotedValueContinuation => {
      if self.begin is None {
        self.begin = Some(pos)
      }
      if c == 34 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(lp)) => {
            self.add_event(pos, pos, "attr_quote_marker")
            self.add_event(b, lp, "value")
            self.begin = None
            Scanning
          }
          _ => ScanningQuotedValueContinuation
        }
      } else if c == 10 {
        match (self.begin, self.lastpos) {
          (Some(b), Some(_lp)) => {
            self.add_event(b, pos, "value")
            self.begin = None
            ScanningQuotedValueContinuation
          }
          _ => ScanningQuotedValueContinuation
        }
      } else if c == 92 {
        ScanningEscapedInContinuation
      } else {
        ScanningQuotedValueContinuation
      }
    }
  }
}

///|
/// Feeds `subject[startpos ..= endpos]` into the attribute state machine.
pub fn AttributeParser::feed(
  self : AttributeParser,
  startpos : Int32,
  endpos : Int32,
) -> FeedResult {
  let mut pos = startpos
  while pos <= endpos {
    self.state = self.step(pos)
    match self.state {
      DoneState => return { status: Done, position: pos, }
      FailState => {
        self.lastpos = Some(pos)
        return { status: Fail, position: pos, }
      }
      _ => {
        self.lastpos = Some(pos)
        pos = pos + 1
      }
    }
  }
  { status: Continue, position: endpos, }
}
