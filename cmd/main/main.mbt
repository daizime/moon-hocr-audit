///|
/// Run without arguments for a synthetic demo; with one argument for a
/// local UTF-8 hOCR file. Never print paths or recognized text in reports.
fn main {
  let args = @env.args()
  let sample = "<div class='ocr_page' title='bbox 0 0 400 200'><span class='ocr_line' title='bbox 10 10 100 35'><span class='ocrx_word' title='bbox 10 10 45 30; x_wconf 99'>Hello</span><span class='ocrx_word' title='bbox 48 10 112 30; x_wconf 35'>World</span></span></div>"
  let input = if args.length() == 1 {
    sample
  } else if args.length() == 2 {
    let path = args[1]
    try {
      if @fs.file_size(path) > 8 * 1024 * 1024 {
        println("Input file exceeds 8 MiB")
        @env.exit(2)
      }
      @fs.read_file_to_string(path)
    } catch {
      _ => {
        println("Could not read a UTF-8 hOCR file")
        @env.exit(2)
      }
    }
  } else {
    println("Usage: moon run --target native cmd/main -- FILE.hocr")
    @env.exit(2)
  }
  match @lib.audit_hocr(input) {
    Ok(a) => {
      println(@lib.privacy_summary(a))
      if a.findings.length() > 0 && args.length() == 2 {
        @env.exit(1)
      }
    }
    Err(e) => {
      println(e)
      @env.exit(2)
    }
  }
}
