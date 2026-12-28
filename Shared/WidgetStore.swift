import Foundation

enum WidgetStore {
  static let kind = "MoriMonth"
  static let scheme = "moricalendar"
  static let group = "KNS7MMQF3V.com.stone.moricalendar"
  static let defaults = UserDefaults(suiteName: group)!
  static let options = "calendarOptions"
  static let holidays = "scheduleData"
  static let selection = "selectedDate"

  static let numericCalendar = "numericCalendar"
  static let showAdjustedHolidays = "showAdjustedHolidays"

  static func migrate(from legacy: UserDefaults) {
    for key in [numericCalendar, showAdjustedHolidays] where defaults.object(forKey: key) == nil {
      defaults.set(legacy.object(forKey: key) as? Bool ?? (key == showAdjustedHolidays), forKey: key)
    }
  }

  static func link(_ destination: String, day: Day) -> URL {
    URL(string: "\(scheme)://\(destination)/\(day.key)")!
  }
}

struct WidgetOptions: Codable, Equatable {
  var sunday = false
  var adjusted = true
  var numeric = false
  var theme = CalendarTheme.blue.rawValue
  var rgb = CalendarTheme.defaultRGB
  var visibility = FestivalVisibility().rawValue
}
