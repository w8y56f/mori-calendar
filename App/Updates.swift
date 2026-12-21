import Sparkle
import SwiftUI

enum GitHub {
  static let repo = "w8y56f/mori-calendar"
  static let web = URL(string: "https://github.com/" + repo)!
  static let isPublic = Bundle.main.object(forInfoDictionaryKey: "PublicFeed") as? Bool == true
  static func fetch(_ path: String) async throws -> Data {
    if isPublic {
      let url = URL(
        string: "https://raw.githubusercontent.com/" + repo + "/holidays/holidays.json")!
      let (data, response) = try await URLSession.shared.data(from: url)
      guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw URLError(.badServerResponse)
      }
      return data
    }
    return try await Task.detached {
      let p = Process()
      let pipe = Pipe()
      guard
        let gh = ["/opt/homebrew/bin/gh", "/usr/local/bin/gh"].first(where: {
          FileManager.default.isExecutableFile(atPath: $0)
        })
      else { throw URLError(.fileDoesNotExist) }
      p.executableURL = URL(fileURLWithPath: gh)
      p.arguments = [
        "api", "--hostname", "github.com", "repos/" + repo + "/" + path, "-H",
        "Accept: application/vnd.github.raw+json",
      ]
      p.standardOutput = pipe
      p.standardError = FileHandle.nullDevice
      p.environment = ProcessInfo.processInfo.environment.merging([
        "GH_PROMPT_DISABLED": "1", "GH_NO_UPDATE_NOTIFIER": "1",
      ]) { _, v in v }
      try p.run()
      let data = pipe.fileHandleForReading.readDataToEndOfFile()
      p.waitUntilExit()
      guard p.terminationStatus == 0 else { throw URLError(.cannotLoadFromNetwork) }
      return data
    }.value
  }
}

@MainActor final class Updates: ObservableObject {
  @Published var schedule: Schedule
  @Published var message = ""
  @Published var release = ""
  @Published var busy = false
  @Published var last = UserDefaults.standard.object(forKey: "last") as? Date
  let cache = URL.applicationSupportDirectory.appending(path: "MoriCalendar/holidays.json")
  private var sparkle: SPUStandardUpdaterController?
  init() {
    let base = try! Schedule(
      Data(contentsOf: Bundle.main.url(forResource: "holidays", withExtension: "json")!))
    schedule = (try? Schedule(Data(contentsOf: cache), replacing: base)) ?? base
  }
  func refresh(manual: Bool = false) {
    guard !busy else { return }
    let defaults = UserDefaults.standard
    if !manual {
      guard defaults.bool(forKey: "automatic"),
        Date().timeIntervalSince(defaults.object(forKey: "attempt") as? Date ?? .distantPast)
          >= 86400
      else { return }
    }
    busy = true
    defaults.set(Date(), forKey: "attempt")
    message = "正在检查…"
    Task {
      defer { busy = false }
      do {
        let data = try await GitHub.fetch("contents/holidays.json?ref=holidays")
        let next = try Schedule(data, replacing: schedule)
        if next.file.version > schedule.file.version {
          try FileManager.default.createDirectory(
            at: cache.deletingLastPathComponent(), withIntermediateDirectories: true)
          try data.write(to: cache, options: .atomic)
          schedule = next
          message = "节假日数据已更新"
        } else {
          message = "已是最新数据"
        }
        last = Date()
        defaults.set(last, forKey: "last")
      } catch is Schedule.Issue { message = "数据校验失败，已保留原数据" } catch {
        message = GitHub.isPublic ? "更新失败，请检查网络" : "更新失败，请检查网络及 gh 登录状态"
      }
    }
  }
  func checkApp() {
    if GitHub.isPublic {
      if sparkle == nil {
        sparkle = SPUStandardUpdaterController(
          startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
      }
      sparkle?.checkForUpdates(nil)
      return
    }
    release = "正在检查…"
    Task {
      do {
        struct Release: Decodable { let tag_name: String }
        let items = try JSONDecoder().decode(
          [Release].self, from: try await GitHub.fetch("releases?per_page=1"))
        guard let tag = items.first?.tag_name else {
          release = "暂无已发布版本"
          return
        }
        if String(tag.drop(while: { $0 == "v" })).compare(version, options: .numeric)
          == .orderedDescending
        {
          release = "发现新版 " + tag
          NSWorkspace.shared.open(GitHub.web.appending(path: "releases"))
        } else {
          release = "已是最新版本"
        }
      } catch { release = "请检查网络及 gh 登录状态" }
    }
  }
}
let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as! String
