///|
/// 下游工作流 4：技术知识库（RAG）文章摄入——剥离 Frontmatter、保留原文件行号、生成嵌套目录 HTML、按章节树切分片段并盘点外链图片资源。
fn assert_cond(ok : Bool, msg : String) -> Unit {
  if !ok {
    abort("example assertion failed: " + msg)
  }
}

///|
fn main {
  let doc_text =
    #|---
    #|title: "MoonBit 标记语言索引指南"
    #|tags: [moonbit, djot, rag]
    #|---
    #|{#arch}
    #|# 整体架构
    #|
    #|系统包含事件扫描与 AST 归约两个阶段，详见 [设计文档][arch_ref]。
    #|
    #|## 向量分块
    #|
    #|按自动 `<section>` 边界切分文本，配图 ![流水线](pipeline.svg)。
    #|
    #|[arch_ref]: https://djot.net
    #|

  let (fm_opt, doc) = @djot.parse_with_frontmatter(
    doc_text,
    source_positions=true,
  )
  let fm = match fm_opt {
    Some(f) => f
    None => abort("expected YAML frontmatter")
  }
  assert_cond(
    fm.get("title") == Some("MoonBit 标记语言索引指南"),
    "expected title from frontmatter",
  )
  assert_cond(
    fm.get_list("tags") == ["moonbit", "djot", "rag"],
    "expected tags array from frontmatter",
  )

  let toc = @djot.extract_toc(doc)
  let toc_html = @djot.render_toc_html(toc)
  assert_cond(
    toc.length() == 2 && toc[0].pos.unwrap().start.line == 6,
    "heading line number must align with original file line 6",
  )
  assert_cond(
    toc_html.contains("<nav class=\"toc\">") &&
    toc_html.contains("<a href=\"#arch\">整体架构</a>"),
    "expected nested nav TOC HTML",
  )

  let chunks = @djot.extract_chunks(doc)
  assert_cond(chunks.length() == 2, "expected 2 section chunks")
  assert_cond(
    chunks[1].heading_path == ["整体架构", "向量分块"],
    "child chunk must carry full ancestor heading_path",
  )

  let assets = @djot.collect_assets(doc)
  assert_cond(
    assets.length() == 2 &&
    assets[0].url == "https://djot.net" &&
    assets[1].url == "pipeline.svg",
    "expected resolved reference hyperlink and image asset",
  )

  let title = fm.get("title").unwrap()
  println(
    "rag_kb OK: title=\{title}, chunks=\{chunks.length()}, assets=\{assets.length()}",
  )
}
