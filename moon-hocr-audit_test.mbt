///|
test "valid text, entities, formatting, DOM order" {
  let sample = "<div class='ocr_page' title='image \"test;page.png\"; bbox 0 0 200 100'><span class='ocr_line' title='bbox 10 10 180 30'><span class='ocrx_word' title='bbox 10 10 40 30; x_wconf 95'><strong>A&amp;B</strong></span> <span class='ocrx_word' title='bbox 50 10 90 30; x_wconf 85'>你好</span></span></div>"
  match @moon-hocr-audit.audit_hocr(sample) {
    Ok(a) => {
      assert_eq(a.pages, 1)
      assert_eq(a.lines, 1)
      assert_eq(a.words.length(), 2)
      assert_eq(a.words[0].text, "A&B")
      assert_eq(a.words[1].text, "你好")
      assert_eq(a.findings.length(), 0)
    }
    Err(e) => fail(e)
  }
}

///|
test "flags low confidence, invalid geometry and excludes text from report" {
  let sample = "<div class='ocr_page' title='bbox 0 0 200 100'><span class='ocr_line' title='bbox 10 10 180 30'><span class='ocrx_word' title='bbox 10 10 210 30; x_wconf 40'>Sensitive-example</span><span class='ocrx_word' title='bbox 90 10 80 20; x_wconf 120'>X</span></span></div>"
  match @moon-hocr-audit.audit_hocr(sample) {
    Ok(a) => {
      assert_eq(a.findings.length(), 5)
      let report = @moon-hocr-audit.privacy_summary(a)
      assert_true(report.contains("low-confidence"))
      assert_true(report.contains("word-outside-page-box"))
      assert_true(report.contains("invalid-word-box"))
      assert_true(report.contains("invalid-confidence"))
      assert_false(report.contains("Sensitive-example"))
    }
    Err(e) => fail(e)
  }
}

///|
test "missing page and invalid threshold" {
  assert_true(@moon-hocr-audit.audit_hocr("<p>plain HTML</p>") is Err(_))
  assert_true(@moon-hocr-audit.audit_hocr("", threshold=101) is Err(_))
}

///|
test "multiple pages and distinct layout contexts" {
  let sample = "<div class='ocr_page' title='bbox 0 0 20 20'><span class='ocr_line' title='bbox 0 0 20 20'><span class='ocrx_word' title='bbox 1 1 9 9'>A</span></span></div><div class='ocr_page' title='bbox 0 0 30 30'><span class='ocr_line' title='bbox 1 1 19 19'><span class='ocrx_word' title='bbox 2 2 5 5; x_wconf 99'>B</span></span></div>"
  match @moon-hocr-audit.audit_hocr(sample) {
    Ok(a) => {
      assert_eq(a.pages, 2)
      assert_eq(a.words[0].page, 1)
      assert_eq(a.words[1].page, 2)
      assert_eq(a.words[0].confidence, None)
      assert_eq(a.findings.length(), 0)
    }
    Err(e) => fail(e)
  }
}

///|
test "malformed integer and repeated bbox are rejected" {
  let sample = "<div class='ocr_page' title='bbox 0 0 999999999999999999 100'><span class='ocr_line' title='bbox 0 0 20 20'><span class='ocrx_word' title='bbox 1 1 9 9; bbox 1 1 8 8; x_wconf 1'>A</span></span></div>"
  match @moon-hocr-audit.audit_hocr(sample) {
    Ok(a) => {
      assert_eq(a.findings.length(), 3)
      assert_eq(a.words[0].bbox, None)
    }
    Err(e) => fail(e)
  }
}
