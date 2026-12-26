import SwiftUI

/// Shared between live hardware controls and the local profile draft.
struct CrosshairGallery: View {
  let selected: Int?
  let color: Int?
  let select: (Int) -> Void
  private var automatic: Bool { color == 2 }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 8) {
        ForEach(1...6, id: \.self) { index in
          let active = selected == index
          Button {
            select(index)
          } label: {
            VStack(spacing: 5) {
              ZStack {
                Color(red: 0.075, green: 0.095, blue: 0.14)
                if automatic {
                  Color(white: 0.86).mask(alignment: .trailing) {
                    GeometryReader { proxy in
                      Rectangle().offset(x: proxy.size.width / 2)
                    }
                  }
                }
                let icon = Reticle(index: index)
                icon.fill(color == 1 ? Color(red: 1, green: 0.2, blue: 0.23) : .white)
                  .frame(width: 40, height: 40)
                if automatic {
                  icon.fill(.black).frame(width: 40, height: 40)
                    .mask(alignment: .trailing) { Rectangle().frame(width: 20) }
                }
              }
              .frame(maxWidth: .infinity).frame(height: 62)
              .clipShape(RoundedRectangle(cornerRadius: 9))
              .overlay {
                RoundedRectangle(cornerRadius: 9)
                  .strokeBorder(active ? Color.accentColor : .clear, lineWidth: 3)
              }
              HStack(spacing: 3) {
                if active { Image(systemName: "checkmark.circle.fill") }
                Text(String(index)).monospacedDigit()
              }
              .font(.caption.bold()).foregroundStyle(active ? Color.accentColor : .secondary)
            }
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(L("Crosshair %@", "\(index)"))
          .accessibilityAddTraits(active ? .isSelected : [])
          .help(L("Choose crosshair %@", "\(index)"))
        }
      }
      if automatic {
        Text(L("Auto · example on dark and light backgrounds."))
          .font(.caption).foregroundStyle(.secondary)
      } else if color == nil {
        Text(L("Unknown color. Showing white for preview."))
          .font(.caption).foregroundStyle(.secondary)
      }
    }.padding(.vertical, 4)
  }
}

/// Vector equivalents of the six MAG reticles on a 40-point grid.
struct Reticle: Shape {
  let index: Int

  func path(in rect: CGRect) -> Path {
    var strokes = Path()
    var dots = Path()
    func line(_ points: CGPoint...) {
      guard let first = points.first else { return }
      strokes.move(to: first)
      for point in points.dropFirst() { strokes.addLine(to: point) }
    }
    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    func dot() { dots.addEllipse(in: CGRect(x: 18.4, y: 18.4, width: 3.2, height: 3.2)) }
    switch index {
    case 1:
      for x: CGFloat in [5, 35] {
        for y: CGFloat in [5, 35] {
          line(p(x + (x == 5 ? 7 : -7), y), p(x, y), p(x, y + (y == 5 ? 7 : -7)))
        }
      }
      line(p(16, 20), p(24, 20))
      line(p(20, 16), p(20, 24))
    case 2, 4:
      dot()
      for x: CGFloat in [-1, 1] {
        if index == 2 {
          line(p(20 + 6 * x, 20), p(20 + 16 * x, 20))
          line(p(20, 20 + 6 * x), p(20, 20 + 16 * x))
        } else {
          for y: CGFloat in [-1, 1] {
            line(p(20 + 6 * x, 20 + 6 * y), p(20 + 15 * x, 20 + 15 * y))
          }
        }
      }
    case 3:
      for x: CGFloat in [-1, 1] {
        line(p(20 + 5 * x, 19), p(20 + 5 * x, 15), p(20 + 15 * x, 15))
        for d: CGFloat in [10, 15] { line(p(20 + d * x, 13), p(20 + d * x, 17)) }
      }
      line(p(17, 19), p(20, 15), p(23, 19))
      line(p(20, 15), p(20, 29))
      line(p(17, 24), p(23, 24))
      line(p(18, 29), p(22, 29))
    case 5:
      dot()
      for angle in stride(from: 0.0, to: 360, by: 90) {
        strokes.move(
          to: p(
            20 + 15 * cos((angle - 21) * Double.pi / 180),
            20 + 15 * sin((angle - 21) * Double.pi / 180)))
        strokes.addArc(
          center: p(20, 20), radius: 15, startAngle: .degrees(angle - 21),
          endAngle: .degrees(angle + 21), clockwise: false)
      }
    case 6:
      dot()
      line(p(17, 10), p(20, 5), p(23, 10))
      line(p(8, 26), p(5, 31), p(11, 31))
      line(p(29, 31), p(35, 31), p(32, 26))
    default: return Path()
    }
    let scale = min(rect.width, rect.height) / 40
    let transform = CGAffineTransform(
      translationX: rect.midX - 20 * scale, y: rect.midY - 20 * scale
    ).scaledBy(x: scale, y: scale)
    dots.addPath(strokes.strokedPath(.init(lineWidth: 2, lineCap: .round, lineJoin: .round)))
    return dots.applying(transform)
  }
}
