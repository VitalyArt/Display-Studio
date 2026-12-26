import AppKit

func color(_ n: Int) -> NSColor {
  NSColor(
    srgbRed: CGFloat(n >> 16) / 255, green: CGFloat((n >> 8) & 255) / 255,
    blue: CGFloat(n & 255) / 255, alpha: 1)
}
func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ r: Int) -> NSBezierPath {
  NSBezierPath(
    roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: CGFloat(r), yRadius: CGFloat(r))
}
func grad(_ p: NSBezierPath, _ colors: [Int], _ angle: CGFloat = 90) {
  NSGradient(colors: colors.map(color))!.draw(in: p, angle: angle)
}
func glass() {
  let tile = rect(90, 90, 844, 844, 192)
  func shine(_ p: NSBezierPath, _ a: CGFloat, _ w: CGFloat) {
    NSColor.white.withAlphaComponent(a).setStroke()
    p.lineWidth = w
    p.stroke()
  }
  func glow(_ x: Int, _ y: Int, _ r: CGFloat, _ c: Int) {
    NSGradient(starting: color(c), ending: color(c).withAlphaComponent(0))!.draw(
      fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: r,
      options: [])
  }
  grad(tile, [0xe3abff, 0x63419a, 0x281557, 0x7a5fe3, 0xffecff], 60)
  NSGraphicsContext.saveGraphicsState()
  tile.addClip()
  glow(770, 305, 470, 0xff887d)
  glow(230, 210, 440, 0x535bff)
  glow(360, 765, 540, 0xc575f7)
  let inner = rect(105, 105, 814, 814, 179)
  NSGradient(colors: [
    NSColor.white.withAlphaComponent(0.54), .clear, .clear, NSColor.white.withAlphaComponent(0.46),
  ])!.draw(in: inner, angle: 115)
  shine(inner, 0.24, 3)
  NSGraphicsContext.restoreGraphicsState()
  shine(tile, 0.75, 5)
  let silver = [0xfffaff, 0x9581db, 0xe4d5ff, 0xffffff, 0xb695ef]
  grad(rect(456, 265, 112, 130, 14), silver, 0)
  grad(rect(341, 247, 342, 39, 20), silver, 88)
  shine(rect(341, 247, 342, 39, 20), 0.75, 3)
  let frame = rect(157, 342, 710, 420, 68)
  NSGraphicsContext.saveGraphicsState()
  let shadow = NSShadow()
  shadow.shadowColor = color(0x250a53).withAlphaComponent(0.65)
  shadow.shadowOffset = NSSize(width: 0, height: -16)
  shadow.shadowBlurRadius = 30
  shadow.set()
  grad(frame, silver, 117)
  NSGraphicsContext.restoreGraphicsState()
  shine(frame, 0.96, 5)
  let screen = rect(181, 366, 662, 372, 47)
  grad(screen, [0xe44776, 0xffab66, 0xff7585, 0xa242b5, 0x371880])
  NSGraphicsContext.saveGraphicsState()
  screen.addClip()
  glow(576, 515, 228, 0xffce75)
  grad(rect(504, 444, 154, 154, 77), [0xffda91, 0xffffee])
  for (j, pts) in [
    [(150, 450), (367, 611), (579, 466), (815, 589), (870, 543)],
    [(150, 554), (430, 419), (676, 525), (870, 445)],
    [(150, 400), (325, 451), (508, 406), (870, 534)],
  ].enumerated() {
    let p = NSBezierPath()
    p.move(to: NSPoint(x: 150, y: 325))
    for (x, y) in pts { p.line(to: NSPoint(x: x, y: y)) }
    p.line(to: NSPoint(x: 870, y: 325))
    p.close()
    grad(p, [[0x482291, 0xff77aa], [0x241970, 0x984adb], [0x151348, 0x6136b3]][j], 70)
    shine(p, 0.38, 3)
  }
  let shinePath = NSBezierPath()
  shinePath.move(to: NSPoint(x: 160, y: 480))
  shinePath.curve(
    to: NSPoint(x: 860, y: 712), controlPoint1: NSPoint(x: 390, y: 670),
    controlPoint2: NSPoint(x: 700, y: 532))
  shinePath.line(to: NSPoint(x: 860, y: 780))
  shinePath.line(to: NSPoint(x: 160, y: 780))
  shinePath.close()
  NSGradient(starting: NSColor.white.withAlphaComponent(0.33), ending: .clear)!.draw(
    in: shinePath, angle: 10)
  NSGraphicsContext.restoreGraphicsState()
  shine(screen, 0.65, 4)
}

let dir = URL(fileURLWithPath: "build/Display.iconset")
try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = base * scale
    let image = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
    let transform = NSAffineTransform()
    transform.scale(by: CGFloat(n) / 1024)
    transform.concat()
    glass()
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    try image.representation(using: .png, properties: [:])!.write(
      to: dir.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
  }
}
