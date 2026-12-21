import Carbon
import SwiftUI

let defaults = UserDefaults.standard
let options: [String: Bool] = [
  "icon": true, "time": false, "military": true, "ampm": false, "seconds": false, "date": true,
  "solar": true, "lunar": false, "weekday": true,
]
let letters = [
  0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q",
  13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 31: "O", 32: "U", 34: "I", 35: "P", 37: "L", 38: "J",
  40: "K", 45: "N", 46: "M",
]

@main @MainActor final class App: NSObject, NSApplicationDelegate {
  static let instance = App()
  static func main() {
    let app = NSApplication.shared
    app.delegate = instance
    app.run()
  }
  let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pop = NSPopover()
  let state = Selection()
  let updates = Updates()
  var window: NSWindow?
  var timer: Timer?
  var hot: EventHotKeyRef?
  var registered = -1
  var enabledSeconds: Bool?
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.appearance = NSAppearance(named: .aqua)
    defaults.register(defaults: options.merging(["automatic": true, "hidden": true]) { a, _ in a })
    defaults.register(defaults: ["key": 35])
    status.button?.action = #selector(toggle)
    status.button?.target = self
    pop.behavior = .transient
    pop.contentViewController = NSHostingController(
      rootView: Panel(state: state, updates: updates, settings: showSettings))
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, _ in
        DispatchQueue.main.async { App.instance.toggle() }
        return noErr
      }, 1, &type, nil, nil)
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [self] event in
      if event.modifierFlags.contains(.command) {
        switch event.charactersIgnoringModifiers {
        case ",":
          showSettings()
          return nil
        case "w":
          window?.close()
          pop.performClose(nil)
          return nil
        case "q":
          NSApp.terminate(nil)
          return nil
        default: break
        }
      }
      if pop.isShown && event.keyCode == 49 {
        state.day = state.today
        return nil
      }
      return event
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(configure), name: UserDefaults.didChangeNotification,
      object: defaults)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(tick), name: NSWorkspace.didWakeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(tick), name: NSNotification.Name.NSSystemTimeZoneDidChange,
      object: nil)
    configure()
    if !defaults.bool(forKey: "hidden") { showSettings() }
  }
  @objc func configure() {
    let key = defaults.integer(forKey: "key")
    if registered != key {
      var next: EventHotKeyRef?
      if RegisterEventHotKey(
        UInt32(key), UInt32(cmdKey | shiftKey), EventHotKeyID(signature: 123456, id: UInt32(key)),
        GetApplicationEventTarget(), 0, &next) == noErr
      {
        if let hot { UnregisterEventHotKey(hot) }
        hot = next
        registered = key
      } else if registered >= 0 {
        defaults.set(registered, forKey: "key")
        NSSound.beep()
      }
    }
    let seconds = defaults.bool(forKey: "seconds") && defaults.bool(forKey: "time")
    if seconds != enabledSeconds {
      enabledSeconds = seconds
      timer?.invalidate()
      let interval = seconds ? 1.0 : 60.0
      let start = Date(
        timeIntervalSince1970: (floor(Date().timeIntervalSince1970 / interval) + 1) * interval)
      timer = Timer(
        fireAt: start, interval: interval, target: self, selector: #selector(tick), userInfo: nil,
        repeats: true)
      RunLoop.main.add(timer!, forMode: .common)
    }
    tick()
  }
  @objc func tick() {
    state.tick()
    let day = state.today
    var parts = [String]()
    let enabled = defaults.bool(forKey:)
    if enabled("date") {
      if enabled("solar") { parts.append("\(day.m)月\(day.d)日") }
      if enabled("weekday") { parts.append("周" + String(Day.weeks[day.weekday])) }
      if enabled("lunar") { parts.append(day.info(terms: state.terms).full) }
    }
    if enabled("time") {
      let c = Calendar.current.dateComponents([.hour, .minute, .second], from: Date())
      let h = c.hour!
      let use24 = enabled("military")
      parts.append(
        (!use24 && enabled("ampm") ? (h < 12 ? "上午" : "下午") : "")
          + String(format: "%02d:%02d", use24 ? h : (h + 11) % 12 + 1, c.minute!)
          + (enabled("seconds") ? String(format: ":%02d", c.second!) : ""))
    }
    status.button?.image =
      enabled("icon") || parts.isEmpty
      ? NSImage(systemSymbolName: "calendar", accessibilityDescription: "日历") : nil
    status.button?.imagePosition = .imageLeading
    status.button?.title = parts.joined(separator: " ")
    if !updates.busy { updates.refresh() }
  }
  @objc func toggle() {
    if pop.isShown {
      pop.performClose(nil)
      return
    }
    tick()
    state.day = state.today
    NSApp.activate()
    if let button = status.button {
      pop.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }
  }
  func showSettings() {
    pop.performClose(nil)
    if window == nil {
      let w = NSWindow(
        contentViewController: NSHostingController(rootView: SettingsView(updates: updates)))
      w.styleMask = [.titled, .closable, .miniaturizable]
      w.title = "设置"
      w.isReleasedWhenClosed = false
      w.center()
      window = w
    }
    NSApp.activate()
    window?.makeKeyAndOrderFront(nil)
  }
}
