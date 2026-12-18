import AppKit

for (name, size) in [
  (16, 1), (16, 2), (32, 1), (32, 2), (128, 1), (128, 2), (256, 1), (256, 2), (512, 1), (512, 2),
] {
  let w = name * size
  let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: w, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
  let scale = CGFloat(w) / 1024
  NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
  let shape = NSBezierPath(
    roundedRect: NSRect(x: 74, y: 74, width: 876, height: 876), xRadius: 201, yRadius: 201)
  NSGradient(
    starting: NSColor(red: 0.29, green: 0.08, blue: 0.27, alpha: 1),
    ending: NSColor(red: 0.86, green: 0.19, blue: 0.36, alpha: 1))!.draw(in: shape, angle: 76)
  let glass = NSBezierPath()
  glass.move(to: NSPoint(x: 322, y: 771))
  glass.line(to: NSPoint(x: 702, y: 771))
  glass.curve(
    to: NSPoint(x: 512, y: 403), controlPoint1: NSPoint(x: 736, y: 557),
    controlPoint2: NSPoint(x: 727, y: 403))
  glass.curve(
    to: NSPoint(x: 322, y: 771), controlPoint1: NSPoint(x: 297, y: 403),
    controlPoint2: NSPoint(x: 288, y: 557))
  glass.close()
  glass.move(to: NSPoint(x: 512, y: 400))
  glass.line(to: NSPoint(x: 512, y: 247))
  glass.move(to: NSPoint(x: 390, y: 242))
  glass.line(to: NSPoint(x: 634, y: 242))
  glass.lineWidth = 49
  glass.lineCapStyle = .round
  glass.lineJoinStyle = .round
  NSColor.white.setStroke()
  glass.stroke()
  let plus = NSBezierPath()
  plus.move(to: NSPoint(x: 432, y: 592))
  plus.line(to: NSPoint(x: 592, y: 592))
  plus.move(to: NSPoint(x: 512, y: 512))
  plus.line(to: NSPoint(x: 512, y: 672))
  plus.lineCapStyle = .round
  plus.lineWidth = 55
  NSColor(red: 1, green: 0.82, blue: 0.51, alpha: 1).setStroke()
  plus.stroke()
  NSGraphicsContext.restoreGraphicsState()
  try bitmap.representation(using: .png, properties: [:])!.write(
    to: URL(
      fileURLWithPath: "Glass.iconset/icon_\(name)x\(name)" + (size == 2 ? "@2x" : "") + ".png"))
}
