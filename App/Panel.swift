import SwiftUI

@MainActor final class Selection: ObservableObject {
  @Published var day = Day.today
  @Published var today = Day.today
  let terms = try! JSONDecoder().decode(
    [String: String].self,
    from: Data(contentsOf: Bundle.main.url(forResource: "terms", withExtension: "json")!))
  func tick() {
    let current = Day.today
    if current != today {
      if day == today { day = current }
      today = current
    }
  }
}

struct Panel: View {
  @ObservedObject var state: Selection
  @ObservedObject var updates: Updates
  @AppStorage("sunday") var sunday = false
  @State var hover: Day?
  let settings: () -> Void
  let blue = Color(red: 0.09, green: 0.66, blue: 0.98)
  let red = Color(red: 0.95, green: 0.18, blue: 0.18)
  var day: Day { state.day }
  var body: some View {
    HStack(spacing: 0) {
      VStack(spacing: 0) {
        HStack {
          Picker(
            "", selection: Binding(get: { day.y }, set: { state.day = day.add($0 - day.y, .year) })
          ) {
            ForEach(1900...2049, id: \.self) { y in Text(String(y)).tag(y) }
          }.labelsHidden().frame(width: 94).background(
            .white, in: RoundedRectangle(cornerRadius: 5))
          Spacer()
          arrow(-1)
          Text(day.md).font(.system(size: 17, weight: .semibold)).monospacedDigit().frame(width: 78)
          arrow(1)
          Spacer()
          Button("返回今天") { state.day = state.today }.foregroundStyle(.black.opacity(0.75)).padding(
            .horizontal, 9
          ).padding(.vertical, 5).background(.white, in: RoundedRectangle(cornerRadius: 4))
        }.buttonStyle(.plain).foregroundStyle(.white).padding(.horizontal, 14).frame(height: 48)
        HStack(spacing: 0) {
          ForEach(0..<7) { i in
            let w = (i + (sunday ? 0 : 1)) % 7
            Text("周" + String(Day.weeks[w])).foregroundStyle(
              w == 0 || w == 6 ? red : Color.secondary
            ).frame(maxWidth: .infinity)
          }
        }.padding(.horizontal, 7).frame(height: 29).background(Color(white: 0.97))
        Divider().background(Color.white)
        LazyVGrid(
          columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 7), spacing: 3
        ) {
          ForEach(day.grid(sunday: sunday), id: \.self) { item in cell(item) }
        }.padding(7).background(.white)
      }.frame(width: 385)
      VStack(spacing: 0) {
        TimelineView(.everyMinute) { ctx in
          Text(
            ctx.date,
            format: Date.FormatStyle().hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(
              Locale(identifier: "zh_CN"))
          ).font(.system(size: 27, weight: .light)).monospacedDigit()
        }
        Text(day.week).font(.system(size: 14, weight: .semibold)).padding(.vertical, 9)
        Text(String(day.d)).font(.system(size: 40, weight: .medium)).frame(width: 68, height: 68)
          .background(Color(red: 1, green: 0.73, blue: 0))
        Spacer()
        let info = day.info(terms: state.terms)
        Text(info.year)
        Text(info.full).padding(.top, 7)
        Spacer()
        Button(action: settings) {
          Image(systemName: "gearshape").font(.system(size: 19)).padding(5)
        }.buttonStyle(.plain).help("设置").frame(maxWidth: .infinity, alignment: .trailing).padding(
          .trailing, 6)
      }.font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).padding(.top, 12)
        .padding(.bottom, 5).frame(width: 110)
    }.fixedSize(horizontal: true, vertical: true).background(blue).preferredColorScheme(.light)
  }
  func arrow(_ n: Int) -> some View {
    let target = day.add(n, .month)
    return Button {
      state.day = target
    } label: {
      Image(systemName: n < 0 ? "chevron.left" : "chevron.right").padding(6)
    }.disabled(!target.allowed)
  }
  func cell(_ item: Day) -> some View {
    let info = item.info(terms: state.terms)
    let badge = updates.schedule.badges[item]
    let weekend = item.weekday == 0 || item.weekday == 6
    let outside = item.m != day.m
    let tint = badge == "休" ? red : Color.gray
    return Button {
      state.day = item
    } label: {
      VStack(spacing: 2) {
        Text(String(item.d)).font(.system(size: 17, weight: .medium)).foregroundStyle(
          weekend ? red : Color(white: 0.2))
        Text(info.names.first ?? info.short).font(.system(size: 11)).lineLimit(1)
          .minimumScaleFactor(0.75).foregroundStyle(info.names.isEmpty ? Color(white: 0.32) : red)
      }.opacity(outside ? 0.25 : 1).frame(maxWidth: .infinity).frame(height: 48)
        .background(badge != nil ? tint.opacity(0.08) : Color.clear)
        .background(hover == item ? Color.orange.opacity(0.1) : Color.clear)
        .overlay(alignment: .topLeading) {
          if let badge {
            Text(badge).font(.system(size: 10)).foregroundStyle(.white).frame(width: 13, height: 13)
              .background(tint)
          }
        }
        .overlay {
          if item == state.today || item == day {
            Rectangle().strokeBorder(Color.orange, lineWidth: item == day ? 1.5 : 1)
          }
        }
        .contentShape(Rectangle())
    }.buttonStyle(.plain).disabled(!item.allowed).onHover { inside in hover = inside ? item : nil }
      .help(([item.key, info.full] + info.names).joined(separator: " · "))
  }
}
