///|
/// Configuration for HTML/XSS sanitization over a Djot `Doc` AST.
pub(all) struct SanitizeOptions {
  allow_raw_html : Bool
  allow_data_images : Bool
}

///|
pub fn SanitizeOptions::default() -> SanitizeOptions {
  { allow_raw_html: false, allow_data_images: false, }
}

///|
pub fn SanitizeOptions::new(
  allow_raw_html~ : Bool = false,
  allow_data_images~ : Bool = false,
) -> SanitizeOptions {
  { allow_raw_html, allow_data_images, }
}

///|
fn strip_ctrl_and_lower_ascii(s : String) -> String {
  let buf = StringBuilder()
  for ch in s {
    let c = ch.to_int()
    if c <= 32 || c == 127 {
      continue
    }
    if c >= 65 && c <= 90 {
      buf.write_char((c + 32).unsafe_to_char())
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}

///|
fn lower_ascii_trim(s : String) -> String {
  let mut start = 0
  let mut end = s.length()
  while start < end && @ast.cu_at(s, start) <= 32 {
    start = start + 1
  }
  while end > start && @ast.cu_at(s, end - 1) <= 32 {
    end = end - 1
  }
  let buf = StringBuilder()
  for i = start; i < end; i = i + 1 {
    let c = @ast.cu_at(s, i)
    if c >= 65 && c <= 90 {
      buf.write_char((c + 32).unsafe_to_char())
    } else {
      buf.write_char(c.unsafe_to_char())
    }
  }
  buf.to_string()
}

///|
fn is_safe_raster_data_image(cleaned : String) -> Bool {
  cleaned.has_prefix("data:image/png;base64,") ||
  cleaned.has_prefix("data:image/jpeg;base64,") ||
  cleaned.has_prefix("data:image/jpg;base64,") ||
  cleaned.has_prefix("data:image/gif;base64,") ||
  cleaned.has_prefix("data:image/webp;base64,")
}

///|
/// Checks whether `url` uses a safe URI scheme (or is a relative reference).
/// Rejects `javascript:`, `vbscript:`, `file:`, `data:` (except raster base64
/// images when `allow_data_images=true`; `image/svg+xml` is always rejected).
pub fn is_safe_url(url : String, allow_data_images~ : Bool = false) -> Bool {
  let cleaned = strip_ctrl_and_lower_ascii(url)
  if cleaned.is_empty() {
    return true
  }
  // Find whether a URI scheme (`scheme:`) precedes any `/`, `?`, or `#`
  let mut colon_idx = -1
  for i = 0; i < cleaned.length(); i = i + 1 {
    let c = @ast.cu_at(cleaned, i)
    if c == 58 {
      colon_idx = i
      break
    }
    if c == 47 || c == 63 || c == 35 {
      break
    }
  }
  if colon_idx < 0 {
    return true
  }
  if colon_idx == 0 {
    return false
  }
  // Validate RFC 3986 scheme characters (`ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )`)
  let first = @ast.cu_at(cleaned, 0)
  if !(first >= 97 && first <= 122) {
    return true
  }
  for i = 1; i < colon_idx; i = i + 1 {
    let c = @ast.cu_at(cleaned, i)
    let ok = (c >= 97 && c <= 122) ||
      (c >= 48 && c <= 57) ||
      c == 43 ||
      c == 45 ||
      c == 46
    if !ok {
      return true
    }
  }
  let scheme = @ast.slice_range(cleaned, 0, colon_idx)
  match scheme {
    "http" | "https" | "mailto" | "tel" => true
    "data" => allow_data_images && is_safe_raster_data_image(cleaned)
    _ => false
  }
}

///|
fn is_safe_attr_name(k_low : String) -> Bool {
  if k_low.is_empty() {
    return false
  }
  if k_low.has_prefix("on") || k_low == "srcdoc" {
    return false
  }
  for i = 0; i < k_low.length(); i = i + 1 {
    let c = @ast.cu_at(k_low, i)
    if c <= 32 || c == 34 || c == 39 || c == 60 || c == 62 || c == 47 || c == 61 {
      return false
    }
  }
  true
}

///|
fn is_safe_style_value(val : String) -> Bool {
  let cleaned = strip_ctrl_and_lower_ascii(val)
  !cleaned.contains("javascript:") &&
  !cleaned.contains("vbscript:") &&
  !cleaned.contains("expression(") &&
  !cleaned.contains("-moz-binding") &&
  !cleaned.contains("@import") &&
  !cleaned.contains("\\")
}

///|
fn scrub_attributes_opt(
  attrs_opt : @ast.Attributes?,
  options : SanitizeOptions,
) -> @ast.Attributes? {
  match attrs_opt {
    None => None
    Some(attrs) => {
      let clean = @ast.Attributes::new()
      for entry in attrs.entries {
        let k_low = lower_ascii_trim(entry.0)
        if !is_safe_attr_name(k_low) {
          continue
        }
        if k_low == "href" ||
          k_low == "xlink:href" ||
          k_low == "action" ||
          k_low == "formaction" {
          if !is_safe_url(entry.1, allow_data_images=false) {
            continue
          }
        } else if k_low == "src" || k_low == "poster" || k_low == "data" {
          if !is_safe_url(entry.1, allow_data_images=options.allow_data_images) {
            continue
          }
        } else if k_low == "style" {
          if !is_safe_style_value(entry.1) {
            continue
          }
        }
        clean.entries.push((entry.0, entry.1))
      }
      if clean.is_empty() {
        None
      } else {
        Some(clean)
      }
    }
  }
}

///|
fn scrub_meta_in_place(meta : @ast.NodeMeta, options : SanitizeOptions) -> Unit {
  meta.attributes = scrub_attributes_opt(meta.attributes, options)
  meta.auto_attributes = scrub_attributes_opt(meta.auto_attributes, options)
}

///|
/// Builds an AST `Filter` that strips raw HTML blocks/inlines (unless permitted),
/// removes event-handler (`on*`) and unsafe URL/style attributes, and neutralizes
/// `javascript:` / `vbscript:` / `data:` links and images.
///
/// Use `sanitize_doc` (or `@moon_djot.sanitize`) to also scrub `doc.meta`,
/// `doc.references`, and `doc.auto_references` together with the AST walk.
pub fn sanitize_filter(
  options~ : SanitizeOptions = SanitizeOptions::default(),
  unsafe_refs~ : Map[String, Bool] = Map([]),
) -> Filter {
  Filter::new(
    block_enter=fn(b) {
      match b {
        @ast.Block::RawBlock(format~, meta~, ..) =>
          if options.allow_raw_html && lower_ascii_trim(format) == "html" {
            scrub_meta_in_place(meta, options)
            Keep
          } else {
            Splice([])
          }
        @ast.Block::BulletList(items~, meta~, ..)
        | @ast.Block::OrderedList(items~, meta~, ..) => {
          scrub_meta_in_place(meta, options)
          for it in items {
            scrub_meta_in_place(it.meta, options)
          }
          Keep
        }
        @ast.Block::TaskList(items~, meta~, ..) => {
          scrub_meta_in_place(meta, options)
          for it in items {
            scrub_meta_in_place(it.meta, options)
          }
          Keep
        }
        @ast.Block::DefinitionList(items~, meta~) => {
          scrub_meta_in_place(meta, options)
          for it in items {
            scrub_meta_in_place(it.meta, options)
            scrub_meta_in_place(it.term.meta, options)
            scrub_meta_in_place(it.definition.meta, options)
          }
          Keep
        }
        @ast.Block::Table(caption~, rows~, meta~) => {
          scrub_meta_in_place(meta, options)
          scrub_meta_in_place(caption.meta, options)
          for r in rows {
            scrub_meta_in_place(r.meta, options)
            for c in r.cells {
              scrub_meta_in_place(c.meta, options)
            }
          }
          Keep
        }
        _ => {
          scrub_meta_in_place(b.meta(), options)
          Keep
        }
      }
    },
    inline_exit=fn(i) {
      match i {
        @ast.Inline::RawInline(format~, meta~, ..) =>
          if options.allow_raw_html && lower_ascii_trim(format) == "html" {
            scrub_meta_in_place(meta, options)
            Keep
          } else {
            Splice([])
          }
        @ast.Inline::Link(destination~, reference~, children~, meta~) => {
          scrub_meta_in_place(meta, options)
          let bad_dest = match destination {
            Some(d) => !is_safe_url(d, allow_data_images=false)
            None => false
          }
          let bad_ref = match reference {
            Some(r) => unsafe_refs.get(r) == Some(true)
            None => false
          }
          if bad_dest || bad_ref {
            Replace(@ast.Inline::Span(children~, meta~))
          } else {
            Keep
          }
        }
        @ast.Inline::Image(destination~, reference~, meta~, ..) => {
          scrub_meta_in_place(meta, options)
          let bad_dest = match destination {
            Some(d) =>
              !is_safe_url(d, allow_data_images=options.allow_data_images)
            None => false
          }
          let bad_ref = match reference {
            Some(r) => unsafe_refs.get(r) == Some(true)
            None => false
          }
          if bad_dest || bad_ref {
            Splice([])
          } else {
            Keep
          }
        }
        @ast.Inline::Url(text~, meta~) => {
          scrub_meta_in_place(meta, options)
          if !is_safe_url(text, allow_data_images=false) {
            Replace(@ast.Inline::Str(text~, meta~))
          } else {
            Keep
          }
        }
        _ => {
          scrub_meta_in_place(i.meta(), options)
          Keep
        }
      }
    },
    footnote_enter=fn(fn_node) {
      scrub_meta_in_place(fn_node.meta, options)
      true
    },
  )
}

///|
/// Sanitizes `doc` in-place against HTML/XSS injection: removes raw HTML nodes
/// (unless `allow_raw_html=true`), strips `on*` event attributes, `srcdoc`, and
/// unsafe `href`/`src`/`style` attributes across all nodes, and neutralizes
/// dangerous URL schemes in links, images, autolinks, and reference definitions.
pub fn sanitize_doc(
  doc : @ast.Doc,
  options~ : SanitizeOptions = SanitizeOptions::default(),
) -> Unit {
  scrub_meta_in_place(doc.meta, options)
  let unsafe_refs : Map[String, Bool] = Map([])
  let ref_keys_to_remove : Array[String] = []
  for k, r in doc.references {
    scrub_meta_in_place(r.meta, options)
    if !is_safe_url(r.destination, allow_data_images=options.allow_data_images) {
      unsafe_refs[k] = true
      ref_keys_to_remove.push(k)
    }
  }
  for k in ref_keys_to_remove {
    doc.references.remove(k)
  }
  let auto_keys_to_remove : Array[String] = []
  for k, r in doc.auto_references {
    scrub_meta_in_place(r.meta, options)
    if !is_safe_url(r.destination, allow_data_images=options.allow_data_images) {
      unsafe_refs[k] = true
      auto_keys_to_remove.push(k)
    }
  }
  for k in auto_keys_to_remove {
    doc.auto_references.remove(k)
  }
  apply_filter(doc, sanitize_filter(options~, unsafe_refs~))
}
