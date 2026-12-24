///|
/// Pixel coordinates from an hOCR bbox, origin at the upper-left.
#derive(Eq, Debug)
pub(all) struct Box {
  x0 : Int32
  y0 : Int32
  x1 : Int32
  y1 : Int32
}

///|
/// Word in document order. Text is returned to the caller in memory, never
/// included in the default privacy-preserving audit summary.
#derive(Eq, Debug)
pub(all) struct Word {
  page : Int32
  line : Int32
  text : String
  bbox : Box?
  confidence : Int32?
}

///|
/// Review a specific word/page/line by position, not recognized text.
#derive(Eq, Debug)
pub(all) struct Finding {
  page : Int32
  line : Int32
  word : Int32
  code : String
}

///|
#derive(Eq, Debug)
pub(all) struct Audit {
  pages : Int32
  lines : Int32
  words : Array[Word]
  findings : Array[Finding]
}

///|
priv struct Frame {
  node : Int32
  page : Int32
  line : Int32
  page_box : Box?
  line_box : Box?
}

///|
/// Split space-separated values using HTML whitespace, avoiding empty tokens.
fn words_of(text : String) -> Array[String] {
  let result : Array[String] = []
  let mut part = StringBuilder()
  let mut len = 0
  for c in text {
    if c == ' ' || c == '\t' || c == '\r' || c == '\n' || c == '\u{000c}' {
      if len > 0 {
        result.push(part.to_string())
        part = StringBuilder()
        len = 0
      }
    } else {
      part.write_char(c)
      len += 1
    }
  }
  if len > 0 {
    result.push(part.to_string())
  }
  result
}

///|
/// hOCR title properties use semicolons except in quoted strings.
fn title_fields(title : String) -> Array[Array[String]] {
  let output : Array[Array[String]] = []
  let mut part = StringBuilder()
  let mut quoted = false
  for c in title {
    if c == '"' {
      quoted = !quoted
      part.write_char(c)
    } else if c == ';' && !quoted {
      let tokens = words_of(part.to_string())
      if !tokens.is_empty() {
        output.push(tokens)
      }
      part = StringBuilder()
    } else {
      part.write_char(c)
    }
  }
  let tokens = words_of(part.to_string())
  if !tokens.is_empty() {
    output.push(tokens)
  }
  output
}

///|
/// Bounded manual decimal parser; no exceptions or integer overflow.
fn decimal(s : String, max : Int32) -> Int32? {
  if s == "" {
    return None
  }
  let mut n = 0
  for c in s {
    if c < '0' || c > '9' {
      return None
    }
    let digit = c.to_int() - '0'.to_int()
    if digit > max || n > (max - digit) / 10 {
      return None
    }
    n = n * 10 + digit
  }
  Some(n)
}

///|
fn read_box(fields : Array[Array[String]]) -> Box? {
  let mut bbox : Box? = None
  let mut seen = false
  for field in fields {
    if field[0] == "bbox" {
      if seen || field.length() != 5 {
        return None
      }
      seen = true
      match
        (
          decimal(field[1], 100000000),
          decimal(field[2], 100000000),
          decimal(field[3], 100000000),
          decimal(field[4], 100000000),
        ) {
        (Some(x0), Some(y0), Some(x1), Some(y1)) =>
          if x1 > x0 && y1 > y0 {
            bbox = Some({ x0, y0, x1, y1, })
          } else {
            return None
          }
        _ => return None
      }
    }
  }
  bbox
}

///|
fn read_confidence(fields : Array[Array[String]]) -> (Bool, Int32?) {
  let mut found = false
  let mut confidence : Int32? = None
  for field in fields {
    if field[0] == "x_wconf" {
      if found || field.length() != 2 {
        return (true, None)
      }
      found = true
      confidence = decimal(field[1], 100)
    }
  }
  (found, confidence)
}

///|
fn inside(inner : Box, outer : Box) -> Bool {
  inner.x0 >= outer.x0 &&
  inner.y0 >= outer.y0 &&
  inner.x1 <= outer.x1 &&
  inner.y1 <= outer.y1
}

///|
fn has_class(classes : Array[String], name : String) -> Bool {
  for c in classes {
    if c == name {
      return true
    }
  }
  false
}

///|
fn finding(page : Int32, line : Int32, word : Int32, code : String) -> Finding {
  { page, line, word, code, }
}

///|
/// Inspect Tesseract-style UTF-8 hOCR HTML without executing markup or fetching
/// resources. Validates page/line/word boxes and word confidence. This is a
/// bounded audit subset, not a claim of exhaustive hOCR 1.2 conformance.
pub fn audit_hocr(
  input : String,
  threshold~ : Int32 = 70,
) -> Result[Audit, String] {
  if threshold < 0 || threshold > 100 {
    return Err("threshold must be in 0..100")
  }
  if input.length() > 2 * 1024 * 1024 {
    return Err("input exceeds 2 Mi UTF-16 code unit limit")
  }
  let doc = @html.parse(input)
  let stack : Array[Frame] = [
    {
      node: doc.document_element,
      page: 0,
      line: 0,
      page_box: None,
      line_box: None,
    },
  ]
  let result : Array[Word] = []
  let issues : Array[Finding] = []
  let mut pages = 0
  let mut lines = 0
  let mut visited = 0
  while stack.pop() is Some(frame) {
    visited += 1
    if visited > 100000 {
      return Err("document exceeds 100000 traversed nodes")
    }
    let classes = words_of(doc.get_attribute(frame.node, "class").unwrap_or(""))
    let title = doc.get_attribute(frame.node, "title").unwrap_or("")
    let mut page = frame.page
    let mut line = frame.line
    let mut page_box = frame.page_box
    let mut line_box = frame.line_box
    if has_class(classes, "ocr_page") {
      pages += 1
      page = pages
      line = 0
      line_box = None
      page_box = read_box(title_fields(title))
      if page_box is None {
        issues.push(finding(page, 0, 0, "invalid-page-box"))
      }
    } else if has_class(classes, "ocr_line") || has_class(classes, "ocrx_line") {
      lines += 1
      line = lines
      line_box = read_box(title_fields(title))
      if page == 0 {
        issues.push(finding(page, line, 0, "line-outside-page"))
      }
      match line_box {
        None => issues.push(finding(page, line, 0, "invalid-line-box"))
        Some(b) =>
          if page_box is Some(p) && !inside(b, p) {
            issues.push(finding(page, line, 0, "line-outside-page-box"))
          }
      }
    } else if has_class(classes, "ocrx_word") || has_class(classes, "ocr_word") {
      let fields = title_fields(title)
      let bbox = read_box(fields)
      let (has_confidence, confidence) = read_confidence(fields)
      let text = doc.get_text_content(frame.node).trim().to_owned()
      result.push({ page, line, text, bbox, confidence, })
      let word = result.length()
      if page == 0 || line == 0 {
        issues.push(finding(page, line, word, "word-outside-layout"))
      }
      if text == "" {
        issues.push(finding(page, line, word, "empty-word"))
      }
      match bbox {
        None => issues.push(finding(page, line, word, "invalid-word-box"))
        Some(b) => {
          if page_box is Some(p) && !inside(b, p) {
            issues.push(finding(page, line, word, "word-outside-page-box"))
          }
          if line_box is Some(l) && !inside(b, l) {
            issues.push(finding(page, line, word, "word-outside-line-box"))
          }
        }
      }
      if has_confidence && confidence is None {
        issues.push(finding(page, line, word, "invalid-confidence"))
      }
      if confidence is Some(score) && score < threshold {
        issues.push(finding(page, line, word, "low-confidence"))
      }
      // Do not traverse inside a word; nested formatting contributes text
      // but does not produce duplicate words.
      continue
    }
    let children = doc.get_children(frame.node)
    for i = children.length() - 1; i >= 0; i = i - 1 {
      stack.push({ node: children[i], page, line, page_box, line_box, })
    }
  }
  if pages == 0 {
    return Err("no hOCR page found")
  }
  Ok({ pages, lines, words: result, findings: issues, })
}

///|
/// A compact report that omits document text, filenames, and HTML attributes.
pub fn privacy_summary(audit : Audit) -> String {
  let sb = StringBuilder()
  sb.write_string(
    "pages=" +
    audit.pages.to_string() +
    " lines=" +
    audit.lines.to_string() +
    " words=" +
    audit.words.length().to_string() +
    " findings=" +
    audit.findings.length().to_string() +
    "\n",
  )
  for f in audit.findings {
    sb.write_string(
      "page=" +
      f.page.to_string() +
      " line=" +
      f.line.to_string() +
      " word=" +
      f.word.to_string() +
      " code=" +
      f.code +
      "\n",
    )
  }
  sb.to_string()
}
