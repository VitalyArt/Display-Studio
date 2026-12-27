import SwiftUI
import UniformTypeIdentifiers

#if !PREVIEW_TEST
  import Sparkle
  @main struct DisplayApp: App {
    private let updater = SPUStandardUpdaterController(
      startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    @NSApplicationDelegateAdaptor(ExitGuard.self) private var exitGuard
    @AppStorage("showMenuBar") private var showMenuBar = true
    @StateObject private var model = Monitor()
    var body: some Scene {
      Window("Display Studio", id: "main") {
        Dashboard().environmentObject(model).onAppear { exitGuard.monitor = model }
      }
      .defaultSize(width: 1020, height: 780)
      .commands {
        CommandGroup(after: .appInfo) {
          Button(L("Check for Updates…")) { updater.checkForUpdates(nil) }
        }
      }
      SwiftUI.Settings { ApplyPreferences().environmentObject(model) }
      MenuBarExtra("Display Studio", systemImage: "display", isInserted: $showMenuBar) {
        Quick().environmentObject(model)
      }
      .menuBarExtraStyle(.window)
    }
  }
#endif
enum Tab: String, CaseIterable, Identifiable {
  case home = "Overview"
  case image = "Picture"
  case gaming = "Gaming"
  case sources = "Inputs & sound"
  case profiles = "Profiles"
  case rules = "Automation"
  case log = "Diagnostics"
  var id: String { rawValue }
  var icon: String {
    switch self {
    case .home: return "display"
    case .image: return "sun.max"
    case .gaming: return "gamecontroller"
    case .sources: return "cable.connector"
    case .profiles: return "slider.horizontal.3"
    case .rules: return "bolt"
    case .log: return "waveform.path.ecg"
    }
  }
}
struct Control: View {
  var f: Feature
  var value: Int
  var change: (Int) -> Void
  @State private var draft: Double?
  var body: some View {
    if f.labels.isEmpty {
      HStack {
        Text(f.title).frame(minWidth: 100, alignment: .leading)
        Slider(
          value: Binding(get: { draft ?? Double(value) }, set: { draft = $0 }),
          in: 0...Double(f.max), step: 1,
          onEditingChanged: { editing in
            if !editing, let n = draft {
              draft = nil
              change(Int(n))
            }
          })
        Text("\(Int(draft ?? Double(value)))").monospacedDigit().frame(width: 32)
      }
    } else {
      Picker(f.title, selection: Binding(get: { value }, set: change)) {
        ForEach(f.labels.indices, id: \.self) { i in Text(f.choices[i]).tag(i) }
      }
    }
  }
}
struct Controls: View {
  @EnvironmentObject var m: Monitor
  let keys: [String]
  var body: some View {
    ForEach(keys, id: \.self) { key in
      if let f = m.features.first(where: { $0.id == key }) {
        if let v = m.values[key] {
          Control(f: f, value: v) { m.send([key: $0]) }.disabled(m.busy)
        } else {
          LabeledContent(f.title, value: L("Unavailable")).foregroundStyle(.secondary)
        }
      }
    }
  }
}
struct Quick: View {
  @EnvironmentObject var m: Monitor
  @Environment(\.openWindow) var open
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Label(m.current == "demo" ? L("MAG401QR · Demo") : m.deviceName, systemImage: "display")
        .bold()
      Controls(keys: ["brightness", "volume", "input"])
      Menu {
        ForEach(m.profiles) { p in
          Button {
            m.apply(p)
          } label: {
            if m.activeProfile?.id == p.id {
              Label(p.name, systemImage: m.profileState.symbol)
            } else {
              Text(p.name)
            }
          }
        }
      } label: {
        Text(
          m.activeProfile.map {
            $0.name + " · "
              + (m.draftChangesProfile && m.profileState == .active
                ? L("Unsaved changes") : L(m.profileState.rawValue))
          } ?? L("No profile")
        )
        .lineLimit(1)
      }.disabled(m.profiles.isEmpty || m.busy || m.current.isEmpty)
      Divider()
      Text(m.status).font(.caption).foregroundStyle(.secondary)
      HStack {
        Button(L("Open Display Studio")) {
          open(id: "main")
          NSApp.activate(ignoringOtherApps: true)
        }
        Spacer()
        Button(L("Quit")) { NSApp.terminate(nil) }
      }
    }.padding(18).frame(width: 320)
  }
}
struct Dashboard: View {
  @EnvironmentObject var m: Monitor
  @State var tab: Tab? = .home
  @State var pending: Device?
  @State var editor: Profile?
  @State var rule: Rule?
  var tabs: [Tab] {
    Tab.allCases.filter { tab in
      switch tab {
      case .image:
        return [
          "brightness", "contrast", "temperature", "eye", "sharpness", "red", "green", "blue",
          "info", "osd-opacity",
        ].contains { m.values[$0] != nil }
      case .gaming:
        return [
          "game", "response", "motion", "adaptive-sync", "night", "hdcr", "ai-vision", "scope",
          "fps", "timer", "crosshair",
        ].contains { m.values[$0] != nil }
      case .sources: return ["input", "kvm", "volume", "pip"].contains { m.values[$0] != nil }
      default: return true
      }
    }
  }
  var body: some View {
    NavigationSplitView {
      List(tabs, selection: $tab) {
        t in Label(L(t.rawValue), systemImage: t.icon).tag(t)
      }
      .navigationSplitViewColumnWidth(min: 175, ideal: 195)
      .safeAreaInset(edge: .bottom) {
        VStack(alignment: .leading, spacing: 6) {
          Text(m.deviceName).font(.headline)
          Text(
            m.current.isEmpty
              ? L("Disconnected") : m.current == "demo" ? L("Demo · no writes") : L("Experimental")
          ).foregroundStyle(.secondary)
        }.padding()
      }
    } detail: {
      VStack(alignment: .leading, spacing: 0) {
        HStack {
          Menu {
            ForEach(m.devices) { d in Button(d.label) { pending = d } }
            Divider()
            Button(L("Try demo")) { m.selectDevice("demo") }
            Button(L("Disconnect")) { m.selectDevice("") }
          } label: {
            Text(
              m.current.isEmpty
                ? L("Choose display")
                : m.current == "demo"
                  ? L("Demo · MAG401QR")
                  : m.deviceName)
          }
          Button {
            m.scan()
          } label: {
            Image(systemName: "magnifyingglass")
          }.help(L("Scan for displays"))
          Button {
            m.send()
          } label: {
            Image(systemName: "arrow.clockwise")
          }.disabled(m.current.isEmpty).help(L("Refresh values"))
          if m.busy { ProgressView().controlSize(.small) }
          Spacer()
          SettingsLink { Image(systemName: "gearshape") }.help(L("App settings"))
        }.disabled(m.busy).padding()
        Divider()
        Group {
          if let t = tab, [Tab.image, .gaming, .sources].contains(t), !m.current.isEmpty {
            Studio(tab: t).id(t.rawValue + m.current)
          } else {
            ScrollView {
              VStack(alignment: .leading, spacing: 16) {
                section
              }.padding(20)
            }.id(tab)
          }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
          LinearGradient(
            colors: [Color.indigo.opacity(0.065), Color.clear, Color.teal.opacity(0.045)],
            startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .animation(.easeOut(duration: 0.2), value: tab)
        Group {
          if !m.pendingValues.isEmpty {
            ApplyBar(editor: $editor).padding(10)
              .transition(.move(edge: .bottom).combined(with: .opacity))
          }
        }
        .animation(.easeInOut(duration: 0.22), value: m.pendingValues.isEmpty)
        Divider()
        HStack {
          Text(m.status).lineLimit(2)
          Spacer()
          if !m.details.isEmpty { Button(L("Details")) { tab = .log } }
        }.font(.callout).padding(12)
      }.navigationTitle(L(tab?.rawValue ?? "Display Studio"))
    }.frame(minWidth: 780, minHeight: 560)
      .onChange(of: tabs) { _, next in
        if let selected = tab, !next.contains(selected) { tab = .home }
      }
      .background(WindowGuard(monitor: m))
      .alert(
        L("Verify display"),
        isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
        presenting: pending
      ) { d in
        Button(L("Connect")) { m.selectDevice(d.id) }
        Button(L("Cancel"), role: .cancel) {}
      } message: { d in
        Text(
          L(
            "%@\nVerify the selected display. Commands are experimental. Enabled rules can change its settings.",
            "\(d.label)")
        )
      }
      .sheet(item: $editor) { p in EditProfile(p: p).environmentObject(m) }
      .sheet(item: $rule) { r in EditRule(r: r).environmentObject(m) }
  }
  @ViewBuilder var section: some View {
    switch tab ?? .image {
    case .profiles:
      HStack {
        Text(L("Local profiles")).font(.title2.bold())
        Spacer()
        Button {
          editor = Profile()
        } label: {
          Label(L("Create profile"), systemImage: "plus")
        }.buttonStyle(.borderedProminent)
      }
      if m.allowsRules && !m.unassigned.isEmpty {
        Menu(L("Assign saved profile")) {
          ForEach(m.unassigned) { p in Button(p.name) { m.assign(p) } }
        }
      }
      ProfileShelf(editor: $editor)
    case .rules:
      HStack {
        Text(L("Rules")).font(.title2.bold())
        Spacer()
        Button(L("Add rule")) { if let p = m.profiles.first { rule = Rule(profile: p.id) } }
          .disabled(m.profiles.isEmpty || !m.allowsRules).buttonStyle(.borderedProminent)
      }
      if !m.rules.contains(where: { rule in m.profiles.contains { $0.id == rule.profile } }) {
        VStack(spacing: 14) {
          Image(systemName: "clock.arrow.2.circlepath").font(.system(size: 38)).foregroundStyle(
            .indigo)
          Text(L("Schedule a profile or trigger it when an app opens")).font(.headline)
          Text(L("For example, dim your screen and switch to warmer colors at 10 PM."))
            .foregroundStyle(.secondary)
          if m.profiles.isEmpty { Button(L("Create first profile")) { tab = .profiles } }
        }.frame(maxWidth: .infinity).surface(30)
      }
      ForEach($m.rules) { $r in
        if m.profiles.contains(where: { $0.id == r.profile }) {
          HStack {
            Toggle(isOn: $r.enabled) {
              Text(m.profiles.first(where: { $0.id == r.profile })?.name ?? "—")
            }
            Text(r.byTime ? r.time.formatted(date: .omitted, time: .shortened) : r.app)
              .foregroundStyle(.secondary)
            if r.route {
              Image(systemName: "cable.connector").help(L("Input and KVM switching enabled"))
            }
            Button(L("Edit")) { rule = r }
            Button(role: .destructive) {
              m.rules.removeAll { $0.id == r.id }
            } label: {
              Image(systemName: "trash")
            }
          }.surface()
        }
      }
      Text(L("The first matching rule runs. Keep the app open.")).foregroundStyle(
        .secondary)
    case .log:
      Label(L("Device"), systemImage: "display").font(.title2.bold())
      VStack(alignment: .leading, spacing: 8) {
        Text(m.current.isEmpty ? L("None selected") : m.current).textSelection(.enabled)
        Text(L("Connections found: %@", "\(m.devices.count)"))
      }.surface()
      Label(L("Last operation"), systemImage: "waveform.path.ecg").font(.headline)
      VStack(alignment: .leading, spacing: 12) {
        Text(m.status)
        Text(m.details.isEmpty ? L("No issues") : m.details).font(
          .system(.body, design: .monospaced)
        ).textSelection(.enabled)
      }.surface()
    default: Home(tab: $tab, editor: $editor)
    }
  }
}
struct EditProfile: View {
  @EnvironmentObject var m: Monitor
  @Environment(\.dismiss) var dismiss
  @State var p: Profile
  var body: some View {
    VStack {
      Group {
        let merged = m.values.merging(p.values) { _, n in n }
        if p.values["pip"] != nil || p.values["input"] != nil {
          SourceScene(v: merged)
        } else if p.values["crosshair"] != nil || p.values["response"] != nil
          || p.values["motion"] != nil
        {
          MotionDemo(v: merged)
        } else {
          Picture(v: merged)
        }
      }.frame(height: 140).clipShape(
        RoundedRectangle(cornerRadius: 12)
      ).padding([.top, .horizontal])
      Form {
        TextField(L("Name"), text: $p.name)
        Section(L("Include in profile")) {
          ForEach(m.features) { f in
            HStack {
              Toggle(
                f.title,
                isOn: Binding(
                  get: { p.values[f.id] != nil },
                  set: { on in p.values[f.id] = on ? m.values[f.id] ?? 0 : nil })
              ).labelsHidden().toggleStyle(.checkbox)
              if let v = p.values[f.id] {
                Control(f: f, value: v) { p.values[f.id] = $0 }
              } else {
                Text(f.title).foregroundStyle(.secondary)
              }
            }
            if f.id == "crosshair-color" {
              CrosshairGallery(
                selected: p.values["crosshair"],
                color: p.values["crosshair-color"] ?? m.values["crosshair-color"]
              ) { index in
                p.values["crosshair"] = index
              }
            }
          }
        }
      }.formStyle(.grouped)
      HStack {
        Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
        Spacer()
        Button(m.profiles.contains(where: { $0.id == p.id }) ? L("Update profile") : L("Save")) {
          if let i = m.profiles.firstIndex(where: { $0.id == p.id }) {
            m.profiles[i] = p
          } else {
            m.profiles.append(p)
          }
          m.updateKeys()
          dismiss()
        }.keyboardShortcut(.defaultAction).disabled(
          m.current.isEmpty || p.values.isEmpty
            || p.name.trimmingCharacters(in: .whitespaces).isEmpty)
      }.padding()
    }.frame(width: 540, height: 620)
  }
}
struct EditRule: View {
  @EnvironmentObject var m: Monitor
  @Environment(\.dismiss) var dismiss
  @State var r: Rule
  var body: some View {
    VStack {
      Form {
        Picker(L("Profile"), selection: $r.profile) {
          ForEach(m.profiles) { p in Text(p.name).tag(p.id) }
        }
        Picker(L("Event"), selection: $r.byTime) {
          Text(L("Daily")).tag(true)
          Text(L("App launch")).tag(false)
        }
        if r.byTime {
          DatePicker(L("Time"), selection: $r.time, displayedComponents: .hourAndMinute)
        } else {
          TextField("Bundle ID", text: $r.app, prompt: Text("com.apple.Safari"))
          Button(L("Choose application…")) {
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.applicationBundle]
            panel.directoryURL = URL(fileURLWithPath: "/Applications")
            if panel.runModal() == .OK, let url = panel.url,
              let id = Bundle(url: url)?.bundleIdentifier
            {
              r.app = id
            }
          }
        }
        Toggle(L("Allow input and KVM switching"), isOn: $r.route)
      }.formStyle(.grouped)
      HStack {
        Button(L("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
        Spacer()
        Button(L("Save")) {
          if let i = m.rules.firstIndex(where: { $0.id == r.id }) {
            m.rules[i] = r
          } else {
            m.rules.append(r)
          }
          dismiss()
        }.keyboardShortcut(.defaultAction).disabled(!r.byTime && r.app.isEmpty)
      }.padding()
    }.frame(width: 480, height: 340)
  }
}
