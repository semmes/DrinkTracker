// Writes the digit and plus outlines the "Log a drink" control's numbered
// drops are drawn with (ADR-0063's amendment), as source art for
// `scripts/make-drink-symbols.py`.
//
// Run on a Mac, from the repository root:
//
//   swiftc -module-cache-path "$TMPDIR/mc" scripts/export-count-glyphs.swift -o "$TMPDIR/export-count-glyphs"
//   "$TMPDIR/export-count-glyphs"
//
// It reads Inter Display Bold (SIL Open Font License 1.1, the font the App
// Store art already uses, `scripts/app-store-creative/fonts/`) and writes
// `docs/design/control-count/<name>.svg`, one path each, in a 24-unit frame
// where the 0, its overshoot included, is 10 units tall on a baseline at y 20.
// Flat figures such as 1 and 4 come out 9.69 units tall and round ones dip
// 0.16 below the baseline, as type does. The generator
// scales and places them; this script only lifts the outlines, so the
// symbols can be regenerated anywhere Python runs without the font.
//
// SF Pro is not used: its licence, as Apple's Fonts page shows it, covers
// mock-ups of user interfaces and not artwork (ADR-0060).

import CoreGraphics
import CoreText
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let fontURL = root.appendingPathComponent("scripts/app-store-creative/fonts/InterDisplay-Bold.otf")
let outDir = root.appendingPathComponent("docs/design/control-count")

guard
  let descriptors = CTFontManagerCreateFontDescriptorsFromURL(fontURL as CFURL) as? [CTFontDescriptor],
  let descriptor = descriptors.first
else {
  fatalError("Inter Display Bold not found at \(fontURL.path)")
}
let font = CTFontCreateWithFontDescriptor(descriptor, 1000, nil)

/// The figure height every glyph is scaled to, and the baseline it sits on.
let figureHeight = 10.0
let baseline = 20.0

func glyph(for character: Character) -> CGGlyph {
  let utf16 = Array(String(character).utf16)
  var glyphs = [CGGlyph](repeating: 0, count: utf16.count)
  guard CTFontGetGlyphsForCharacters(font, utf16, &glyphs, utf16.count) else {
    fatalError("Inter Display Bold has no glyph for \(character)")
  }
  return glyphs[0]
}

// The scale, from the 0's height with its overshoot: the flat figures are a
// little shorter, which keeps the font's own proportions between them.
let zeroBounds = CTFontCreatePathForGlyph(font, glyph(for: "0"), nil)!.boundingBoxOfPath
let scale = figureHeight / Double(zeroBounds.height)

func number(_ value: Double) -> String {
  var text = String(format: "%.3f", value)
  while text.contains(".") && (text.hasSuffix("0") || text.hasSuffix(".")) { text.removeLast() }
  return text == "-0" ? "0" : text
}

/// Font units to the art frame: scaled, flipped, the baseline at y 20, and
/// the ink's left edge at x 0, so the generator places by ink.
func pathData(for character: Character) -> String {
  let path = CTFontCreatePathForGlyph(font, glyph(for: character), nil)!
  let left = Double(path.boundingBoxOfPath.minX)
  func point(_ p: CGPoint) -> String {
    "\(number((Double(p.x) - left) * scale)) \(number(baseline - Double(p.y) * scale))"
  }
  var parts: [String] = []
  var current = CGPoint.zero
  path.applyWithBlock { element in
    let points = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint:
      parts.append("M\(point(points[0]))")
      current = points[0]
    case .addLineToPoint:
      parts.append("L\(point(points[0]))")
      current = points[0]
    case .addQuadCurveToPoint:
      // The generator reads cubic curves only, so a quadratic is raised to
      // the cubic that draws the same curve.
      let control = points[0], end = points[1]
      let c1 = CGPoint(x: current.x + 2 / 3 * (control.x - current.x), y: current.y + 2 / 3 * (control.y - current.y))
      let c2 = CGPoint(x: end.x + 2 / 3 * (control.x - end.x), y: end.y + 2 / 3 * (control.y - end.y))
      parts.append("C\(point(c1)) \(point(c2)) \(point(end))")
      current = end
    case .addCurveToPoint:
      parts.append("C\(point(points[0])) \(point(points[1])) \(point(points[2]))")
      current = points[2]
    case .closeSubpath:
      parts.append("Z")
    @unknown default:
      fatalError("an outline element this script does not know")
    }
  }
  return parts.joined(separator: " ")
}

let names: [(Character, String)] = (0...9).map { (Character(String($0)), String($0)) } + [("+", "plus")]
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
for (character, name) in names {
  let svg = """
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">
      <!-- \(character) from Inter Display Bold, SIL Open Font License 1.1. Written by scripts/export-count-glyphs.swift. -->
      <path d="\(pathData(for: character))" fill="currentColor"/>
    </svg>

    """
  try svg.write(to: outDir.appendingPathComponent("\(name).svg"), atomically: false, encoding: .utf8)
  print("wrote \(name).svg")
}
