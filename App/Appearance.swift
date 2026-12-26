import SwiftUI

enum CalendarTheme: String, CaseIterable {
  case blue, lakeBlue, red, orange, pink, charcoal, custom

  var title: String {
    switch self {
    case .blue: "默认蓝色风格"
    case .lakeBlue: "静谧湖蓝"
    case .red: "喜庆春节风"
    case .orange: "小清新风格"
    case .pink: "温馨粉色"
    case .charcoal: "炫酷黑色"
    case .custom: "自定义风格"
    }
  }

  static let defaultRGB = 0x17A8FA

  func color(custom: Int) -> Color {
    let rgb: Int = switch self {
    case .blue: Self.defaultRGB
    case .lakeBlue: 0x3D81A9
    case .red: 0xFF3300
    case .orange: 0xFF9500
    case .pink: 0xFFC0DC
    case .charcoal: 0x4F4F4F
    case .custom: custom
    }
    return Color(nsColor: RGB.color(rgb))
  }
}

enum RGB {
  static let shifts = [16, 8, 0]

  static func color(_ value: Int) -> NSColor {
    let parts = shifts.map { CGFloat((value >> $0) & 255) / 255 }
    return NSColor(srgbRed: parts[0], green: parts[1], blue: parts[2], alpha: 1)
  }

  static func packed(_ color: NSColor) -> Int? {
    guard let c = color.usingColorSpace(.sRGB) else { return nil }
    return [c.redComponent, c.greenComponent, c.blueComponent].reduce(0) {
      ($0 << 8) | Int((min(1, max(0, $1)) * 255).rounded())
    }
  }

  static func replacing(_ value: Int, channel: Int, input: String) -> Int? {
    let digits = input.hasPrefix("-") ? input.dropFirst() : input[...]
    guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return nil }
    let number = input.hasPrefix("-") ? 0 : Int(input) ?? 255
    let shift = shifts[channel]
    return (value & ~(255 << shift)) | (min(255, max(0, number)) << shift)
  }
}

struct AppearanceSettings: View {
  @AppStorage("calendarTheme") private var theme = CalendarTheme.blue
  @AppStorage("customRGB") private var custom = CalendarTheme.defaultRGB
  private let picker = ThemePicker.shared

  var body: some View {
    VStack(spacing: 12) {
      ForEach(CalendarTheme.allCases, id: \.self) { option in
        HStack(spacing: 0) {
          Button {
            picker.close()
            theme = option
          } label: {
            HStack {
              Image(systemName: theme == option ? "circle.inset.filled" : "circle")
                .foregroundStyle(theme == option ? Color.accentColor : Color.secondary)
              Text(option.title)
              Spacer()
            }.frame(height: 24).contentShape(Rectangle())
          }
          .accessibilityAddTraits(theme == option ? .isSelected : [])
          Button {
            theme = option
            if option == .custom {
              picker.open(value: $custom)
            } else {
              picker.close()
            }
          } label: {
            Rectangle().fill(option.color(custom: custom))
              .frame(width: 104, height: 22)
              .overlay(Rectangle().strokeBorder(.black.opacity(0.1)))
          }
          .accessibilityLabel(option == .custom ? "编辑自定义颜色" : option.title)
        }
      }
      HStack {
        Spacer()
        Button("还原") {
          picker.close()
          theme = .blue
        }.buttonStyle(.bordered)
      }.padding(.top, 4)
    }
    .buttonStyle(.plain)
    .frame(width: 310)
    .onDisappear { picker.close() }
    .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { event in
      if let window = event.object as? NSWindow, window === App.instance.window {
        picker.close()
      }
    }
  }
}

@MainActor private final class ThemePicker: NSObject, NSTextFieldDelegate {
  static let shared = ThemePicker()
  private var value: Binding<Int>?
  private var fields = [NSTextField]()
  private var updating = false

  func open(value: Binding<Int>) {
    self.value = value
    if fields.isEmpty {
      NSColorPanel.setPickerMask(.wheelModeMask)
      let row = NSStackView()
      row.orientation = .horizontal
      row.spacing = 5
      row.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 8, right: 8)
      for name in ["R", "G", "B"] {
        let field = NSTextField(string: "")
        field.widthAnchor.constraint(equalToConstant: 46).isActive = true
        field.alignment = .right
        field.delegate = self
        field.setAccessibilityLabel(name)
        row.addArrangedSubview(NSTextField(labelWithString: name))
        row.addArrangedSubview(field)
        fields.append(field)
      }
      row.setFrameSize(row.fittingSize)
      NSColorPanel.shared.accessoryView = row
    }
    let panel = NSColorPanel.shared
    panel.mode = .wheel
    panel.showsAlpha = false
    panel.isContinuous = true
    panel.setTarget(self)
    panel.setAction(#selector(wheelChanged))
    update(value.wrappedValue)
    panel.makeKeyAndOrderFront(nil)
  }

  func close() {
    guard value != nil else { return }
    value = nil
    NSColorPanel.shared.close()
  }

  private func update(_ rgb: Int, editing: NSTextField? = nil, fromWheel: Bool = false) {
    updating = true
    defer { updating = false }
    if value?.wrappedValue != rgb { value?.wrappedValue = rgb }
    if !fromWheel { NSColorPanel.shared.color = RGB.color(rgb) }
    for (field, shift) in zip(fields, RGB.shifts) where field !== editing {
      field.stringValue = String((rgb >> shift) & 255)
    }
  }

  @objc private func wheelChanged() {
    guard !updating, value != nil, let color = RGB.packed(NSColorPanel.shared.color) else { return }
    update(color, fromWheel: true)
  }

  func controlTextDidChange(_ notification: Notification) {
    guard !updating, let field = notification.object as? NSTextField,
      let index = fields.firstIndex(of: field), let value,
      let rgb = RGB.replacing(value.wrappedValue, channel: index, input: field.stringValue)
    else { return }
    update(rgb, editing: field)
  }

  func controlTextDidEndEditing(_ notification: Notification) {
    guard let value else { return }
    update(value.wrappedValue)
  }
}
