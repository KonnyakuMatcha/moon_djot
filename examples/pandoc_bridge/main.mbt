///|
/// 下游工作流 3：自定义符号宏展开 + Pandoc JSON AST (v1.23) 双向互转流水线。
/// 仅调用公开接口并对 JSON 协议字段与往返语义执行断言。
fn assert_cond(ok : Bool, msg : String) -> Unit {
  if !ok {
    abort("example assertion failed: " + msg)
  }
}

///|
fn main {
  let src =
    #|# 出版管线 :rocket:
    #|
    #|| 模块 | 公式 | 状态 |
    #||:---|:---:|---:|
    #|| 核心解析 | $`O(n)` | {=通过=} |
    #|
    #|^ 性能与状态摘要
    #|

  let doc = @djot.parse(src)

  // 将自定义 `:rocket:` 符号节点展开为真实 Emoji 文本
  @djot.apply_filter(
    doc,
    @filter.Filter::new(inline_exit=fn(node) {
      match node {
        @ast.Inline::Symb(symbol~, meta~) =>
          if symbol == "rocket" {
            @filter.Replace(@ast.Inline::Str(text="🚀", meta~))
          } else {
            @filter.Keep
          }
        _ => @filter.Keep
      }
    }),
  )

  // 导出为 Pandoc JSON AST v1.23，再导回 MoonBit Doc AST 渲染验证
  let pandoc_json = @djot.to_pandoc_json(doc, compact=true)
  assert_cond(
    pandoc_json.contains("\"pandoc-api-version\":[1,23]"),
    "expected pandoc-api-version [1,23]",
  )
  assert_cond(
    pandoc_json.contains("\"Table\"") && pandoc_json.contains("\"InlineMath\""),
    "expected Pandoc Table and InlineMath nodes",
  )

  let restored = match @djot.from_pandoc_json(pandoc_json) {
    Ok(d) => d
    Err(e) => abort("failed to decode Pandoc JSON v1.23: " + e)
  }
  let html = @djot.render_html(restored)
  assert_cond(
    html.contains("🚀") &&
    html.contains("<caption>性能与状态摘要</caption>") &&
    html.contains("<span class=\"mark\">通过</span>"),
    "restored Doc must preserve emoji, table caption, and Pandoc Span.mark mapping",
  )

  println(
    "pandoc_bridge OK: pandoc_json_bytes=\{pandoc_json.length()}, html_bytes=\{html.length()}",
  )
}
