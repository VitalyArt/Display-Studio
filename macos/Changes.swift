import SwiftUI

struct ApplyPreferences: View {
  @AppStorage("showMenuBar") private var showMenuBar = true
  @EnvironmentObject var m: Monitor
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      Toggle(L("Apply changes automatically"), isOn: $m.autoApply)
        .disabled(!m.pendingValues.isEmpty || m.busy)
      Text(
        m.pendingValues.isEmpty
          ? L(
            "Manual edits update the preview first. Menu bar commands, profiles and rules apply immediately."
          )
          : L("Apply or discard changes in the main window before switching modes.")
      )
      .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if let version = Bundle.main.object(forInfoDictionaryKey: "DisplayVersion") as? String {
        Text("Display Studio " + version).font(.caption).foregroundStyle(.secondary)
      }
      Divider()
      Toggle(L("Show Display Studio in the menu bar"), isOn: $showMenuBar)
    }.padding(24).frame(width: 400)
  }
}
struct EditMark: View {
  @EnvironmentObject var m: Monitor
  let key: String
  var body: some View {
    if m.pendingValues[key] != nil {
      Circle().fill(Color.accentColor).frame(width: 6, height: 6)
      Button {
        m.reset(key)
      } label: {
        Image(systemName: "arrow.uturn.backward.circle")
      }
      .buttonStyle(.plain).help(L("Reset this setting")).disabled(m.busy)
    }
  }
}
struct ApplyBar: View {
  @EnvironmentObject var m: Monitor
  @Binding var editor: Profile?
  @State private var comparing = false
  func label(_ f: Feature, _ n: Int?) -> String {
    guard let n else { return "—" }
    return f.choices.indices.contains(n) ? f.choices[n] : String(n)
  }
  var body: some View {
    HStack(spacing: 12) {
      Button {
        comparing.toggle()
      } label: {
        Label(L("Compare (%@)", "\(m.pendingValues.count)"), systemImage: "rectangle.split.2x1")
      }.buttonStyle(.plain).popover(isPresented: $comparing, arrowEdge: .top) {
        VStack(alignment: .leading, spacing: 12) {
          Text(L("On display → Draft")).font(.headline)
          ScrollView {
            VStack(spacing: 10) {
              ForEach(m.features) { f in
                if let n = m.pendingValues[f.id] {
                  HStack {
                    Text(f.title)
                    Spacer()
                    Text(label(f, m.values[f.id])).foregroundStyle(.secondary)
                    Image(systemName: "arrow.right")
                    Text(label(f, n)).bold()
                    EditMark(key: f.id)
                  }
                }
              }
            }
          }.frame(height: min(320, CGFloat(m.pendingValues.count) * 38))
        }.padding().frame(width: 460)
      }
      Menu {
        Button(L("Create new profile…"), systemImage: "plus") {
          editor = Profile(values: m.pendingValues)
        }
        if !m.profiles.isEmpty {
          Section(L("Update profile")) {
            ForEach(m.profiles) { profile in
              Button(profile.name) { editor = profile.updating(m.pendingValues) }
            }
          }
        }
      } label: {
        Label(L("Save to profile"), systemImage: "square.and.arrow.down")
      }.fixedSize().help(L("Create or update a profile without writing to the display"))
      Spacer()
      Button(L("Discard")) { m.discard() }
      Button(L("Apply")) { m.commit() }.buttonStyle(.borderedProminent)
        .keyboardShortcut("s", modifiers: .command).disabled(m.current.isEmpty)
    }.disabled(m.busy).padding(.horizontal, 16).padding(.vertical, 12)
      .modifier(BarMaterial())
      .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
  }
}
private struct BarMaterial: ViewModifier {
  func body(content: Content) -> some View {
    #if compiler(>=6.2)
      if #available(macOS 26, *) {
        content.background(
          Color(nsColor: .windowBackgroundColor).opacity(0.58),
          in: RoundedRectangle(cornerRadius: 20)
        ).glassEffect(.regular, in: .rect(cornerRadius: 20))
      } else {
        content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
      }
    #else
      content.background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
    #endif
  }
}

extension Monitor {
  @MainActor func confirmDiscard() -> Bool {
    guard !pendingValues.isEmpty else { return true }
    let alert = NSAlert()
    alert.messageText = L("Unapplied changes")
    alert.informativeText = L("Return to settings to apply your changes or discard the draft.")
    alert.addButton(withTitle: L("Go back")).keyEquivalent = "\r"
    alert.addButton(withTitle: L("Discard draft")).hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn else { return false }
    discard()
    return true
  }
  @MainActor func selectDevice(_ id: String) {
    if canChoose(id) || confirmDiscard() { choose(id) }
  }
}
final class ExitGuard: NSObject, NSApplicationDelegate {
  weak var monitor: Monitor?
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    monitor?.confirmDiscard() == false ? .terminateCancel : .terminateNow
  }
}

// Preserve SwiftUI's window delegate and forward the rest of its callbacks.
struct WindowGuard: NSViewRepresentable {
  let monitor: Monitor
  final class Host: NSView, NSWindowDelegate {
    weak var monitor: Monitor?
    weak var original: NSWindowDelegate?
    override func viewWillMove(toWindow newWindow: NSWindow?) {
      if let window, window.delegate === self { window.delegate = original }
      super.viewWillMove(toWindow: newWindow)
    }
    override func viewDidMoveToWindow() {
      super.viewDidMoveToWindow()
      guard let window, window.delegate !== self else { return }
      original = window.delegate
      window.delegate = self
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool {
      guard original?.windowShouldClose?(sender) ?? true else { return false }
      return monitor?.confirmDiscard() ?? true
    }
    override func responds(to selector: Selector!) -> Bool {
      super.responds(to: selector) || original?.responds(to: selector) == true
    }
    override func forwardingTarget(for selector: Selector!) -> Any? {
      original?.responds(to: selector) == true ? original : super.forwardingTarget(for: selector)
    }
  }
  func makeNSView(context: Context) -> Host {
    let host = Host()
    host.monitor = monitor
    return host
  }
  func updateNSView(_ nsView: Host, context: Context) {}
}
