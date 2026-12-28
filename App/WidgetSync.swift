import WidgetKit
import Foundation

@MainActor enum WidgetSync {
  private static var lastVersion: Int?

  static func publish(_ schedule: Schedule) {
    let store = WidgetStore.defaults
    let options = WidgetOptions(
      sunday: defaults.bool(forKey: "sunday"),
      adjusted: store.object(forKey: WidgetStore.showAdjustedHolidays) as? Bool ?? true,
      numeric: store.bool(forKey: WidgetStore.numericCalendar),
      theme: defaults.string(forKey: "calendarTheme") ?? CalendarTheme.blue.rawValue,
      rgb: defaults.object(forKey: "customRGB") as? Int ?? CalendarTheme.defaultRGB,
      visibility: defaults.string(forKey: FestivalVisibility.key) ?? FestivalVisibility().rawValue)
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    var changed = false
    if let data = try? encoder.encode(options), data != store.data(forKey: WidgetStore.options) {
      store.set(data, forKey: WidgetStore.options)
      changed = true
    }
    if lastVersion != schedule.file.version, let data = try? encoder.encode(schedule.file) {
      lastVersion = schedule.file.version
      if data != store.data(forKey: WidgetStore.holidays) {
        store.set(data, forKey: WidgetStore.holidays)
        changed = true
      }
    }
    if changed { WidgetCenter.shared.reloadTimelines(ofKind: WidgetStore.kind) }
  }
}
