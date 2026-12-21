import ServiceManagement
import SwiftUI

struct SettingsView: View {
  @ObservedObject var updates: Updates
  @AppStorage("key") var key = 35
  @AppStorage("hidden") var hidden = true
  @AppStorage("automatic") var automatic = true
  @AppStorage("sunday") var sunday = false
  @AppStorage("time") var time = false
  @AppStorage("date") var date = true
  @AppStorage("military") var military = true
  @State var login = SMAppService.mainApp.status == .enabled
  @State var error = ""
  @State var tab = 0
  var body: some View {
    VStack(spacing: 0) {
      HStack(spacing: 6) {
        ForEach(0..<3) { i in
          Button {
            tab = i
          } label: {
            VStack(spacing: 4) {
              Image(systemName: ["gearshape", "menubar.rectangle", "info.circle"][i]).font(
                .system(size: 21))
              Text(["通用", "状态栏", "关于"][i]).font(.system(size: 12))
            }.frame(width: 68, height: 54).foregroundStyle(tab == i ? Color.blue : Color.secondary)
              .background(
                tab == i ? Color.black.opacity(0.06) : .clear, in: RoundedRectangle(cornerRadius: 7)
              )
          }.buttonStyle(.plain)
        }
      }.padding(.vertical, 7)
      Divider()
      Group {
        switch tab {
        case 0: general
        case 1: bar
        default: about
        }
      }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }.frame(width: 520, height: 420).background(Color(white: 0.96)).preferredColorScheme(.light)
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
    VStack(spacing: 14) {
      Form {
        Toggle("登录时自动启动", isOn: Binding(get: { login }, set: setLogin))
        Toggle("启动时隐藏设置窗口", isOn: $hidden)
        Toggle("自动更新节假日数据", isOn: $automatic)
        Picker("一周开始于", selection: $sunday) {
          Text("周一").tag(false)
          Text("周日").tag(true)
        }.frame(width: 205)
        Picker("全局快捷键", selection: $key) {
          ForEach(letters.keys.sorted { letters[$0]! < letters[$1]! }, id: \.self) { code in
            Text("⇧⌘" + letters[code]!).tag(code)
          }
        }.frame(width: 205)
      }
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
          key = 35
        }
        Button("退出") { NSApp.terminate(nil) }
      }
    }.padding(22)
  }
  func option(_ title: String, _ name: String) -> some View { OptionRow(title: title, key: name) }
  var bar: some View {
    VStack(alignment: .leading, spacing: 7) {
      option("显示日历图标", "icon")
      Toggle("时间选项", isOn: $time)
      Group {
        Toggle("使用 24 小时格式", isOn: $military)
        option("显示上午 / 下午", "ampm").disabled(military)
        option("时间精确到秒", "seconds")
      }.padding(.leading, 24).disabled(!time)
      Toggle("日期选项", isOn: $date)
      Group {
        option("显示农历", "lunar")
        option("显示阳历", "solar")
        option("显示星期几", "weekday")
      }.padding(.leading, 24).disabled(!date)
      Button("还原") { for k in options.keys { defaults.removeObject(forKey: k) } }.frame(
        width: 240, alignment: .trailing)
    }
  }
  var about: some View {
    VStack(spacing: 9) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 68, height: 68)
      Text("Mori Calendar").font(.title2.bold())
      Text(
        "版本 " + version + " ("
          + (Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as! String) + ")  ·  Stone"
      )
      Link("GitHub 项目", destination: GitHub.web)
      Divider()
      Text(
        "节假日数据 v\(updates.schedule.file.version)   ·   "
          + updates.schedule.file.years.keys.sorted().joined(separator: "、") + " 年")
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
  init(title: String, key: String) {
    self.title = title
    _value = AppStorage(wrappedValue: options[key]!, key)
  }
  var body: some View { Toggle(title, isOn: $value) }
}
