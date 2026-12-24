///|
fn render_playground_json(
  input : String,
  use_frontmatter : Bool,
  use_sanitize : Bool,
  use_sourcepos : Bool,
) -> String {
  let warnings : Array[String] = []
  let warn_fn = fn(w : @ast.Warning) { warnings.push(w.render()) }

  let (fm_opt, doc) = if use_frontmatter {
    @djot.parse_with_frontmatter(
      input,
      source_positions=use_sourcepos,
      warn=warn_fn,
    )
  } else {
    (None, @djot.parse(input, source_positions=use_sourcepos, warn=warn_fn))
  }

  if use_sanitize {
    @djot.sanitize(doc)
  }

  let html = @djot.render_html(doc, warn=warn_fn)
  let toc = @djot.extract_toc(doc)
  let toc_html = @djot.render_toc_html(toc)
  let ast_pretty = @djot.render_ast(doc)
  let djot_formatted = @djot.render_djot(doc, wrap_width=72)
  let pandoc_json = @djot.to_pandoc_json(doc, warn=warn_fn)
  let plain_text = @djot.to_plain_text(doc)
  let chunks = @djot.extract_chunks(doc)
  let assets = @djot.collect_assets(doc)

  let root : Map[String, Json] = Map([])
  root["html"] = Json::string(html)
  root["toc_html"] = Json::string(toc_html)
  root["ast_pretty"] = Json::string(ast_pretty)
  root["djot_formatted"] = Json::string(djot_formatted)
  root["pandoc_json"] = Json::string(pandoc_json)
  root["plain_text"] = Json::string(plain_text)
  root["warnings"] = Json::array(warnings.map(Json::string))

  match fm_opt {
    Some(fm) => {
      let fm_obj : Map[String, Json] = Map([])
      fm_obj["format"] = Json::string(fm.format)
      fm_obj["end_line"] = Json::number(fm.end_line.to_double())
      let kv : Array[Json] = []
      for pair in fm.entries {
        kv.push(Json::array([Json::string(pair.0), Json::string(pair.1)]))
      }
      fm_obj["entries"] = Json::array(kv)
      root["frontmatter"] = Json::object(fm_obj)
    }
    None => root["frontmatter"] = Json::null()
  }

  root["chunks"] = Json::array(
    chunks.map(fn(c) {
      let cm : Map[String, Json] = Map([])
      cm["id"] = Json::string(c.id)
      cm["level"] = Json::number(c.level.to_double())
      cm["heading"] = Json::string(c.heading)
      cm["heading_path"] = Json::array(c.heading_path.map(Json::string))
      cm["text"] = Json::string(c.text)
      Json::object(cm)
    }),
  )

  root["assets"] = Json::array(
    assets.map(fn(a) {
      let am : Map[String, Json] = Map([])
      am["kind"] = Json::string(a.kind.as_string())
      am["url"] = Json::string(a.url)
      am["text"] = Json::string(a.text)
      Json::object(am)
    }),
  )

  ignore(@parser.json_quote(""))
  Json::object(root).stringify()
}

///|
#cfg(target="js")
extern "js" fn install_browser_api(
  runner : (String, Bool, Bool, Bool) -> String,
  ver : String,
) -> Unit =
  #| (runner, ver) => {
  #|   globalThis.MoonDjotPlayground = {
  #|     version: ver,
  #|     convert(input, useFm, useSanitize, useSourcepos) {
  #|       return JSON.parse(runner(String(input ?? ""), !!useFm, !!useSanitize, !!useSourcepos));
  #|     }
  #|   };
  #|   if (typeof globalThis.onMoonDjotReady === "function") {
  #|     globalThis.onMoonDjotReady(globalThis.MoonDjotPlayground);
  #|   }
  #| }

///|
#cfg(target="js")
fn main {
  install_browser_api(render_playground_json, "0.4.0")
}

///|
#cfg(not(target="js"))
fn main {
  let out = render_playground_json("# Playground Check\n", true, true, false)
  if !out.contains("Playground-Check") {
    abort("playground self-check failed")
  }
}
