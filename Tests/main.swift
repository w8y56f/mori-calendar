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
