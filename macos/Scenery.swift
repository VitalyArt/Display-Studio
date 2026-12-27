import SwiftUI

typealias Settings = [String: Int]
extension Dictionary where Key == String, Value == Int {
  func n(_ key: String, _ fallback: Int = 0) -> Double { Double(self[key] ?? fallback) }
  func with(_ key: String, _ value: Int) -> Self { merging([key: value]) { _, new in new } }
}

// Rasterize the shared reference scene once. Filters and overlays stay interactive.
@MainActor enum Landscape {
  static let image: NSImage = {
    let scene = Canvas { c, size in
      var seed: UInt64 = 51
      func random() -> CGFloat {
        seed = seed * 16807 % 2_147_483_647
        return CGFloat(seed) / 2_147_483_647
      }
      func color(_ hex: Int) -> Color {
        Color(
          red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
          blue: Double(hex & 255) / 255)
      }
      func gradient(_ colors: [Int], _ y: CGFloat, _ end: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(
          Gradient(colors: colors.map(color)), startPoint: CGPoint(x: 0, y: y),
          endPoint: CGPoint(x: 0, y: end))
      }
      func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
        Path(CGRect(x: x, y: y, width: w, height: h))
      }
      c.fill(
        rect(0, 0, 1440, 600), with: gradient([0x142859, 0x7363bc, 0xf0989a, 0xffda97], 0, 370))
      for _ in 0..<210 {
        c.fill(
          rect(random() * 1440, random() * 180, 1.7, 1.7),
          with: .color(.white.opacity(random() * 0.8)))
      }
      c.fill(
        rect(600, 0, 680, 400),
        with: .radialGradient(
          Gradient(colors: [color(0xffbc57).opacity(0.76), .clear]),
          center: CGPoint(x: 930, y: 225), startRadius: 42, endRadius: 265))
      c.fill(
        Path(ellipseIn: CGRect(x: 876, y: 171, width: 108, height: 108)),
        with: .color(color(0xffefc7)))
      for i in 0..<40 {
        let x = random() * 1300
        let y = 190 + random() * 140
        c.fill(
          Path(ellipseIn: CGRect(x: x, y: y, width: random() * 260, height: CGFloat(i % 4) + 1)),
          with: .color(.white.opacity(0.1)))
      }
      func hill(_ base: CGFloat, _ depth: CGFloat, _ hex: Int, _ trees: CGFloat) {
        var ridge = Path()
        ridge.move(to: .init(x: 0, y: 610))
        for x in stride(from: CGFloat(0), through: 1440, by: 3) {
          let wave: CGFloat =
            0.64 + 0.22 * sin(x / 87 + base) + 0.09 * sin(x / 30) + 0.045 * cos(x / 9)
          let y = base - depth * (wave + random() * 0.04) * min(1, abs(x - 925) / 600 + 0.11)
          ridge.addLine(to: .init(x: x, y: y))
          if trees > 0 {
            let h = (0.3 + random()) * trees
            ridge.addLine(to: .init(x: x + 2, y: y - h))
            ridge.addLine(to: .init(x: x + 5, y: y + 2))
          }
        }
        ridge.addLine(to: .init(x: 1440, y: 610))
        ridge.closeSubpath()
        c.fill(ridge, with: .color(color(hex)))
      }
      hill(364, 275, 0x986687, 0)
      hill(388, 225, 0x57477e, 0)
      hill(407, 164, 0x333967, 12)
      c.fill(
        rect(0, 388, 1440, 212), with: gradient([0xffb581, 0xab7aa8, 0x4b6498, 0x243967], 388, 600))
      for i in 0..<1500 {
        let y = random() * 210
        c.fill(
          rect(random() * 1440, 389 + y, random() * 57, 1.6), with: .color(.white.opacity(0.15)))
        if i % 4 == 0 {
          c.fill(
            rect(932 + (random() - 0.5) * (70 + y * 0.85), 390 + y, random() * 29, 2),
            with: .color(color(0xffe89b).opacity(0.47)))
        }
      }
      hill(588, 284, 0x222b55, 24)
      hill(701, 330, 0x101a35, 70)
    }.frame(width: 1440, height: 600)
    let renderer = ImageRenderer(content: scene)
    renderer.scale = 1
    return renderer.nsImage ?? NSImage(size: NSSize(width: 1440, height: 600))
  }()
}

struct Picture: View {
  var v: Settings
  var body: some View {
    let warmth = v["temperature"] ?? 1
    let night = v.n("night") * 0.047
    let mode = min(4, max(0, v["game"] ?? 0))
    let tint: Color = warmth == 0 ? .blue : warmth == 2 ? .orange : .clear
    let rgb = Color(
      red: 0.35 + v.n("red", 50) * 0.013, green: 0.35 + v.n("green", 50) * 0.013,
      blue: 0.35 + v.n("blue", 50) * 0.013)
    GeometryReader { geo in
      Image(nsImage: Landscape.image).resizable().scaledToFill()
        .frame(width: geo.size.width, height: geo.size.height).clipped()
    }
    .blur(radius: max(0, 3 - v.n("sharpness", 3)) * 0.53)
    .colorMultiply(rgb)
    .overlay(tint.opacity(0.23))
    .overlay([Color.clear, .blue, .red, .green, .purple][mode].opacity(0.15))
    .overlay(Color.black.opacity(max(0, 50 - v.n("brightness", 50)) / 160))
    .overlay(Color.orange.opacity(v.n("eye") * 0.26))
    .saturation([1.0, 0.76, 1.55, 1.2, 1.35][mode] + v.n("ai-vision") * 0.34)
    .contrast(
      0.45 + v.n("contrast", 50) * 0.011 + v.n("hdcr") * 0.29 + max(0, v.n("sharpness", 3) - 3)
        * 0.075
    )
    .brightness((v.n("brightness", 50) - 50) / 170 + night + (mode == 1 ? 0.09 : 0))
    .clipped()
  }
}
extension View {
  func tagOnScreen() -> some View {
    self.font(.caption.weight(.medium)).foregroundStyle(.white).padding(.horizontal, 9).padding(
      .vertical, 5
    ).background(.black.opacity(0.55), in: Capsule())
  }
  func surface(_ padding: CGFloat = 16) -> some View {
    self.padding(padding).frame(maxWidth: .infinity, alignment: .leading)
      .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
      .overlay(RoundedRectangle(cornerRadius: 16).stroke(.primary.opacity(0.07)))
  }
}
struct CompareScene: View {
  var v: Settings
  var original: Settings
  var modelName = "Display Studio"
  @State private var divider = 0.42
  @State private var loupe = false
  var body: some View {
    GeometryReader { g in
      let x = g.size.width * divider
      ZStack {
        Picture(v: v).scaleEffect(loupe ? 2 : 1)
        Picture(v: original).scaleEffect(loupe ? 2 : 1).mask(alignment: .leading) {
          Rectangle().frame(width: x)
        }
        HStack {
          Text(L("Before")).tagOnScreen()
          Spacer()
          Text(L("After")).tagOnScreen()
        }.padding(12).frame(maxHeight: .infinity, alignment: .top)
        if v["info"] == 1 {
          Text(modelName).font(.caption.bold()).foregroundStyle(.white).padding(10).background(
            .black.opacity(0.9 - v.n("osd-opacity") * 0.12), in: RoundedRectangle(cornerRadius: 8)
          ).padding().frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        }
        Rectangle().fill(.white).frame(width: 2).overlay {
          Image(systemName: "arrow.left.and.right").font(.caption.bold()).foregroundStyle(.black)
            .frame(width: 30, height: 30).background(.white, in: Circle()).shadow(radius: 5)
        }.position(x: x, y: g.size.height / 2)
      }.contentShape(Rectangle()).gesture(
        DragGesture(minimumDistance: 0).onChanged { d in
          divider = max(0.04, min(0.96, d.location.x / g.size.width))
        }
      )
      .accessibilityElement().accessibilityLabel(L("Before and after")).accessibilityValue(
        L("%@ percent", "\(Int(divider*100))")
      ).accessibilityAdjustableAction { d in
        divider = min(0.96, max(0.04, divider + (d == .increment ? 0.1 : -0.1)))
      }
      .overlay(alignment: .bottomLeading) {
        Button {
          withAnimation { loupe.toggle() }
        } label: {
          Label(loupe ? "1×" : "2×", systemImage: "magnifyingglass").tagOnScreen()
        }.buttonStyle(.plain).padding(10)
      }
    }
  }
}
