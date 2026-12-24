///|
/// Renders an extracted `Array[@ast.TocEntry]` into a nested `<nav>` HTML outline.
/// Returns `""` when `entries` is empty.
pub fn render_toc_html(
  entries : Array[@ast.TocEntry],
  nav_class~ : String = "toc",
  ordered~ : Bool = false,
) -> String {
  if entries.is_empty() {
    return ""
  }
  let list_tag = if ordered { "ol" } else { "ul" }
  let out = StringBuilder()
  out.write_string("<nav")
  if !nav_class.is_empty() {
    out.write_string(" class=\"")
    out.write_string(escape_attr(nav_class))
    out.write_char('"')
  }
  out.write_string(">\n")

  // Stack of open list heading levels
  let level_stack : Array[Int32] = []
  for entry in entries {
    let lvl = if entry.level < 1 { 1 } else { entry.level }
    if level_stack.is_empty() {
      level_stack.push(lvl)
      out.write_string("<\{list_tag}>\n<li>")
    } else {
      let cur = level_stack[level_stack.length() - 1]
      if lvl > cur {
        level_stack.push(lvl)
        out.write_string("\n<\{list_tag}>\n<li>")
      } else if lvl == cur {
        out.write_string("</li>\n<li>")
      } else {
        while level_stack.length() > 1 &&
              level_stack[level_stack.length() - 1] > lvl {
          ignore(level_stack.pop())
          out.write_string("</li>\n</\{list_tag}>\n")
        }
        level_stack[level_stack.length() - 1] = lvl
        out.write_string("</li>\n<li>")
      }
    }
    if entry.id.is_empty() {
      out.write_string(escape_html(entry.text))
    } else {
      out.write_string("<a href=\"#")
      out.write_string(escape_attr(entry.id))
      out.write_string("\">")
      out.write_string(escape_html(entry.text))
      out.write_string("</a>")
    }
  }

  while !level_stack.is_empty() {
    ignore(level_stack.pop())
    out.write_string("</li>\n</\{list_tag}>\n")
  }
  out.write_string("</nav>\n")
  out.to_string()
}
