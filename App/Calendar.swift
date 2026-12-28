import Foundation

struct CalendarClockFormat {
  static let hourKey = "calendarClock24Hour"
  static let secondsKey = "calendarClockSeconds"
  static let periodKey = "calendarClockAMPM"

  let use24: Bool
  let seconds: Bool
  let showPeriod: Bool

  func text(at date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
    let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
    let hour = parts.hour!
    let displayHour = use24 ? hour : (hour + 11) % 12 + 1
    let prefix = !use24 && showPeriod
      ? (hour < 12 ? "上午 " : "下午 ") + String(displayHour)
      : String(format: "%02d", displayHour)
    return prefix + String(format: ":%02d", parts.minute!)
      + (seconds ? String(format: ":%02d", parts.second!) : "")
  }
}

struct Day: Hashable {
  static let solar = calendar(.gregorian), lunar = calendar(.chinese)
  static func calendar(_ id: Calendar.Identifier) -> Calendar {
    var c = Calendar(identifier: id)
    c.timeZone = TimeZone(identifier: "Asia/Shanghai")!
    return c
  }
  static var today: Day {
    let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
    return Day(c.year!, c.month!, c.day!)
  }
  let y: Int, m: Int, d: Int
  init(_ year: Int, _ month: Int, _ day: Int) {
    y = year
    m = month
    d = day
  }
  init(_ date: Date) {
    let c = Self.solar.dateComponents([.year, .month, .day], from: date)
    self.init(c.year!, c.month!, c.day!)
  }
  init?(_ key: String) {
    let a = key.split(separator: "-").compactMap { Int($0) }
    guard a.count == 3, (1800...2150).contains(a[0]), (1...12).contains(a[1]),
      (1...31).contains(a[2])
    else { return nil }
    self.init(a[0], a[1], a[2])
    guard self.key == key, Day(date) == self else { return nil }
  }
  var date: Date { Self.solar.date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }
  var md: String { String(format: "%02d-%02d", m, d) }
  var key: String { "\(y)-\(md)" }
  var allowed: Bool { (1900...2049).contains(y) }
  var weekday: Int { Self.solar.component(.weekday, from: date) - 1 }
  static let weeks = Array("日一二三四五六")
  var week: String { "星期" + String(Self.weeks[weekday]) }
  func add(_ count: Int, _ unit: Calendar.Component = .day) -> Day {
    Day(Self.solar.date(byAdding: unit, value: count, to: date)!)
  }
  func grid(sunday: Bool) -> [Day] {
    let first = Day(y, m, 1)
    let offset = (first.weekday + (sunday ? 0 : 6)) % 7
    return (0..<42).map { first.add($0 - offset) }
  }
  static func lunarLabels(_ month: Int, _ n: Int) -> (String, String) {
    let lm = String(Array("正二三四五六七八九十冬腊")[month - 1]) + "月"
    let ld =
      n == 10
      ? "初十"
      : n == 20
        ? "二十"
        : n == 30 ? "三十" : ["初", "十", "廿"][(n - 1) / 10] + String(Array("十一二三四五六七八九")[n % 10])
    return (lm, ld)
  }

  func info(terms: [String: String], visibility: FestivalVisibility = .init()) -> Info {
    let c = Self.lunar.dateComponents([.month, .day, .year], from: date)
    let i = c.year! - 1
    let n = c.day!
    let month = c.month!
    let year =
      String(Array("甲乙丙丁戊己庚辛壬癸")[i % 10]) + String(Array("子丑寅卯辰巳午未申酉戌亥")[i % 12]) + "年【"
      + String(Array("鼠牛虎兔龙蛇马羊猴鸡狗猪")[i % 12]) + "年】"
    let leap = c.isLeapMonth == true
    let (monthName, ld) = Self.lunarLabels(month, n)
    let lm = (leap ? "闰" : "") + monthName
    let lunarKey = month * 100 + n
    var traditional = leap ? nil : visibility.visible(HolidayGuide.lunar[lunarKey], id: "lunar.\(lunarKey)")
    if month == 12 && n >= 29 && Self.lunar.component(.month, from: add(1).date) == 1 {
      traditional = visibility.visible(HolidayGuide.eve, id: "lunar.eve")
    }
    let solarKey = m * 100 + d
    let fixed = visibility.visible(HolidayGuide.solar[solarKey], id: "solar.\(solarKey)")
    let floating = visibility.visible(HolidayGuide.floating[m]?.name(on: self), id: "weekly.\(m)")
    let term = terms[key].flatMap { visibility.visible($0, id: "term.\($0)") }
    let lunarExtras = leap ? [] : HolidayGuide.extraLunar[lunarKey, default: []].filter(visibility.shows).map { $0.row.name }
    let solarExtras = HolidayGuide.extraSolar[solarKey, default: []].filter(visibility.shows).map { $0.row.name }
    let names = [traditional].compactMap { $0 } + lunarExtras
      + [fixed, floating].compactMap { $0 } + solarExtras + [term].compactMap { $0 }
    let numeric = (leap ? "闰" : "") + "\(month).\(n)"
    return Info(year: year, full: lm + ld, short: n == 1 ? lm : ld, numeric: numeric, names: names)
  }
  struct Info {
    let year, full, short, numeric: String
    let names: [String]
  }
}

struct Schedule {
  struct Entry: Codable {
    let name, start, end: String
    let workdays: [String]
  }
  struct File: Codable {
    let version: Int
    let updatedAt: String
    let years: [String: [Entry]]

    var yearSummary: String {
      let sorted = years.keys.compactMap { Int($0) }.sorted()
      guard var start = sorted.first else { return "" }
      var end = start
      var ranges: [String] = []
      func label() -> String { start == end ? String(start) : "\(start)–\(end)" }
      for year in sorted.dropFirst() {
        if year != end + 1 {
          ranges.append(label())
          start = year
        }
        end = year
      }
      ranges.append(label())
      return ranges.joined(separator: "、")
    }
  }
  let file: File
  private(set) var badges = [Day: String]()
  enum Issue: Error { case invalid }
  init(_ data: Data, replacing old: Schedule? = nil) throws {
    file = try JSONDecoder().decode(File.self, from: data)
    guard file.version > 0, Day(file.updatedAt) != nil, !file.years.isEmpty else {
      throw Issue.invalid
    }
    if let old {
      guard file.version >= old.file.version, Set(old.file.years.keys).isSubset(of: file.years.keys)
      else { throw Issue.invalid }
    }
    for (year, list) in file.years {
      let names = list.map(\.name).joined()
      guard ["元旦", "春节", "清明", "劳动", "端午", "中秋", "国庆"].allSatisfy({ names.contains($0) }) else {
        throw Issue.invalid
      }
      for h in list {
        guard let start = Day(h.start), let end = Day(h.end),
          String(start.y) == year || String(end.y) == year,
          (0...15).contains(
            Day.solar.dateComponents([.day], from: start.date, to: end.date).day ?? -1)
        else { throw Issue.invalid }
        var day = start
        while true {
          guard badges.updateValue("休", forKey: day) == nil else { throw Issue.invalid }
          if day == end { break }
          day = day.add(1)
        }
        for k in h.workdays {
          guard let work = Day(k), abs(work.date.timeIntervalSince(start.date)) < 32 * 86400,
            badges.updateValue("班", forKey: work) == nil
          else { throw Issue.invalid }
        }
      }
    }
  }
}

// Traditional wheels emit discrete ticks. Limit a continuous gesture to one month.
struct MonthScroll {
  private var distance = 0.0
  private var consumed = false
  private var last = -Double.infinity
  mutating func step(
    delta: Double, horizontal: Double, precise: Bool, began: Bool, momentum: Bool, time: Double,
    reversed: Bool
  ) -> Int {
    guard !momentum else { return 0 }
    if began || time - last > 0.24 {
      consumed = false
      distance = 0
    }
    last = time
    guard abs(delta) > abs(horizontal) else { return 0 }
    if precise {
      guard !consumed else { return 0 }
      if distance * delta < 0 { distance = 0 }
      distance += delta
      guard abs(distance) >= 28 else { return 0 }
      consumed = true
    }
    return (delta < 0) != reversed ? 1 : -1
  }
}

/// 按 2025 年起的法定日期推算，周末重合的假日顺延到空闲工作日。
struct EstimatedHolidays {
  private let terms: [String: String]
  private var cache: [Int: Set<Day>] = [:]

  init(terms: [String: String]) { self.terms = terms }

  mutating func badge(for day: Day, schedule: Schedule) -> String? {
    guard day.y >= 2025, schedule.file.years[String(day.y)] != nil else { return nil }
    guard (1...5).contains(day.weekday) else { return nil }
    if cache[day.y] == nil { cache[day.y] = holidays(in: day.y) }
    return cache[day.y]?.contains(day) == true ? "休" : nil
  }

  private func holidays(in year: Int) -> Set<Day> {
    var dates: Set<Day> = [
      Day(year, 1, 1), Day(year, 5, 1), Day(year, 5, 2),
      Day(year, 10, 1), Day(year, 10, 2), Day(year, 10, 3),
    ]
    var day = Day(year, 1, 1)
    while day.y == year {
      let lunar = Day.lunar.dateComponents([.month, .day, .isLeapMonth], from: day.date)
      if lunar.isLeapMonth != true {
        switch (lunar.month, lunar.day) {
        case (1, 1): dates.formUnion((-1...2).map { day.add($0) })
        case (5, 5), (8, 15): dates.insert(day)
        default: break
        }
      }
      if terms[day.key] == "清明" { dates.insert(day) }
      day = day.add(1)
    }
    return Self.addingWeekdayRest(to: dates)
  }

  static func addingWeekdayRest(to dates: Set<Day>) -> Set<Day> {
    var result = dates
    for day in dates where day.weekday == 0 || day.weekday == 6 {
      var next = day.add(1)
      while next.weekday == 0 || next.weekday == 6 || result.contains(next) {
        next = next.add(1)
      }
      result.insert(next)
    }
    return result
  }
}

enum HolidayGuide {
  static let statutory = [
    ("元旦", 1), ("春节", 4), ("清明节", 1), ("劳动节", 2), ("端午节", 1), ("中秋节", 1), ("国庆节", 3),
  ]
  static let total = statutory.reduce(0) { $0 + $1.1 }
  static let solar = [
    101: "元旦", 214: "情人节", 308: "妇女节", 312: "植树节", 401: "愚人节",
    501: "劳动节", 504: "青年节", 601: "儿童节", 701: "建党节",
    801: "建军节", 910: "教师节", 1001: "国庆节", 1031: "万圣夜", 1224: "平安夜", 1225: "圣诞节",
  ]
  static let lunar = [
    101: "春节", 115: "元宵节", 202: "龙抬头", 505: "端午节", 707: "七夕", 715: "中元节", 815: "中秋节",
    909: "重阳节", 1208: "腊八节",
  ]
  static let eve = "除夕"
  struct WeekdayFestival {
    let name: String
    let occurrence: Int
    let weekday: Int

    func name(on day: Day) -> String? {
      (day.d - 1) / 7 + 1 == occurrence && day.weekday == weekday ? name : nil
    }

    var rule: String {
      let ordinal = ["一", "二", "三", "四", "五"][occurrence - 1]
      return "第\(ordinal)个星期\(Day.weeks[weekday])"
    }
  }

  static let floating = [
    5: WeekdayFestival(name: "母亲节", occurrence: 2, weekday: 0),
    6: WeekdayFestival(name: "父亲节", occurrence: 3, weekday: 0),
    11: WeekdayFestival(name: "感恩节", occurrence: 4, weekday: 4),
  ]

  typealias Row = (name: String, date: String, kind: String?)
  enum Category: String, CaseIterable {
    case solar = "公历节日", lunar = "农历节日", terms = "二十四节气"

    var entries: [HolidayGuide.Entry] {
      switch self {
      case .solar: HolidayGuide.solarEntries
      case .lunar: HolidayGuide.lunarEntries
      case .terms: HolidayGuide.termEntries
      }
    }

    var dateTitle: String {
      switch self {
      case .solar: "公历日期"
      case .lunar: "农历日期"
      case .terms: "季节"
      }
    }
  }

  struct Entry: Identifiable {
    let category: Category
    let id: String
    let row: Row
    var defaultVisible = true
  }

  private static let optionalSolar: [(Int, String)] = [
    (110, "中国人民警察节"),
    (305, "学雷锋纪念日"),
    (314, "白色情人节"),
    (315, "国际消费者权益日"),
    (322, "世界水日"),
    (407, "世界卫生日"),
    (415, "全民国家安全教育日"),
    (422, "世界地球日"),
    (423, "世界读书日"),
    (512, "国际护士节"),
    (512, "全国防灾减灾日"),
    (520, "520"),
    (605, "世界环境日"),
    (618, "618"),
    (626, "国际禁毒日"),
    (819, "中国医师节"),
    (1108, "中国记者节"),
    (1111, "光棍节／双十一"),
    (1201, "世界艾滋病日"),
    (1204, "国家宪法日"),
    (1212, "双十二"),
    (701, "香港回归"),
    (707, "七七事变"),
    (815, "日本投降日"),
    (903, "抗战胜利纪念日"),
    (918, "九一八事变"),
    (930, "烈士纪念日"),
    (1025, "台湾光复"),
    (1213, "南京大屠杀死难者国家公祭日"),
    (1220, "澳门回归"),
    (1224, "长津湖胜利"),
  ]

  private static let optionalLunar: [(Int, String)] = [
    (105, "破五"),
    (107, "人日"),
    (120, "天穿节"),
    (303, "上巳节"),
    (408, "佛诞日"),
    (606, "六月六"),
    (1001, "寒衣节"),
    (1015, "下元节"),
    (1223, "北方小年"),
    (1224, "南方小年"),
  ]

  private static func addedEntries(_ items: [(Int, String)], category: Category) -> [(Int, Entry)] {
    items.map { item in
      let (key, name) = item
      let date: String
      if category == .solar {
        date = "\(key / 100) 月 \(key % 100) 日"
      } else {
        let labels = Day.lunarLabels(key / 100, key % 100)
        date = labels.0 + labels.1
      }
      let id = category == .solar ? "added.solar.\(key).\(name)" : "added.lunar.\(key)"
      return (key, Entry(category: category, id: id, row: (name, date, "固定"),
        defaultVisible: category == .lunar && key >= 1223))
    }
  }

  private static let addedSolar = addedEntries(optionalSolar, category: .solar)
  private static let addedLunar = addedEntries(optionalLunar, category: .lunar)
  static let extraSolar = Dictionary(grouping: addedSolar, by: { $0.0 }).mapValues { $0.map { $0.1 } }
  static let extraLunar = Dictionary(grouping: addedLunar, by: { $0.0 }).mapValues { $0.map { $0.1 } }

  static let solarEntries: [Entry] = {
    let fixed = solar.map { key, name in
      (key, Entry(category: .solar, id: "solar.\(key)", row: (name, "\(key / 100) 月 \(key % 100) 日", "固定")))
    }
    let variable = floating.map { month, festival in
      let label = festival.name == "感恩节" ? "感恩节（美国）" : festival.name
      let firstPossibleDay = (festival.occurrence - 1) * 7 + 1
      let entry = Entry(category: .solar, id: "weekly.\(month)", row: (label, "\(month) 月\(festival.rule)", "浮动"))
      return (month * 100 + firstPossibleDay, entry)
    }
    return (fixed + variable + addedSolar).sorted { $0.0 < $1.0 }.map { $0.1 }
  }()
  static let lunarEntries: [Entry] = {
    let fixed = lunar.map { key, name in
      let (month, day) = Day.lunarLabels(key / 100, key % 100)
      return (key, Entry(category: .lunar, id: "lunar.\(key)", row: (name, month + day, "固定")))
    }
    return (fixed + addedLunar).sorted { $0.0 < $1.0 }.map { $0.1 }
      + [Entry(category: .lunar, id: "lunar.eve", row: (eve, "腊月廿九或三十", "浮动"))]
  }()
  static let solarRows = solarEntries.map(\.row)
  static let lunarRows = lunarEntries.map(\.row)

  static let termRows = [
    ("春", "立春、雨水、惊蛰、春分、清明、谷雨"),
    ("夏", "立夏、小满、芒种、夏至、小暑、大暑"),
    ("秋", "立秋、处暑、白露、秋分、寒露、霜降"),
    ("冬", "立冬、小雪、大雪、冬至、小寒、大寒"),
  ]
  static let termEntries = termRows.flatMap { season, names in
    names.components(separatedBy: "、").map { name in
      Entry(category: .terms, id: "term.\(name)", row: (name, season, "浮动"))
    }
  }
  static let allEntries = solarEntries + lunarEntries + termEntries
}

struct FestivalVisibility: RawRepresentable, Equatable {
  static let key = "hiddenFestivalIDs"
  private var hidden: Set<String>

  private static let defaultHidden = Set(HolidayGuide.allEntries.filter { !$0.defaultVisible }.map(\.id))

  init() { hidden = Self.defaultHidden }

  init(rawValue: String) {
    if rawValue.hasPrefix("v2:") {
      hidden = Set(rawValue.dropFirst(3).split(separator: ",").map(String.init))
    } else {
      hidden = Self.defaultHidden.union(rawValue.split(separator: ",").map(String.init))
    }
  }

  var rawValue: String { "v2:" + hidden.sorted().joined(separator: ",") }

  func visible(_ name: String?, id: @autoclosure () -> String) -> String? {
    guard let name else { return nil }
    return hidden.isEmpty || !hidden.contains(id()) ? name : nil
  }

  func shows(_ entry: HolidayGuide.Entry) -> Bool { !hidden.contains(entry.id) }

  func count(in entries: [HolidayGuide.Entry]) -> Int {
    entries.filter(shows).count
  }

  mutating func restoreDefaults(for entries: [HolidayGuide.Entry]) {
    hidden.subtract(entries.map(\.id))
    hidden.formUnion(entries.filter { !$0.defaultVisible }.map(\.id))
  }

  mutating func set(_ entries: [HolidayGuide.Entry], shown: Bool) {
    let ids = entries.map(\.id)
    if shown { hidden.subtract(ids) } else { hidden.formUnion(ids) }
  }
}

struct FestivalFilter: Equatable {
  static let kinds = ["固定", "浮动"]
  static let defaults = ["是", "否"]
  static let states = ["已勾选", "未勾选"]
  var name = ""
  var date = ""
  var kinds = Set(Self.kinds)
  var defaults = Set(Self.defaults)
  var states = Set(Self.states)

  static func normalized(_ text: String) -> String {
    text.filter { !$0.isWhitespace }.lowercased()
  }

  enum SearchScope: String, CaseIterable {
    case all = "搜所有", checked = "搜已勾选", unchecked = "搜未勾选"
  }

  static func search(_ keyword: String, scope: SearchScope = .all,
    visibility: FestivalVisibility = .init()
  ) -> [HolidayGuide.Entry] {
    let query = normalized(keyword)
    return HolidayGuide.allEntries.filter { entry in
      normalized(entry.row.name).contains(query)
        && (scope == .all || visibility.shows(entry) == (scope == .checked))
    }
  }

  func matches(in category: HolidayGuide.Category, visibility: FestivalVisibility) -> [HolidayGuide.Entry] {
    let title = Self.normalized(name)
    let value = Self.normalized(date)
    return category.entries.filter { entry in
      let row = entry.row
      return (title.isEmpty || Self.normalized(row.name).contains(title))
        && (value.isEmpty || Self.normalized(row.date).contains(value))
        && kinds.contains(row.kind ?? "")
        && defaults.contains(entry.defaultVisible ? "是" : "否")
        && states.contains(visibility.shows(entry) ? "已勾选" : "未勾选")
    }
  }
}
