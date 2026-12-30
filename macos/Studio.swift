import SwiftUI

extension Feature {
  var choices: [String] {
    let labelsRU = [
      "temperature": [L("Cool"), L("Normal"), L("Warm"), L("Custom.137")],
      "response": [L("Normal.92"), L("Fast"), L("Fastest")], "eye": [L("Off"), L("On")],
      "pip": [L("Single"), "PIP", "PBP"], "pip-position": ["↖", "↗", "↙", "↘"],
      "pip-size": [L("Small"), L("Medium.155"), L("Large")],
      "night": [L("Off"), L("Weak"), L("Medium"), L("Strong"), "AI"],
      "game": [L("Custom"), "FPS", L("Racing"), "RTS", "RPG"],
    ]
    return labelsRU[id]
      ?? labels.map { ["Off": L("Off"), "On": L("On"), "Auto": L("Auto")][$0] ?? L($0) }
  }
  var hint: String? {
    [
      "response": L("Compare the trail behind the plane."),
      "motion": L("Reduces motion blur. May restrict brightness and response time."),
      "adaptive-sync":
        L("Matches refreshes to game frames. The preview illustrates reduced tearing."),
      "night": L("Brightens dark areas."),
      "hdcr": L("Adjusts scene contrast automatically."),
      "scope": L("Enlarges part of the picture. Move the pointer over the scene to try it."),
      "eye": L("Reduces blue light."),
      "ai-vision": L("Adjusts colors and shadow detail."),
      "pip": L("PIP places a second window in a corner. PBP splits the display."),
      "kvm": L("Select a USB connection for your keyboard and mouse. This Mac may lose access."),
      "input": L("Changes video source. You may lose the picture from this Mac."),
      "timer": L("Monitor timer preset. The countdown is illustrative."),
      "info": L("Show input information on the display."),
      "osd-opacity": L("Adjusts monitor menu opacity. Enable Information to preview it."),
    ][id]
  }
  var glyph: String {
    [
      "volume": "speaker.wave.2", "brightness": "sun.max", "contrast": "circle.lefthalf.filled",
      "sharpness": "triangle", "red": "circle.fill", "green": "circle.fill", "blue": "circle.fill",
      "eye": "eye", "timer": "timer", "motion": "wind", "night": "moon.stars", "fps": "speedometer",
      "scope": "scope", "hdcr": "sun.max", "ai-vision": "sparkles",
      "adaptive-sync": "arrow.triangle.2.circlepath", "kvm": "keyboard", "input": "cable.connector",
      "response": "hare", "info": "info.circle", "temperature": "thermometer.medium",
      "game": "gamecontroller", "pip": "rectangle.on.rectangle", "crosshair-color": "paintpalette",
    ][id] ?? "slider.horizontal.3"
  }
}

struct StudioRow: View {
  @EnvironmentObject var m: Monitor
  @Binding var draft: Settings
  let f: Feature
  var id: String { f.id }
  var tint: Color { ["red": Color.red, "green": .green, "blue": .blue][id] ?? .accentColor }
  func send(_ value: Int) { m.edit(id, value) }
  var body: some View {
    let value = draft[id] ?? m.preview[id]
    let blocked = m.preview["motion"] == 1 && ["response", "brightness"].contains(id)
    VStack(alignment: .leading, spacing: 8) {
      HStack {
        Image(systemName: f.glyph).foregroundStyle(tint).frame(width: 20)
        Text(f.title).fontWeight(.medium)
        EditMark(key: id)
        Spacer()
        if let value {
          if f.labels.isEmpty {
            Text(String(value) + (f.max == 100 ? "%" : "")).monospacedDigit().fontWeight(.semibold)
              .contentTransition(.numericText())
          } else if f.max == 1 && id != "pbp-layout" {
            Toggle(f.title, isOn: Binding(get: { value == 1 }, set: { send($0 ? 1 : 0) }))
              .toggleStyle(.switch).labelsHidden().disabled(m.busy)
          }
        } else {
          Text(L("Unavailable")).font(.caption).foregroundStyle(.secondary)
        }
      }
      if let value {
        if f.labels.isEmpty {
          Slider(
            value: Binding(get: { Double(value) }, set: { draft[id] = Int($0.rounded()) }),
            in: 0...Double(f.max), step: 1,
            onEditingChanged: { active in
              if !active, let n = draft.removeValue(forKey: id) { send(n) }
            }
          ).tint(tint).accessibilityLabel(f.title).disabled(m.busy || blocked)
        } else if f.max > 1 || id == "pbp-layout" {
          HStack(spacing: 5) {
            ForEach(f.choices.indices, id: \.self) { i in
              Button {
                send(i)
              } label: {
                VStack(spacing: 6) {
                  if id == "temperature" || id == "game" {
                    Picture(v: m.preview.with(id, i)).frame(height: 43).clipShape(
                      RoundedRectangle(cornerRadius: 6))
                  }
                  if id == "pip" {
                    Image(systemName: ["rectangle", "pip", "rectangle.split.2x1"][i]).font(.title2)
                  }
                  if id == "input" || id == "kvm" {
                    Image(systemName: id == "input" ? "display" : "keyboard").font(.title3)
                  }
                  Text(f.choices[i]).font(.callout).lineLimit(1).minimumScaleFactor(0.75)
                }.padding(6).frame(maxWidth: .infinity)
                  .foregroundStyle(value == i ? Color.accentColor : Color.primary)
                  .background(
                    value == i ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.045),
                    in: RoundedRectangle(cornerRadius: 9)
                  )
                  .overlay(
                    RoundedRectangle(cornerRadius: 9).stroke(
                      value == i ? Color.accentColor : Color.clear)
                  )
                  .contentShape(Rectangle())
              }.buttonStyle(.plain).accessibilityAddTraits(i == value ? .isSelected : []).disabled(
                m.busy || blocked)
            }
          }
        }
        if blocked {
          Button(L("Turn off motion blur reduction to change")) { m.edit("motion", 0) }
            .buttonStyle(.link).font(.caption).disabled(m.busy)
        } else if let hint = f.hint {
          Text(hint).font(.caption).foregroundStyle(.secondary).fixedSize(
            horizontal: false, vertical: true)
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct Studio: View {
  @EnvironmentObject var m: Monitor
  var tab: Tab
  @State private var draft: Settings = [:]
  @State private var original: Settings = [:]
  var live: Settings { m.preview.merging(draft) { _, b in b } }
  @ViewBuilder func rows(_ candidates: [String]) -> some View {
    let keys = candidates.filter { m.values[$0] != nil }
    if !keys.isEmpty {
      VStack(spacing: 14) {
        ForEach(keys, id: \.self) { key in
          if let f = m.features.first(where: { $0.id == key }) {
            if key != keys.first { Divider() }
            StudioRow(draft: $draft, f: f)
          }
        }
      }.surface()
    }
  }
  var body: some View {
    GeometryReader { g in
      let h = min(244, max(140, g.size.height * 0.37))
      VStack(spacing: 0) {
        VStack(spacing: 9) {
          HStack {
            Text(
              tab == .image
                ? L("Comparison") : tab == .gaming ? L("Game preview") : L("Display layout")
            )
            .font(.headline)
            Spacer()
            if tab == .image && m.autoApply {
              Button(L("Refresh Before")) { original = m.values }.buttonStyle(.link).disabled(
                m.busy)
            }
            if tab == .sources && live["pip"] == 1 && live["pip-position"] != nil {
              Text(L("Drag the window to a corner")).font(.caption)
            }
            Text(L("Simulation")).font(.caption).foregroundStyle(.secondary)
          }
          Group {
            if tab == .image {
              CompareScene(
                v: live, original: m.autoApply ? original : m.values, modelName: m.deviceName)
            } else if tab == .gaming {
              MotionDemo(v: live)
            } else {
              SourceScene(
                v: live,
                move: m.preview["pip-position"] != nil && !m.busy
                  ? { n in m.edit("pip-position", n) } : nil)
            }
          }.frame(height: h).clipShape(RoundedRectangle(cornerRadius: 15))
          if tab == .sources && live["kvm"] != nil {
            HStack {
              Label(L("Keyboard"), systemImage: "keyboard")
              Image(systemName: "plus")
              Label(L("Mouse"), systemImage: "computermouse")
              Image(systemName: "arrow.right")
              Text(m.display("kvm")).bold()
            }.foregroundStyle(.secondary)
          }
        }.padding(.horizontal, 20).padding(.vertical, 12)
        ScrollView {
          VStack(spacing: 14) {
            if tab == .image {
              HStack(alignment: .top) {
                rows(["brightness"])
                rows(["contrast"])
              }
              rows(["temperature", "eye"])
              rows(["sharpness", "red", "green", "blue"])
              rows(["info", "osd-opacity"])
            } else if tab == .gaming {
              if live["crosshair"] != nil {
                VStack(spacing: 12) {
                  HStack {
                    Text(L("On-screen crosshair")).font(.headline)
                    EditMark(key: "crosshair")
                    Spacer()
                    Button(L("Off")) { m.edit("crosshair", 0) }.disabled(
                      m.busy || (m.preview["crosshair"] ?? 0) == 0)
                  }
                  CrosshairGallery(
                    selected: m.preview["crosshair"], color: m.preview["crosshair-color"]
                  ) { m.edit("crosshair", $0) }.disabled(m.busy || m.preview["crosshair"] == nil)
                  if let f = m.features.first(where: { $0.id == "crosshair-color" }) {
                    StudioRow(draft: $draft, f: f)
                  }
                }.surface()
              }
              rows(["game", "response", "motion", "adaptive-sync"])
              rows(["night", "hdcr", "ai-vision"])
              rows(["scope", "fps", "timer"])
            } else {
              rows(["pip"])
              if live["pip"] == 1 { rows(["pip-source", "pip-size", "pip-position"]) }
              if live["pip"] == 2 { rows(["pbp-layout", "pbp-source"]) }
              rows(["input", "kvm", "volume"])
            }
          }.padding(.horizontal, 20).padding(.bottom, 24)
        }
      }
    }.onAppear { original = m.values }
      .onChange(of: m.values) { _, new in if original.isEmpty { original = new } }
  }
}
extension Monitor {
  func display(_ key: String) -> String {
    guard let f = features.first(where: { $0.id == key }), let n = preview[key] else { return "—" }
    return f.choices.indices.contains(n) ? f.choices[n] : String(n)
  }
}
