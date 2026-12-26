import SwiftUI

extension Monitor.ProfileState {
  var symbol: String {
    switch self {
    case .none: return "person.crop.circle"
    case .active: return "checkmark.circle.fill"
    case .changed: return "pencil.circle.fill"
    case .unknown: return "questionmark.circle"
    }
  }
  var tint: Color {
    switch self {
    case .none: return .secondary
    case .active: return .green
    case .changed, .unknown: return .orange
    }
  }
}

struct Home: View {
  @EnvironmentObject var m: Monitor
  @Binding var tab: Tab?
  @Binding var editor: Profile?
  @State private var draft: Settings = [:]
  var live: Settings { m.preview.merging(draft) { _, new in new } }
  var displayMode: String {
    guard !m.current.isEmpty else { return L("Waiting for a display") }
    if m.current == "demo" { return L("3440 × 1440  ·  144 Hz  ·  Demo") }
    if m.current.hasPrefix("ddc:") { return "DDC/CI" }
    let found = NSScreen.screens.filter {
      $0.localizedName.uppercased().replacingOccurrences(of: " ", with: "").contains("MAG401QR")
    }
    guard found.count == 1,
      let id = found[0].deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
      let mode = CGDisplayCopyDisplayMode(id.uint32Value)
    else { return m.display("input") }
    return "\(mode.pixelWidth) × \(mode.pixelHeight)"
      + (mode.refreshRate > 0 ? L("  ·  %@ Hz", "\(Int(mode.refreshRate.rounded()))") : "")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(spacing: 14) {
        MonitorFrame { Picture(v: live) }.frame(maxWidth: 490)
        VStack(spacing: 5) {
          Text(m.deviceName).font(.title2.bold())
          Text(displayMode).foregroundStyle(.secondary).monospacedDigit()
        }
        if m.current.isEmpty {
          Text(L("Connect a display or explore the demo."))
            .multilineTextAlignment(.center).foregroundStyle(.secondary)
          HStack {
            Button(L("Find display")) { m.scan() }
            Button(L("Open demo")) { m.selectDevice("demo") }.buttonStyle(.borderedProminent)
          }.disabled(m.busy)
        } else {
          HStack(spacing: 6) {
            Image(systemName: m.profileState.symbol).foregroundStyle(m.profileState.tint)
            if let p = m.activeProfile {
              Text(p.name).fontWeight(.semibold).lineLimit(1)
            }
            Text(L(m.profileState.rawValue)).fixedSize()
            if m.draftChangesProfile {
              Text(L("· Unsaved changes")).foregroundStyle(.orange)
            }
          }.font(.callout).padding(.horizontal, 12).padding(.vertical, 6)
            .background(.regularMaterial, in: Capsule()).padding(.horizontal)
          HStack(spacing: 15) {
            Label(m.display("input"), systemImage: "cable.connector")
            if !m.current.hasPrefix("ddc:") {
              Text("KVM · " + m.display("kvm"))
              Text("Adaptive Sync · " + m.display("adaptive-sync"))
            }
          }.font(.callout)
        }
      }.padding(.vertical, 17).frame(maxWidth: .infinity)
        .background(
          LinearGradient(
            colors: [.indigo.opacity(0.21), .purple.opacity(0.09), .orange.opacity(0.05)],
            startPoint: .topLeading, endPoint: .bottomTrailing),
          in: RoundedRectangle(cornerRadius: 22))
      if !m.current.isEmpty {
        HStack(alignment: .top) {
          ForEach(["brightness", "volume"], id: \.self) { key in
            if let f = m.features.first(where: { $0.id == key }) {
              StudioRow(draft: $draft, f: f).surface()
            }
          }
        }
      }
      HStack {
        Text(L("Profiles")).font(.title3.bold())
        Spacer()
        Button(L("All profiles")) { tab = .profiles }.buttonStyle(.link)
      }
      ProfileShelf(editor: $editor, compact: true)
    }
  }
}

struct ProfileShelf: View {
  @EnvironmentObject var m: Monitor
  @Binding var editor: Profile?
  var compact = false
  @State private var removal: Profile?
  let samples = [
    Profile(name: L("Work"), values: ["brightness": 65, "contrast": 52, "temperature": 1]),
    Profile(
      name: L("Gaming"), values: ["brightness": 85, "contrast": 70, "temperature": 0, "game": 1]),
    Profile(name: L("Evening"), values: ["brightness": 27, "eye": 1, "temperature": 2]),
  ]
  var body: some View {
    let examples = m.profiles.isEmpty
    let items = examples ? samples : Array(m.profiles.prefix(compact ? 3 : m.profiles.count))
    VStack(alignment: .leading, spacing: 12) {
      if examples {
        Text(L("Templates · choose one to customize and save")).foregroundStyle(
          .secondary)
      }
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14
      ) {
        ForEach(Array(items.enumerated()), id: \.offset) { i, p in
          VStack(alignment: .leading, spacing: 10) {
            Button {
              editor =
                examples
                ? Profile(name: p.name, values: p.values.filter { m.values[$0.key] != nil }) : p
            } label: {
              Picture(v: m.values.merging(p.values) { _, n in n }).frame(height: 85)
                .overlay {
                  Reticle(index: p.values["crosshair"] ?? 0).fill(
                    p.values["crosshair-color"] == 1 ? Color.red : .white
                  ).frame(width: 24, height: 24)
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }.buttonStyle(.plain).help(L("Configure profile"))
            HStack {
              if m.activeProfile?.id == p.id {
                Image(systemName: m.profileState.symbol).foregroundStyle(m.profileState.tint)
                  .help(L(m.profileState.rawValue))
              }
              Text(p.name).font(.headline).lineLimit(1)
              Spacer()
              if !examples && i < 9 {
                Text(m.keySlots.contains(i) ? "⌥⌘\(i+1)" : L("Busy")).font(.caption)
                  .foregroundStyle(
                    .secondary)
              }
            }
            Text(
              m.features.filter { p.values[$0.id] != nil }.map { $0.title }.joined(separator: " · ")
            ).lineLimit(2, reservesSpace: true).font(.caption).foregroundStyle(.secondary)
            if examples {
              Button(L("Customize")) {
                editor =
                  examples
                  ? Profile(name: p.name, values: p.values.filter { m.values[$0.key] != nil }) : p
              }
            } else {
              HStack {
                Button(L("Apply")) { m.apply(p) }.disabled(m.busy || m.current.isEmpty)
                Spacer()
                Menu {
                  Button(L("Edit")) {
                    editor =
                      examples
                      ? Profile(name: p.name, values: p.values.filter { m.values[$0.key] != nil })
                      : p
                  }
                  Button(L("Delete"), role: .destructive) { removal = p }
                } label: {
                  Image(systemName: "ellipsis.circle")
                }.menuStyle(.borderlessButton).fixedSize()
              }
            }
          }.surface(11)
        }
      }
    }.alert(
      L("Delete this profile and its rules?"),
      isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
      presenting: removal
    ) { p in
      Button(L("Delete"), role: .destructive) {
        m.rules.removeAll { $0.profile == p.id }
        m.profiles.removeAll { $0.id == p.id }
        m.updateKeys()
      }
      Button(L("Cancel"), role: .cancel) {}
    }
  }
}
