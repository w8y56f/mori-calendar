---
name: mori-calendar-release
description: 构建、签名或按明确发布请求发布 Mori Calendar 的 macOS DMG 与 Sparkle 更新清单。节假日更新使用独立技能。
---
在项目根目录核对 git 状态、仓库可见性、版本和最新 Release。修改 project.yml 中版本与递增构建号后用 xcodegen generate 同步工程。运行 bash Scripts/package.sh，检查 build/package.log（若重定向）、build/build.log、DMG 校验和清单签名。使用本机钥匙串 mori-calendar 账户，不导出私钥。
仅打包时返回本地路径。要求发布时确认目标提交已推送，运行 bash Scripts/release.sh。该脚本创建私有仓库 Release，下载比对后才更新 updates。若 Release 已存在，先比对远端附件，完全一致时可单独运行 bash Scripts/publish-file.sh updates。不要替换不同内容的同版本附件。报告版本、链接、签名及清单状态。不要更改仓库可见性。
