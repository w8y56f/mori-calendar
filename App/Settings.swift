import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
  @ObservedObject var updates: Updates
  @ObservedObject var tooltip: DateTooltip
  @State private var tooltipReset = 0
  let requestQuit: () -> Void
  @AppStorage("scrollMonths") var scrollMonths = true
  @AppStorage("reverseMonths") var reverseMonths = false
  @AppStorage("keepVisible") var keepVisible = false
  @AppStorage("showAdjustedHolidays") private var showAdjustedHolidays = true
  @AppStorage("numericCalendar") private var numericCalendar = false
  @AppStorage("hidden") var hidden = true
  @AppStorage("automatic") var automatic = true
  @AppStorage(CalendarSize.preferenceKey) var calendarSize = CalendarSize.medium
  @AppStorage("sunday") var sunday = false
  @AppStorage("time") var time = false
  @AppStorage(StatusDisplayPreferences.iconKey) var statusShowsIcon = true
  @AppStorage(StatusDisplayPreferences.dateKey) var statusShowsDate = true
  @AppStorage("solar") var showSolar = true
  @AppStorage("lunar") var showLunar = false
  @AppStorage("weekday") var showWeekday = true
  @AppStorage("military") var military = true
  @State var login = SMAppService.mainApp.status == .enabled
  @State var error = ""
  @State var tab = 0
  @State private var hoveredTab: Int?
  @State private var statusWarning: String?
  @State private var warningTimeout: Task<Void, Never>?
  @State private var checkboxRevision = 0
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        ForEach(0..<4) { i in
          Button {
            tab = i
          } label: {
            VStack(spacing: 4) {
              Image(systemName: ["gearshape", "paintpalette", "menubar.rectangle", "info.circle"][i]).font(
                .system(size: 21))
              Text(["通用", "样式", "状态栏", "关于"][i]).font(.system(size: 12))
            }
            .frame(width: 68, height: 54)
            .foregroundStyle(tab == i ? Color.blue : Color.secondary)
            .background(
              tab == i || hoveredTab == i ? Color.black.opacity(0.06) : .clear,
              in: RoundedRectangle(cornerRadius: 7)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7))
          }
          .buttonStyle(.plain)
          .onHover { isHovering in
            if isHovering {
              hoveredTab = i
            } else if hoveredTab == i {
              hoveredTab = nil
            }
          }
        }
      }.padding(.vertical, 7)
      Divider()
      Group {
        switch tab {
        case 0: general
        case 1: AppearanceSettings()
        case 2: bar
        default: about
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.frame(width: 520, height: tab == 0 ? 665 : 420).background(Color(white: 0.96))
      .preferredColorScheme(.light)
  }
  func setLogin(_ value: Bool) {
    do {
      if value {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      error = SMAppService.mainApp.status == .requiresApproval ? "请在系统设置的登录项中允许启动" : ""
    } catch { self.error = "无法更改登录项，请先将应用移到应用程序目录" }
    login = SMAppService.mainApp.status == .enabled
  }
  var general: some View {
    VStack(spacing: 11) {
      Form {
        Toggle("登录时自动启动", isOn: Binding(get: { login }, set: setLogin))
        Toggle("启动时隐藏设置窗口", isOn: $hidden)
        Toggle("自动更新节假日数据", isOn: $automatic)
        Toggle("使用数字日历（123）", isOn: $numericCalendar)
        VStack(alignment: .leading, spacing: 3) {
          Toggle("显示调休安排", isOn: $showAdjustedHolidays)
          Text("关闭后仅显示法定假日及顺延补假（推算）")
            .font(.caption).foregroundStyle(.secondary).padding(.leading, 20)
        }
        Picker("一周开始于", selection: $sunday) {
          Text("周一").tag(false)
          Text("周日").tag(true)
        }.frame(width: 205)
        Picker("日历大小", selection: $calendarSize) {
          Text("大").tag(CalendarSize.large)
          Text("中").tag(CalendarSize.medium)
          Text("小").tag(CalendarSize.small)
        }.frame(width: 205)
        KeyboardShortcuts.Recorder("全局快捷键", name: .toggleCalendar)
      }
      Divider()
      VStack(alignment: .leading, spacing: 9) {
        Toggle("滚动鼠标滚轮切换月份", isOn: $scrollMonths)
        Toggle("反转滚动方向（仅本应用）", isOn: $reverseMonths).disabled(!scrollMonths).padding(.leading, 22)
        Toggle("点击日历外部时不收起", isOn: $keepVisible)
      }
      Divider()
      VStack(alignment: .leading, spacing: 8) {
        Toggle("鼠标悬停时显示日期详情", isOn: $tooltip.preferences.enabled)
        VStack(alignment: .leading, spacing: 8) {
          DelayField(
            title: "首次显示延迟",
            value: Binding(
              get: { tooltip.preferences.first },
              set: { newValue in
                var preferences = tooltip.preferences
                preferences.first = newValue
                preferences.subsequent = min(preferences.subsequent, newValue)
                tooltip.preferences = preferences
              }), maximum: TooltipPreferences.maxDelay)
          Toggle("连续悬停时加快显示（未勾选时沿用首次显示延迟）", isOn: $tooltip.preferences.faster)
          DelayField(
            title: "连续显示延迟", value: $tooltip.preferences.subsequent,
            maximum: tooltip.preferences.first
          )
          .disabled(!tooltip.preferences.faster)
        }.padding(.leading, 22).disabled(!tooltip.preferences.enabled)
      }.id(tooltipReset)
      if !error.isEmpty { Text(error).foregroundStyle(.red) }
      Divider()
      Text("空格键  返回今天      ⌘,  打开设置      ⌘W  关闭窗口").foregroundStyle(.secondary)
      HStack {
        Spacer()
        Button("还原") {
          if login { setLogin(false) }
          hidden = true
          automatic = true
          sunday = false
          calendarSize = .medium
          numericCalendar = false
          showAdjustedHolidays = true
          scrollMonths = true
          reverseMonths = false
          keepVisible = false
          tooltipReset += 1
          tooltip.preferences = TooltipPreferences()
          KeyboardShortcuts.reset(.toggleCalendar)
        }
        Button("退出软件", action: requestQuit)
      }
    }.padding(22)
  }
  func option(_ title: String, _ name: String) -> some View {
    OptionRow(title: title, key: name, onChange: clearStatusWarning)
  }
  private var showDateSelection: Binding<Bool> {
    Binding(
      get: { statusShowsDate },
      set: { enabled in
        if enabled { StatusDisplayPreferences.ensureDateField(in: defaults) }
        statusShowsDate = enabled
      })
  }

  private func clearStatusWarning() {
    warningTimeout?.cancel()
    warningTimeout = nil
    statusWarning = nil
  }

  private func protectedOption(
    _ option: Binding<Bool>, alternatives: [Binding<Bool>], warning: String
  ) -> Binding<Bool> {
    Binding(
      get: { option.wrappedValue },
      set: { enabled in
        clearStatusWarning()
        guard enabled || alternatives.contains(where: { $0.wrappedValue }) else {
          // Re-sync the native checkboxes even when the stored value didn't change.
          checkboxRevision += 1
          statusWarning = warning
          warningTimeout = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            statusWarning = nil
            warningTimeout = nil
          }
          return
        }
        option.wrappedValue = enabled
      })
  }

  var bar: some View {
    let displayHint = "图标和日期至少显示一项"
    let dateHint = "请至少选择一种日期显示内容"
    return VStack(alignment: .leading, spacing: 7) {
      VStack(alignment: .leading, spacing: 7) {
        Toggle(
          "显示日历图标",
          isOn: protectedOption(
            $statusShowsIcon, alternatives: [$statusShowsDate], warning: displayHint))
        Toggle(
          "显示日期",
          isOn: protectedOption(
            showDateSelection, alternatives: [$statusShowsIcon], warning: displayHint))
        Group {
          Toggle(
            "显示农历",
            isOn: protectedOption(
              $showLunar, alternatives: [$showSolar, $showWeekday], warning: dateHint))
          Toggle(
            "显示阳历",
            isOn: protectedOption(
              $showSolar, alternatives: [$showLunar, $showWeekday], warning: dateHint))
          Toggle(
            "显示星期几",
            isOn: protectedOption(
              $showWeekday, alternatives: [$showLunar, $showSolar], warning: dateHint))
        }.padding(.leading, 24).disabled(!statusShowsDate)
      }.id(checkboxRevision)
      HStack(spacing: 4) {
        if statusWarning != nil { Image(systemName: "exclamationmark.triangle.fill") }
        Text(statusWarning ?? displayHint)
      }.font(.caption).foregroundStyle(statusWarning == nil ? Color.secondary : .red)

      Toggle("时间选项", isOn: $time)
      Group {
        Toggle("使用 24 小时格式", isOn: $military)
        option("显示上午 / 下午", "ampm").disabled(military)
        option("时间精确到秒", "seconds")
      }.padding(.leading, 24).disabled(!time)
      Button("还原") {
        clearStatusWarning()
        statusShowsIcon = true
        statusShowsDate = true
        for key in options.keys { defaults.removeObject(forKey: key) }
      }.frame(width: 240, alignment: .trailing)
    }
    .onChange(of: time) { clearStatusWarning() }
    .onChange(of: military) { clearStatusWarning() }
    .onDisappear { clearStatusWarning() }
  }
  private static let revision = Bundle.main.url(forResource: "revision", withExtension: "txt")
    .flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "未知提交"

  var about: some View {
    VStack(spacing: 9) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 68, height: 68)
      Text("Mori Calendar").font(.title2.bold())
      Text(
        "版本 " + version + " ("
          + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as! String) + ")  ·  " + Self.revision
      ).textSelection(.enabled)
      Text("Powered by Stone Wang").foregroundStyle(.secondary)
      Link("GitHub 项目", destination: GitHub.web)
      Divider()
      Text(
        "节假日数据 v\(updates.schedule.file.version)   ·   "
          + updates.schedule.file.yearSummary + " 年")
      Text("上次检查 " + (updates.last?.formatted(date: .numeric, time: .shortened) ?? "尚未成功检查"))
        .foregroundStyle(.secondary)
      HStack {
        Button("检查软件更新") {
          updates.message = ""
          updates.checkApp()
        }
        Button("检查节假日数据更新") {
          updates.release = ""
          updates.refresh(manual: true)
        }.disabled(updates.busy)
      }
      Text(updates.release.isEmpty ? updates.message : updates.release).font(.callout)
        .foregroundStyle(.secondary)
    }.padding()
  }
}
struct OptionRow: View {
  let title: String
  @AppStorage var value: Bool
  let onChange: () -> Void
  init(title: String, key: String, onChange: @escaping () -> Void) {
    self.onChange = onChange
    self.title = title
    _value = AppStorage(wrappedValue: options[key]!, key)
  }
  var body: some View { Toggle(title, isOn: $value).onChange(of: value) { onChange() } }
}

private struct DelayField: View {
  let title: String
  @Binding var value: Int
  let maximum: Int
  @State private var draft: String?
  @FocusState private var focused: Bool

  private func commit() {
    guard let draft else { return }
    value = TooltipPreferences.validated(draft, previous: value, maximum: maximum)
    self.draft = nil
  }

  private func adjust(by step: Int) {
    commit()
    value = min(maximum, max(0, value + step))
  }

  var body: some View {
    HStack(spacing: 6) {
      Text(title)
      TextField(title, text: Binding(get: { draft ?? String(value) }, set: { draft = $0 }))
        .labelsHidden().multilineTextAlignment(.trailing).frame(width: 62)
        .focused($focused)
        .onSubmit { commit() }
        .onChange(of: focused) { _, editing in
          if !editing { commit() }
        }
        .onChange(of: maximum) { _, _ in commit() }
      Stepper(title, onIncrement: { adjust(by: 50) }, onDecrement: { adjust(by: -50) })
        .labelsHidden()
      Text("毫秒")
    }
  }
}
