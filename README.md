# Mori Calendar

macOS 15+ 中文菜单栏日历。打开 DMG 后拖入「应用程序」，启动后点菜单栏日历图标。空格回到今天，⌘, 打开设置，⌘W 关闭窗口。默认周一开头，全局快捷键默认未绑定。在「通用」中点击「设置快捷键」并按下组合键，点清除按钮即可取消绑定。登录启动由系统登录项管理。

[Windows 版 Mori Calendar](https://github.com/w8y56f/mori-calendar-win)

## 构建与维护

使用 Xcode 26 打开 MoriCalendar.xcodeproj，选择 MoriCalendar 方案。本机使用 Apple Development 手动签名。修改 project.yml 后用 XcodeGen 重新生成工程。运行 bash Scripts/package.sh 可测试、构建、校验并生成 build 下的 DMG 和 Sparkle 清单。打包依赖本机钥匙串中的 mori-calendar 签名密钥。仅供个人使用，未公证。发布流程见 .agents/skills。

## 节假日

[节日、节气与农历显示规则](holidays.md)列出了日期格第二行的四类标签、完整名单和显示优先级。

内置数据来自[2026 年国务院通知](https://www.beijing.gov.cn/zhengce/zhengcefagui/202511/t20251104_4258873.html)和[2027 年国务院通知](https://gaj.wuhan.gov.cn/jmzx/gwyxx/202611/t20261106_2875651.html)。没有年度安排的年份只显示节日与节气。农历按北京时间对应的公历日计算，节气使用 lunar_python 1.5.0 离线生成，重建脚本为 Scripts/terms.py。

应用直接从公开的 holidays 分支读取节假日数据，每 24 小时尝试一次，也可在关于页手动检查。离线使用安装包或 ~/Library/Application Support/MoriCalendar/holidays.json 中的有效数据。更新数据需提高 version、保留旧年份、同步内置文件，再执行 bash Scripts/publish-file.sh holidays。

从 1.2.0 起，在关于页检查软件更新时，Sparkle 读取 updates 分支的 appcast.xml 并从公开的 GitHub Release 下载安装包，无需登录 GitHub。发布脚本要求仓库为公开状态且 PublicFeed 为 true。

## 窗口与滚轮

在「通用」中开启滚轮翻月后，下滚前进一个月，上滚后退一个月。反转只影响本应用，年份列表展开时优先滚动年份。触控板一次连续滑动最多翻一个月。

日历显示时位于普通应用窗口上方，窗口层级为 25。默认点击外部收起日历。开启「点击日历外部时不收起」可让面板留在原处。再次点菜单栏图标收起。

齿轮左侧的图钉临时开启浮动置顶。拖动右侧信息区或顶栏空白处移动，重新点击图钉回到菜单栏下方。关闭日历会取消浮动，保留通用设置。
