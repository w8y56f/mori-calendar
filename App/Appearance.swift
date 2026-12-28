import SwiftUI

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
