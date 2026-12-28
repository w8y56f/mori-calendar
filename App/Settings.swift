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
  @AppStorage(WidgetStore.showAdjustedHolidays, store: WidgetStore.defaults) private var showAdjustedHolidays = true
  @AppStorage(WidgetStore.numericCalendar, store: WidgetStore.defaults) private var numericCalendar = false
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
  @AppStorage(CalendarClockFormat.hourKey) private var clock24 = true
  @AppStorage(CalendarClockFormat.secondsKey) private var clockSeconds = false
  @AppStorage(CalendarClockFormat.periodKey) private var clockPeriod = false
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
        ForEach(0..<6) { i in
          Button {
            tab = i
          } label: {
            VStack(spacing: 4) {
              Image(systemName: ["gearshape", "paintpalette", "menubar.rectangle", "calendar.badge.checkmark", "rectangle.grid.2x2", "info.circle"][i]).font(
                .system(size: 21))
              Text(["通用", "样式", "状态栏", "节日显示", "Widget", "关于"][i]).font(.system(size: 12))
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
        case 0: ScrollView { general.frame(maxWidth: .infinity) }
        case 1: AppearanceSettings()
        case 2: bar
        case 3: FestivalSettings()
        case 4: widgetGuide
        default: about
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.frame(width: tab == 3 ? 580 : 520, height: tab == 0 ? min(770, (NSScreen.main?.visibleFrame.height ?? 820) - 50) : tab == 3 ? 665 : tab == 4 ? 490 : 420).background(Color(white: 0.96))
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
  private var widgetGuide: some View {
    let appName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Mori Calendar"
    return VStack(alignment: .leading, spacing: 12) {
      Label("添加桌面小组件", systemImage: "plus.rectangle").font(.headline)
      Text("在桌面空白处点按右键，选择「编辑小组件」，搜索「\(appName)」，然后添加大号日历。")
      Divider()
      Label("支持的功能", systemImage: "checkmark.circle").font(.headline)
      VStack(alignment: .leading, spacing: 6) {
        Text("查看月历、农历、节日和二十四节气")
        Text("用左右箭头切换月份，点选日期或返回今天")
        Text("切换数字日历（123）和调休安排，与主程序双向同步")
        Text("打开中国节假日速查表和设置，点击年月打开主日历")
        Text("沿用主程序的主题颜色、每周起始日和节日显示偏好")
      }
      Divider()
      Label("系统限制", systemImage: "info.circle").font(.headline)
      VStack(alignment: .leading, spacing: 8) {
        Label("小组件不支持滚轮切换月份，请使用顶部左右箭头。", systemImage: "computermouse")
        Label("macOS 管理小组件的刷新时间，无法保证每分钟准时更新，因此小组件不显示实时时钟。", systemImage: "clock")
      }.foregroundStyle(.secondary)
    }.lineSpacing(2).padding(.horizontal, 28)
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
        Picker("日历时钟", selection: $clock24) {
          Text("24 小时制").tag(true)
          Text("12 小时制").tag(false)
        }.pickerStyle(.radioGroup).horizontalRadioGroupLayout()
        HStack(spacing: 16) {
          Toggle("显示秒数", isOn: $clockSeconds)
          Toggle("显示上午 / 下午", isOn: $clockPeriod).disabled(clock24)
        }
        KeyboardShortcuts.Recorder("全局快捷键", name: .toggleCalendar)
      }
      Divider()
      VStack(alignment: .leading, spacing: 9) {
        VStack(alignment: .leading, spacing: 3) {
          Toggle("滚动鼠标滚轮切换月份", isOn: $scrollMonths)
          Text("仅适用于主程序，Widget 不支持此功能。")
            .font(.caption).foregroundStyle(.secondary).padding(.leading, 20)
        }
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
          clock24 = true
          clockSeconds = false
          clockPeriod = false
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
          updates.refresh(manual: true)
        }.disabled(updates.busy)
      }
      Text(updates.message).font(.callout)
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

private struct FestivalSettings: View {
  private typealias Category = HolidayGuide.Category
  @State private var category = Category.solar
  @State private var filters: [Category: FestivalFilter] = [:]
  @State private var query = ""
  @State private var searchScope = FestivalFilter.SearchScope.all
  @State private var restoringDefaults = false
  @AppStorage(FestivalVisibility.key) private var visibility = FestivalVisibility()

  private var searching: Bool { !FestivalFilter.normalized(query).isEmpty }
  private var filter: Binding<FestivalFilter> {
    let key = category
    return Binding(get: { filters[key] ?? FestivalFilter() }, set: { filters[key] = $0 })
  }

  private var searchBar: some View {
    HStack(spacing: 6) {
      Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
      TextField("搜索全部节日和节气…", text: $query)
        .textFieldStyle(.plain)
        .onExitCommand { query = "" }
      if !query.isEmpty {
        Button { query = "" } label: {
          Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
        }.buttonStyle(.plain).accessibilityLabel("清空搜索")
      }
    }
    .padding(.horizontal, 9).frame(height: 29)
    .background(.white, in: RoundedRectangle(cornerRadius: 7))
    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.14)))
  }

  private var categoryPicker: some View {
    Picker("节日分类", selection: $category) {
      ForEach(Category.allCases, id: \.self) { item in
        Text("\(item.rawValue) \(visibility.count(in: item.entries))/\(item.entries.count)").tag(item)
      }
    }.pickerStyle(.segmented).labelsHidden()
  }

  private func columns(_ entry: HolidayGuide.Entry? = nil) -> some View {
    HStack(spacing: 6) {
      Group {
        if let entry { Text(entry.row.name) }
        else if searching { Text("名称") }
        else { FestivalColumn(title: "名称", criterion: .text(filter.name)) }
      }.frame(width: searching ? 99 : 118, alignment: .leading)
      if searching {
        Text(entry?.category.rawValue ?? "所属分类").frame(width: 74, alignment: .leading)
      }
      Group {
        if let entry { Text(entry.row.date) }
        else if searching { Text("日期/季节") }
        else { FestivalColumn(title: category.dateTitle, criterion: .text(filter.date)) }
      }.frame(width: searching ? 135 : 158, alignment: .leading)
      Group {
        if let entry { Text(entry.row.kind ?? "") }
        else if searching { Text("日期类型") }
        else { FestivalColumn(title: "日期类型", criterion: .choices(FestivalFilter.kinds, filter.kinds)) }
      }.frame(width: searching ? 62 : 86, alignment: .leading)
      Group {
        if let entry {
          Text(entry.defaultVisible ? "是" : "否").foregroundStyle(.secondary)
        } else {
          if searching {
            Text("默认值")
          } else {
            FestivalColumn(title: "默认值", criterion: .choices(FestivalFilter.defaults, filter.defaults))
          }
        }
      }.frame(width: 62)
      Group {
        if let entry {
          Toggle(entry.row.name, isOn: Binding(
            get: { visibility.shows(entry) },
            set: { visibility.set([entry], shown: $0) }
          )).toggleStyle(.checkbox).labelsHidden()
        } else if searching {
          Text("显示")
        } else {
          FestivalColumn(title: "显示", criterion: .choices(FestivalFilter.states, filter.states))
        }
      }.frame(width: 54)
    }
    .lineLimit(1).minimumScaleFactor(0.9)
    .padding(.leading, 12)
    .frame(maxWidth: .infinity, minHeight: 31, alignment: .leading)
  }

  var body: some View {
    let current = filter.wrappedValue
    let entries = searching ? FestivalFilter.search(query, scope: searchScope, visibility: visibility) : current.matches(in: category, visibility: visibility)
    let selected = visibility.count(in: entries)
    let all = HolidayGuide.allEntries
    VStack(spacing: 12) {
      HStack {
        searchBar
        Picker("搜索范围", selection: $searchScope) {
          ForEach(FestivalFilter.SearchScope.allCases, id: \.self) { scope in
            Text(scope.rawValue).tag(scope)
          }
        }.labelsHidden().frame(width: 110)
      }
      if searching {
        Text("搜索结果 · \(entries.count) 项").fontWeight(.medium)
          .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
      } else {
        categoryPicker
      }
      VStack(spacing: 0) {
        columns().fontWeight(.semibold).background(Color.accentColor.opacity(0.09))
        Divider()
        ScrollView {
          VStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
              columns(entry).background(index.isMultiple(of: 2) ? Color.white : Color(white: 0.97))
            }
          }
        }
        .id(searching ? query : category.rawValue)
        .overlay {
          if entries.isEmpty { Text("没有符合条件的项目").foregroundStyle(.secondary) }
        }
      }
      .background(.white)
      .clipShape(RoundedRectangle(cornerRadius: 8))
      .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.black.opacity(0.12)))
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 8) {
          Text("合计已显示 \(visibility.count(in: all))/\(all.count)")
          Text(searching
            ? "搜索所有分类匹配 \(entries.count)/\(all.count)"
            : "当前分类匹配 \(entries.count)/\(category.entries.count)")
            .foregroundStyle(.secondary)
        }.font(.callout).monospacedDigit()
        HStack(spacing: 8) {
          Spacer()
          if !searching && current != FestivalFilter() {
            Button("清除筛选") { filters[category] = nil }
          }
          Button("恢复默认勾选") { restoringDefaults = true }
            .popover(isPresented: $restoringDefaults, arrowEdge: .top) {
              VStack(alignment: .leading, spacing: 10) {
                Button("恢复「\(category.rawValue)」的默认勾选") {
                  visibility.restoreDefaults(for: category.entries)
                  restoringDefaults = false
                }
                Button("恢复所有分类的默认勾选") {
                  visibility.restoreDefaults(for: all)
                  restoringDefaults = false
                }
                Button("取消", role: .cancel) { restoringDefaults = false }
              }.padding(14)
            }
          Button("全选") { visibility.set(entries, shown: true) }.disabled(selected == entries.count)
          Button("全不选") { visibility.set(entries, shown: false) }.disabled(selected == 0)
        }
      }
    }.padding(20)
    .onKeyPress(.escape) {
      guard !query.isEmpty else { return .ignored }
      query = ""
      return .handled
    }
  }
}

private struct FestivalColumn: View {
  enum Criterion {
    case text(Binding<String>)
    case choices([String], Binding<Set<String>>)
  }

  let title: String
  let criterion: Criterion
  @State private var presented = false

  private var active: Bool {
    switch criterion {
    case .text(let text): !FestivalFilter.normalized(text.wrappedValue).isEmpty
    case .choices(let options, let selected): selected.wrappedValue != Set(options)
    }
  }

  var body: some View {
    Button { presented.toggle() } label: {
      HStack(spacing: 3) {
        Text(title)
        Image(systemName: active ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
          .foregroundStyle(active ? Color.blue : Color.secondary)
      }
    }
    .buttonStyle(.plain)
    .accessibilityLabel("筛选" + title)
    .popover(isPresented: $presented, arrowEdge: .bottom) {
      VStack(alignment: .leading, spacing: 9) {
        Text("筛选" + title).fontWeight(.semibold)
        switch criterion {
        case .text(let text):
          TextField("输入关键词…", text: text)
            .textFieldStyle(.roundedBorder).onSubmit { presented = false }
        case .choices(let options, let selected):
          Toggle("全部", isOn: Binding(
            get: { selected.wrappedValue == Set(options) },
            set: { selected.wrappedValue = $0 ? Set(options) : [] }
          ))
          Divider()
          ForEach(options, id: \.self) { option in
            Toggle(option, isOn: Binding(
              get: { selected.wrappedValue.contains(option) },
              set: { enabled in
                if enabled { selected.wrappedValue.insert(option) }
                else { selected.wrappedValue.remove(option) }
              }
            ))
          }
        }
        Divider()
        Button("清除此列筛选") {
          switch criterion {
          case .text(let text): text.wrappedValue = ""
          case .choices(let options, let selected): selected.wrappedValue = Set(options)
          }
          presented = false
        }.disabled(!active)
      }.toggleStyle(.checkbox).fontWeight(.regular).frame(width: 165).padding(14)
    }
  }
}
