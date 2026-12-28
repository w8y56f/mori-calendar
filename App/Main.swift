import Carbon
import KeyboardShortcuts
import SwiftUI

let defaults = UserDefaults.standard
let options: [String: Bool] = [
  "time": false, "military": true, "ampm": false, "seconds": false,
  "solar": true, "lunar": false, "weekday": true,
]

enum StatusDisplayPreferences {
  static let iconKey = "statusShowsIcon"
  static let dateKey = "statusShowsDate"

  static func migrate(in preferences: UserDefaults) {
    if preferences.object(forKey: iconKey) == nil && preferences.object(forKey: dateKey) == nil {
      let previousMode = preferences.string(forKey: "statusDisplayMode")
      let showIcon: Bool
      let showDate: Bool
      switch previousMode {
      case "icon":
        (showIcon, showDate) = (true, false)
      case "date":
        (showIcon, showDate) = (false, true)
      default:
        showIcon = preferences.object(forKey: "icon") as? Bool ?? true
        showDate = preferences.object(forKey: "date") as? Bool ?? true
      }
      preferences.set(showIcon || !showDate, forKey: iconKey)
      preferences.set(showDate, forKey: dateKey)
    }

    if preferences.bool(forKey: dateKey) {
      ensureDateField(in: preferences)
    }
  }

  static func ensureDateField(in preferences: UserDefaults) {
    if !["solar", "lunar", "weekday"].contains(where: preferences.bool(forKey:)) {
      preferences.set(true, forKey: "solar")
    }
  }
}
extension KeyboardShortcuts.Name {
  static let toggleCalendar = Self("toggleCalendar")
}

final class CalendarPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { App.instance.dismissCalendar() }
}

@main @MainActor final class App: NSObject, NSApplicationDelegate {
  static let instance = App()
  static func main() {
    let app = NSApplication.shared
    app.delegate = instance
    app.run()
  }
  let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pop = CalendarPanel(
    contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
  private let icon: NSImage = {
    let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { _ in
      NSColor.black.set()
      let outline = NSBezierPath(
        roundedRect: NSRect(x: 2, y: 2, width: 16, height: 15), xRadius: 2, yRadius: 2)
      outline.lineWidth = 1.5
      outline.stroke()
      let lines = NSBezierPath()
      lines.lineWidth = 1.5
      lines.lineCapStyle = .round
      lines.move(to: NSPoint(x: 2, y: 12))
      lines.line(to: NSPoint(x: 18, y: 12))
      for x: CGFloat in [6, 14] {
        lines.move(to: NSPoint(x: x, y: 15.5))
        lines.line(to: NSPoint(x: x, y: 18.5))
      }
      lines.stroke()
      for x: CGFloat in [6, 10, 14] {
        for y: CGFloat in [6, 9] where x != 14 || y != 6 {
          NSBezierPath(ovalIn: NSRect(x: x - 1, y: y - 1, width: 2, height: 2)).fill()
        }
      }
      return true
    }
    image.isTemplate = true
    image.accessibilityDescription = "日历"
    return image
  }()
  let state = Selection()
  let updates = Updates()
  var window: NSWindow?
  var timer: Timer?
  var enabledSeconds: Bool?
  private lazy var calendarPanel = Panel(
    state: state, updates: updates, showAppMenu: showAppMenu,
    toggleFloating: toggleFloating, dismiss: dismissCalendar)
  private lazy var calendarHost = NSHostingController(rootView: AnyView(calendarPanel))
  private var baseCalendarSize = CGSize.zero
  private var appliedCalendarSize: CalendarSize?
  func applicationDidFinishLaunching(_ notification: Notification) {
    NSApp.appearance = NSAppearance(named: .aqua)
    defaults.register(defaults: options)
    defaults.register(defaults: ["automatic": true, "hidden": true, "scrollMonths": true, "reverseMonths": false])
    WidgetStore.migrate(from: defaults)
    StatusDisplayPreferences.migrate(in: defaults)
    if let previous = defaults.object(forKey: "key") as? Int {
      if previous != 35, KeyboardShortcuts.getShortcut(for: .toggleCalendar) == nil {
        KeyboardShortcuts.setShortcut(
          .init(carbonKeyCode: previous, carbonModifiers: cmdKey | shiftKey), for: .toggleCalendar)
      }
      defaults.removeObject(forKey: "key")
    }
    status.button?.action = #selector(toggle)
    status.button?.target = self
    baseCalendarSize = calendarHost.view.fittingSize
    calendarHost.sizingOptions = []
    state.tooltip.calendar = pop
    pop.contentViewController = calendarHost
    pop.isOpaque = false
    pop.backgroundColor = .clear
    pop.hasShadow = true
    // Keep the calendar above normal windows without exceeding Snipaste’s pin level.
    pop.level = NSWindow.Level(rawValue: 25)
    pop.isMovable = false
    pop.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
    pop.hidesOnDeactivate = false
    pop.allowsToolTipsWhenApplicationIsInactive = true
    NSEvent.addLocalMonitorForEvents(matching: [
      .leftMouseDown, .rightMouseDown, .otherMouseDown, .scrollWheel,
    ]) { [self] event in
      guard pop.isVisible, !confirmingQuit else { return event }
      if event.type == .scrollWheel {
        guard event.window === pop, !state.choosingYear, !state.showingHolidays,
          defaults.bool(forKey: "scrollMonths")
        else {
          scroll = MonthScroll()
          return event
        }
        let step = scroll.step(
          delta: event.scrollingDeltaY, horizontal: event.scrollingDeltaX,
          precise: event.hasPreciseScrollingDeltas, began: event.phase.contains(.began),
          momentum: !event.momentumPhase.isEmpty, time: event.timestamp,
          reversed: defaults.bool(forKey: "reverseMonths"))
        if step != 0 {
          let target = state.day.add(step, .month)
          if target.allowed { state.day = target }
        }
        return nil
      }
      if event.window === pop { state.tooltip.cancelButtonHint() }
      if event.window !== pop && event.window !== status.button?.window { dismissIfNeeded() }
      return event
    }
    KeyboardShortcuts.onKeyUp(for: .toggleCalendar) { [weak self] in self?.toggle() }
    NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [self] event in
      if confirmingQuit || event.window is NSColorPanel || event.window?.firstResponder is NSTextView { return event }
      if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command {
        switch event.charactersIgnoringModifiers {
        case ",":
          showSettings()
          return nil
        case "w":
          if pop.isKeyWindow { dismissCalendar() } else { window?.close() }
          return nil
        case "q":
          requestQuit()
          return nil
        default: break
        }
      }
      if pop.isKeyWindow && event.keyCode == 53 {
        if state.showingHolidays {
          state.showingHolidays = false
        } else if state.choosingYear {
          state.choosingYear = false
        } else {
          dismissCalendar()
        }
        return nil
      }
      if pop.isKeyWindow && event.keyCode == 49 {
        state.choosingYear = false
        if state.showingHolidays { return event }
        state.day = state.today
        return nil
      }
      return event
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(configure), name: UserDefaults.didChangeNotification,
      object: defaults)
    NotificationCenter.default.addObserver(
      forName: UserDefaults.didChangeNotification, object: WidgetStore.defaults, queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        guard let self else { return }
        WidgetSync.publish(self.updates.schedule)
      }
    }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(tick), name: NSWorkspace.didWakeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(tick), name: NSNotification.Name.NSSystemTimeZoneDidChange,
      object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(frontApplicationChanged),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    configure()
    if !defaults.bool(forKey: "hidden") { showSettings() }
  }
  private var confirmingQuit = false
  private var outsideMonitor: Any?
  private var scroll = MonthScroll()
  private var persistent: Bool { defaults.bool(forKey: "keepVisible") }
  func applicationDidResignActive(_ notification: Notification) { dismissIfNeeded() }
  @objc private func frontApplicationChanged(_ note: Notification) {
    guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
      app.processIdentifier != ProcessInfo.processInfo.processIdentifier
    else { return }
    dismissIfNeeded()
  }
  private func dismissIfNeeded() {
    if pop.isVisible && !state.floating && !persistent && !confirmingQuit { dismissCalendar() }
  }
  func dismissCalendar() {
    if let outsideMonitor {
      NSEvent.removeMonitor(outsideMonitor)
      self.outsideMonitor = nil
    }
    state.tooltip.reset()
    state.hoveredControl = nil
    state.clearFeedback()
    pop.orderOut(nil)
    state.floating = false
    state.choosingYear = false
    state.showingHolidays = false
    scroll = MonthScroll()
    applyMode()
  }
  private func applyMode() {
    pop.isMovable = state.floating
  }
  private func toggleFloating() {
    state.floating.toggle()
    applyMode()
    if !state.floating { anchorCalendar() }
    pop.invalidateShadow()
  }
  @objc func configure() {
    WidgetSync.publish(updates.schedule)
    applyMode()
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
    resizeCalendarIfNeeded()
  }

  private func resizeCalendarIfNeeded() {
    let preference = defaults.string(forKey: CalendarSize.preferenceKey) ?? ""
    let size = CalendarSize(rawValue: preference) ?? .medium
    guard appliedCalendarSize != size else { return }
    state.tooltip.reset()
    appliedCalendarSize = size

    let oldFrame = pop.frame
    let floatingScreen = state.floating ? pop.screen : nil
    let scale = size.scale
    let width = baseCalendarSize.width * scale
    let height = baseCalendarSize.height * scale
    calendarHost.rootView = AnyView(
      calendarPanel
        .frame(width: baseCalendarSize.width, height: baseCalendarSize.height)
        .scaleEffect(scale, anchor: .topLeading)
        .frame(width: width, height: height, alignment: .topLeading))
    pop.setContentSize(NSSize(width: width, height: height))

    if let visible = floatingScreen?.visibleFrame {
      let x = max(visible.minX, min(oldFrame.minX, visible.maxX - width))
      let y = max(visible.minY, min(oldFrame.maxY, visible.maxY) - height)
      pop.setFrameOrigin(NSPoint(x: x, y: y))
    } else if pop.isVisible && !state.floating {
      anchorCalendar()
    }
    pop.invalidateShadow()
  }

  @objc func tick() {
    state.tick()
    let day = state.today
    var parts = [String]()
    let enabled = defaults.bool(forKey:)
    let showDate = defaults.object(forKey: StatusDisplayPreferences.dateKey) as? Bool ?? true
    let showIcon = defaults.object(forKey: StatusDisplayPreferences.iconKey) as? Bool ?? true
    if showDate {
      if enabled("solar") || (!enabled("weekday") && !enabled("lunar")) {
        parts.append("\(day.m)月\(day.d)日")
      }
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
    status.button?.image = showIcon || !showDate ? icon : nil
    status.button?.imagePosition = .imageLeading
    status.button?.title = parts.joined(separator: " ")
    if !updates.busy { updates.refresh() }
  }
  func application(_ application: NSApplication, open urls: [URL]) {
    guard let url = urls.first, url.scheme == WidgetStore.scheme else { return }
    if url.host == "settings" { showSettings(); return }
    guard url.host == "calendar" || url.host == "holidays" else { return }
    if !pop.isVisible { toggle() }
    state.choosingYear = false
    if let day = Day(url.lastPathComponent), day.allowed { state.day = day }
    state.showingHolidays = url.host == "holidays"
    NSApp.activate()
    pop.makeKeyAndOrderFront(nil)
  }

  @objc func toggle() {
    guard !confirmingQuit else { return }
    if pop.isVisible {
      dismissCalendar()
      return
    }
    tick()
    state.choosingYear = false
    state.day = state.today
    applyMode()
    anchorCalendar()
    NSApp.activate()
    pop.makeKeyAndOrderFront(nil)
    outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [
      .leftMouseDown, .rightMouseDown, .otherMouseDown,
    ]) { [weak self] _ in
      self?.dismissIfNeeded()
    }
  }
  private func anchorCalendar() {
    guard let button = status.button, let bar = button.window,
      let screen = bar.screen ?? NSScreen.main
    else { return }
    let anchor = bar.convertToScreen(button.convert(button.bounds, to: nil))
    let image = button.cell?.imageRect(forBounds: button.bounds) ?? .zero
    let center =
      button.image != nil && !image.isEmpty
      ? bar.convertToScreen(button.convert(image, to: nil)).midX : anchor.midX
    let visible = screen.visibleFrame
    let size = pop.frame.size
    let x = min(max(center - size.width / 2, visible.minX + 6), visible.maxX - size.width - 6)
    let menuBottom = screen.frame.maxY - NSStatusBar.system.thickness
    let top = min(visible.maxY, menuBottom, anchor.minY) - 1
    let y = max(visible.minY + 6, top - size.height)
    let scale = (appliedCalendarSize ?? .medium).scale
    state.pointerX = min(max((center - x.rounded()) / scale, 22), baseCalendarSize.width - 22)
    pop.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
  }
  private func showAppMenu() {
    state.tooltip.cancelButtonHint()
    let menu = NSMenu()
    menu.addItem(withTitle: "设置", action: #selector(showSettings), keyEquivalent: "").target = self
    menu.addItem(withTitle: "退出", action: #selector(requestQuit), keyEquivalent: "").target = self

    // Anchor below the gear even for keyboard activation and floating windows.
    let scale = (appliedCalendarSize ?? .medium).scale
    let anchor = NSPoint(x: pop.frame.maxX - 36 * scale, y: pop.frame.minY + 5 * scale)
    menu.popUp(positioning: nil, at: anchor, in: nil)
  }

  @objc private func requestQuit() {
    guard !confirmingQuit else { return }
    confirmingQuit = true
    // Let the gear menu finish tracking before presenting the modal alert.
    DispatchQueue.main.async { [self] in
      let alert = NSAlert()
      alert.messageText = "退出 Mori Calendar？"
      alert.informativeText = "退出后，菜单栏中的日历将关闭。"
      alert.addButton(withTitle: "取消")
      alert.addButton(withTitle: "退出")
      if pop.isVisible { alert.window.level = pop.level }
      NSApp.activate()
      let response = alert.runModal()
      confirmingQuit = false
      if response == .alertSecondButtonReturn { NSApp.terminate(nil) }
    }
  }

  @objc func showSettings() {
    dismissCalendar()
    if window == nil {
      let w = NSWindow(
        contentViewController: NSHostingController(
          rootView: SettingsView(updates: updates, tooltip: state.tooltip, requestQuit: requestQuit)
        ))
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
