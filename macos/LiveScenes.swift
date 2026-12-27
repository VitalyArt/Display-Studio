import SwiftUI

struct MotionDemo: View {
  var v: Settings
  @Environment(\.accessibilityReduceMotion) private var reduced
  @State private var paused = false
  @State private var start = Date()
  @State private var elapsed: TimeInterval = 0
  @State private var focus = UnitPoint.center
  var body: some View {
    GeometryReader { g in
      let size = g.size
      let point = CGPoint(x: size.width * focus.x, y: size.height * focus.y)
      ZStack {
        Picture(v: v)
        if v["scope"] == 1 {
          Picture(v: v).scaleEffect(2.3, anchor: focus).mask(
            Circle().frame(width: 106, height: 106).position(point))
          Circle().stroke(.white.opacity(0.85), lineWidth: 2).frame(width: 106, height: 106)
            .position(point)
        }
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduced || paused)) { clock in
          let t = elapsed + (paused || reduced ? 0 : max(0, clock.date.timeIntervalSince(start)))
          let phase = (t + 1.35).truncatingRemainder(dividingBy: 5) / 5
          let tx = (size.width + 110) * phase - 55
          let ty = size.height * 0.48 + sin(phase * Double.pi * 2) * size.height * 0.14
          Canvas { ctx, _ in
            let trail = v["motion"] == 1 ? 0 : (2 - (v["response"] ?? 1)) * 3 + 1
            var plane = ctx.resolve(Image(systemName: "airplane"))
            plane.shading = .color(.white)
            for i in (0...trail).reversed() {
              var layer = ctx
              layer.opacity = i == 0 ? 1 : 0.24 / Double(i)
              let rect = CGRect(x: tx - 22 - CGFloat(i * 6), y: ty - 22, width: 44, height: 44)
              if v["adaptive-sync"] == 0 && phase > 0.2 && phase < 0.8 {
                var top = layer
                top.clip(to: Path(CGRect(x: 0, y: 0, width: size.width, height: ty)))
                top.draw(plane, in: rect)
                layer.clip(to: Path(CGRect(x: 0, y: ty, width: size.width, height: size.height)))
                layer.draw(plane, in: rect.offsetBy(dx: -9, dy: 0))
              } else {
                layer.draw(plane, in: rect)
              }
            }
          }
          .overlay(alignment: .topTrailing) {
            HStack {
              if v["fps"] == 1 { Text(L("144 Hz · example")).tagOnScreen() }
              if let preset = v["timer"], preset > 0 {
                let seconds = max(0, preset * 60 - Int(t))
                Text(String(format: "%02d:%02d", seconds / 60, seconds % 60)).monospacedDigit()
                  .tagOnScreen()
              }
            }.padding(12)
          }
        }
        Reticle(index: v["crosshair"] ?? 0).fill(v["crosshair-color"] == 1 ? Color.red : .white)
          .frame(width: 44, height: 44)
          .blendMode(v["crosshair-color"] == 2 ? .difference : .normal).shadow(radius: 1)
      }
      .contentShape(Rectangle())
      .onContinuousHover { phase in
        if case .active(let location) = phase, v["scope"] == 1 {
          focus = UnitPoint(x: location.x / size.width, y: location.y / size.height)
        }
      }
      .overlay(alignment: .bottomLeading) {
        HStack {
          if !reduced {
            Button {
              if paused { start = Date() } else { elapsed += Date().timeIntervalSince(start) }
              paused.toggle()
            } label: {
              Label(
                paused ? L("Resume") : L("Pause"), systemImage: paused ? "play.fill" : "pause.fill"
              ).tagOnScreen()
            }.buttonStyle(.plain)
          }
          if v["scope"] == 1 { Text(L("Move the pointer to zoom")).tagOnScreen() }
        }.padding(12)
      }
    }
  }
}

struct SourceScene: View {
  var v: Settings
  var move: ((Int) -> Void)? = nil
  @GestureState private var drag: CGSize = .zero
  static func nearest(_ point: CGPoint, in size: CGSize) -> Int {
    (point.x < size.width / 2 ? 0 : 1) + (point.y < size.height / 2 ? 0 : 2)
  }
  var portNames = ["HDMI 1", "HDMI 2", "DisplayPort", "USB-C"]
  func port(_ key: String) -> String {
    guard let i = v[key], portNames.indices.contains(i) else { return "—" }
    return portNames[i]
  }
  var body: some View {
    GeometryReader { g in
      let pip = v["pip"] ?? 0
      let corner = v["pip-position"] ?? 0
      let fraction = 0.28 + v.n("pip-size") * 0.08
      let half = pip == 2
      let w = g.size.width
      let h = g.size.height
      let secondW = half ? w / 2 : w * fraction
      let secondH = half ? h : h * fraction
      ZStack(alignment: .topLeading) {
        Picture(v: v).frame(width: half ? w / 2 : w, height: h)
          .overlay { Text(port("input")).tagOnScreen() }
        if pip > 0 {
          Picture(v: ["temperature": 0, "brightness": 34]).hueRotation(.degrees(262)).scaleEffect(
            x: -1
          )
          .frame(width: secondW, height: secondH)
          .overlay { Text(port(half ? "pbp-source" : "pip-source")).tagOnScreen() }
          .clipShape(RoundedRectangle(cornerRadius: half ? 0 : 9))
          .overlay(
            RoundedRectangle(cornerRadius: half ? 0 : 9).strokeBorder(
              .white.opacity(0.8), lineWidth: 1)
          )
          .shadow(radius: 5)
          .contentShape(Rectangle())
          .gesture(
            DragGesture(coordinateSpace: .named("screen"))
              .updating($drag) { value, state, _ in state = value.translation }
              .onEnded { d in
                let next = Self.nearest(d.location, in: g.size)
                if next != corner { move?(next) }
              }, including: !half && move != nil ? .all : .none
          )
          .offset(drag)
          .offset(
            x: half ? w / 2 : corner % 2 == 0 ? 12 : w - secondW - 12,
            y: half ? 0 : corner < 2 ? 12 : h - secondH - 12)
        }
      }.frame(width: w, height: h, alignment: .topLeading)
        .coordinateSpace(name: "screen").clipped().animation(.easeInOut(duration: 0.28), value: v)
    }
  }
}
struct MonitorFrame<Content: View>: View {
  var ratio: CGFloat = 3440.0 / 1440
  @ViewBuilder var content: () -> Content
  var body: some View {
    VStack(spacing: 0) {
      content().aspectRatio(ratio, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .padding(6).padding(.bottom, 4).background(
          Color(white: 0.095), in: RoundedRectangle(cornerRadius: 11)
        )
        .overlay(alignment: .bottom) {
          Capsule().fill(.white.opacity(0.75)).frame(width: 16, height: 2).padding(.bottom, 4)
        }
      Rectangle().fill(
        LinearGradient(
          colors: [.gray, .secondary, .gray], startPoint: .leading, endPoint: .trailing)
      ).frame(width: 42, height: 19)
      Capsule().fill(.gray.gradient).frame(width: 127, height: 5)
    }.shadow(color: .black.opacity(0.16), radius: 8, y: 5)
  }
}
