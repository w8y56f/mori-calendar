import AppIntents
import SwiftUI
import WidgetKit

struct KeepWidgetOpen: AppIntent {
  static let title: LocalizedStringResource = "保持日历展开"
  static let isDiscoverable = false

  func perform() async throws -> some IntentResult {
    .result()
  }
}

struct SelectDay: AppIntent {
  static let title: LocalizedStringResource = "选择日期"
  static let isDiscoverable = false
  @Parameter(title: "日期") var key: String

  init() {}
  init(_ day: Day?) { key = day?.key ?? "today" }

  func perform() async throws -> some IntentResult {
    if key == "today" {
      WidgetStore.defaults.removeObject(forKey: WidgetStore.selection)
    } else if let day = Day(key), day.allowed {
      WidgetStore.defaults.set(key, forKey: WidgetStore.selection)
    }
    return .result()
  }
}

struct ToggleDisplay: AppIntent {
  static let title: LocalizedStringResource = "切换日历显示"
  static let isDiscoverable = false
  @Parameter(title: "数字日历") var numeric: Bool

  init() {}
  init(numeric: Bool) { self.numeric = numeric }

  func perform() async throws -> some IntentResult {
    let store = WidgetStore.defaults
    let key = numeric ? WidgetStore.numericCalendar : WidgetStore.showAdjustedHolidays
    let options = WidgetOptions.current()
    store.set(!(numeric ? options.numeric : options.adjusted), forKey: key)
    return .result()
  }
}

extension WidgetOptions {
  static func current() -> WidgetOptions {
    let store = WidgetStore.defaults
    var options = store.data(forKey: WidgetStore.options).flatMap {
      try? JSONDecoder().decode(Self.self, from: $0)
    } ?? Self()
    // Shared switches may change while the app is closed.
    options.numeric = store.object(forKey: WidgetStore.numericCalendar) as? Bool ?? options.numeric
    options.adjusted = store.object(forKey: WidgetStore.showAdjustedHolidays) as? Bool ?? options.adjusted
    return options
  }
}

struct MonthEntry: TimelineEntry {
  let date: Date
  let today: Day
  let selected: Day
  let options: WidgetOptions
  let cells: [Cell]

  struct Cell: Identifiable {
    let id: Day
    let info: Day.Info
    let badge: String?
  }

  init(date: Date, selected: Day?, options: WidgetOptions, terms: [String: String],
       schedule: Schedule, estimated: inout EstimatedHolidays) {
    self.date = date
    let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    today = Day(parts.year!, parts.month!, parts.day!)
    self.selected = selected ?? today
    self.options = options
    let visible = FestivalVisibility(rawValue: options.visibility)
    cells = self.selected.grid(sunday: options.sunday).map { day in
      let badge = options.adjusted ? schedule.badges[day] : estimated.badge(for: day, schedule: schedule)
      return Cell(id: day, info: day.info(terms: terms, visibility: visible), badge: badge)
    }
  }
}

struct MonthProvider: TimelineProvider {
  private static func resource(_ name: String) -> Data {
    try! Data(contentsOf: Bundle.main.url(forResource: name, withExtension: "json")!)
  }
  private static let terms = try! JSONDecoder().decode([String: String].self, from: resource("terms"))
  private static let bundled = try! Schedule(resource("holidays"))

  private func entries(count: Int) -> [MonthEntry] {
    let store = WidgetStore.defaults
    let options = WidgetOptions.current()
    let schedule = store.data(forKey: WidgetStore.holidays).flatMap {
      try? Schedule($0, replacing: Self.bundled)
    } ?? Self.bundled
    let selected = store.string(forKey: WidgetStore.selection).flatMap(Day.init)
    var estimated = EstimatedHolidays(terms: Self.terms)
    let now = Date()
    let calendar = Calendar(identifier: .gregorian)
    let start = calendar.startOfDay(for: now)
    return (0..<count).map { offset in
      let date = offset == 0 ? now : calendar.date(byAdding: .day, value: offset, to: start)!
      return MonthEntry(date: date, selected: selected, options: options, terms: Self.terms,
                        schedule: schedule, estimated: &estimated)
    }
  }

  func placeholder(in context: Context) -> MonthEntry { entries(count: 1)[0] }
  func getSnapshot(in context: Context, completion: @escaping (MonthEntry) -> Void) {
    completion(placeholder(in: context))
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<MonthEntry>) -> Void) {
    completion(Timeline(entries: entries(count: 3), policy: .atEnd))
  }
}

struct MonthView: View {
  let entry: MonthEntry
  @Environment(\.widgetRenderingMode) private var mode
  private var full: Bool { mode == .fullColor }
  private var day: Day { entry.selected }
  private var theme: Color {
    let options = entry.options
    return (CalendarTheme(rawValue: options.theme) ?? .blue).color(custom: options.rgb)
  }
  private let gold = Color(red: 1, green: 0.73, blue: 0)

  var body: some View {
    GeometryReader { box in
      let side = max(74, box.size.width * 0.215)
      let width = (box.size.width - side - 6) / 7
      let height = (box.size.height - 64) / 6
      HStack(spacing: 0) {
        VStack(spacing: 0) {
          HStack(spacing: 0) {
            Link(destination: WidgetStore.link("calendar", day: day)) {
              Text(verbatim: "\(day.y)年\(day.m)月").font(.system(size: 14, weight: .bold))
            }
            Spacer(minLength: 0)
            arrow(-1)
            let away = day != entry.today
            Button(intent: SelectDay(nil)) {
              Text("今天").font(.system(size: 12, weight: .medium))
                .frame(width: 42, height: 24)
                .foregroundStyle(full ? (away ? Color.black : .white) : .primary)
                .background(away && full ? gold : .white.opacity(0.2), in: Capsule())
                .overlay { if away && !full { Capsule().stroke(lineWidth: 1.5) } }
            }
            arrow(1)
          }.foregroundStyle(full ? Color.white : .primary)
            .padding(.leading, 12).padding(.trailing, 3).frame(height: 38)
            .background(full ? theme : .clear)
          HStack(spacing: 0) {
            ForEach(0..<7) { index in
              let w = (index + (entry.options.sunday ? 0 : 1)) % 7
              Text(String(Day.weeks[w])).font(.system(size: 11, weight: .medium))
                .foregroundStyle(w == 0 || w == 6 ? Color.red : .secondary)
                .frame(width: width)
            }
          }.frame(height: 22).frame(maxWidth: .infinity).background(.gray.opacity(0.07))
          ForEach(0..<6) { row in
            HStack(spacing: 0) {
              ForEach(0..<7) { column in
                cell(entry.cells[row * 7 + column], width: width, height: height)
              }
            }
          }
        }.frame(width: width * 7 + 6).padding(.bottom, 4)
        sidebar.frame(width: side, height: box.size.height).background(full ? theme : .clear)
      }.background {
        // Handle otherwise unclaimed taps without launching the containing app.
        Button(intent: KeepWidgetOpen()) {
          Color.clear.contentShape(Rectangle())
        }.accessibilityHidden(true)
      }
    }.buttonStyle(.plain)
  }

  private func arrow(_ offset: Int) -> some View {
    let target = day.add(offset, .month)
    return Button(intent: SelectDay(target)) {
      Image(systemName: offset < 0 ? "chevron.left" : "chevron.right")
        .font(.system(size: 12, weight: .bold)).frame(width: 30, height: 32)
    }.disabled(!target.allowed).accessibilityLabel(offset < 0 ? "上个月" : "下个月")
  }

  private func cell(_ cell: MonthEntry.Cell, width: CGFloat, height: CGFloat) -> some View {
    let item = cell.id
    let info = cell.info
    let today = item == entry.today
    let weekend = item.weekday == 0 || item.weekday == 6
    let tint: Color = cell.badge == "休" ? (entry.options.adjusted ? .red : .green) : .gray
    let numeric = entry.options.numeric
    let holiday = info.names.first
    return Button(intent: SelectDay(item)) {
      VStack(spacing: 0) {
        Text(String(item.d)).font(.system(size: numeric ? 13 : 15, weight: .semibold))
          .foregroundStyle(today && full ? Color.black : weekend ? .red : .primary)
          .overlay(alignment: .topLeading) {
            if numeric { Text(String(item.m)).font(.system(size: 7)).offset(x: -9) }
          }
        if numeric { Text(info.numeric).font(.system(size: 9)) }
        Text(holiday ?? (numeric ? "" : info.short))
          .font(.system(size: numeric ? 9 : 10)).lineLimit(1).minimumScaleFactor(0.7)
          .foregroundStyle(today && full ? Color.black : holiday == nil ? .secondary : .red)
      }
      .frame(width: width - 2, height: height - 2)
      .background(today ? gold : cell.badge == nil ? .clear : tint.opacity(0.1))
      .overlay {
        if item == day || (today && !full) {
          Rectangle().strokeBorder(item == day ? gold : Color.primary, lineWidth: 1.5)
        }
      }
      .overlay(alignment: .topTrailing) {
        if let badge = cell.badge {
          Text(badge).font(.system(size: 8, weight: .bold)).foregroundStyle(.white)
            .frame(width: 10, height: 10).background(tint)
        }
      }.opacity(item.m == day.m || today ? 1 : 0.35)
        .frame(width: width, height: height).contentShape(Rectangle())
    }.disabled(!item.allowed).accessibilityLabel(([item.key, info.full] + info.names + [cell.badge].compactMap { $0 }).joined(separator: " "))
  }

  private func activeBackground(_ active: Bool) -> some View {
    RoundedRectangle(cornerRadius: 6).fill((full ? Color.white : .primary).opacity(active ? 0.28 : 0))
  }

  private var sidebar: some View {
    VStack(spacing: 4) {
      Text(day.week).font(.system(size: 13, weight: .semibold))
        .frame(maxWidth: .infinity).frame(height: 34)
      VStack(spacing: 1) {
        Text(verbatim: "\(day.y)年\(day.m)月").font(.system(size: 10))
        Text(String(day.d)).font(.system(size: 32, weight: .semibold))
      }.frame(maxWidth: .infinity).padding(.vertical, 6).background(gold)
        .foregroundStyle(full ? Color.black : .primary)
      Spacer(minLength: 2)
      if let info = entry.cells.first(where: { $0.id == day })?.info {
        ForEach(info.names, id: \.self) { Text($0).minimumScaleFactor(0.75) }
        Spacer(minLength: 2)
        Text(info.year).lineLimit(1).minimumScaleFactor(0.75)
        Text(info.full)
      }
      Spacer(minLength: 2)
      HStack(spacing: 4) {
        Button(intent: ToggleDisplay(numeric: false)) {
          AdjustmentIcon().stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            .frame(width: 19, height: 19).frame(width: 28, height: 26)
            .background(activeBackground(entry.options.adjusted))
        }.accessibilityLabel(entry.options.adjusted ? "关闭调休安排" : "开启调休安排")
        Link(destination: WidgetStore.link("calendar", day: day)) {
          Image(systemName: "menubar.rectangle").frame(width: 28, height: 26)
        }.accessibilityLabel("打开日历")
      }.font(.system(size: 16))
      HStack(spacing: 4) {
        Button(intent: ToggleDisplay(numeric: true)) {
          Text("123").font(.system(size: 12, weight: .semibold)).frame(width: 28, height: 26)
            .background(activeBackground(entry.options.numeric))
        }.accessibilityLabel(entry.options.numeric ? "切换到传统日历" : "切换到数字日历")
        Link(destination: WidgetStore.link("settings", day: day)) {
          Image(systemName: "gearshape").frame(width: 28, height: 26)
        }.accessibilityLabel("设置")
      }.font(.system(size: 16))
    }.font(.system(size: 11, weight: .medium)).multilineTextAlignment(.center)
      .foregroundStyle(full ? Color.white : .primary)
      .padding(.horizontal, 5).padding(.top, 2).padding(.bottom, 6)
  }
}

@main
struct MoriWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: WidgetStore.kind, provider: MonthProvider()) { entry in
      MonthView(entry: entry).containerBackground(for: .widget) { Color(nsColor: .textBackgroundColor) }
    }
    .configurationDisplayName("Mori Calendar")
    .description("查看月历、农历和节假日，点击日期查看详情。")
    .supportedFamilies([.systemLarge])
    .contentMarginsDisabled()
  }
}
