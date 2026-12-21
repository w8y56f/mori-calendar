# Mori Calendar

macOS 15+ 中文菜单栏日历。打开 DMG 后拖入「应用程序」，启动后点菜单栏日历图标或按 ⇧⌘P。空格回到今天，⌘, 打开设置，⌘W 关闭窗口。快捷键可换为 ⇧⌘ 加其他英文字母。登录启动由系统登录项管理。

## 构建与维护

使用 Xcode 26 打开 MoriCalendar.xcodeproj，选择 MoriCalendar 方案。本机使用 Apple Development 手动签名。修改 project.yml 后用 XcodeGen 重新生成工程。运行 bash Scripts/package.sh 可测试、构建、校验并生成 build 下的 DMG 和 Sparkle 清单。打包依赖本机钥匙串中的 mori-calendar 签名密钥。仅供个人使用，未公证。发布流程见 .agents/skills。

## 节假日

内置数据来自[2026 年国务院通知](https://www.beijing.gov.cn/zhengce/zhengcefagui/202511/t20251104_4258873.html)和[2027 年国务院通知](https://gaj.wuhan.gov.cn/jmzx/gwyxx/202611/t20261106_2875651.html)。没有年度安排的年份只显示节日与节气。农历按北京时间对应的公历日计算，节气使用 lunar_python 1.5.0 离线生成，重建脚本为 Scripts/terms.py。

私有仓库模式使用 Homebrew 安装并已登录的 gh 读取 holidays 分支，每 24 小时尝试一次，也可在关于页手动检查。离线使用安装包或 ~/Library/Application Support/MoriCalendar/holidays.json 中的有效数据。更新数据需提高 version、保留旧年份、同步内置文件，再执行 bash Scripts/publish-file.sh holidays。

软件更新通过 gh 检查私有 Release，发现新版时打开下载页面，手动安装。updates 分支保留 Sparkle 清单。若未来改用公开下载，需先保证清单和安装包可匿名访问，然后将 project.yml 中 PublicFeed 设为 true，重新生成并构建。私有发布脚本会拒绝向公开仓库上传。
