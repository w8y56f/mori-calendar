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
precondition(HolidayGuide.solarRows.count == 12 && HolidayGuide.solarRows[0] == ("元旦", "1 月 1 日"))
precondition(HolidayGuide.lunarRows.count == 10 && HolidayGuide.lunarRows[0] == ("春节", "正月初一"))
precondition(HolidayGuide.lunarRows[9] == ("除夕", "腊月廿九或三十"))
precondition(HolidayGuide.termRows.map { $0.0 } == ["春", "夏", "秋", "冬"])
let seasonalTerms = HolidayGuide.termRows.flatMap { row -> [String] in
  let names = row.1.components(separatedBy: "、")
  precondition(names.count == 6 && names.first == "立" + row.0)
  return names
}
precondition(HolidayGuide.termCount == 24 && Set(seasonalTerms).count == HolidayGuide.termCount)
for year in 1900...2049 {
  let dates = terms.keys.filter { $0.hasPrefix("\(year)-") }.sorted()
  let names = dates.compactMap { terms[$0] }
  precondition(Array(names.dropFirst(2) + names.prefix(2)) == seasonalTerms)
}
print("中国假期速查测试通过")
