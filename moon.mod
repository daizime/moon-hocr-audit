// Learn more about moon.mod configuration:
// https://docs.moonbitlang.com/en/latest/toolchain/moon/module.html
//
// To add a dependency, run this command in your terminal:
//   moon add moonbitlang/x
//
// Or manually declare it in `import`, for example:
// import {
//   "moonbitlang/x@0.4.6",
// }

name = "daizime/moon-hocr-audit"

version = "0.1.0"

readme = "README.mbt.md"

repository = "https://github.com/daizime/moon-hocr-audit"

license = "Apache-2.0"

keywords = [ "ocr", "hocr", "document-quality" ]

preferred_target = "native"

description = "Offline word-level hOCR layout and confidence audit with a text-free summary."

import {
  "moonbit-community/html@0.2.5",
  "moonbitlang/x@0.5.9",
}
