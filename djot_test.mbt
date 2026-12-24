///|
test "facade end-to-end conversion pipeline" {
  assert_eq(@moon_djot.version(), "0.3.2")
  let sample = "{#intro}\n# MoonBit Djot\n\nSupports *strong*, _emph_, {=highlight=}, $`E = mc^2`, and [spans]{.tag}.\n"
  let html = @moon_djot.to_html(sample)
  assert_eq(
    html, "<section id=\"intro\">\n<h1>MoonBit Djot</h1>\n<p>Supports <strong>strong</strong>, <em>emph</em>, <mark>highlight</mark>, <span class=\"math inline\">\\(E = mc^2\\)</span>, and <span class=\"tag\">spans</span>.</p>\n</section>\n",
  )
  let doc = @moon_djot.parse(sample)
  assert_eq(@moon_djot.render_djot(doc), sample)
  let ev_text = @moon_djot.render_events(@moon_djot.parse_events("hi"))
  assert_true(ev_text.contains("annot: \"+para\""))
}

///|
test "facade to_html with custom HTMLOverrides" {
  let overrides = @html.HTMLOverrides::new(inline=fn(node, ctx) {
    match node {
      @ast.Inline::Mark(children~, ..) =>
        Some("<mark class=\"hl\">" + ctx.render_inlines(children) + "</mark>")
      _ => None
    }
  })
  assert_eq(
    @moon_djot.to_html("Hello {=MoonBit=}!", overrides~),
    "<p>Hello <mark class=\"hl\">MoonBit</mark>!</p>\n",
  )
}

///|
test "facade extract_toc, from_ast_json, and sanitize" {
  let src =
    #|{#custom-top}
    #|# 第一章
    #|
    #|## 小节 *A*
    #|
    #|[安全](https://djot.net) 与 [危险](javascript:void(0)){onclick="bad()"}
    #|
  let doc = @moon_djot.parse(src, source_positions=true)
  let toc = @moon_djot.extract_toc(doc)
  assert_eq(toc.length(), 2)
  assert_eq(toc[0].level, 1)
  assert_eq(toc[0].id, "custom-top")
  assert_eq(toc[0].text, "第一章")
  assert_eq(toc[1].level, 2)
  assert_eq(toc[1].id, "小节-A")
  assert_eq(toc[1].text, "小节 A")

  let ast_json = @moon_djot.render_ast_json(doc, compact=true)
  let roundtripped = match @moon_djot.from_ast_json(ast_json) {
    Ok(d) => d
    Err(e) => abort(e)
  }
  assert_eq(roundtripped, doc)

  @moon_djot.sanitize(roundtripped)
  let safe_html = @moon_djot.render_html(roundtripped)
  assert_true(!safe_html.contains("javascript:"))
  assert_true(!safe_html.contains("onclick"))
  assert_true(safe_html.contains(">危险</span>"))
}

///|
test "facade frontmatter line alignment, nested toc html, rag chunks, plain text, and assets" {
  let article =
    #|---
    #|title: "MoonBit 文档工具链"
    #|tags: [moonbit, djot, rag]
    #|draft: false
    #|---
    #|{#guide}
    #|# 指南
    #|
    #|导言说明，详见 [官网][site] 与 ![架构](arch.svg)。
    #|
    #|## 安装
    #|
    #|运行 `moon add`。
    #|
    #|### 离线模式
    #|
    #|无需外网请求，反馈邮箱 <hi@example.com>。
    #|
    #|[site]: https://djot.net
    #|
  let (fm_opt, doc) = @moon_djot.parse_with_frontmatter(
    article,
    source_positions=true,
  )
  let fm = match fm_opt {
    Some(f) => f
    None => abort("expected frontmatter")
  }
  assert_eq(fm.format, "yaml")
  assert_eq(fm.get("title"), Some("MoonBit 文档工具链"))
  assert_eq(fm.get_list("tags"), ["moonbit", "djot", "rag"])
  assert_eq(fm.end_line, 5)

  // Body starts on line 6 (`{#guide}`), heading on line 7 (`# 指南`)
  let toc = @moon_djot.extract_toc(doc)
  assert_eq(toc.length(), 3)
  assert_eq(toc[0].pos.unwrap().start.line, 7)

  // Two thematic breaks wrapping plain prose must NOT be mistaken for frontmatter
  let hr_prose = "---\nPlain paragraph without key value.\n---\n"
  let (no_fm, _) = @moon_djot.extract_frontmatter(hr_prose)
  assert_true(no_fm is None)

  // Nested `<nav class="toc">` HTML
  let toc_html = @moon_djot.render_toc_html(toc)
  assert_true(
    toc_html.has_prefix(
      "<nav class=\"toc\">\n<ul>\n<li><a href=\"#guide\">指南</a>\n<ul>\n<li><a href=\"#安装\">安装</a>\n<ul>\n<li><a href=\"#离线模式\">离线模式</a></li>\n</ul>\n</li>\n</ul>\n</li>\n</ul>\n</nav>\n",
    ),
  )

  // RAG chunks carry full ancestor heading_path breadcrumbs
  let chunks = @moon_djot.extract_chunks(doc)
  assert_eq(chunks.length(), 3)
  assert_eq(chunks[0].heading_path, ["指南"])
  assert_eq(chunks[1].heading_path, ["指南", "安装"])
  assert_eq(chunks[2].heading_path, ["指南", "安装", "离线模式"])
  assert_true(chunks[2].text.contains("无需外网请求"))

  // Plain text & resolved assets
  let plain = @moon_djot.to_plain_text(doc)
  assert_true(plain.contains("指南") && plain.contains("运行 moon add。"))

  let assets = @moon_djot.collect_assets(doc)
  assert_eq(assets.length(), 3)
  assert_eq(assets[0].kind, @ast.AssetKind::Hyperlink)
  assert_eq(assets[0].url, "https://djot.net")
  assert_eq(assets[1].kind, @ast.AssetKind::ImageAsset)
  assert_eq(assets[1].url, "arch.svg")
  assert_eq(assets[2].kind, @ast.AssetKind::EmailLink)
  assert_eq(assets[2].url, "mailto:hi@example.com")
}
