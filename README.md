# Moon hOCR Audit (development prototype)

本地检查 hOCR 格式的 OCR 结果，而不是重新识别图片。面向需要复核扫描件、票据、文档数字化结果和标注数据的开发者。

## Quick start

The CLI currently targets native Linux/macOS/Windows; only Linux native and the library demo were tested locally. Cross-target CLI support is not claimed.

Install MoonBit from <https://www.moonbitlang.com/download/>. Then run:

```bash
moon update
moon check --target native --deny-warn
moon test --target native
moon run --target native cmd/main -- examples/clean.hocr
moon run --target native cmd/main -- examples/review.hocr
```

A clean file produces `pages=1 lines=1 words=2 findings=0`. The review fixture produces two findings (a word bounding box outside its line and low confidence), and exits 1. Malformed or unreadable input exits 2. Running without a file provides a synthetic demonstration. The default confidence threshold is 70; use the library's optional threshold parameter to change it.

## Library API

- `audit_hocr(text, threshold=70)`: returns typed pages, lines, recognized words and findings.
- `privacy_summary(audit)`: reports counts and one-based page, line and word indices without printing the words, filenames or markup.
- `Box`: upper-left and lower-right pixel coordinates.
- `Finding`: an issue code and a location that the calling application can use to review the original in place.

Default reports flag missing, malformed or reversed bounding boxes, line/word boxes outside parent bounds, absent layout ancestors, invalid confidence values and low confidence. The tool does not assume missing confidence is zero. It never changes a source document.

## Scope and limitations

- Supports a subset of hOCR 1.2 commonly produced by Tesseract: `ocr_page`, `ocr_line`, `ocr_word` and `ocrx_word`; the `bbox` and `x_wconf` properties.
- Uses the existing MoonBit HTML parser, not an invented XML parser. Markup is parsed as data; scripts are not executed; external images are not fetched. It preserves DOM order rather than guessing reading order from geometry.
- No full hOCR conformance claim. Rotation, alternative recognitions, arbitrary engine-specific properties, and pixel-level validation against source images are out of scope. Confidence is a review hint, not a guarantee of accuracy.
- A 2 Mi code-unit input limit and 100,000-node traversal limit are conservative guards for this prototype; the CLI checks local file size first. This is not a security sandbox for arbitrary hostile HTML.
- The typed word output contains recognized text; only the default CLI summary omits it. Do not upload confidential OCR data to an external service.
- All included test data is synthetic. The project is licensed under Apache-2.0. Both listed dependencies declare Apache-2.0; dependency source is not bundled in this repository.

## Standards and dependencies

- [hOCR 1.2 specification](https://kba.github.io/hocr-spec/1.2/)
- [Tesseract CLI](https://github.com/tesseract-ocr/tesseract/blob/main/doc/tesseract.1.asc)
- [moonbit-community/html](https://mooncakes.io/docs/moonbit-community/html)
- [moonbitlang/x](https://mooncakes.io/docs/moonbitlang/x)

This is a development prototype; it is not a submitted competition application and has not yet been published to the Mooncakes registry.
