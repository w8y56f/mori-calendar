import Foundation

let data = try Data(contentsOf: URL(fileURLWithPath: "App/holidays.json"))
let terms = try JSONDecoder().decode(
  [String: String].self, from: Data(contentsOf: URL(fileURLWithPath: "App/terms.json")))
let schedule = try Schedule(data)
for s in ["2026-09-20", "2026-10-10", "2027-09-26", "2027-10-09"] {
  precondition(schedule.badges[Day(s)!] == "班")
}
for (start, count) in [("2026-09-25", 3), ("2026-10-01", 7), ("2027-02-05", 9)] {
  for n in 0..<count { precondition(schedule.badges[Day(start)!.add(n)] == "休") }
}
let sept = Day(2026, 9, 21)
precondition(sept.grid(sunday: false)[40] == Day(2026, 10, 10))
precondition(sept.grid(sunday: true).first!.weekday == 0)
precondition(sept.info(terms: terms).full == "八月十一")
let grainRain = Day(2026, 4, 20).info(terms: terms)
precondition(grainRain.numeric == "3.4" && grainRain.names.first == "谷雨")
precondition(Day(2025, 7, 26).info(terms: terms).numeric == "闰6.2")
let christmas = Day(2026, 12, 25).info(terms: terms)
precondition(christmas.numeric == "11.17" && christmas.names.first == "圣诞节")
let overlap = Day(2020, 10, 1).info(terms: terms)
precondition(overlap.numeric == "8.15" && overlap.names == ["中秋节", "国庆节"])
for (key, names) in [
  ("2026-12-27", []), ("2026-12-25", ["圣诞节"]), ("2026-12-22", ["冬至"]),
  ("2026-03-20", ["龙抬头", "春分"]), ("2027-08-08", ["七夕", "立秋"]),
  ("2027-10-08", ["重阳节", "寒露"]),
] {
  precondition(Day(key)!.info(terms: terms).names == names, key)
}
precondition(Day(2026, 9, 25).info(terms: terms).names.contains("中秋节"))
precondition(Day(2027, 2, 5).info(terms: terms).names.contains("除夕"))
precondition(Day(2025, 7, 25).info(terms: terms).full == "闰六月初一")
precondition(Day(2024, 2, 29).add(1, .year) == Day(2025, 2, 28))
precondition(!Day(1900, 1, 1).add(-1, .month).allowed && !Day(2049, 12, 1).add(1, .month).allowed)
precondition(terms["2026-09-23"] == "秋分")
for y in 1900...2049 {
  precondition(terms.keys.filter { $0.hasPrefix(String(y)) }.count == 24)
  for m in 1...12 { precondition(Day(y, m, 1).grid(sunday: false).count == 42) }
}
for bad in [
  "{}",
  String(decoding: data, as: UTF8.self).replacingOccurrences(of: "2026-09-20", with: "2026-10-01"),
] {
  precondition((try? Schedule(Data(bad.utf8), replacing: schedule)) == nil)
}
print("日历和节假日数据验证通过")

var wheel = MonthScroll()
func turn(
  _ dy: Double, precise: Bool = false, begin: Bool = false, momentum: Bool = false,
  reverse: Bool = false, dx: Double = 0
) -> Int {
  wheel.step(
    delta: dy, horizontal: dx, precise: precise, began: begin, momentum: momentum, time: 1,
    reversed: reverse)
}
precondition(turn(-1) == 1 && turn(1) == -1)
precondition(turn(-1, reverse: true) == -1 && turn(1, reverse: true) == 1)
precondition(turn(12, precise: true, begin: true) == 0 && turn(18, precise: true) == -1)
precondition(turn(50, precise: true) == 0 && turn(80, precise: true, momentum: true) == 0)
precondition(turn(-44, precise: true, begin: true) == 1 && turn(1, dx: 20) == 0)
print("滚轮与触控板测试通过")

var estimated = EstimatedHolidays(terms: terms)
for (year, ranges) in [
  2026: [(1, 1, 1), (2, 16, 4), (4, 6, 1), (5, 1, 1), (5, 4, 1), (6, 19, 1), (9, 25, 1), (10, 1, 2), (10, 5, 1)],
  2027: [(1, 1, 1), (2, 5, 1), (2, 8, 3), (4, 5, 1), (5, 3, 2), (6, 9, 1), (9, 15, 1), (10, 1, 1), (10, 4, 2)],
] {
  var expected = Set<Day>()
  for (month, start, count) in ranges {
    for offset in 0..<count { expected.insert(Day(year, month, start + offset)) }
  }
  precondition(expected.count == 13)
  var date = Day(year, 1, 1)
  while date.y == year {
    let badge = estimated.badge(for: date, schedule: schedule)
    precondition(badge == (expected.contains(date) ? "休" : nil), date.key)
    date = date.add(1)
  }
}
precondition(estimated.badge(for: Day(2025, 1, 1), schedule: schedule) == nil)
let saturday = Day(2026, 1, 31)
precondition(EstimatedHolidays.addingWeekdayRest(to: [saturday, saturday.add(2)]) ==
  [saturday, saturday.add(2), saturday.add(3)])
print("调休关闭模式与跨月补假测试通过")

for (years, expected) in [
  (["2026"], "2026"),
  (["2027", "2026"], "2026–2027"),
  (["2029", "2026", "2027"], "2026–2027、2029"),
  (["2026", "2027", "2029", "2030"], "2026–2027、2029–2030"),
  (["2026", "2028", "2029", "2030"], "2026、2028–2030"),
  ((2026...2035).map(String.init), "2026–2035"),
] {
  let file = Schedule.File(version: 1, updatedAt: "", years: Dictionary(uniqueKeysWithValues: years.map { ($0, []) }))
  precondition(file.yearSummary == expected)
}
print("节假日年份区间显示测试通过")

precondition(HolidayGuide.statutory.map { $0.1 } == [1, 4, 1, 2, 1, 1, 3])
precondition(HolidayGuide.total == 13)
precondition(HolidayGuide.solarRows.count == 49)
precondition(HolidayGuide.solarRows.filter { $0.kind == "浮动" }.map { $0.date } ==
  ["5 月第二个星期日", "6 月第三个星期日", "11 月第四个星期四"])
precondition(HolidayGuide.solarRows.filter { $0.kind == "固定" }.count == 46)
precondition(HolidayGuide.lunarRows.count == 20 && HolidayGuide.lunarRows[0] == ("春节", "正月初一", "固定"))
precondition(HolidayGuide.lunarRows.dropLast().allSatisfy { $0.kind == "固定" })
precondition(HolidayGuide.lunarRows[19] == ("除夕", "腊月廿九或三十", "浮动"))
for (date, name) in [
  ("2026-04-01", "愚人节"), ("2026-10-31", "万圣夜"), ("2026-12-24", "平安夜"),
  ("2025-05-11", "母亲节"), ("2025-06-15", "父亲节"), ("2025-11-27", "感恩节"),
  ("2026-05-10", "母亲节"), ("2026-06-21", "父亲节"), ("2026-11-26", "感恩节"),
  ("2027-05-09", "母亲节"), ("2027-06-20", "父亲节"), ("2027-11-25", "感恩节"),
] {
  let day = Day(date)!
  precondition(day.info(terms: terms).names.contains(name), date)
  for offset in [-7, -1, 1, 7] {
    precondition(!day.add(offset).info(terms: terms).names.contains(name), date)
  }
}
precondition(Day(2026, 6, 21).info(terms: terms).names == ["父亲节", "夏至"])
precondition(HolidayGuide.termRows.map { $0.0 } == ["春", "夏", "秋", "冬"])
let seasonalTerms = HolidayGuide.termRows.flatMap { row -> [String] in
  let names = row.1.components(separatedBy: "、")
  precondition(names.count == 6 && names.first == "立" + row.0)
  return names
}
precondition(Set(seasonalTerms).count == 24)
for year in 1900...2049 {
  let dates = terms.keys.filter { $0.hasPrefix("\(year)-") }.sorted()
  let names = dates.compactMap { terms[$0] }
  precondition(Array(names.dropFirst(2) + names.prefix(2)) == seasonalTerms)
}
print("中国假期速查测试通过")

let catalog = HolidayGuide.allEntries
precondition(catalog.count == 93 && Set(catalog.map(\.id)).count == 93)
var visibility = FestivalVisibility()
precondition(visibility.count(in: catalog) == 54)
let doubleDay = Day(2027, 10, 8)
let chongyang = catalog.first { $0.row.name == "重阳节" }!
visibility.set([chongyang], shown: false)
precondition(visibility.count(in: HolidayGuide.lunarEntries) == 11)
precondition(visibility.count(in: catalog) == 53)
precondition(doubleDay.info(terms: terms, visibility: visibility).names == ["寒露"])
visibility.set(HolidayGuide.termEntries, shown: false)
let filtered = doubleDay.info(terms: terms, visibility: visibility)
precondition(filtered.names.isEmpty && filtered.short == "初九" && filtered.numeric == "9.9")
visibility.set(HolidayGuide.lunarEntries, shown: true)
precondition(doubleDay.info(terms: terms, visibility: visibility).names == ["重阳节"])
precondition(visibility.count(in: catalog) == 38)
let suite = "FestivalTests." + UUID().uuidString
let preferences = UserDefaults(suiteName: suite)!
preferences.set(visibility.rawValue, forKey: FestivalVisibility.key)
let restored = FestivalVisibility(rawValue: preferences.string(forKey: FestivalVisibility.key)!)
preferences.removePersistentDomain(forName: suite)
precondition(restored == visibility)
visibility.set(catalog, shown: false)
precondition(visibility.count(in: catalog) == 0)
precondition(catalog.allSatisfy { !visibility.shows($0) })
precondition(FestivalVisibility(rawValue: visibility.rawValue).count(in: catalog) == 0)
for year in 2026...2027 {
  var date = Day(year, 1, 1)
  while date.y == year {
    precondition(date.info(terms: terms, visibility: visibility).names.isEmpty, date.key)
    date = date.add(1)
  }
}
precondition(estimated.badge(for: Day(2026, 4, 6), schedule: schedule) == "休")
precondition(schedule.badges[Day(2026, 10, 1)] == "休")
precondition(HolidayGuide.solarRows.count == 49 && HolidayGuide.lunarRows.count == 20)
visibility.set(catalog, shown: true)
precondition(visibility.rawValue == "v2:")
print("节日显示、分类计数、偏好保存与重叠日期测试通过")

let springResults = FestivalFilter.search(" 春 ")
precondition(springResults.map { $0.row.name } == ["春节", "立春", "春分"])
precondition(springResults.map { $0.category } == [.lunar, .terms, .terms])
precondition(FestivalFilter.search("美国").map { $0.row.name } == ["感恩节（美国）"])
precondition(FestivalFilter.search("星期日").isEmpty)
var criteria = FestivalFilter()
func matchingNames(_ category: HolidayGuide.Category) -> [String] {
  criteria.matches(in: category, visibility: visibility).map { $0.row.name }
}
criteria.name = "亲"
criteria.date = "星期 日"
precondition(matchingNames(.solar) == ["母亲节", "父亲节"])
criteria.date = "5月"
precondition(matchingNames(.solar) == ["母亲节"])
criteria.name = ""
precondition(matchingNames(.solar) == ["劳动节", "青年节", "母亲节", "国际护士节", "全国防灾减灾日", "520"])
criteria.date = "正月"
precondition(matchingNames(.lunar) == ["春节", "破五", "人日", "元宵节", "天穿节"])
criteria.date = "春"
precondition(matchingNames(.terms) == ["立春", "雨水", "惊蛰", "春分", "清明", "谷雨"])
criteria.date = ""
criteria.kinds = ["浮动"]
precondition(matchingNames(.solar) == ["母亲节", "父亲节", "感恩节（美国）"])
precondition(matchingNames(.lunar) == ["除夕"])
criteria.states = ["未勾选"]
precondition(matchingNames(.solar).isEmpty)
visibility.set(springResults, shown: false)
visibility.set(HolidayGuide.solarEntries, shown: false)
let matches = criteria.matches(in: .solar, visibility: visibility)
precondition(matches.count == 3)
visibility.set(matches, shown: true)
precondition(matchingNames(.solar).isEmpty && visibility.count(in: HolidayGuide.solarEntries) == 3)
precondition(visibility.count(in: catalog) == 44)
precondition(FestivalFilter.search("春").allSatisfy { !visibility.shows($0) })
criteria.states = []
precondition(matchingNames(.terms).isEmpty)
criteria = FestivalFilter()
criteria.kinds = []
precondition(matchingNames(.lunar).isEmpty)
print("节日列筛选、跨分类搜索和批量操作测试通过")

var defaultFilter = FestivalFilter()
defaultFilter.defaults = ["否"]
precondition(defaultFilter.matches(in: .solar, visibility: visibility).count == 31)
defaultFilter.defaults = ["是"]
precondition(defaultFilter.matches(in: .solar, visibility: visibility).count == 18)
visibility.set(catalog, shown: false)
visibility.restoreDefaults(for: HolidayGuide.lunarEntries)
precondition(visibility.count(in: catalog) == 12)
visibility.restoreDefaults(for: catalog)
precondition(visibility.count(in: catalog) == 54)


let migrated = FestivalVisibility(rawValue: "solar.101")
precondition(migrated.count(in: catalog) == 53)
precondition(FestivalFilter.search("小年", scope: .checked, visibility: migrated).count == 2)
precondition(FestivalFilter.search("小年", scope: .unchecked, visibility: migrated).isEmpty)
let hk = FestivalFilter.search("香港回归", scope: .unchecked, visibility: migrated)
precondition(hk.count == 1)
var upgraded = migrated
upgraded.set(hk, shown: true)
let sameDate = Day(2027, 7, 1)
precondition(sameDate.info(terms: terms, visibility: upgraded).names == ["建党节", "香港回归"])
precondition(FestivalVisibility(rawValue: upgraded.rawValue) == upgraded)
precondition(Day(2025, 1, 22).info(terms: terms).names == ["北方小年"])
precondition(Day(2025, 1, 23).info(terms: terms).names == ["南方小年"])

do {
  let calendar = Day.solar
  func clock(_ hour: Int, _ minute: Int, _ second: Int, _ use24: Bool, _ seconds: Bool, _ period: Bool) -> String {
    let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 28,
                                                  hour: hour, minute: minute, second: second))!
    return CalendarClockFormat(use24: use24, seconds: seconds, showPeriod: period)
      .text(at: date, calendar: calendar)
  }
  precondition(clock(17, 29, 36, true, false, false) == "17:29")
  precondition(clock(17, 29, 36, true, true, true) == "17:29:36")
  precondition(clock(17, 29, 36, false, false, false) == "05:29")
  precondition(clock(17, 29, 36, false, true, false) == "05:29:36")
  precondition(clock(17, 29, 36, false, false, true) == "下午 5:29")
  precondition(clock(17, 29, 36, false, true, true) == "下午 5:29:36")
  precondition(clock(11, 59, 59, false, true, true) == "上午 11:59:59")
  precondition(clock(12, 0, 0, false, true, true) == "下午 12:00:00")
  precondition(clock(23, 59, 59, false, true, true) == "下午 11:59:59")
  precondition(clock(0, 0, 0, false, true, true) == "上午 12:00:00")
  print("日历时钟格式及正午、午夜测试通过")
}
