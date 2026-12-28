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

struct AdjustmentIcon: Shape {
  func path(in rect: CGRect) -> Path {
    var path = Path()
    path.addRoundedRect(in: CGRect(x: 2, y: 3, width: 16, height: 15), cornerSize: CGSize(width: 2, height: 2))
    for x: CGFloat in [6, 14] {
      path.move(to: CGPoint(x: x, y: 1.5))
      path.addLine(to: CGPoint(x: x, y: 4.5))
    }
    path.move(to: CGPoint(x: 2, y: 6.5))
    path.addLine(to: CGPoint(x: 18, y: 6.5))
    for direction: CGFloat in [1, -1] {
      let y = 12 - 2 * direction
      let tip = 10 + 4.5 * direction
      path.move(to: CGPoint(x: 20 - tip, y: y))
      path.addLine(to: CGPoint(x: tip, y: y))
      path.move(to: CGPoint(x: tip - 1.75 * direction, y: y - 1.75))
      path.addLine(to: CGPoint(x: tip, y: y))
      path.addLine(to: CGPoint(x: tip - 1.75 * direction, y: y + 1.75))
    }
    return path.applying(CGAffineTransform(scaleX: rect.width / 20, y: rect.height / 20))
  }
}
