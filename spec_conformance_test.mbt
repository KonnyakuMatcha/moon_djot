///|
// Official upstream jgm/djot.js v0.3.2 specification conformance suite (317 cases across 25 .test files).
fn check_spec_case(
  input : String,
  expected : String,
  ast_mode : Bool,
  source_pos : Bool,
) -> Unit raise {
  let doc = @moon_djot.parse(input, source_positions=source_pos)
  let actual = if ast_mode {
    @moon_djot.render_ast(doc)
  } else {
    @moon_djot.render_html(doc)
  }
  assert_eq(actual, expected)
}

///|
test "upstream spec: attributes.test:4" {
  check_spec_case(
    "foo привет{.ru}\n", "<p>foo <span class=\"ru\">привет</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:10" {
  check_spec_case(
    "(some text){.attr}\n", "<p>(some <span class=\"attr\">text)</span></p>\n", false,
    false,
  )
}

///|
test "upstream spec: attributes.test:16" {
  check_spec_case(
    "[some text]{.attr}\n", "<p><span class=\"attr\">some text</span></p>\n", false,
    false,
  )
}

///|
test "upstream spec: attributes.test:25" {
  check_spec_case(
    "a *b{#id key=\"*\"}*\n", "<p>a <strong><span id=\"id\" key=\"*\">b</span></strong></p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:31" {
  check_spec_case(
    "a *b{#id key=\"*\"}o\n", "<p>a <span id=\"id\" key=\"*\">*b</span>o</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:39" {
  check_spec_case(
    "hi{key=\"{#hi\"}\n", "<p><span key=\"{#hi\">hi</span></p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:47" {
  check_spec_case(
    "hi{key=\"\\\\\\\\\\*\"}\n\n{key=\"\\\\\\\\\\*\"}\nfoo\n", "<p><span key=\"\\\\*\">hi</span></p>\n<p key=\"\\\\*\">foo</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:60" {
  check_spec_case(
    "hi\\{key=\"abc{#hi}\"\n", "<p>hi{key=“<span id=\"hi\">abc</span>”</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:66" {
  check_spec_case(
    "hi{key=\"\\\"#hi\"}\n", "<p><span key=\"&quot;#hi\">hi</span></p>\n", false,
    false,
  )
}

///|
test "upstream spec: attributes.test:72" {
  check_spec_case(
    "hi{key=\"hi\\\"#hi\"}\n", "<p><span key=\"hi&quot;#hi\">hi</span></p>\n", false,
    false,
  )
}

///|
test "upstream spec: attributes.test:80" {
  check_spec_case(
    "hi{#id .class\nkey=\"value\"}\n", "<p><span id=\"id\" class=\"class\" key=\"value\">hi</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:89" {
  check_spec_case(
    "{#id} at beginning\n", "<p> at beginning</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:95" {
  check_spec_case(
    "After {#id} space\n{.class}\n", "<p>After  space\n</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:105" {
  check_spec_case(
    "{#id .class}\nA paragraph\n", "<p id=\"id\" class=\"class\">A paragraph</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:114" {
  check_spec_case(
    "{#id .class}\n\nA paragraph\n", "<p>A paragraph</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:124" {
  check_spec_case(
    "{#id .class\n  style=\"color:red\"}\nA paragraph\n", "<p id=\"id\" class=\"class\" style=\"color:red\">A paragraph</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:135" {
  check_spec_case(
    "{#id .cla*ss*\n", "<p>{#id .cla<strong>ss</strong></p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:145" {
  check_spec_case(
    "{#id}\n{key=val}\n{.foo .bar}\n{key=val2}\n{.baz}\n{#id2}\nOkay\n", "<p id=\"id2\" key=\"val2\" class=\"foo bar baz\">Okay</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:159" {
  check_spec_case(
    "{#id}\n> Block quote\n", "<blockquote id=\"id\">\n<p>Block quote</p>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:168" {
  check_spec_case(
    "{#id}\n# Heading\n", "<section id=\"id\">\n<h1>Heading</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:177" {
  check_spec_case("{.blue}\n- - - - -\n", "<hr class=\"blue\">\n", false, false)
}

///|
test "upstream spec: attributes.test:184" {
  check_spec_case(
    "{highlight=3}\n``` ruby\nx = 3\n```\n", "<pre highlight=\"3\"><code class=\"language-ruby\">x = 3\n</code></pre>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:194" {
  check_spec_case(
    "{.special}\n1. one\n2. two\n", "<ol class=\"special\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:209" {
  check_spec_case(
    "> {.foo}\n> > {.bar}\n> > nested\n", "<blockquote>\n<blockquote class=\"foo\">\n<p class=\"bar\">nested</p>\n</blockquote>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:227" {
  check_spec_case(
    "foo{#ident % this is a comment % .class}\n", "<p><span id=\"ident\" class=\"class\">foo</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:233" {
  check_spec_case(
    "foo{#ident % this is a comment}\n", "<p><span id=\"ident\">foo</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:242" {
  check_spec_case(
    "{% This is  a comment before a\n  block-level item. %}\nParagraph.\n", "<p>Paragraph.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:253" {
  check_spec_case(
    "{%\nSPDX-FileCopyrightText: 2025\n%}\n\nHello.\n", "<p>{%\nSPDX-FileCopyrightText: 2025\n%}</p>\n<p>Hello.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:269" {
  check_spec_case(
    "{%\n  SPDX-FileCopyrightText: 2025\n  %}\n\nHello.\n", "<p>Hello.</p>\n", false,
    false,
  )
}

///|
test "upstream spec: attributes.test:282" {
  check_spec_case(
    "Foo bar {% This is a comment, spanning\nmultiple lines %} baz.\n", "<p>Foo bar  baz.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: attributes.test:291" {
  check_spec_case("hi{}\n", "<p>hi</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:300" {
  check_spec_case("[text]{}\n", "<p><span>text</span></p>\n", false, false)
}

///|
test "upstream spec: attributes.test:306" {
  check_spec_case(
    "[link](url){}\n", "<p><a href=\"url\">link</a></p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:314" {
  check_spec_case("{}\nhi\n", "<p>hi</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:327" {
  check_spec_case("{#a<b}\nfoo\n", "<p>{#a&lt;b}\nfoo</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:337" {
  check_spec_case(
    "text{a=x\n\nhello\n", "<p>text{a=x</p>\n<p>hello</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:346" {
  check_spec_case("{a=x\nhello\n", "<p>{a=x\nhello</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:354" {
  check_spec_case(
    "text{a=x\n# non-heading\n", "<p>text{a=x\n# non-heading</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:362" {
  check_spec_case(
    "{a=x\n# non-heading\n", "<p>{a=x\n# non-heading</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:370" {
  check_spec_case(
    "{a=\" inline text\n", "<p>{a=“ inline text</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:381" {
  check_spec_case("[x]{key}\n", "<p>[x]{key}</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:387" {
  check_spec_case("[y]{key=}\n", "<p>[y]{key=}</p>\n", false, false)
}

///|
test "upstream spec: attributes.test:396" {
  check_spec_case(
    "{.a key}\n# not a heading\n", "<p>{.a key}\n# not a heading</p>\n", false, false,
  )
}

///|
test "upstream spec: attributes.test:405" {
  check_spec_case(
    "{\n attr=\"long\n value\n spanning\n multiple\n lines\"\n }\n> a\n", "doc\n  block_quote attr=\"long value spanning multiple lines\"\n    para\n      str text=\"a\"\n",
    true, false,
  )
}

///|
test "upstream spec: attributes.test:421" {
  check_spec_case(
    "> {key=\"bar\n>    a\\$bim\"}\n> ou\n", "doc\n  block_quote\n    para key=\"bar a$bim\"\n      str text=\"ou\"\n",
    true, false,
  )
}

///|
test "upstream spec: block_quote.test:1" {
  check_spec_case(
    "> Basic\n> block _quote_.\n", "<blockquote>\n<p>Basic\nblock <em>quote</em>.</p>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:11" {
  check_spec_case(
    "> Lazy\nblock _quote_.\n", "<blockquote>\n<p>Lazy\nblock <em>quote</em>.</p>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:21" {
  check_spec_case(
    "> block\n>\n> quote\n", "<blockquote>\n<p>block</p>\n<p>quote</p>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:32" {
  check_spec_case(
    "> block\n\n> quote\n", "<blockquote>\n<p>block</p>\n</blockquote>\n<blockquote>\n<p>quote</p>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:45" {
  check_spec_case(
    "> > > nested\n", "<blockquote>\n<blockquote>\n<blockquote>\n<p>nested</p>\n</blockquote>\n</blockquote>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:57" {
  check_spec_case(
    "> > > nested\nlazy\n", "<blockquote>\n<blockquote>\n<blockquote>\n<p>nested\nlazy</p>\n</blockquote>\n</blockquote>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:71" {
  check_spec_case(
    "> > > nested\n> lazy\n", "<blockquote>\n<blockquote>\n<blockquote>\n<p>nested\nlazy</p>\n</blockquote>\n</blockquote>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:85" {
  check_spec_case(
    "> nested\n>\n> > more\n", "<blockquote>\n<p>nested</p>\n<blockquote>\n<p>more</p>\n</blockquote>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:98" {
  check_spec_case(
    ">not blockquote\n", "<p>&gt;not blockquote</p>\n", false, false,
  )
}

///|
test "upstream spec: block_quote.test:104" {
  check_spec_case(
    ">> not blockquote\n", "<p>&gt;&gt; not blockquote</p>\n", false, false,
  )
}

///|
test "upstream spec: block_quote.test:110" {
  check_spec_case(">\n", "<blockquote>\n</blockquote>\n", false, false)
}

///|
test "upstream spec: block_quote.test:117" {
  check_spec_case(
    "> # Heading\n", "<blockquote>\n<h1 id=\"Heading\">Heading</h1>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: block_quote.test:125" {
  check_spec_case(
    "> hi\n>there\n", "<blockquote>\n<p>hi\n&gt;there</p>\n</blockquote>\n", false,
    false,
  )
}

///|
test "upstream spec: block_quote.test:135" {
  check_spec_case("aaa\n> bbb\n", "<p>aaa\n&gt; bbb</p>\n", false, false)
}

///|
test "upstream spec: block_quote.test:143" {
  check_spec_case(
    "aaa\n\n> bbb\n", "<p>aaa</p>\n<blockquote>\n<p>bbb</p>\n</blockquote>\n", false,
    false,
  )
}

///|
test "upstream spec: code_blocks.test:1" {
  check_spec_case(
    "~~~\ncode\n  block\n~~~\n", "<pre><code>code\n  block\n</code></pre>\n", false,
    false,
  )
}

///|
test "upstream spec: code_blocks.test:12" {
  check_spec_case(
    "``` python\nx = y + 3\n```\n", "<pre><code class=\"language-python\">x = y + 3\n</code></pre>\n",
    false, false,
  )
}

///|
test "upstream spec: code_blocks.test:21" {
  check_spec_case(
    "  ``` python\n  if true:\n    x = 3\n  ```\n", "<pre><code class=\"language-python\">if true:\n  x = 3\n</code></pre>\n",
    false, false,
  )
}

///|
test "upstream spec: code_blocks.test:32" {
  check_spec_case(
    "``` not a code block ```\n", "<p><code> not a code block </code></p>\n", false,
    false,
  )
}

///|
test "upstream spec: code_blocks.test:38" {
  check_spec_case(
    "``` not a code block\n", "<p><code> not a code block</code></p>\n", false, false,
  )
}

///|
test "upstream spec: code_blocks.test:44" {
  check_spec_case(
    "```\nhi\n```\n```\ntwo\n```\n", "<pre><code>hi\n</code></pre>\n<pre><code>two\n</code></pre>\n",
    false, false,
  )
}

///|
test "upstream spec: code_blocks.test:60" {
  check_spec_case("```\n```\n", "<pre><code></code></pre>\n", false, false)
}

///|
test "upstream spec: definition_lists.test:6" {
  check_spec_case(
    ": apple\n\n  red fruit\n: banana\n\n  yellow fruit\n", "<dl>\n<dt>apple</dt>\n<dd>\n<p>red fruit</p>\n</dd>\n<dt>banana</dt>\n<dd>\n<p>yellow fruit</p>\n</dd>\n</dl>\n",
    false, false,
  )
}

///|
test "upstream spec: definition_lists.test:28" {
  check_spec_case(
    ": apple\n\n  red fruit\n\n: banana\n\n  yellow fruit\n", "<dl>\n<dt>apple</dt>\n<dd>\n<p>red fruit</p>\n</dd>\n<dt>banana</dt>\n<dd>\n<p>yellow fruit</p>\n</dd>\n</dl>\n",
    false, false,
  )
}

///|
test "upstream spec: definition_lists.test:49" {
  check_spec_case(
    ": apple\n fruit\n\n  Paragraph one\n\n  Paragraph two\n\n  - sub\n  - list\n\n: orange\n",
    "<dl>\n<dt>apple\nfruit</dt>\n<dd>\n<p>Paragraph one</p>\n<p>Paragraph two</p>\n<ul>\n<li>\nsub\n</li>\n<li>\nlist\n</li>\n</ul>\n</dd>\n<dt>orange</dt>\n<dd>\n</dd>\n</dl>\n",
    false, false,
  )
}

///|
test "upstream spec: definition_lists.test:83" {
  check_spec_case(
    ": ```\n  ok\n  ```\n", "<dl>\n<dt></dt>\n<dd>\n<pre><code>ok\n</code></pre>\n</dd>\n</dl>\n",
    false, false,
  )
}

///|
test "upstream spec: definition_lists.test:100" {
  check_spec_case(":\n", "<dl>\n<dt></dt>\n<dd>\n</dd>\n</dl>\n", false, false)
}

///|
test "upstream spec: definition_lists.test:113" {
  check_spec_case(
    "{variant=Simple}\n: term\n\n  definition\n", "<dl variant=\"Simple\">\n<dt>term</dt>\n<dd>\n<p>definition</p>\n</dd>\n</dl>\n",
    false, false,
  )
}

///|
test "upstream spec: symb.test:1" {
  check_spec_case(
    ":+1: :scream:\n", "doc\n  para\n    symb alias=\"+1\"\n    str text=\" \"\n    symb alias=\"scream\"\n",
    true, false,
  )
}

///|
test "upstream spec: symb.test:11" {
  check_spec_case(
    ":ice:scream:\n", "doc\n  para\n    symb alias=\"ice\"\n    str text=\"scream:\"\n",
    true, false,
  )
}

///|
test "upstream spec: emphasis.test:1" {
  check_spec_case(
    "*foo bar*\n", "<p><strong>foo bar</strong></p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:7" {
  check_spec_case("a* foo bar*\n", "<p>a* foo bar*</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:13" {
  check_spec_case("*foo bar *\n", "<p>*foo bar *</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:21" {
  check_spec_case("* a *\n", "<p><strong> a </strong></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:29" {
  check_spec_case(
    "foo*bar*baz\n", "<p>foo<strong>bar</strong>baz</p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:35" {
  check_spec_case("_foo bar_\n", "<p><em>foo bar</em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:41" {
  check_spec_case("_ foo bar_\n", "<p>_ foo bar_</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:47" {
  check_spec_case("_foo bar _\n", "<p>_foo bar _</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:55" {
  check_spec_case("_ a _\n", "<p><em> a </em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:63" {
  check_spec_case("foo_bar_baz\n", "<p>foo<em>bar</em>baz</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:69" {
  check_spec_case(
    "aa_\"bb\"_cc\n", "<p>aa<em>“bb”</em>cc</p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:75" {
  check_spec_case("*foo_\n", "<p>*foo_</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:81" {
  check_spec_case("_foo*\n", "<p>_foo*</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:89" {
  check_spec_case("_foo bar\n_\n", "<p>_foo bar\n_</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:99" {
  check_spec_case("_\ta_\n", "<p>_\ta_</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:107" {
  check_spec_case(
    "_(_foo_)_\n", "<p><em>(</em>foo<em>)</em></p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:116" {
  check_spec_case(
    "_({_foo_})_\n", "<p><em>(<em>foo</em>)</em></p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:126" {
  check_spec_case(
    "{_ x_ _} _x_}\n", "<p><em> x_ </em> _x_}</p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:133" {
  check_spec_case(
    "_(*foo*)_\n", "<p><em>(<strong>foo</strong>)</em></p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:141" {
  check_spec_case(
    "_foo *bar_ baz*\n", "<p><em>foo *bar</em> baz*</p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:149" {
  check_spec_case("_foo\nbar_\n", "<p><em>foo\nbar</em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:159" {
  check_spec_case(
    "*foo [link](url) `*`*\n", "<p><strong>foo <a href=\"url\">link</a> <code>*</code></strong></p>\n",
    false, false,
  )
}

///|
test "upstream spec: emphasis.test:167" {
  check_spec_case("___\n", "<p>___</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:175" {
  check_spec_case("_\\__\n", "<p><em>_</em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:183" {
  check_spec_case("__\n", "<p>__</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:189" {
  check_spec_case("_}b_\n", "<p>_}b_</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:195" {
  check_spec_case("_\\}b_\n", "<p><em>}b</em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:201" {
  check_spec_case("_ab\\_c_\n", "<p><em>ab_c</em></p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:207" {
  check_spec_case(
    "*****a*****\n", "<p><strong><strong><strong><strong><strong>a</strong></strong></strong></strong></strong></p>\n",
    false, false,
  )
}

///|
test "upstream spec: emphasis.test:213" {
  check_spec_case(
    "_[bar_](url)\n", "<p><em>[bar</em>](url)</p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:219" {
  check_spec_case(
    "\\_[bar_](url)\n", "<p>_<a href=\"url\">bar_</a></p>\n", false, false,
  )
}

///|
test "upstream spec: emphasis.test:228" {
  check_spec_case(
    "*not strong *strong*\n", "<p>*not strong <strong>strong</strong></p>\n", false,
    false,
  )
}

///|
test "upstream spec: emphasis.test:236" {
  check_spec_case(
    "__emphasis inside_ emphasis_\n", "<p><em><em>emphasis inside</em> emphasis</em></p>\n",
    false, false,
  )
}

///|
test "upstream spec: emphasis.test:244" {
  check_spec_case("_`a_`b\n", "<p>_<code>a_</code>b</p>\n", false, false)
}

///|
test "upstream spec: emphasis.test:252" {
  check_spec_case(
    "_<http://example.com/a_b>\n", "<p>_<a href=\"http://example.com/a_b\">http://example.com/a_b</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: escapes.test:3" {
  check_spec_case("\\`\\*\\_\\[\\#\n", "<p>`*_[#</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:11" {
  check_spec_case("\\a\\«\n", "<p>\\a\\«</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:19" {
  check_spec_case("ab\\\nc\n", "<p>ab<br>\nc</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:30" {
  check_spec_case("para\\\n", "<p>para<br>\n</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:39" {
  check_spec_case("ab\\\t  \nc\n", "<p>ab<br>\nc</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:49" {
  check_spec_case("ab \t \\  \t\nc\n", "<p>ab<br>\nc</p>\n", false, false)
}

///|
test "upstream spec: escapes.test:59" {
  check_spec_case("a\\ b\n", "<p>a&nbsp;b</p>\n", false, false)
}

///|
test "upstream spec: fenced_divs.test:16" {
  check_spec_case(
    ":::::::::: foo\nHi\n\n> A block quote.\n:::::::::::\n", "<div class=\"foo\">\n<p>Hi</p>\n<blockquote>\n<p>A block quote.</p>\n</blockquote>\n</div>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:31" {
  check_spec_case(
    "{#bar .foo}\n:::\nHi\n\n> A block quote.\n:::::::::::::\n", "<div id=\"bar\" class=\"foo\">\n<p>Hi</p>\n<blockquote>\n<p>A block quote.</p>\n</blockquote>\n</div>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:49" {
  check_spec_case(
    "{#bar .foo}\n::::\nHi\n\n::: baz\n> A block quote.\n:::\n::::\n", "<div id=\"bar\" class=\"foo\">\n<p>Hi</p>\n<div class=\"baz\">\n<blockquote>\n<p>A block quote.</p>\n</blockquote>\n</div>\n</div>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:72" {
  check_spec_case(
    "Paragraph text\n::::\nHi\n::::\n", "<p>Paragraph text\n::::\nHi\n::::</p>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:86" {
  check_spec_case(
    "::::\nHi\n::::\n", "<div>\n<p>Hi</p>\n</div>\n", false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:98" {
  check_spec_case(
    "::::::::: foo\nHi\n::::\n", "<div class=\"foo\">\n<p>Hi\n::::</p>\n</div>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:112" {
  check_spec_case(
    "> :::: foo\n> Hi\n", "<blockquote>\n<div class=\"foo\">\n<p>Hi</p>\n</div>\n</blockquote>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:123" {
  check_spec_case(
    "::: outer\n```\n:::\n```\n:::\n", "<div class=\"outer\">\n<pre><code>:::\n</code></pre>\n</div>\n",
    false, false,
  )
}

///|
test "upstream spec: fenced_divs.test:139" {
  check_spec_case(":::\n\n:::\n", "<div>\n</div>\n", false, false)
}

///|
test "upstream spec: footnotes.test:1" {
  check_spec_case(
    "test[^a] and another[^foo_bar].\n\n[^a]: This is a note.\n\n  Second paragraph.\n\n[^foo_bar]:\n  ```\n  code\n  ```\n\nanother ref to the first note[^a].\n",
    "<p>test<a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a> and another<a id=\"fnref2\" href=\"#fn2\" role=\"doc-noteref\"><sup>2</sup></a>.</p>\n<p>another ref to the first note<a href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a>.</p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p>This is a note.</p>\n<p>Second paragraph.<a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n<li id=\"fn2\">\n<pre><code>code\n</code></pre>\n<p><a href=\"#fnref2\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:33" {
  check_spec_case(
    "test[^nonexistent]\n\n[^unused]: note\n\n  more\n", "<p>test<a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a></p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p><a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:51" {
  check_spec_case(
    "[^a]\n[^b]\n\n[^b]:\n", "<p><a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a>\n<a id=\"fnref2\" href=\"#fn2\" role=\"doc-noteref\"><sup>2</sup></a></p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p><a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n<li id=\"fn2\">\n<p><a href=\"#fnref2\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:74" {
  check_spec_case(
    "text[^footnote].\n\n[^footnote]: very long footnote[^another-footnote]\n[^another-footnote]: bla bla[^another-footnote]\n",
    "<p>text<a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a>.</p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p>very long footnote<a id=\"fnref2\" href=\"#fn2\" role=\"doc-noteref\"><sup>2</sup></a><a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n<li id=\"fn2\">\n<p>bla bla<a href=\"#fn2\" role=\"doc-noteref\"><sup>2</sup></a><a href=\"#fnref2\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:97" {
  check_spec_case(
    "[^a\n  b]\n\n[^a b]:\n    foo\n", "<p><a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a></p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p>foo<a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:118" {
  check_spec_case(
    "[^a\nb]:  \n    foo\n", "<p><a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a>:  \nfoo</p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p><a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: footnotes.test:138" {
  check_spec_case(
    "[^a b]\n\n[^a  b]: foo\n", "<p><a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a></p>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p>foo<a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:1" {
  check_spec_case(
    "## Heading\n", "<section id=\"Heading\">\n<h2>Heading</h2>\n</section>\n", false,
    false,
  )
}

///|
test "upstream spec: headings.test:9" {
  check_spec_case(
    "# Heading\n\n# another\n", "<section id=\"Heading\">\n<h1>Heading</h1>\n</section>\n<section id=\"another\">\n<h1>another</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:22" {
  check_spec_case(
    "# Heading\n# continued\n", "<section id=\"Heading-continued\">\n<h1>Heading\ncontinued</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:36" {
  check_spec_case(
    "# h\n#\n# x\n", "<section id=\"h-x\">\n<h1>h\nx</h1>\n</section>\n", false,
    false,
  )
}

///|
test "upstream spec: headings.test:47" {
  check_spec_case(
    "##\nheading\n\npara\n", "<section id=\"heading\">\n<h2>heading</h2>\n<p>para</p>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:59" {
  check_spec_case(
    "##\n", "<section id=\"s-1\">\n<h2></h2>\n</section>\n", false, false,
  )
}

///|
test "upstream spec: headings.test:67" {
  check_spec_case(
    "## Heading\n### Next level\n", "<section id=\"Heading\">\n<h2>Heading</h2>\n<section id=\"Next-level\">\n<h3>Next level</h3>\n</section>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:79" {
  check_spec_case(
    "# Heading\nlazy\n", "<section id=\"Heading-lazy\">\n<h1>Heading\nlazy</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:89" {
  check_spec_case(
    "# Heading\nlazy\n# more\nlazy\n\ntext\n", "<section id=\"Heading-lazy-more-lazy\">\n<h1>Heading\nlazy\nmore\nlazy</h1>\n<p>text</p>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:106" {
  check_spec_case("##Notheading\n", "<p>##Notheading</p>\n", false, false)
}

///|
test "upstream spec: headings.test:112" {
  check_spec_case(
    "   ##    Heading\n", "<section id=\"Heading\">\n<h2>Heading</h2>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:120" {
  check_spec_case(
    "## heading ##\n", "<section id=\"heading\">\n<h2>heading ##</h2>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:128" {
  check_spec_case(
    "# # heading\n", "<section id=\"heading\">\n<h1># heading</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:138" {
  check_spec_case(
    "{#Foo-bar}\nParagraph\n\n# Foo bar\n\n## Foo  bar\n\n{#baz}\n# Foo bar\n", "<p id=\"Foo-bar\">Paragraph</p>\n<section id=\"Foo-bar-1\">\n<h1>Foo bar</h1>\n<section id=\"Foo-bar-2\">\n<h2>Foo  bar</h2>\n</section>\n</section>\n<section id=\"baz\">\n<h1>Foo bar</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:163" {
  check_spec_case(
    "# Introduction[^1]\n\n[^1]: A note.\n", "<section id=\"Introduction\">\n<h1>Introduction<a id=\"fnref1\" href=\"#fn1\" role=\"doc-noteref\"><sup>1</sup></a></h1>\n</section>\n<section role=\"doc-endnotes\">\n<hr>\n<ol>\n<li id=\"fn1\">\n<p>A note.<a href=\"#fnref1\" role=\"doc-backlink\">↩︎</a></p>\n</li>\n</ol>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:183" {
  check_spec_case(
    "See [Introduction][].\n\n# Introduction\n", "<p>See <a href=\"#Introduction\">Introduction</a>.</p>\n<section id=\"Introduction\">\n<h1>Introduction</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:194" {
  check_spec_case(
    "See [Introduction][].\n\n{#foo}\n# Introduction\n", "<p>See <a href=\"#foo\">Introduction</a>.</p>\n<section id=\"foo\">\n<h1>Introduction</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: headings.test:206" {
  check_spec_case(
    "See [Introduction][].\n\n# Introduction\n\n[Introduction]: #bar\n", "<p>See <a href=\"#bar\">Introduction</a>.</p>\n<section id=\"Introduction\">\n<h1>Introduction</h1>\n</section>\n",
    false, false,
  )
}

///|
test "upstream spec: insert_delete_mark.test:1" {
  check_spec_case(
    "This is {-deleted\n_text_-}. The braces are -required-.\nAnd they must be in the -}right order{-.\n",
    "<p>This is <del>deleted\n<em>text</em></del>. The braces are -required-.\nAnd they must be in the -}right order{-.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: insert_delete_mark.test:11" {
  check_spec_case(
    "{+ Inserted text +}\n", "<p><ins> Inserted text </ins></p>\n", false, false,
  )
}

///|
test "upstream spec: insert_delete_mark.test:19" {
  check_spec_case("{--hello--}\n", "<p><del>-hello-</del></p>\n", false, false)
}

///|
test "upstream spec: insert_delete_mark.test:25" {
  check_spec_case(
    "This is {=marked *text*=}.\n", "<p>This is <mark>marked <strong>text</strong></mark>.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:1" {
  check_spec_case(
    "[basic _link_][a_b_]\n\n[a_b_]: url\n", "<p><a href=\"url\">basic <em>link</em></a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:9" {
  check_spec_case(
    "![basic _image_][a_b_]\n\n[a_b_]: url\n", "<p><img alt=\"basic image\" src=\"url\"></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:17" {
  check_spec_case(
    "[link][]\n\n[link]: url\n", "<p><a href=\"url\">link</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:25" {
  check_spec_case(
    "[link][]\n\n[link]:\n url\n", "<p><a href=\"url\">link</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:36" {
  check_spec_case(
    "[link][]\n\n[link]:\n url\n  andurl\n", "<p><a href=\"urlandurl\">link</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:46" {
  check_spec_case(
    "[link](url\nandurl)\n", "<p><a href=\"urlandurl\">link</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:55" {
  check_spec_case(
    "[link](http://example.com?n=123\n    456)\n", "<p><a href=\"http://example.com?n=123456\">link</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:62" {
  check_spec_case(
    "[link][]\n\n[link]:\n[link2]: url\n", "<p><a href=\"\">link</a></p>\n", false,
    false,
  )
}

///|
test "upstream spec: links_and_images.test:71" {
  check_spec_case(
    "[link][]\n[link][link2]\n\n[link2]:\n  url2\n[link]:\n url\n", "<p><a href=\"url\">link</a>\n<a href=\"url2\">link</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:84" {
  check_spec_case(
    "[link][a and\nb]\n\n[a and b]: url\n", "<p><a href=\"url\">link</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:95" {
  check_spec_case("[link][a and\nb]\n", "<p><a>link</a></p>\n", false, false)
}

///|
test "upstream spec: links_and_images.test:104" {
  check_spec_case(
    "[link][a and\nb]\n\n[a and\nb]: url\n", "<p><a>link</a></p>\n<p>[a and\nb]: url</p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:118" {
  check_spec_case(
    "[Link][]\n\n[link]: /url\n", "<p><a>Link</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:129" {
  check_spec_case(
    "{title=foo}\n[ref]: /url\n\n[ref][]\n", "<p><a href=\"/url\" title=\"foo\">ref</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:140" {
  check_spec_case(
    "{title=foo}\n[ref]: /url\n\n[ref][]{title=bar}\n", "<p><a href=\"/url\" title=\"bar\">ref</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:149" {
  check_spec_case(
    "[link _and_ link][]\n\n[link and link]: url\n", "<p><a href=\"url\">link <em>and</em> link</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:157" {
  check_spec_case(
    "![basic _image_](url)\n", "<p><img alt=\"basic image\" src=\"url\"></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:163" {
  check_spec_case(
    "[![image](img.jpg)](url)\n", "<p><a href=\"url\"><img alt=\"image\" src=\"img.jpg\"></a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:171" {
  check_spec_case(
    "![alt](img.jpg){.photo}\n", "<p><img alt=\"alt\" src=\"img.jpg\" class=\"photo\"></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:183" {
  check_spec_case(
    "[foo]: http://example.com \"title\"\n\n[foo][]\n", "<p>[foo]: http://example.com “title”</p>\n<p><a>foo</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:192" {
  check_spec_case(
    "[foo]: http://example.com extra\n\n[foo][]\n", "<p>[foo]: http://example.com extra</p>\n<p><a>foo</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:204" {
  check_spec_case(
    "[foo]: http://example.com/foo\n\n![alt with [foo][] text](/img.png)\n", "<p><img alt=\"alt with foo text\" src=\"/img.png\"></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:212" {
  check_spec_case(
    "[foo]: http://example.com/foo\n\n![alt [foo][foo] here](/img.png)\n", "<p><img alt=\"alt foo here\" src=\"/img.png\"></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:220" {
  check_spec_case(
    "[unclosed](hello *a\nb*\n", "<p>[unclosed](hello <strong>a\nb</strong></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:230" {
  check_spec_case(
    "[closed](hello *a\nb*)\n", "<p><a href=\"hello *ab*\">closed</a></p>\n", false,
    false,
  )
}

///|
test "upstream spec: links_and_images.test:239" {
  check_spec_case(
    "*[closed](hello*)\n", "<p>*<a href=\"hello*\">closed</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:246" {
  check_spec_case(
    "*[closed](hello\\*)\n", "<p>*<a href=\"hello*\">closed</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:253" {
  check_spec_case(
    "_[link](http://example.com?foo_bar=1), more text_\n", "<p><em><a href=\"http://example.com?foo_bar=1\">link</a>, more text</em></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:259" {
  check_spec_case(
    "_hello [link](a_b) world_\n", "<p><em>hello <a href=\"a_b\">link</a> world</em></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:265" {
  check_spec_case(
    "[x](a{\"b)\n", "<p><a href=\"a{&quot;b\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:271" {
  check_spec_case(
    "[x](a{'b)\n", "<p><a href=\"a{'b\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:277" {
  check_spec_case(
    "![x](a{\"b)\n", "<p><img alt=\"x\" src=\"a{&quot;b\"></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:283" {
  check_spec_case(
    "![x](a{'b)\n", "<p><img alt=\"x\" src=\"a{'b\"></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:289" {
  check_spec_case(
    "[x](a{\"b\"}c)\n", "<p><a href=\"a{&quot;b&quot;}c\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:295" {
  check_spec_case(
    "[x](a{'b'}c)\n", "<p><a href=\"a{'b'}c\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:301" {
  check_spec_case(
    "![x](a{\"b\"}c)\n", "<p><img alt=\"x\" src=\"a{&quot;b&quot;}c\"></p>\n", false,
    false,
  )
}

///|
test "upstream spec: links_and_images.test:307" {
  check_spec_case(
    "![x](a{'b'}c)\n", "<p><img alt=\"x\" src=\"a{'b'}c\"></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:313" {
  check_spec_case(
    "[x](a\"}b)\n", "<p><a href=\"a&quot;}b\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:319" {
  check_spec_case(
    "[x][double]\n[x][single]\n\n[double]: a{\"b\n[single]: a{'b\n", "<p><a href=\"a{&quot;b\">x</a>\n<a href=\"a{'b\">x</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:330" {
  check_spec_case(
    "[x](a{_b)\n", "<p><a href=\"a{_b\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:336" {
  check_spec_case("[x](a{_b\n", "<p>[x](a{_b</p>\n", false, false)
}

///|
test "upstream spec: links_and_images.test:342" {
  check_spec_case(
    "[x][a{\"b]\n\n[a{\"b]: url\n", "<p><a href=\"url\">x</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:351" {
  check_spec_case(
    "[[foo](bar)](baz)\n", "<p><a href=\"baz\"><a href=\"bar\">foo</a></a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:358" {
  check_spec_case(
    "![[link](url)](img)\n", "<p><img alt=\"link\" src=\"img\"></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:365" {
  check_spec_case(
    "[![image](img)](url)\n", "<p><a href=\"url\"><img alt=\"image\" src=\"img\"></a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:372" {
  check_spec_case(
    "<http://example.com/foo>\n<me@example.com>\n<me.and.you+something@example.com>\n<mailto:me@example.com>\n<https://example.com?email=me@example.com>\n<tel:+1-555-555-5555>\n",
    "<p><a href=\"http://example.com/foo\">http://example.com/foo</a>\n<a href=\"mailto:me@example.com\">me@example.com</a>\n<a href=\"mailto:me.and.you+something@example.com\">me.and.you+something@example.com</a>\n<a href=\"mailto:me@example.com\">mailto:me@example.com</a>\n<a href=\"https://example.com?email=me@example.com\">https://example.com?email=me@example.com</a>\n<a href=\"tel:+1-555-555-5555\">tel:+1-555-555-5555</a></p>\n",
    false, false,
  )
}

///|
test "upstream spec: links_and_images.test:392" {
  check_spec_case(
    "[x_y](x_y)\n", "<p><a href=\"x_y\">x_y</a></p>\n", false, false,
  )
}

///|
test "upstream spec: links_and_images.test:398" {
  check_spec_case("[x_y](x_\n", "<p>[x_y](x_</p>\n", false, false)
}

///|
test "upstream spec: links_and_images.test:404" {
  check_spec_case(
    "[x_y]{.bar_}\n", "<p><span class=\"bar_\">x_y</span></p>\n", false, false,
  )
}

///|
test "upstream spec: lists.test:1" {
  check_spec_case(
    "- one\n- two\n", "<ul>\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ul>\n", false,
    false,
  )
}

///|
test "upstream spec: lists.test:15" {
  check_spec_case(
    "- one\n - two\n  - three\n", "<ul>\n<li>\none\n- two\n- three\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:29" {
  check_spec_case(
    "- one\n\n - two\n\n  - three\n", "<ul>\n<li>\none\n<ul>\n<li>\ntwo\n<ul>\n<li>\nthree\n</li>\n</ul>\n</li>\n</ul>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:53" {
  check_spec_case(
    "- one\n  and\n\n  another paragraph\n\n  - a list\n\n- two\n", "<ul>\n<li>\n<p>one\nand</p>\n<p>another paragraph</p>\n<ul>\n<li>\na list\n</li>\n</ul>\n</li>\n<li>\n<p>two</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:83" {
  check_spec_case(
    "- a\n- b\n- c\n\n  more\n\n- d\n", "<ul>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n<li>\n<p>c</p>\n<p>more</p>\n</li>\n<li>\n<p>d</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:114" {
  check_spec_case(
    "- a\n    - sub\n- b\n    - sub\n\nPara.\n", "<ul>\n<li>\na\n- sub\n</li>\n<li>\nb\n- sub\n</li>\n</ul>\n<p>Para.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:139" {
  check_spec_case(
    "- a\n- b\n\ntext\n\n- x\n\n- y\n", "<ul>\n<li>\na\n</li>\n<li>\nb\n</li>\n</ul>\n<p>text</p>\n<ul>\n<li>\n<p>x</p>\n</li>\n<li>\n<p>y</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:168" {
  check_spec_case(
    "- one\nlazy\n- two\n", "<ul>\n<li>\none\nlazy\n</li>\n<li>\ntwo\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:184" {
  check_spec_case(
    "- a\n- b\n+ c\n", "<ul>\n<li>\na\n</li>\n<li>\nb\n</li>\n</ul>\n<ul>\n<li>\nc\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:204" {
  check_spec_case(
    "- a\n\n- b\n", "<ul>\n<li>\n<p>a</p>\n</li>\n<li>\n<p>b</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:219" {
  check_spec_case(
    "- a\n  - b\n\n  - c\n- d\n", "<ul>\n<li>\na\n- b\n<ul>\n<li>\nc\n</li>\n</ul>\n</li>\n<li>\nd\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:242" {
  check_spec_case(
    "- a\n  - b\n\n  - c\n\n- d\n", "<ul>\n<li>\na\n- b\n<ul>\n<li>\nc\n</li>\n</ul>\n</li>\n<li>\nd\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:266" {
  check_spec_case(
    "- a\n\n  b\n- c\n", "<ul>\n<li>\n<p>a</p>\n<p>b</p>\n</li>\n<li>\n<p>c</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:283" {
  check_spec_case(
    "- a\n\n  - b\n  - c\n- d\n", "<ul>\n<li>\na\n<ul>\n<li>\nb\n</li>\n<li>\nc\n</li>\n</ul>\n</li>\n<li>\nd\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:308" {
  check_spec_case(
    "- a\n\n  - b\n  - c\n\n- d\n", "<ul>\n<li>\na\n<ul>\n<li>\nb\n</li>\n<li>\nc\n</li>\n</ul>\n</li>\n<li>\nd\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:334" {
  check_spec_case(
    "- a\n\n  * b\ncd\n", "<ul>\n<li>\na\n<ul>\n<li>\nb\ncd\n</li>\n</ul>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:353" {
  check_spec_case(
    "- - - a\n", "<ul>\n<li>\n<ul>\n<li>\n<ul>\n<li>\na\n</li>\n</ul>\n</li>\n</ul>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:371" {
  check_spec_case(
    "1. one\n1. two\n", "<ol>\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n", false,
    false,
  )
}

///|
test "upstream spec: lists.test:385" {
  check_spec_case(
    "1. one\n\n 1. two\n", "<ol>\n<li>\none\n<ol>\n<li>\ntwo\n</li>\n</ol>\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:402" {
  check_spec_case(
    "4. one\n5. two\n", "<ol start=\"4\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:416" {
  check_spec_case(
    "1) one\n2) two\n", "<ol>\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n", false,
    false,
  )
}

///|
test "upstream spec: lists.test:430" {
  check_spec_case(
    "(1) one\n(2) two\n", "<ol>\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n", false,
    false,
  )
}

///|
test "upstream spec: lists.test:444" {
  check_spec_case(
    "(a) one\n(b) two\n", "<ol type=\"a\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:458" {
  check_spec_case(
    "(D) one\n(E) two\n", "<ol start=\"4\" type=\"A\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:472" {
  check_spec_case(
    "a. one\nb. two\n", "<ol type=\"a\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:486" {
  check_spec_case(
    "i. one\nii. two\n", "<ol type=\"i\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:500" {
  check_spec_case(
    "xli) one\nxlii) two\n", "<ol start=\"41\" type=\"i\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:514" {
  check_spec_case(
    "(IV) one\n(V) two\n", "<ol start=\"4\" type=\"I\">\n<li>\none\n</li>\n<li>\ntwo\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:528" {
  check_spec_case(
    "i. a\nii. b\n", "<ol type=\"i\">\n<li>\na\n</li>\n<li>\nb\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:542" {
  check_spec_case(
    "i. a\nj. b\n", "<ol start=\"9\" type=\"a\">\n<li>\na\n</li>\n<li>\nb\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:558" {
  check_spec_case(
    "i. a\ni. b\n", "<ol type=\"i\">\n<li>\na\n</li>\n<li>\nb\n</li>\n</ol>\n", false,
    false,
  )
}

///|
test "upstream spec: lists.test:572" {
  check_spec_case(
    "I. a\nII. b\nE. d\n", "<ol type=\"I\">\n<li>\na\n</li>\n<li>\nb\n</li>\n</ol>\n<ol start=\"5\" type=\"A\">\n<li>\nd\n</li>\n</ol>\n",
    false, false,
  )
}

///|
test "upstream spec: lists.test:592" {
  check_spec_case(
    "The civil war ended in\n1865. And this should not start a list.\n", "<p>The civil war ended in\n1865. And this should not start a list.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:4" {
  check_spec_case(
    "$`e=mc^2`\n", "<p><span class=\"math inline\">\\(e=mc^2\\)</span></p>\n", false,
    false,
  )
}

///|
test "upstream spec: math.test:10" {
  check_spec_case(
    "My equation: $`e=mc^2`\n", "<p>My equation: <span class=\"math inline\">\\(e=mc^2\\)</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:16" {
  check_spec_case(
    "$$`e=mc^2`\n", "<p><span class=\"math display\">\\[e=mc^2\\]</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:22" {
  check_spec_case(
    "My equation: $$`e=mc^2`\n", "<p>My equation: <span class=\"math display\">\\[e=mc^2\\]</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:30" {
  check_spec_case(
    "$`e=\nmc^2`\n", "<p><span class=\"math inline\">\\(e=\nmc^2\\)</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:40" {
  check_spec_case(
    "$`e=\\text{the number $\\pi$}`\n", "<p><span class=\"math inline\">\\(e=\\text{the number $\\pi$}\\)</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: math.test:48" {
  check_spec_case(
    "\\$`e=mc^2`\n", "<p>$<code>e=mc^2</code></p>\n", false, false,
  )
}

///|
test "upstream spec: math.test:56" {
  check_spec_case(
    "\\\\$`e=mc^2`\n", "<p>\\<span class=\"math inline\">\\(e=mc^2\\)</span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: para.test:1" {
  check_spec_case("hi  \nthere  \n", "<p>hi  \nthere</p>\n", false, false)
}

///|
test "upstream spec: para.test:13" {
  check_spec_case(
    "para\n \npara2\n", "<p>para</p>\n<p>para2</p>\n", false, false,
  )
}

///|
test "upstream spec: raw.test:3" {
  check_spec_case("`<a>`{=html}\n", "<p><a></p>\n", false, false)
}

///|
test "upstream spec: raw.test:11" {
  check_spec_case("``` =html\n<table>\n```\n", "<table>\n", false, false)
}

///|
test "upstream spec: raw.test:21" {
  check_spec_case(
    "`<b>foo</b>`{=html #id}\n```\n", "<p><code>&lt;b&gt;foo&lt;/b&gt;</code>{=html #id}\n<code></code></p>\n",
    false, false,
  )
}

///|
test "upstream spec: raw.test:31" {
  check_spec_case(
    "{.foo}\n``` =html\n<table>\n```\n", "<table>\n", false, false,
  )
}

///|
test "upstream spec: regression.test:3" {
  check_spec_case(
    "{1--}\n\n{1-}\n", "<p>{1--}</p>\n<p>{1-}</p>\n", false, false,
  )
}

///|
test "upstream spec: regression.test:14" {
  check_spec_case("\n|`|\n", "<p>|<code>|</code></p>\n", false, false)
}

///|
test "upstream spec: regression.test:21" {
  check_spec_case("\n|`|x\n", "<p>|<code>|x</code></p>\n", false, false)
}

///|
test "upstream spec: regression.test:30" {
  check_spec_case(
    "\\$$`a`\n", "<p>$<span class=\"math inline\">\\(a\\)</span></p>\n", false, false,
  )
}

///|
test "upstream spec: regression.test:36" {
  check_spec_case("{\n .`\n", "<p>{\n.<code></code></p>\n", false, false)
}

///|
test "upstream spec: regression.test:46" {
  check_spec_case(
    "| 1 | 2 |\n\n ^ cap1\n\n ^ cap2\n", "doc\n  table\n    caption\n      str text=\"cap2\"\n    row head=false\n      cell head=false align=\"default\"\n        str text=\"1\"\n      cell head=false align=\"default\"\n        str text=\"2\"\n",
    true, false,
  )
}

///|
test "upstream spec: smart.test:5" {
  check_spec_case(
    "\"Hello,\" said the spider.\n\"'Shelob' is my name.\"\n", "<p>“Hello,” said the spider.\n“‘Shelob’ is my name.”</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:13" {
  check_spec_case(
    "'A', 'B', and 'C' are letters.\n", "<p>‘A’, ‘B’, and ‘C’ are letters.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:19" {
  check_spec_case(
    "'Oak,' 'elm,' and 'beech' are names of trees.\nSo is 'pine.'\n", "<p>‘Oak,’ ‘elm,’ and ‘beech’ are names of trees.\nSo is ‘pine.’</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:27" {
  check_spec_case(
    "'He said, \"I want to go.\"'\n", "<p>‘He said, “I want to go.”’</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:37" {
  check_spec_case(
    "Were you alive in the '70s?\n", "<p>Were you alive in the ’70s?</p>\n", false,
    false,
  )
}

///|
test "upstream spec: smart.test:43" {
  check_spec_case(
    "Here is some quoted '`code`' and a \"[quoted link](url)\".\n", "<p>Here is some quoted ‘<code>code</code>’ and a “<a href=\"url\">quoted link</a>”.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:53" {
  check_spec_case(
    "'tis the season to be 'jolly'\n", "<p>’tis the season to be ‘jolly’</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:61" {
  check_spec_case(
    "'We'll use Jane's boat and John's truck,' Jenna said.\n", "<p>‘We’ll use Jane’s boat and John’s truck,’ Jenna said.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:70" {
  check_spec_case(
    "\"A paragraph with no closing quote.\n\n\"Second paragraph by same speaker, in fiction.\"\n",
    "<p>“A paragraph with no closing quote.</p>\n<p>“Second paragraph by same speaker, in fiction.”</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:82" {
  check_spec_case("[a]'s b'\n", "<p>[a]’s b’</p>\n", false, false)
}

///|
test "upstream spec: smart.test:91" {
  check_spec_case(
    "\\\"This is not smart.\\\"\nThis isn\\'t either.\n5\\'8\\\"\n", "<p>\"This is not smart.\"\nThis isn't either.\n5'8\"</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:103" {
  check_spec_case("''hi''\n", "<p>‘‘hi’’</p>\n", false, false)
}

///|
test "upstream spec: smart.test:112" {
  check_spec_case("''\n", "<p>’’</p>\n", false, false)
}

///|
test "upstream spec: smart.test:118" {
  check_spec_case("\"\"\n", "<p>““</p>\n", false, false)
}

///|
test "upstream spec: smart.test:127" {
  check_spec_case("{''}hi{''}\n", "<p>‘’hi‘’</p>\n", false, false)
}

///|
test "upstream spec: smart.test:135" {
  check_spec_case(
    "Some dashes:  em---em\nen--en\nem --- em\nen -- en\n2--3\n", "<p>Some dashes:  em—em\nen–en\nem — em\nen – en\n2–3</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:160" {
  check_spec_case(
    "one-\ntwo--\nthree---\nfour----\nfive-----\nsix------\nseven-------\neight--------\nnine---------\nthirteen-------------.\n",
    "<p>one-\ntwo–\nthree—\nfour––\nfive—–\nsix——\nseven—––\neight––––\nnine———\nthirteen———––.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: smart.test:186" {
  check_spec_case(
    "Escaped hyphens: \\-- \\-\\-\\-.\n", "<p>Escaped hyphens: -- ---.</p>\n", false,
    false,
  )
}

///|
test "upstream spec: smart.test:194" {
  check_spec_case(
    "Ellipses...and...and....\n", "<p>Ellipses…and…and….</p>\n", false, false,
  )
}

///|
test "upstream spec: smart.test:203" {
  check_spec_case(
    "No ellipses\\.\\.\\.\n", "<p>No ellipses...</p>\n", false, false,
  )
}

///|
test "upstream spec: smart.test:213" {
  check_spec_case(
    "He said \"hello\"}\n\nLater an unmatched \"quote here.\n", "<p>He said “hello”</p>\n<p>Later an unmatched “quote here.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: spans.test:1" {
  check_spec_case(
    "This is a [test of\n*color*]{.blue}.\n", "<p>This is a <span class=\"blue\">test of\n<strong>color</strong></span>.</p>\n",
    false, false,
  )
}

///|
test "upstream spec: spans.test:9" {
  check_spec_case(
    "not a [span] {#id}.\n", "<p>not a [span] .</p>\n", false, false,
  )
}

///|
test "upstream spec: spans.test:15" {
  check_spec_case(
    "[nested [span]{.blue}]{#ident}\n", "<p><span id=\"ident\">nested <span class=\"blue\">span</span></span></p>\n",
    false, false,
  )
}

///|
test "upstream spec: spans.test:21" {
  check_spec_case(
    "[not a span]{#a<b}\n", "<p>[not a span]{#a&lt;b}</p>\n", false, false,
  )
}

///|
test "upstream spec: spans.test:27" {
  check_spec_case(
    "[*not* a span]{#a<b}\n", "<p>[<strong>not</strong> a span]{#a&lt;b}</p>\n",
    false, false,
  )
}

///|
test "upstream spec: spans.test:33" {
  check_spec_case("[not a span]{#a\n", "<p>[not a span]{#a</p>\n", false, false)
}

///|
test "upstream spec: sourcepos.test:1" {
  check_spec_case(
    " - a\n - b\n", "doc\n  bullet_list (1:2:1-3:0:9) tight=true style=\"-\"\n    list_item (1:2:1-2:0:4)\n      para (1:4:3-2:0:4)\n        str (1:4:3-1:4:3) text=\"a\"\n    list_item (2:2:6-3:0:9)\n      para (2:4:8-3:0:9)\n        str (2:4:8-2:4:8) text=\"b\"\n",
    true, true,
  )
}

///|
test "upstream spec: super_subscript.test:1" {
  check_spec_case("H~2~O\n", "<p>H<sub>2</sub>O</p>\n", false, false)
}

///|
test "upstream spec: super_subscript.test:7" {
  check_spec_case("mc^2^\n", "<p>mc<sup>2</sup></p>\n", false, false)
}

///|
test "upstream spec: super_subscript.test:13" {
  check_spec_case(
    "test^of superscript ~with subscript~^\n", "<p>test<sup>of superscript <sub>with subscript</sub></sup></p>\n",
    false, false,
  )
}

///|
test "upstream spec: super_subscript.test:19" {
  check_spec_case("H{~2 ~}O\n", "<p>H<sub>2 </sub>O</p>\n", false, false)
}

///|
test "upstream spec: tables.test:3" {
  check_spec_case(
    "| a |\n", "<table>\n<tr>\n<td>a</td>\n</tr>\n</table>\n", false, false,
  )
}

///|
test "upstream spec: tables.test:13" {
  check_spec_case(
    "|a|   *b*|\n|*c| d* |\n", "<table>\n<tr>\n<td>a</td>\n<td><strong>b</strong></td>\n</tr>\n<tr>\n<td>*c</td>\n<td>d*</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:29" {
  check_spec_case("| `a |`\n", "<p>| <code>a |</code></p>\n", false, false)
}

///|
test "upstream spec: tables.test:35" {
  check_spec_case(
    "| a | b |\n\n^ With a _caption_\nand another line.\n", "<table>\n<caption>With a <em>caption</em>\nand another line.</caption>\n<tr>\n<td>a</td>\n<td>b</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:54" {
  check_spec_case(
    "|a|b|\n|:-|---:|\n|c|d|\n|cc|dd|\n|-:|:-:|\n|e|f|\n|g|h|\n", "<table>\n<tr>\n<th style=\"text-align: left;\">a</th>\n<th style=\"text-align: right;\">b</th>\n</tr>\n<tr>\n<td style=\"text-align: left;\">c</td>\n<td style=\"text-align: right;\">d</td>\n</tr>\n<tr>\n<th style=\"text-align: right;\">cc</th>\n<th style=\"text-align: center;\">dd</th>\n</tr>\n<tr>\n<td style=\"text-align: right;\">e</td>\n<td style=\"text-align: center;\">f</td>\n</tr>\n<tr>\n<td style=\"text-align: right;\">g</td>\n<td style=\"text-align: center;\">h</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:87" {
  check_spec_case("|--|--|\n", "<table>\n</table>\n", false, false)
}

///|
test "upstream spec: tables.test:94" {
  check_spec_case(
    "|---|---|\n| a | b |\n", "<table>\n<tr>\n<td>a</td>\n<td>b</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:111" {
  check_spec_case(
    "| a | b |\n| --- | --- |\n| c | d |\n", "<table>\n<tr>\n<td>a</td>\n<td>b</td>\n</tr>\n<tr>\n<td>—</td>\n<td>—</td>\n</tr>\n<tr>\n<td>c</td>\n<td>d</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:132" {
  check_spec_case(
    "| a | b |\n|---|---|\n| c | d |\n", "<table>\n<tr>\n<th>a</th>\n<th>b</th>\n</tr>\n<tr>\n<td>c</td>\n<td>d</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:149" {
  check_spec_case(
    "| |\n", "<table>\n<tr>\n<td></td>\n</tr>\n</table>\n", false, false,
  )
}

///|
test "upstream spec: tables.test:159" {
  check_spec_case(
    "| just two \\| `|` | cells in this table |\n", "<table>\n<tr>\n<td>just two | <code>|</code></td>\n<td>cells in this table</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:170" {
  check_spec_case(
    "| a\t| b \t|\n", "<table>\n<tr>\n<td>a</td>\n<td>b</td>\n</tr>\n</table>\n",
    false, false,
  )
}

///|
test "upstream spec: tables.test:181" {
  check_spec_case(
    "| a \\ \t|\n", "<table>\n<tr>\n<td>a &nbsp;</td>\n</tr>\n</table>\n", false,
    false,
  )
}

///|
test "upstream spec: task_lists.test:1" {
  check_spec_case(
    "- [ ] an unchecked task list item\n- [x] checked item\n", "<ul class=\"task-list\">\n<li>\n<input disabled=\"\" type=\"checkbox\"/>\nan unchecked task list item\n</li>\n<li>\n<input disabled=\"\" type=\"checkbox\" checked=\"\"/>\nchecked item\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: task_lists.test:17" {
  check_spec_case(
    "* [ ] an unchecked task list item\n\n  with two paragraphs\n\n* [x] checked item\n",
    "<ul class=\"task-list\">\n<li>\n<input disabled=\"\" type=\"checkbox\"/>\n<p>an unchecked task list item</p>\n<p>with two paragraphs</p>\n</li>\n<li>\n<input disabled=\"\" type=\"checkbox\" checked=\"\"/>\n<p>checked item</p>\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: task_lists.test:38" {
  check_spec_case(
    "- [ ] foo\n+ [ ] bar\n* [ ] baz\n", "<ul class=\"task-list\">\n<li>\n<input disabled=\"\" type=\"checkbox\"/>\nfoo\n</li>\n</ul>\n<ul class=\"task-list\">\n<li>\n<input disabled=\"\" type=\"checkbox\"/>\nbar\n</li>\n</ul>\n<ul class=\"task-list\">\n<li>\n<input disabled=\"\" type=\"checkbox\"/>\nbaz\n</li>\n</ul>\n",
    false, false,
  )
}

///|
test "upstream spec: thematic_breaks.test:1" {
  check_spec_case(
    "hello\n\n- - -\n\nthere\n", "<p>hello</p>\n<hr>\n<p>there</p>\n", false, false,
  )
}

///|
test "upstream spec: thematic_breaks.test:13" {
  check_spec_case(
    "hello\n\n   **   **\n\nthere\n", "<p>hello</p>\n<hr>\n<p>there</p>\n", false,
    false,
  )
}

///|
test "upstream spec: thematic_breaks.test:25" {
  check_spec_case(
    "hello\n\n   *-*-*-*\n\nthere\n", "<p>hello</p>\n<hr>\n<p>there</p>\n", false,
    false,
  )
}

///|
test "upstream spec: thematic_breaks.test:37" {
  check_spec_case(
    "hello\n   *-*-*-*\nthere\n", "<p>hello\n<strong>-</strong>-<strong>-</strong>\nthere</p>\n",
    false, false,
  )
}

///|
test "upstream spec: verbatim.test:1" {
  check_spec_case(
    "Some `code`\n", "<p>Some <code>code</code></p>\n", false, false,
  )
}

///|
test "upstream spec: verbatim.test:7" {
  check_spec_case(
    "Some `code\nwith a line break`\n", "<p>Some <code>code\nwith a line break</code></p>\n",
    false, false,
  )
}

///|
test "upstream spec: verbatim.test:15" {
  check_spec_case(
    "Special characters: `*hi*`\n", "<p>Special characters: <code>*hi*</code></p>\n",
    false, false,
  )
}

///|
test "upstream spec: verbatim.test:21" {
  check_spec_case("*foo`*`\n", "<p>*foo<code>*</code></p>\n", false, false)
}

///|
test "upstream spec: verbatim.test:27" {
  check_spec_case(
    "`````a`a``a```a````a``````a`````\n", "<p><code>a`a``a```a````a``````a</code></p>\n",
    false, false,
  )
}

///|
test "upstream spec: verbatim.test:33" {
  check_spec_case("` ``a`` `\n", "<p><code>``a``</code></p>\n", false, false)
}

///|
test "upstream spec: verbatim.test:42" {
  check_spec_case("`` `foo` ``\n", "<p><code>`foo`</code></p>\n", false, false)
}

///|
test "upstream spec: verbatim.test:50" {
  check_spec_case("` a\nc\n", "<p><code> a\nc</code></p>\n", false, false)
}
