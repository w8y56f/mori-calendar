---
name: mori-calendar-holidays
description: 为 Mori Calendar 核对国务院年度节假日通知并更新放假与补班数据。仅在用户要求发布或更新远端时推送 holidays 分支。
---
在仓库根目录执行。先用 gh api 获取 holidays 分支的 holidays.json，比较版本和历史年份，避免覆盖远端较新数据。
查阅国务院办公厅正式通知，记录来源和文号。未公布时只报告状态。将通知按假期逐条转为 App/holidays.json 中的日期区间和 workdays，保留周末和跨月补班，逐项复核起止日期、天数和星期。更新 version 整数和 updatedAt，补充 Tests/main.swift 的代表性断言及 README 来源。
运行 mkdir -p build 和 swiftc App/Calendar.swift Tests/main.swift -o build/tests && build/tests。按请求提交主分支的内置副本。授权发布时运行 bash Scripts/publish-file.sh holidays。脚本会读回远端并比较，失败时先检查远端版本和差异，不强推。报告来源、版本和验证结果。
