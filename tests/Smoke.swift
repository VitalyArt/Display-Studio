import Foundation
import SwiftUI

@main struct Smoke {
  static func main() throws {
    let schema = try call(["op": "schema"], [Feature].self)
    precondition(schema.count == 30)
    precondition(Device.match("U2723QE", names: ["MSI MAG401QR", "DELL U2723QE"]) == 1)
    precondition(Device.match("U2723QE", names: ["U2723QE", "U2723QE"]) == nil)
    let panel = Monitor(previewOnly: true)
    panel.current = "hid:test"
    panel.values = ["brightness": 45, "game": 1]
    precondition(Set(panel.features.map { $0.id }) == ["brightness", "game"])
    panel.current = "ddc:test"
    panel.values = ["red": 23]
    precondition(panel.features.map { $0.id } == ["red"])
    let bounds = CGRect(x: 0, y: 0, width: 40, height: 40)
    let icons = (1...6).map { Reticle(index: $0).path(in: bounds) }
    precondition(Reticle(index: 0).path(in: bounds).isEmpty)
    for (i, icon) in icons.enumerated() {
      precondition(!icon.isEmpty && bounds.contains(icon.boundingRect))
      precondition(!icons.prefix(i).contains(icon))
    }
    let a = try call(
      [
        "op": "apply", "device": "demo",
        "values": ["brightness": 37, "crosshair": 4, "crosshair-color": 2, "input": 3],
        "route": false,
      ],
      Reply.self)
    precondition(a.values?["brightness"] == 37 && a.skipped == ["input"])
    let b = try call(["op": "read", "device": "demo"], Reply.self)
    precondition(b.values?["brightness"] == 37 && b.values?.count == schema.count)
    precondition(b.values?["crosshair"] == 4 && b.values?["crosshair-color"] == 2)
    let c = try call(["op": "apply", "device": "demo", "values": ["volume": 101]], Reply.self)
    precondition(c.error != nil)
    let monitor = Monitor(previewOnly: true)
    for _ in 0..<20 {
      monitor.scan()
      let deadline = Date().addingTimeInterval(10)
      while monitor.busy && Date() < deadline {
        _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
      }
      precondition(!monitor.busy && monitor.status == L("Select a display"), monitor.status)
    }
    print("20 monitor scans OK")
    func waitForMonitor() {
      let deadline = Date().addingTimeInterval(10)
      while monitor.busy && Date() < deadline {
        _ = RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
      }
      precondition(!monitor.busy)
    }
    monitor.choose("demo")
    waitForMonitor()
    precondition(!monitor.autoApply)
    monitor.edit("brightness", 54)
    monitor.edit("volume", 81)
    monitor.reset("volume")
    precondition(monitor.preview["brightness"] == 54 && monitor.values["brightness"] == 37)
    let unchanged = try call(["op": "read", "device": "demo"], Reply.self)
    precondition(unchanged.values?["brightness"] == 37)
    let saved = Profile(name: "Работа", values: ["brightness": 10, "contrast": 40])
    let updated = saved.updating(monitor.pendingValues)
    precondition(updated.id == saved.id && updated.name == saved.name)
    precondition(updated.values == ["brightness": 54, "contrast": 40])
    precondition(saved.values["brightness"] == 10 && monitor.pendingValues == ["brightness": 54])
    monitor.send(["brightness": 22])
    waitForMonitor()
    precondition(monitor.values["brightness"] == 22 && monitor.pendingValues == ["brightness": 54])
    monitor.apply(Profile(values: ["volume": 64]), automatic: false)
    waitForMonitor()
    precondition(monitor.values["volume"] == 64 && monitor.preview["brightness"] == 54)
    monitor.edit("brightness", 22)
    precondition(monitor.pendingValues.isEmpty)
    monitor.edit("brightness", 55)
    monitor.edit("motion", 1)
    monitor.edit("input", 1)
    monitor.commit()
    waitForMonitor()
    precondition(monitor.values["brightness"] == 55 && monitor.values["input"] == 3)
    precondition(monitor.pendingValues == ["motion": 1, "input": 1])
    monitor.reset("motion")
    monitor.commit()
    waitForMonitor()
    precondition(monitor.pendingValues.isEmpty && monitor.values["input"] == 1)
    monitor.edit("brightness", 28)
    monitor.choose("")
    precondition(!monitor.canChoose("other") && monitor.canChoose("demo"))
    monitor.discard()
    monitor.choose("demo")
    waitForMonitor()
    precondition(monitor.values["brightness"] == 55)
    let work = Profile(name: "Работа", values: ["brightness": 55, "volume": 64])
    monitor.profiles = [work]
    precondition(monitor.profileState == .none)
    monitor.apply(work, automatic: false)
    waitForMonitor()
    precondition(monitor.profileState == .active && monitor.activeProfile?.id == work.id)
    monitor.edit("brightness", 41)
    precondition(monitor.draftChangesProfile && monitor.profileState == .active)
    monitor.commit()
    waitForMonitor()
    precondition(monitor.profileState == .changed && !monitor.draftChangesProfile)
    monitor.send(["brightness": 55])
    waitForMonitor()
    precondition(monitor.profileState == .active)
    monitor.choose("")
    precondition(monitor.profileState == .none)
    monitor.choose("demo")
    waitForMonitor()
    precondition(monitor.profileState == .active)
    monitor.values["volume"] = nil
    precondition(monitor.profileState == .unknown)
    monitor.send()
    waitForMonitor()
    monitor.autoApply = true
    defer { UserDefaults.standard.removeObject(forKey: "autoApply") }
    monitor.edit("brightness", 32)
    waitForMonitor()
    precondition(monitor.values["brightness"] == 32 && monitor.pendingValues.isEmpty)
    precondition(monitor.profileState == .changed)
    monitor.profiles[0] = work.updating(["brightness": 32])
    precondition(monitor.profileState == .active)
    monitor.profiles.removeAll()
    precondition(monitor.profileState == .none)
    let screens = Monitor(previewOnly: true)
    screens.devices = [
      Device(id: "ddc:1:a", label: "Panel", identity: "a"),
      Device(id: "ddc:2:b", label: "Panel", identity: "b"),
    ]
    screens.current = "ddc:1:a"
    screens.profiles = [work]
    let bound = screens.profiles[0]
    screens.current = "ddc:2:b"
    precondition(screens.profiles.isEmpty)
    screens.apply(bound)
    precondition(!screens.busy)
    screens.devices[0].id = "ddc:3:a"
    screens.current = "ddc:3:a"
    precondition(screens.profiles.first?.id == work.id)
    screens.devices = []
    precondition(!screens.allowsRules && screens.profiles.isEmpty)
    print("Per-display profile isolation OK")
    print("Profile state OK")
    print("Manual, immediate and partial apply OK")
  }
}
