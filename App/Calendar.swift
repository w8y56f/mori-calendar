import Foundation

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

  func info(terms: [String: String]) -> Info {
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
    var traditional = leap ? nil : HolidayGuide.lunar[month * 100 + n]
    if month == 12 && n >= 29 && Self.lunar.component(.month, from: add(1).date) == 1 {
      traditional = HolidayGuide.eve
    }
    let fixed = HolidayGuide.solar[m * 100 + d]
    let names = [traditional, fixed, terms[key]].compactMap { $0 }
    let numeric = (leap ? "闰" : "") + "\(month).\(n)"
    return Info(year: year, full: lm + ld, short: n == 1 ? lm : ld, numeric: numeric, names: names)
  }
  struct Info {
    let year, full, short, numeric: String
    let names: [String]
  }
}

struct Schedule {
  struct Entry: Decodable {
    let name, start, end: String
    let workdays: [String]
  }
  struct File: Decodable {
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
    101: "元旦", 214: "情人节", 308: "妇女节", 312: "植树节", 501: "劳动节", 504: "青年节", 601: "儿童节", 701: "建党节",
    801: "建军节", 910: "教师节", 1001: "国庆节", 1225: "圣诞节",
  ]
  static let lunar = [
    101: "春节", 115: "元宵节", 202: "龙抬头", 505: "端午节", 707: "七夕", 715: "中元节", 815: "中秋节",
    909: "重阳节", 1208: "腊八节",
  ]
  static let eve = "除夕"
  static let solarRows = solar.sorted { $0.key < $1.key }.map { key, name in
    (name, "\(key / 100) 月 \(key % 100) 日")
  }
  static let lunarRows = lunar.sorted { $0.key < $1.key }.map { key, name in
    let (month, day) = Day.lunarLabels(key / 100, key % 100)
    return (name, month + day)
  } + [(eve, "腊月廿九或三十")]

  static let termRows = [
    ("春", "立春、雨水、惊蛰、春分、清明、谷雨"),
    ("夏", "立夏、小满、芒种、夏至、小暑、大暑"),
    ("秋", "立秋、处暑、白露、秋分、寒露、霜降"),
    ("冬", "立冬、小雪、大雪、冬至、小寒、大寒"),
  ]
  static let termCount = termRows.reduce(0) { $0 + $1.1.split(separator: "、").count }
}
