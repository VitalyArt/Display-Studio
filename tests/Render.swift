import SwiftUI

@main struct RenderTests {
  @MainActor static func main() throws {
    _ = NSApplication.shared
    let model = Monitor(previewOnly: true)
    model.current = "demo"
    let r = try call(["op": "read", "device": "demo"], Reply.self)
    model.values = r.values ?? [:]
    model.values.merge([
      "input": 3, "crosshair": 5, "brightness": 46, "pip": 1, "game": 0, "night": 0, "timer": 0,
      "pip-source": 2,
    ]) { _, n in n }
    for f in model.features where !f.labels.isEmpty { precondition(f.choices.count == f.max + 1) }
    func snapshot<V: View>(_ content: V, _ name: String, _ width: CGFloat, _ height: CGFloat) throws
      -> Data
    {
      let view = NSHostingView(
        rootView: content.environmentObject(model).frame(width: width, height: height).background(
          Color(nsColor: .windowBackgroundColor)))
      if name == "light" { view.appearance = NSAppearance(named: .aqua) }
      view.frame = NSRect(x: 0, y: 0, width: width, height: height)
      view.layoutSubtreeIfNeeded()
      let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
      view.cacheDisplay(in: view.bounds, to: bitmap)
      let data = bitmap.representation(using: .png, properties: [:])!
      try data.write(to: URL(fileURLWithPath: "build/" + name + ".png"))
      return data
    }
    for (i, point) in [
      CGPoint(x: 1, y: 2), CGPoint(x: 90, y: 10), CGPoint(x: 1, y: 80), CGPoint(x: 90, y: 90),
    ].enumerated() {
      precondition(SourceScene.nearest(point, in: CGSize(width: 100, height: 100)) == i)
    }
    let pic = try snapshot(
      CompareScene(v: ["temperature": 2, "brightness": 66], original: [:]), "compare", 600, 244)
    let warm = try snapshot(
      CompareScene(v: ["temperature": 0, "brightness": 31], original: [:]), "cool", 600, 244)
    precondition(pic != warm)
    let pip = try snapshot(SourceScene(v: model.values), "pip", 600, 244)
    let pbp = try snapshot(SourceScene(v: model.values.with("pip", 2)), "pbp", 600, 244)
    precondition(pip != pbp)
    for t in [Tab.image, .gaming, .sources] {
      _ = try snapshot(Studio(tab: t), t.id, 640, 660)
    }
    _ = try snapshot(Home(tab: .constant(.home), editor: .constant(nil)), "overview", 700, 780)
    _ = try snapshot(Studio(tab: .image).environment(\.colorScheme, .light), "light", 545, 480)
    _ = try snapshot(MotionDemo(v: model.values.with("scope", 1)), "scope", 590, 220)
    let work = Profile(name: "Работа", values: ["brightness": 46])
    model.profiles = [work]
    model.apply(work)
    let timeout = Date().addingTimeInterval(5)
    while model.busy && Date() < timeout {
      _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
    }
    precondition(model.profileState == .active)
    model.edit("brightness", 70)
    model.edit("crosshair", 2)
    _ = try snapshot(ApplyBar(editor: .constant(nil)), "changes", 520, 80)
    _ = try snapshot(Dashboard(), "draft", 840, 650)
    model.discard()
    model.values["brightness"] = 45
    _ = try snapshot(Home(tab: .constant(.home), editor: .constant(nil)), "changed", 700, 780)
    _ = try snapshot(ApplyPreferences(), "preferences", 440, 200)
    _ = try snapshot(Quick(), "quick", 320, 290)
    print("Preview rendering OK")
  }
}
