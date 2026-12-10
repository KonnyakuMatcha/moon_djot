///|
/// 下游工作流 2：编辑器双阶段诊断收集（解析期语法告警 + 渲染期断链检查）与指定列宽幂等格式化。
/// 仅调用公开接口并对诊断结果与格式化幂等性执行断言。
fn assert_cond(ok : Bool, msg : String) -> Unit {
  if !ok {
    abort("example assertion failed: " + msg)
  }
}

///|
fn main {
  // 1) 诊断示例：同时包含行首孤立属性 `{.orphan}`（解析期告警）与未定义引用 `[快速指南][missing_ref]`（渲染期断链告警）
  let draft_src =
    #|# 规范检查示例
    #|
    #|{.orphan} 请参考 [快速指南][missing_ref] 完成配置。
    #|

  let warnings : Array[@ast.Warning] = []
  let draft_doc = @djot.parse(draft_src, source_positions=true, warn=fn(w) {
    warnings.push(w)
  })
  ignore(@djot.render_html(draft_doc, warn=fn(w) { warnings.push(w) }))

  assert_cond(
    warnings.length() == 2,
    "expected 2 diagnostics (1 parse-time + 1 render-time)",
  )
  assert_cond(
    warnings[0].message.contains("unattached attribute") &&
    warnings[0].source_loc is Some(_),
    "expected parse-time unattached attribute warning with SourceLoc",
  )
  assert_cond(
    warnings[1].message.contains("missing_ref"),
    "expected render-time unresolved reference warning",
  )

  // 2) 格式化示例：补齐引用定义后，将超长段落按 52 列折行重排并验证逐字节幂等
  let clean_src =
    #|# 规范检查示例
    #|
    #|请参考 [快速指南][guide_ref] 完成配置。
    #|
    #|Djot provides deterministic delimiter rules without backtracking, explicit inline and block attributes, and clean roundtrip formatting at a fixed column width.
    #|
    #|[guide_ref]: https://djot.net
    #|
  let clean_warnings : Array[@ast.Warning] = []
  let clean_doc = @djot.parse(clean_src, warn=fn(w) { clean_warnings.push(w) })
  let formatted = @djot.render_djot(clean_doc, wrap_width=52)
  let reparsed = @djot.parse(formatted, warn=fn(w) { clean_warnings.push(w) })
  let html_after = @djot.render_html(reparsed, warn=fn(w) {
    clean_warnings.push(w)
  })
  let formatted_twice = @djot.render_djot(reparsed, wrap_width=52)

  assert_cond(
    clean_warnings.length() == 0,
    "clean document must emit zero warnings across parse and render",
  )
  assert_cond(
    formatted == formatted_twice,
    "render_djot(wrap_width=52) must be byte-for-byte idempotent",
  )
  assert_cond(
    html_after.contains("<a href=\"https://djot.net\">快速指南</a>"),
    "resolved reference link must render in HTML5",
  )

  let line_count = formatted.split("\n").count()
  println(
    "lint_format OK: caught_warnings=\{warnings.length()}, clean_warnings=\{clean_warnings.length()}, formatted_lines=\{line_count}",
  )
}
