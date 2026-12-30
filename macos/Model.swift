import Carbon
import SwiftUI

struct Feature: Codable, Identifiable {
  var id: String
  var max: Int
  var labels: [String]
  var title: String {
    [
      "brightness": L("Brightness"), "volume": L("Volume"), "contrast": L("Contrast"),
      "input": L("Input"),
      "kvm": "KVM", "game": L("Game mode"), "temperature": L("Color temperature"),
      "sharpness": L("Sharpness"),
      "response": L("Response time"), "night": L("Night vision"), "eye": L("Eye care"),
      "pip": "PIP / PBP", "pip-size": L("PIP size"), "pip-position": L("PIP position"),
      "pip-source": L("PIP source"), "pbp-source": L("PBP source"), "pbp-layout": L("PBP layout"),
      "adaptive-sync": "Adaptive Sync",
      "motion": L("Motion blur reduction"), "fps": L("Refresh rate overlay"), "hdcr": "HDCR",
      "crosshair": L("Crosshair"), "crosshair-color": L("Crosshair color"), "timer": L("Timer"),
      "scope": "Optix Scope", "ai-vision": "AI Vision",
      "osd-opacity": L("OSD opacity"), "info": L("Information"), "red": L("Red"),
      "green": L("Green"),
      "blue": L("Blue"),
    ][id] ?? id
  }
}
struct Device: Codable, Identifiable {
  var id: String
  var label: String
  var identity: String?
  var model: String?
  var screenID: CGDirectDisplayID?

  static func match(_ model: String, names: [String]) -> Int? {
    let key = model.uppercased().filter { $0.isLetter || $0.isNumber }
    let matches = names.indices.filter { i in
      let name = names[i].uppercased().filter { $0.isLetter || $0.isNumber }
      return name == key
        || (min(name.count, key.count) >= 5 && (name.hasSuffix(key) || key.hasSuffix(name)))
    }
    return matches.count == 1 ? matches.first : nil
  }
}
struct Profile: Codable, Identifiable {
  var id = UUID()
  var name = ""
  var values: [String: Int] = [:]
  var owner: String?

  func updating(_ changes: [String: Int]) -> Profile {
    var copy = self
    copy.values.merge(changes) { _, new in new }
    return copy
  }
}
struct Rule: Codable, Identifiable {
  var id = UUID()
  var profile: UUID
  var app = ""
  var time = Date()
  var byTime = true
  var route = false
  var enabled = true
}
struct Reply: Decodable {
  var error: String?
  var values: [String: Int]?
  var errors: [String: String]?
  var unconfirmed: [String: String]?
  var skipped: [String]?
}
func call<T: Decodable>(_ q: [String: Any], _: T.Type) throws -> T {
  let data = try JSONSerialization.data(withJSONObject: q)
  guard let result = String(decoding: data, as: UTF8.self).withCString({ msi_request($0) }) else {
    throw CocoaError(.coderInvalidValue)
  }
  defer { msi_free(result) }
  return try JSONDecoder().decode(T.self, from: Data(String(cString: result).utf8))
}
func load<T: Codable>(_ key: String) -> [T] {
  guard let d = UserDefaults.standard.data(forKey: key) else { return [] }
  return (try? JSONDecoder().decode([T].self, from: d)) ?? []
}
func save<T: Codable>(_ values: [T], _ key: String) {
  if let data = try? JSONEncoder().encode(values) { UserDefaults.standard.set(data, forKey: key) }
}
func clockKey(_ d: Date) -> Int {
  let c = Calendar.current.dateComponents([.hour, .minute], from: d)
  return (c.hour ?? 0) * 60 + (c.minute ?? 0)
}
// hidapi schedules its process-wide IOHIDManager on the first caller's run loop.
// A serial DispatchQueue can switch threads and let that run loop disappear.
private final class MonitorWorker {
  static let shared = MonitorWorker()
  private let ready = DispatchSemaphore(value: 0)
  private var loop: CFRunLoop!

  private init() {
    Thread.detachNewThread { [self] in
      Thread.current.name = "ru.msi.monitor"
      let port = Port()
      RunLoop.current.add(port, forMode: .default)
      loop = CFRunLoopGetCurrent()
      ready.signal()
      while true {
        autoreleasepool { _ = RunLoop.current.run(mode: .default, before: .distantFuture) }
      }
    }
    ready.wait()
  }

  func async(_ work: @escaping () -> Void) {
    CFRunLoopPerformBlock(loop, CFRunLoopMode.defaultMode.rawValue, work)
    CFRunLoopWakeUp(loop)
  }
}

final class Monitor: ObservableObject {
  @Published var devices: [Device] = []
  @Published var current = ""
  @Published var values: [String: Int] = [:]
  @Published private(set) var pendingValues: [String: Int] = [:]
  private var draftDevice = ""
  @Published var autoApply = UserDefaults.standard.bool(forKey: "autoApply") {
    didSet { UserDefaults.standard.set(autoApply, forKey: "autoApply") }
  }
  var preview: [String: Int] { values.merging(pendingValues) { _, new in new } }
  func edit(_ key: String, _ value: Int) {
    guard !current.isEmpty, !busy else { return }
    if key == "pip" && value != 2 { pendingValues["pbp-layout"] = nil }
    if autoApply {
      send([key: value])
      return
    }
    draftDevice = current
    pendingValues[key] = values[key] == value ? nil : value
  }
  func reset(_ key: String) { pendingValues[key] = nil }
  func discard() { pendingValues.removeAll() }
  func commit() {
    guard !pendingValues.isEmpty, current == draftDevice else { return }
    send(pendingValues)
  }
  func canChoose(_ id: String) -> Bool {
    pendingValues.isEmpty || draftDevice == id
  }
  @Published var busy = false
  @Published var status = L("Select a display")
  @Published var details = ""
  private let previewOnly: Bool
  var deviceName: String {
    if current == "demo" { return "MSI MAG401QR" }
    return devices.first { $0.id == current }?.label ?? "Display Studio"
  }
  private var session = UUID()
  var owner: String {
    if current == "demo" { return current }
    return devices.first { $0.id == current }?.identity ?? "session:\(session)"
  }
  var allowsRules: Bool { !current.isEmpty && !owner.hasPrefix("session:") }
  @Published private var saved: [Profile] = [] {
    didSet { if !previewOnly { save(saved, "profiles.v2") } }
  }
  var unassigned: [Profile] { saved.filter { $0.owner == nil } }
  func assign(_ profile: Profile) {
    guard allowsRules, let i = saved.firstIndex(where: { $0.id == profile.id && $0.owner == nil })
    else { return }
    saved[i].owner = owner
    updateKeys()
  }
  var profiles: [Profile] {
    get { saved.filter { $0.owner == owner } }
    set {
      let others = saved.filter { $0.owner != owner }
      saved =
        others
        + newValue.map { item in
          var p = item
          p.owner = owner
          return p
        }
      lastProfiles = lastProfiles.filter { entry in
        saved.contains { $0.id.uuidString == entry.value }
      }
    }
  }
  @Published private var lastProfiles: [String: String] = [:] {
    didSet {
      if !previewOnly { UserDefaults.standard.set(lastProfiles, forKey: "lastProfiles") }
    }
  }
  var activeProfile: Profile? {
    guard let id = lastProfiles[owner] else { return nil }
    return profiles.first { $0.id.uuidString == id }
  }
  enum ProfileState: String {
    case none = "No profile"
    case active = "Active"
    case changed = "Modified"
    case unknown = "Unconfirmed"
  }
  var profileState: ProfileState {
    guard let p = activeProfile else { return .none }
    if p.values.contains(where: { values[$0.key] == nil }) { return .unknown }
    return p.values.allSatisfy { values[$0.key] == $0.value } ? .active : .changed
  }
  var draftChangesProfile: Bool {
    guard let p = activeProfile else { return false }
    return pendingValues.contains { p.values[$0.key] != nil && p.values[$0.key] != $0.value }
  }
  @Published var rules: [Rule] = load("rules") { didSet { save(rules, "rules") } }
  var features: [Feature] {

    return catalog.filter { values[$0.id] != nil }
  }
  private let catalog = (try? call(["op": "schema"], [Feature].self)) ?? []
  private let queue = MonitorWorker.shared
  private var demoInitialized = false
  private var lastMinute = clockKey(Date())
  private var lastManual = Date.distantPast
  private var activeRule: UUID?
  private var tokens: [NSObjectProtocol] = []
  private var hotkeys: [EventHotKeyRef] = []
  init(previewOnly: Bool = false) {
    self.previewOnly = previewOnly
    if previewOnly { return }
    let defaults = UserDefaults.standard
    if defaults.data(forKey: "profiles.v2") == nil {
      let old: [Profile] = load("profiles")
      save(old, "profiles.v2")
      if let rulesData = defaults.data(forKey: "rules") {
        defaults.set(rulesData, forKey: "rules.v1.backup")
      }
    }
    saved = load("profiles.v2")
    saved = saved.map { item in
      var p = item
      if p.owner?.hasPrefix("session:") == true { p.owner = nil }
      return p
    }
    lastProfiles =
      UserDefaults.standard.dictionary(forKey: "lastProfiles") as? [String: String] ?? [:]
    scan()
    tokens.append(
      NotificationCenter.default.addObserver(
        forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.scheduleScan() })
    let nc = NSWorkspace.shared.notificationCenter
    tokens.append(
      nc.addObserver(
        forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main
      ) { [weak self] n in
        if let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
          let id = app.bundleIdentifier
        {
          self?.trigger(app: id)
        }
      })
    tokens.append(
      nc.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
        [weak self] _ in
        self?.lastMinute = clockKey(Date())
        self?.choose("")
        self?.scan()
      })
    Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
      guard let self else { return }
      let now = clockKey(Date())
      if now != self.lastMinute {
        self.lastMinute = now
        self.trigger(app: nil)
      }
    }
    registerKeys()
  }
  func registerKeys() {
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, context in
        guard let context else { return OSStatus(eventNotHandledErr) }
        var id = EventHotKeyID()
        GetEventParameter(
          event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
          MemoryLayout<EventHotKeyID>.size, nil, &id)
        guard id.signature == 0x4D53_494D else { return OSStatus(eventNotHandledErr) }
        let model = Unmanaged<Monitor>.fromOpaque(context).takeUnretainedValue()
        if model.profiles.indices.contains(Int(id.id)) { model.apply(model.profiles[Int(id.id)]) }
        return noErr
      }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    updateKeys()
  }
  @Published var keySlots: Set<Int> = []
  func updateKeys() {
    for key in hotkeys { UnregisterEventHotKey(key) }
    hotkeys.removeAll()
    keySlots.removeAll()
    for (i, key) in [18, 19, 20, 21, 23, 22, 26, 28, 25].prefix(profiles.count).enumerated() {
      var ref: EventHotKeyRef?
      if RegisterEventHotKey(
        UInt32(key), UInt32(cmdKey | optionKey),
        EventHotKeyID(signature: 0x4D53_494D, id: UInt32(i)), GetApplicationEventTarget(), 0, &ref)
        == noErr, let ref
      {
        hotkeys.append(ref)
        keySlots.insert(i)
      }
    }
  }
  func trigger(app: String?) {
    guard allowsRules, !busy, Date().timeIntervalSince(lastManual) > 1 else { return }
    guard
      let rule = rules.first(where: { r in
        r.enabled && profiles.contains { $0.id == r.profile }
          && (app.map { !r.byTime && r.app == $0 } ?? (r.byTime && clockKey(r.time) == lastMinute))
      }),
      let p = profiles.first(where: { $0.id == rule.profile })
    else { return }
    let token = UUID()
    activeRule = token
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
      guard let self, self.activeRule == token, !self.busy else { return }
      self.apply(p, automatic: rule.route)
    }
  }
  private var pendingScan: DispatchWorkItem?
  private func scheduleScan() {
    pendingScan?.cancel()
    let task = DispatchWorkItem { [weak self] in
      guard let self else { return }
      if self.busy { self.scheduleScan() } else { self.scan() }
    }
    pendingScan = task
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: task)
  }

  var screenMode: CGDisplayMode? {
    guard let id = devices.first(where: { $0.id == current })?.screenID else { return nil }
    return CGDisplayCopyDisplayMode(id)
  }

  private func identifyScreens() {
    let screens = NSScreen.screens.compactMap {
      screen -> (name: String, id: CGDirectDisplayID, uuid: String)? in
      guard
        let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?
          .uint32Value,
        CGDisplayIsBuiltin(id) == 0
      else { return nil }
      let uuid =
        CGDisplayCreateUUIDFromDisplayID(id).map {
          CFUUIDCreateString(nil, $0.takeRetainedValue()) as String
        } ?? ""
      return (screen.localizedName, id, uuid)
    }
    let hid = devices.indices.filter { devices[$0].id.hasPrefix("hid:") }
    for i in devices.indices {
      let raw = devices[i].model ?? ""
      let usb = hid.contains(i)
      let name = raw.components(separatedBy: " (").first ?? raw
      var match =
        screens.firstIndex { !$0.uuid.isEmpty && raw.localizedCaseInsensitiveContains($0.uuid) }
        ?? Device.match(name, names: screens.map(\.name))
      if usb && hid.count == 1 && match == nil {
        let msi = screens.indices.filter {
          let label = screens[$0].name.uppercased()
          return label.hasPrefix("MSI")
            || label.replacingOccurrences(of: " ", with: "").contains("MAG401QR")
            || CGDisplayVendorNumber(screens[$0].id) == 0x3669
        }
        if msi.count == 1 { match = msi.first }
      }
      guard let match else { continue }
      let screen = screens[match]
      devices[i].screenID = screen.id
      devices[i].label = screen.name + (usb ? " · USB HID" : " · DDC/CI")
    }
  }

  func scan() {
    guard !busy else { return }
    busy = true
    queue.async {
      let result = Result { try call(["op": "list"], [Device].self) }
      DispatchQueue.main.async {
        self.busy = false
        self.devices = (try? result.get()) ?? []
        if self.devices.isEmpty && !self.previewOnly && self.current != "demo" {
          self.status = L("No compatible external display found. Check the connection and DDC/CI.")
        }
        self.identifyScreens()
        if case .failure(let e) = result { self.status = e.localizedDescription }
        if !self.current.isEmpty && self.current != "demo"
          && !self.devices.contains(where: { $0.id == self.current })
        {
          self.choose("")
        }
      }
    }
  }
  func choose(_ id: String) {
    guard id.isEmpty || canChoose(id) else { return }
    activeRule = nil
    if !allowsRules {
      saved = saved.map { item in
        var p = item
        if p.owner == owner { p.owner = nil }
        return p
      }
    }
    session = UUID()
    current = id
    if !previewOnly { updateKeys() }
    values = [:]
    details = ""
    status = id.isEmpty ? L("Select a display") : L("Reading…")
    if id == "demo" && !demoInitialized {
      demoInitialized = true
      _ = try? call(
        [
          "device": "demo", "op": "apply", "route": true,
          "values": [
            "input": 3, "kvm": 2, "pip-source": 2, "pbp-source": 2, "game": 0, "timer": 0,
            "night": 0, "sharpness": 3,
          ],
        ], Reply.self)
    }
    if !id.isEmpty { send() }
  }
  func apply(_ profile: Profile, automatic: Bool? = nil) {
    guard profile.owner == owner || (previewOnly && profile.owner == nil) else { return }
    if !previewOnly && !profile.values.keys.allSatisfy({
      values[$0] != nil || ($0 == "pbp-layout" && profile.values["pip"] == 2)
    }) {
      status = L("Unavailable")
      return
    }
    send(profile.values, route: automatic ?? true, manual: automatic == nil, profileID: profile.id)
  }
  func send(
    _ changes: [String: Int]? = nil, route: Bool = true, manual: Bool = true, profileID: UUID? = nil
  ) {
    if manual {
      activeRule = nil
      lastManual = Date()
    }
    guard !busy, !current.isEmpty else { return }
    busy = true
    let target = current
    let generation = session
    status = changes == nil ? L("Reading…") : L("Applying…")
    queue.async {
      var q: [String: Any] = [
        "device": target, "op": changes == nil ? "read" : "apply", "route": route,
      ]
      if let changes { q["values"] = changes }
      let result = Result { try call(q, Reply.self) }
      DispatchQueue.main.async {
        self.busy = false
        guard self.current == target, self.session == generation else { return }
        do {
          let r = try result.get()
          if let error = r.error {
            self.choose("")
            self.status = error
            return
          }
          if changes == nil { self.values = [:] }
          for k in changes?.keys ?? [:].keys where !(r.skipped ?? []).contains(k) {
            self.values[k] = nil
          }
          if changes?["pip"] != nil { self.values["pbp-layout"] = nil }
          self.values.merge(r.values ?? [:]) { _, v in v }
          if let profileID, let changes, !changes.isEmpty,
            changes.allSatisfy({ r.values?[$0.key] == $0.value })
          {
            self.lastProfiles[self.owner] = profileID.uuidString
          }
          // Reconcile only confirmed settings. Other edits survive immediate actions.
          self.pendingValues = self.pendingValues.filter { key, value in
            r.values?[key] != value
          }
          let notes =
            (r.errors ?? [:]).map { "\($0.key) · \($0.value)" }
            + (r.unconfirmed ?? [:]).map { L("%@ · unconfirmed (%@)", "\($0.key)", "\($0.value)") }
            + (r.skipped ?? []).map { L("%@ · skipped", "\($0)") }
          self.details = notes.sorted().joined(separator: "\n")
          self.status =
            L("Confirmed: %@", "\(r.values?.count ?? 0)")
            + (notes.isEmpty ? "" : L(" · issues: %@", "\(notes.count)"))
          if changes != nil && !notes.isEmpty { NSSound.beep() }
        } catch { self.status = error.localizedDescription }
      }
    }
  }
}
