///|
/// Ordered key-value attribute map preserving exact insertion order
/// and upstream Djot class-merging / auto-attribute override semantics.
#derive(Eq, @debug.Debug)
pub(all) struct Attributes {
  entries : Array[(String, String)]
}

///|
pub fn Attributes::new() -> Attributes {
  { entries: [], }
}

///|
pub fn Attributes::from_array(pairs : Array[(String, String)]) -> Attributes {
  let attrs = Attributes::new()
  for pair in pairs {
    attrs.set(pair.0, pair.1)
  }
  attrs
}

///|
pub fn Attributes::is_empty(self : Attributes) -> Bool {
  self.entries.is_empty()
}

///|
pub fn Attributes::length(self : Attributes) -> Int32 {
  self.entries.length()
}

///|
pub fn Attributes::get(self : Attributes, key : String) -> String? {
  for entry in self.entries {
    if entry.0 == key {
      return Some(entry.1)
    }
  }
  None
}

///|
pub fn Attributes::contains(self : Attributes, key : String) -> Bool {
  self.get(key) is Some(_)
}

///|
/// Sets `key` to `val`, updating in-place if `key` already exists
/// so its original insertion order position is preserved.
pub fn Attributes::set(self : Attributes, key : String, val : String) -> Unit {
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].0 == key {
      self.entries[i] = (key, val)
      return
    }
  }
  self.entries.push((key, val))
}

///|
/// Appends `val` to an existing key's string value (used for multi-slice attribute values).
pub fn Attributes::append_value(
  self : Attributes,
  key : String,
  val : String,
) -> Unit {
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].0 == key {
      self.entries[i] = (key, self.entries[i].1 + val)
      return
    }
  }
  self.entries.push((key, val))
}

///|
/// Appends a CSS class name, joining with a space if `class` already exists.
pub fn Attributes::add_class(self : Attributes, cls : String) -> Unit {
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].0 == "class" {
      let cur = self.entries[i].1
      let next = if cur.is_empty() { cls } else { cur + " " + cls }
      self.entries[i] = ("class", next)
      return
    }
  }
  self.entries.push(("class", cls))
}

///|
pub fn Attributes::remove(self : Attributes, key : String) -> String? {
  for i = 0; i < self.entries.length(); i = i + 1 {
    if self.entries[i].0 == key {
      let removed = self.entries.remove(i)
      return Some(removed.1)
    }
  }
  None
}

///|
pub fn Attributes::clear(self : Attributes) -> Unit {
  self.entries.clear()
}

///|
pub fn Attributes::clone(self : Attributes) -> Attributes {
  let copy : Array[(String, String)] = []
  for entry in self.entries {
    copy.push(entry)
  }
  { entries: copy, }
}

///|
/// Merges `incoming` into `self`, concatenating `class` with a space
/// and overriding other keys in-place.
pub fn Attributes::merge_from(self : Attributes, incoming : Attributes) -> Unit {
  for entry in incoming.entries {
    if entry.0 == "class" {
      self.add_class(entry.1)
    } else {
      self.set(entry.0, entry.1)
    }
  }
}

///|
/// Produces `{ ...auto_attrs, ...attrs }` where `attrs` wins over `auto_attrs`
/// of the same name while keeping `auto_attrs`'s original position.
pub fn merge_auto_and_explicit(
  auto_attrs : Attributes?,
  attrs : Attributes?,
) -> Attributes {
  let out = Attributes::new()
  match auto_attrs {
    Some(a) =>
      for entry in a.entries {
        out.set(entry.0, entry.1)
      }
    None => ()
  }
  match attrs {
    Some(a) =>
      for entry in a.entries {
        out.set(entry.0, entry.1)
      }
    None => ()
  }
  out
}
