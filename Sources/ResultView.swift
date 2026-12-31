import Cocoa

final class UnitButton: NSButton {
  let item: Conversion.Row
  let first: Bool
  private var hover = false
  private var zone: NSTrackingArea?
  init(item: Conversion.Row, index: Int, width: CGFloat) {
    self.item = item
    self.first = index == 0
    super.init(frame: NSRect(x: 0, y: index * 44, width: Int(width), height: 44))
    isBordered = false
    title = ""
    setAccessibilityLabel("复制 " + item.number + " " + item.unit.name)
    toolTip = "复制 " + item.value
  }
  required init?(coder: NSCoder) { fatalError() }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let old = zone { removeTrackingArea(old) }
    let a = NSTrackingArea(
      rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self, userInfo: nil)
    addTrackingArea(a)
    zone = a
  }
  override func mouseEntered(with event: NSEvent) {
    hover = true
    needsDisplay = true
  }
  override func mouseExited(with event: NSEvent) {
    hover = false
    needsDisplay = true
  }
  override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
  override func draw(_ dirtyRect: NSRect) {
    let lit = hover || isHighlighted
    if lit || first {
      teal.withAlphaComponent(lit ? 0.16 : 0.085).setFill()
      NSBezierPath(roundedRect: bounds.insetBy(dx: 0, dy: 1), xRadius: 9, yRadius: 9).fill()
    }
    let ink: NSColor = first || lit ? teal : .labelColor
    func label(
      _ name: String, _ font: NSFont, _ color: NSColor, _ start: CGFloat, alignRight: Bool = false
    ) -> CGFloat {
      let a = NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: color])
      let x = alignRight ? start - a.size().width : start
      a.draw(at: NSPoint(x: x, y: round((bounds.height - a.size().height) / 2)))
      return x + a.size().width
    }
    let end = label(
      item.number,
      .monospacedDigitSystemFont(ofSize: first ? 21 : 18, weight: first ? .semibold : .medium), ink,
      12)
    _ = label(item.unit.symbol, .systemFont(ofSize: 16, weight: .medium), ink, end + 8)
    _ = label(
      item.unit.name, .systemFont(ofSize: 14), .secondaryLabelColor, bounds.width - 43,
      alignRight: true)
    if let icon = NSImage(systemSymbolName: "doc.on.doc", accessibilityDescription: nil)?
      .withSymbolConfiguration(
        .init(pointSize: 13, weight: .regular).applying(
          .init(paletteColors: [lit ? teal : NSColor.secondaryLabelColor])))
    {
      icon.draw(
        in: NSRect(
          x: bounds.width - 28, y: (44 - icon.size.height) / 2, width: icon.size.width,
          height: icon.size.height), from: .zero, operation: .sourceOver, fraction: 1,
        respectFlipped: true, hints: nil)
    }
  }
}

final class ExampleButton: NSButton {
  let sample: String, category: String, glyph: String
  private var hover = false
  private var zone: NSTrackingArea?
  init(index: Int, info: (String, String, String)) {
    (glyph, category, sample) = info
    super.init(frame: NSRect(x: 12, y: 77 + index * 44, width: 576, height: 44))
    isBordered = false
    title = ""
    setAccessibilityLabel(category + "，试试" + sample)
  }
  required init?(coder: NSCoder) { fatalError() }
  override func updateTrackingAreas() {
    super.updateTrackingAreas()
    if let old = zone { removeTrackingArea(old) }
    let a = NSTrackingArea(
      rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
      owner: self, userInfo: nil)
    addTrackingArea(a)
    zone = a
  }
  override func mouseEntered(with event: NSEvent) {
    hover = true
    needsDisplay = true
  }
  override func mouseExited(with event: NSEvent) {
    hover = false
    needsDisplay = true
  }
  override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
  override func draw(_ dirtyRect: NSRect) {
    let live = hover || isHighlighted
    if live {
      teal.withAlphaComponent(0.12).setFill()
      NSBezierPath(roundedRect: bounds, xRadius: 9, yRadius: 9).fill()
    }
    func icon(_ name: String, _ x: CGFloat, _ color: NSColor) {
      if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(
          .init(pointSize: 15, weight: .medium).applying(.init(paletteColors: [color])))
      {
        image.draw(
          in: NSRect(
            x: x - image.size.width / 2, y: 22 - image.size.height / 2, width: image.size.width,
            height: image.size.height), from: .zero, operation: .sourceOver, fraction: 1,
          respectFlipped: true, hints: nil)
      }
    }
    icon(glyph, 24, teal)
    icon("arrow.up.left", 551, live ? teal : .secondaryLabelColor)
    func label(_ name: String, _ x: CGFloat, _ color: NSColor, _ font: NSFont) {
      let s = NSAttributedString(string: name, attributes: [.font: font, .foregroundColor: color])
      s.draw(at: NSPoint(x: x, y: round(22 - s.size().height / 2)))
    }
    label(category, 51, .labelColor, .systemFont(ofSize: 15, weight: .medium))
    label(sample, 177, live ? teal : .secondaryLabelColor, .systemFont(ofSize: 15))
  }
}
