import SwiftUI

enum CalendarSize: String {
  static let preferenceKey = "calendarSize"

  case large, medium, small

  var scale: CGFloat {
    switch self {
    case .large: 1
    case .medium: 0.9
    case .small: 0.8
    }
  }
}

struct TooltipPreferences: Equatable {
  static let maxDelay = 3000
  var enabled = true
  var faster = false
  var first = 500
  var subsequent = 100

  init() {}

  init(store: UserDefaults) {
    enabled = store.object(forKey: "dateTooltipEnabled") as? Bool ?? enabled
    faster = store.object(forKey: "dateTooltipFaster") as? Bool ?? faster
    first = min(Self.maxDelay, max(0, store.object(forKey: "dateTooltipFirst") as? Int ?? first))
    subsequent = min(first, max(0, store.object(forKey: "dateTooltipNext") as? Int ?? subsequent))
  }

  func save(to store: UserDefaults) {
    store.set(enabled, forKey: "dateTooltipEnabled")
    store.set(faster, forKey: "dateTooltipFaster")
    store.set(first, forKey: "dateTooltipFirst")
    store.set(subsequent, forKey: "dateTooltipNext")
  }

  static func validated(_ text: String, previous: Int, maximum: Int) -> Int {
    let negative = text.hasPrefix("-")
    let digits = text.dropFirst(negative ? 1 : 0)
    guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else {
      return previous
    }
    return negative ? 0 : min(Int(digits) ?? maximum, maximum)
  }
}

@MainActor final class DateTooltip: ObservableObject {
  private let store: UserDefaults
  @Published var preferences: TooltipPreferences {
    didSet {
      guard preferences != oldValue else { return }
      preferences.save(to: store)
      reset()
    }
  }
  weak var calendar: NSWindow?
  private var pending: Task<Void, Never>?
  enum Control { case adjustment, holidays, close, numeric, floating, menu }
  private enum Target: Equatable { case date(Day), button(Control) }
  private var hovered: Target?
  private var quickUntil = ContinuousClock.now
  private let label = NSTextField(labelWithString: "")
  private let panel = NSPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)

  init(store: UserDefaults = .standard) {
    self.store = store
    preferences = TooltipPreferences(store: store)
    panel.ignoresMouseEvents = true
    panel.hidesOnDeactivate = false
    panel.hasShadow = true
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.animationBehavior = .none
    let content = NSView()
    content.wantsLayer = true
    content.layer?.backgroundColor = NSColor(white: 0.93, alpha: 1).cgColor
    content.layer?.cornerRadius = 4
    content.layer?.borderWidth = 0.5
    content.layer?.borderColor = NSColor(white: 0.65, alpha: 1).cgColor
    label.font = .systemFont(ofSize: 12)
    label.textColor = .darkGray
    content.addSubview(label)
    panel.contentView = content
  }

  func enter(_ day: Day, text: String) {
    guard preferences.enabled else { return }
    enter(.date(day), text: text)
  }

  func buttonHover(_ control: Control, inside: Bool, text: String) {
    if inside {
      enter(.button(control), text: text)
    } else if hovered == .button(control) {
      hide()
    }
  }

  func cancelButtonHint() {
    if case .button = hovered { hide() }
  }

  private func enter(_ target: Target, text: String) {
    guard hovered != target, calendar?.isVisible == true else { return }
    hide()
    hovered = target
    let milliseconds: Int
    switch target {
    case .button: milliseconds = 500
    case .date:
      let fast = preferences.faster && ContinuousClock.now < quickUntil
      milliseconds = fast ? preferences.subsequent : preferences.first
    }
    if milliseconds == 0 {
      show(text)
      return
    }
    let delay = Duration.milliseconds(milliseconds)
    pending = Task { [weak self] in
      do { try await Task.sleep(for: delay) } catch { return }
      guard let self, !Task.isCancelled, self.hovered == target else { return }
      self.show(text)
    }
  }

  func leave(_ day: Day) {
    // A previous cell's exit may arrive after the next cell's entry.
    if hovered == .date(day) { hide() }
  }

  func reset() {
    hide()
    quickUntil = .now
  }

  private func hide() {
    pending?.cancel()
    pending = nil
    defer { hovered = nil }
    if let parent = panel.parent {
      if case .date = hovered { quickUntil = .now + .milliseconds(500) }
      parent.removeChildWindow(panel)
      panel.orderOut(nil)
    }
  }

  private func show(_ text: String) {
    let mouse = NSEvent.mouseLocation
    guard let calendar, calendar.isVisible, calendar.frame.contains(mouse),
      let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) })
    else { return }
    let visible = screen.visibleFrame.insetBy(dx: 4, dy: 4)
    label.stringValue = text
    label.sizeToFit()
    let width = label.frame.width + 12
    let height = label.frame.height + 6
    let x = max(visible.minX, min(mouse.x + 8, visible.maxX - width))
    let below = mouse.y - height - 18
    let y = below >= visible.minY ? below : min(mouse.y + 12, visible.maxY - height)
    panel.setFrame(NSRect(x: x, y: y, width: width, height: height), display: true)
    label.setFrameOrigin(NSPoint(x: 6, y: 3))
    panel.level = calendar.level
    calendar.addChildWindow(panel, ordered: .above)
    panel.orderFront(nil)
  }
}

@MainActor final class Selection: ObservableObject {
  @Published var floating = false
  @Published var pointerX: CGFloat = 247.5
  let tooltip = DateTooltip()
  @Published private(set) var feedback: String?
  private var feedbackTask: Task<Void, Never>?

  func notify(_ message: String) {
    feedbackTask?.cancel()
    feedback = message
    feedbackTask = Task { [weak self] in
      do { try await Task.sleep(for: .milliseconds(2500)) } catch { return }
      guard !Task.isCancelled else { return }
      self?.feedback = nil
    }
  }

  func clearFeedback() {
    feedbackTask?.cancel()
    feedbackTask = nil
    feedback = nil
  }

  @Published var hoveredControl: DateTooltip.Control?
  @Published var showingHolidays = false
  @Published var choosingYear = false {
    didSet {
      if choosingYear {
        hoveredControl = nil
        tooltip.reset()
      }
    }
  }
  @Published var day = Day.today {
    didSet { if day.y != oldValue.y || day.m != oldValue.m { tooltip.reset() } }
  }
  @Published var today = Day.today
  lazy var estimated = EstimatedHolidays(terms: terms)
  let terms = try! JSONDecoder().decode(
    [String: String].self,
    from: Data(contentsOf: Bundle.main.url(forResource: "terms", withExtension: "json")!))
  func tick() {
    let current = Day.today
    if current != today {
      if day == today { day = current }
      today = current
    }
  }
}

private struct CalendarClock: View {
  @AppStorage(CalendarClockFormat.hourKey) private var use24 = true
  @AppStorage(CalendarClockFormat.secondsKey) private var seconds = false
  @AppStorage(CalendarClockFormat.periodKey) private var showPeriod = false

  var body: some View {
    let format = CalendarClockFormat(use24: use24, seconds: seconds, showPeriod: showPeriod)
    let interval: TimeInterval = seconds ? 1 : 60
    let start = Date(timeIntervalSince1970: floor(Date.now.timeIntervalSince1970 / interval) * interval)
    TimelineView(.periodic(from: start, by: interval)) { context in
      Text(verbatim: format.text(at: context.date))
        .font(.system(size: 27, weight: .light)).monospacedDigit()
        .lineLimit(1).minimumScaleFactor(0.45)
        .frame(width: 100, height: 33)
    }.id(seconds)
  }
}

struct Panel: View {
  @AppStorage(FestivalVisibility.key) private var visibility = FestivalVisibility()
  @ObservedObject var state: Selection
  @ObservedObject var updates: Updates
  @AppStorage("sunday") var sunday = false
  @AppStorage(WidgetStore.showAdjustedHolidays, store: WidgetStore.defaults) private var showAdjustedHolidays = true
  @AppStorage(WidgetStore.numericCalendar, store: WidgetStore.defaults) private var numericCalendar = false
  @State var hover: Day?
  let showAppMenu: () -> Void
  let toggleFloating: () -> Void
  let dismiss: () -> Void
  @ViewBuilder private var dragArea: some View {
    if state.floating {
      Color.clear.contentShape(Rectangle()).gesture(WindowDragGesture())
    }
  }
  @AppStorage("calendarTheme") private var theme = CalendarTheme.blue
  @AppStorage("customRGB") private var customRGB = CalendarTheme.defaultRGB
  private var themeColor: Color { theme.color(custom: customRGB) }
  let todayYellow = Color(red: 1, green: 0.73, blue: 0)
  let red = Color(red: 0.95, green: 0.18, blue: 0.18)
  var day: Day { state.day }
  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 0) {
        HStack(spacing: 0) {
          Button {
            state.choosingYear.toggle()
          } label: {
            HStack(spacing: 0) {
              Text(String(day.y)).font(.system(size: 16)).padding(.leading, 10)
              Spacer()
              Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                .frame(width: 19, height: 19)
                .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
                .padding(.trailing, 2)
            }.foregroundStyle(Color(white: 0.18)).frame(width: 84, height: 23)
              .background(.white, in: RoundedRectangle(cornerRadius: 6)).contentShape(Rectangle())
          }.accessibilityLabel("选择年份").padding(.leading, 20)
          Spacer(minLength: 0)
          arrow(-1)
          Text(day.md).font(.system(size: 17, weight: .semibold)).monospacedDigit().frame(width: 66)
          arrow(1)
          Spacer(minLength: 0)
          Button {
            state.day = state.today
          } label: {
            Text("返回今天").foregroundStyle(.black.opacity(0.75)).frame(width: 74, height: 26)
              .background(
                day == state.today ? Color.white : todayYellow, in: RoundedRectangle(cornerRadius: 4)
              )
              .contentShape(Rectangle())
          }
        }.buttonStyle(.plain).foregroundStyle(.white).frame(height: 48).background { dragArea }
        HStack(spacing: 0) {
          ForEach(0..<7) { i in
            let w = (i + (sunday ? 0 : 1)) % 7
            Text("周" + String(Day.weeks[w])).foregroundStyle(
              w == 0 || w == 6 ? red : Color.secondary
            ).frame(maxWidth: .infinity)
          }
        }.padding(.horizontal, 7).frame(height: 29).background(Color(white: 0.97))
        Divider().background(Color.white)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3
        ) {
          ForEach(day.grid(sunday: sunday), id: \.self) { item in cell(item) }
        }.padding(7).background(.white)
      }.frame(width: 385)
        .allowsHitTesting(!state.showingHolidays)
        .accessibilityHidden(state.showingHolidays)
        .overlay {
          if state.showingHolidays {
            HolidayGuideView(theme: themeColor)
          }
        }
      VStack(spacing: 0) {
        CalendarClock()
        Text(day.week).font(.system(size: 14, weight: .semibold)).padding(.vertical, 9)
        VStack(spacing: 0) {
          Text(verbatim: "\(day.y)年\(day.m)月")
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
          Text(String(day.d)).font(.system(size: 40, weight: .medium))
        }
        .foregroundStyle(.white)
        .frame(width: 84, height: 76)
        .background(todayYellow)
        let info = day.info(terms: state.terms, visibility: visibility)
        Spacer().overlay {
          VStack(spacing: 3) {
            ForEach(info.names, id: \.self) { name in
              Text(name).lineLimit(1).minimumScaleFactor(0.75)
            }
          }
          .frame(width: 100)
          .allowsHitTesting(false)
        }
        Text(info.year)
        Text(info.full).padding(.top, 7)
        Spacer().overlay {
          if let message = state.feedback {
            Text(message).font(.system(size: 11, weight: .medium))
              .multilineTextAlignment(.center).lineSpacing(3)
              .frame(width: 100).fixedSize(horizontal: false, vertical: true)
              .transition(.opacity).allowsHitTesting(false)
          }
        }.animation(.easeInOut(duration: 0.15), value: state.feedback)
        VStack(spacing: 0) {
          HStack(spacing: 4) {
            let hint = showAdjustedHolidays ? "关闭调休安排" : "开启调休安排"
            Button {
              showAdjustedHolidays.toggle()
              state.notify(showAdjustedHolidays ? "已开启调休安排" : "已关闭调休安排\n显示推算假期")
            } label: {
              AdjustmentIcon()
                .stroke(style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
                .foregroundStyle(showAdjustedHolidays ? Color(nsColor: .systemYellow) : Color.white)
                .frame(width: 20, height: 20)
                .frame(width: 30, height: 30).contentShape(Rectangle())
            }.buttonStyle(.plain).sidebarHint(.adjustment, hint, state)
            let guideHint = state.showingHolidays ? "返回日历" : "查看中国假期"
            Button {
              hover = nil
              state.tooltip.reset()
              state.showingHolidays.toggle()
            } label: {
              footerIcon(state.showingHolidays ? Self.activeGuideIcon : Self.guideIcon)
            }.buttonStyle(.plain).accessibilityLabel(guideHint)
              .sidebarHint(.holidays, guideHint, state)
            Button(action: dismiss) {
              footerIcon(Self.closeIcon)
            }.buttonStyle(.plain).sidebarHint(.close, "收起日历", state)
          }
          HStack(spacing: 4) {
            let modeHint = numericCalendar ? "切换到传统日历" : "切换到数字日历"
            Button {
              numericCalendar.toggle()
              state.notify(numericCalendar ? "已切换为数字日历\n数字下方为农历日期" : "已切换为传统日历")
            } label: {
              footerIcon(numericCalendar ? Self.activeNumericIcon : Self.numericIcon)
            }.buttonStyle(.plain).sidebarHint(.numeric, modeHint, state)
            Button {
              toggleFloating()
              state.notify(state.floating ? "已切换为浮动模式\n可拖动日历窗口" : "已切换为固定模式")
            } label: {
              footerIcon(state.floating ? Self.activeFloatingIcon : Self.floatingIcon)
            }.buttonStyle(.plain)
              .sidebarHint(.floating, state.floating ? "切换到固定模式" : "切换到浮动模式", state)
            Button(action: showAppMenu) {
              footerIcon(Self.gearIcon)
            }.buttonStyle(.plain)
              .sidebarHint(.menu, "应用菜单", state)
          }
        }
      }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).padding(.top, 12)
        .padding(.bottom, 5).frame(width: 110).overlay { dragArea.padding(.bottom, 72) }
    }.fixedSize(horizontal: true, vertical: true).background(themeColor).clipShape(
      RoundedRectangle(cornerRadius: 16, style: .continuous)
    )
    .overlay(alignment: .topLeading) {
      if state.choosingYear {
        ZStack(alignment: .topLeading) {
          Color.clear.contentShape(Rectangle()).onTapGesture { state.choosingYear = false }
          yearList.offset(x: 20, y: 37)
        }
      }
    }
    .padding(.top, 11)
    .overlay(alignment: .topLeading) {
      Path { path in
        let x = state.pointerX
        path.move(to: CGPoint(x: x - 21, y: 11))
        path.addCurve(
          to: CGPoint(x: x, y: 0), control1: CGPoint(x: x - 11, y: 11),
          control2: CGPoint(x: x - 6, y: 0))
        path.addCurve(
          to: CGPoint(x: x + 21, y: 11), control1: CGPoint(x: x + 6, y: 0),
          control2: CGPoint(x: x + 11, y: 11))
        path.closeSubpath()
      }.fill(Color(white: 0.93)).opacity(state.floating ? 0 : 1).allowsHitTesting(false)
    }
    .preferredColorScheme(.light)
  }
  private static let numericIcon = tintedSymbol("textformat.123", color: .white)
  private static let activeNumericIcon = tintedSymbol("textformat.123", color: .systemYellow)
  private static let floatingIcon = tintedSymbol("macwindow.on.rectangle", color: .white)
  private static let activeFloatingIcon = tintedSymbol(
    "macwindow.on.rectangle", color: .systemYellow)
  private static let guideIcon = tintedSymbol("calendar.badge.clock", color: .white)
  private static let activeGuideIcon = tintedSymbol("calendar.badge.clock", color: .systemYellow)
  private static let closeIcon = tintedSymbol("xmark.circle", color: .white)
  private static let gearIcon = tintedSymbol("gearshape", color: .white)

  private static func tintedSymbol(_ name: String, color: NSColor) -> NSImage {
    let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
    let image = symbol.withSymbolConfiguration(.init(paletteColors: [color])) ?? symbol
    image.isTemplate = false
    return image
  }

  private func footerIcon(_ image: NSImage) -> some View {
    Image(nsImage: image)
      .renderingMode(.original)
      .resizable()
      .scaledToFit()
      .frame(width: 20, height: 20)
      .frame(width: 30, height: 30)
      .contentShape(Rectangle())
  }

  @State private var hoveredYear: Int?
  private var yearList: some View {
    ScrollViewReader { proxy in
      ScrollView {
        VStack(spacing: 0) {
          ForEach(1900...2049, id: \.self) { year in
            Button {
              state.day = day.add(year - day.y, .year)
              state.choosingYear = false
            } label: {
              Text(String(year)).font(.system(size: 15)).monospacedDigit()
                .frame(maxWidth: .infinity).frame(height: 22)
                .foregroundStyle(year == day.y ? Color.white : Color.primary)
                .background(
                  year == day.y
                    ? themeColor : hoveredYear == year ? Color.black.opacity(0.08) : Color.clear,
                  in: RoundedRectangle(cornerRadius: 5)
                )
                .contentShape(Rectangle())
            }.buttonStyle(.plain).id(year).onHover { over in hoveredYear = over ? year : nil }
          }
        }.padding(.horizontal, 5)
      }.frame(width: 100, height: 110).padding(.vertical, 4)
        .background(Color(white: 0.94), in: RoundedRectangle(cornerRadius: 11))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(.black.opacity(0.16)))
        .shadow(color: .black.opacity(0.24), radius: 7, y: 3)
        .onAppear {
          hoveredYear = nil
          proxy.scrollTo(day.y, anchor: .center)
        }
    }

  }
  @State private var hoveredArrow: Int?

  func arrow(_ n: Int) -> some View {
    let target = day.add(n, .month)
    let turnPage = {
      if target.allowed { state.day = target }
    }
    return Button(action: turnPage) {
      Image(systemName: n < 0 ? "chevron.left" : "chevron.right").font(
        .system(size: 14, weight: .medium)
      ).frame(width: 56, height: 48).contentShape(Rectangle())
    }
    .iconHoverBackground(hoveredArrow == n && target.allowed && !state.choosingYear)
    .disabled(!target.allowed)
    .accessibilityLabel(n < 0 ? "上个月" : "下个月")
    .overlay {
      if state.floating {
        FloatingArrowHitArea(onClick: turnPage)
          .accessibilityHidden(true)
      }
    }
    .onHover { inside in
      if inside {
        hoveredArrow = n
      } else if hoveredArrow == n {
        hoveredArrow = nil
      }
    }
  }
  func cell(_ item: Day) -> some View {
    let info = item.info(terms: state.terms, visibility: visibility)
    let details = ([item.key, info.full] + info.names).joined(separator: " · ")
    let badge = showAdjustedHolidays
      ? updates.schedule.badges[item]
      : state.estimated.badge(for: item, schedule: updates.schedule)
    let weekend = item.weekday == 0 || item.weekday == 6
    let outside = item.m != day.m
    let isToday = item == state.today
    let restColor = showAdjustedHolidays ? red : Color(red: 0.05, green: 0.54, blue: 0.29)
    let tint = badge == "休" ? restColor : Color.gray
    return Button {
      state.day = item
    } label: {
      let dateColor = isToday ? Color.white : (weekend ? red : Color(white: 0.2))
      let lunarColor = isToday ? Color.white : Color(white: 0.32)
      let festivalColor = isToday ? Color.white : red
      VStack(spacing: numericCalendar ? 0 : 2) {
        Text(String(item.d))
          .font(.system(size: numericCalendar ? 16 : 17, weight: .medium))
          .foregroundStyle(dateColor)
          .overlay(alignment: .topLeading) {
            if numericCalendar {
              Text(String(item.m))
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(dateColor)
                .fixedSize()
                .frame(width: 12, alignment: .trailing)
                .offset(x: -13, y: -1)
            }
          }
        if numericCalendar {
          Text(info.numeric).font(.system(size: 11)).foregroundStyle(lunarColor)
          Text(info.names.first ?? "").font(.system(size: 10)).foregroundStyle(festivalColor)
            .lineLimit(1).minimumScaleFactor(0.8).frame(height: 13)
        } else {
          Text(info.names.first ?? info.short).font(.system(size: 11)).lineLimit(1)
            .minimumScaleFactor(0.75).foregroundStyle(
              info.names.isEmpty ? lunarColor : festivalColor)
        }
      }
      .frame(maxWidth: .infinity).frame(height: 48)
      .opacity(outside && !isToday ? 0.25 : 1)
      .background(isToday ? todayYellow : (badge != nil ? tint.opacity(0.08) : Color.clear))
      .background(!isToday && hover == item ? Color.orange.opacity(0.1) : Color.clear)
      .overlay(alignment: .topTrailing) {
        if let badge {
          Text(badge).font(.system(size: 10)).foregroundStyle(.white).frame(width: 13, height: 13)
            .background(tint)
        }
      }
      .overlay {
        if !isToday && item == day {
          Rectangle().strokeBorder(todayYellow, lineWidth: 1.5)
        }
      }
      .contentShape(Rectangle())
    }.buttonStyle(.plain).disabled(!item.allowed)
      .onHover { inside in
        if inside && !state.choosingYear {
          hover = item
          state.tooltip.enter(item, text: details)
        } else {
          if hover == item { hover = nil }
          state.tooltip.leave(item)
        }
      }
      .accessibilityHint(details)
  }
}

private struct FloatingArrowHitArea: NSViewRepresentable {
  let onClick: () -> Void

  func makeNSView(context: Context) -> HitView { HitView() }

  func updateNSView(_ view: HitView, context: Context) {
    view.onClick = onClick
  }

  final class HitView: NSView {
    var onClick: (() -> Void)?
    private var press: (pointer: NSPoint, windowOrigin: NSPoint)?
    private var didDrag = false

    override func mouseDown(with event: NSEvent) {
      guard let window else { return }
      press = (window.convertPoint(toScreen: event.locationInWindow), window.frame.origin)
      didDrag = false
    }

    override func mouseDragged(with event: NSEvent) {
      guard let press, let window else { return }
      // Use screen coordinates so moving the panel does not change the drag origin.
      let pointer = NSEvent.mouseLocation
      let dx = pointer.x - press.pointer.x
      let dy = pointer.y - press.pointer.y
      guard didDrag || hypot(dx, dy) >= 5 else { return }
      didDrag = true
      window.setFrameOrigin(
        NSPoint(x: press.windowOrigin.x + dx, y: press.windowOrigin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
      guard press != nil else { return }
      press = nil
      if !didDrag && bounds.contains(convert(event.locationInWindow, from: nil)) {
        onClick?()
      }
    }
  }
}


private extension View {
  func iconHoverBackground(_ highlighted: Bool) -> some View {
    background {
      RoundedRectangle(cornerRadius: 6)
        .fill(Color.black.opacity(highlighted ? 0.12 : 0))
        .frame(width: 30, height: 30)
        .animation(.easeInOut(duration: 0.1), value: highlighted)
        .allowsHitTesting(false)
    }
  }

  @MainActor func sidebarHint(_ control: DateTooltip.Control, _ text: String, _ state: Selection) -> some View {
    let highlighted = state.hoveredControl == control
    return contentShape(Rectangle())
      .iconHoverBackground(highlighted)
      .onHover { inside in
        let active = inside && !state.choosingYear
        if active {
          state.hoveredControl = control
        } else if state.hoveredControl == control {
          state.hoveredControl = nil
        }
        state.tooltip.buttonHover(control, inside: active, text: text)
      }
      .accessibilityLabel(text)
  }
}

private struct HolidayGuideView: View {
  private enum Tab: String, CaseIterable {
    case statutory = "法定假日", solar = "公历节日", lunar = "农历节日", terms = "二十四节气"
  }

  let theme: Color
  @State private var tab = Tab.statutory

  private var rows: [HolidayGuide.Row] {
    switch tab {
    case .statutory: HolidayGuide.statutory.map { ($0.0, "\($0.1) 天", nil) }
    case .solar: HolidayGuide.solarRows
    case .lunar: HolidayGuide.lunarRows
    case .terms: HolidayGuide.termRows.map { ($0.0, $0.1, nil) }
    }
  }

  private var valueHeader: String {
    switch tab {
    case .statutory: "法定天数"
    case .solar: "公历日期"
    case .lunar: "农历日期"
    case .terms: "节气"
    }
  }

  private func row(_ name: String, _ value: String, kind: String? = nil) -> some View {
    HStack(spacing: 8) {
      if let kind {
        Text(name).frame(width: 110, alignment: .leading)
        Text(value).monospacedDigit().frame(width: 145, alignment: .leading)
        Text(kind).frame(width: 58, alignment: .leading)
      } else if tab == .terms {
        Text(name).frame(width: 48, alignment: .leading)
        Text(value).frame(maxWidth: .infinity, alignment: .leading)
      } else {
        Text(name)
        Spacer()
        Text(value).monospacedDigit()
      }
    }
    .lineLimit(1).minimumScaleFactor(0.9)
    .padding(.horizontal, 18).frame(maxWidth: .infinity, alignment: .leading).frame(height: 30)
  }

  var body: some View {
    let items = rows
    let typeHeader = tab == .solar || tab == .lunar ? "日期类型" : nil
    VStack(spacing: 0) {
      HStack(spacing: 0) {
        ForEach(Tab.allCases, id: \.self) { item in
          Button {
            tab = item
          } label: {
            Text(item.rawValue)
              .fontWeight(tab == item ? .semibold : .regular)
              .frame(maxWidth: .infinity).frame(height: 40)
              .overlay(alignment: .bottom) {
                if tab == item { Capsule().fill(theme).frame(width: 54, height: 3) }
              }.contentShape(Rectangle())
          }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? .isSelected : [])
        }
      }.background(Color(white: 0.93))
      row(tab == .terms ? "季节" : "节日", valueHeader, kind: typeHeader)
        .fontWeight(.semibold).background(theme.opacity(0.12))
      ScrollView {
        VStack(spacing: 0) {
          ForEach(items.indices, id: \.self) { index in
            let item = items[index]
            row(item.name, item.date, kind: item.kind)
              .background(index.isMultiple(of: 2) ? Color.white : Color(white: 0.97))
          }
          if tab == .statutory {
            row("合计", "\(HolidayGuide.total) 天").bold().background(theme.opacity(0.12))
          }
        }
      }.id(tab)
    }.font(.system(size: 13)).foregroundStyle(.primary).background(.white)
  }
}
