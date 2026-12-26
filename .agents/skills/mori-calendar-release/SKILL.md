---
name: mori-calendar-release
description: 为 Mori Calendar 构建、签名和校验支持 Apple Silicon 和 Intel 的 macOS Universal DMG，或按用户明确要求发布公开 GitHub Release 与 Sparkle 清单。节假日数据使用 mori-calendar-holidays。
---

# Mori Calendar 打包与发布

在项目根目录执行。发布目标为公开仓库 `w8y56f/mori-calendar`。源码在 `main`，Sparkle 清单在 `updates`。软件版本取自 `project.yml` 的 `MARKETING_VERSION`，构建号取自 `CURRENT_PROJECT_VERSION`。标签为 `v<版本>`，安装包为 `build/MoriCalendar-<版本>-universal.dmg`，待发布清单为 `build/appcast.xml`。

## 发布前检查

仅在用户明确要求发布时执行远端写入。先用 `gh auth status`、`gh repo view w8y56f/mori-calendar --json visibility` 和 `git remote get-url origin` 核对登录、仓库可见性和远端地址。确认仓库为 `PUBLIC`，且 `project.yml` 的 `PublicFeed` 和 `plutil -extract PublicFeed raw App/Info.plist` 的结果均为 `true`。配置一致时按用户的发布请求继续，无需再次确认公开发布。若不一致，核查原因，不自动更改仓库可见性。

用 `git status --short`、`git ls-remote origin refs/heads/main refs/heads/updates "refs/tags/v<版本>"` 核对本地改动、目标标签和远端分支，记录两个分支的提交。用 `gh release list -R w8y56f/mori-calendar` 检查最近发布及同版本草稿，读取 `updates` 上的 `appcast.xml` 对照版本和构建号。先查明网络或权限错误，再判断远端是否已有版本。

发布构建使用与远端 `main` 一致的干净源码，记录提交 SHA。保持无关改动在原工作区，提交和推送的范围以用户授权为准。目标版本已存在时，说明冲突并按新版本发布。同一次发布后的断点续传按下方恢复流程处理。调整版本时在 `project.yml` 更新版本和构建号，将构建号提高到已发布版本之上，运行 `xcodegen generate` 并核对工程配置。

## 构建与验证

运行 `bash Scripts/package.sh`。发布构建调用 `bash Scripts/build.sh --universal`，指定 `ARCHS=arm64 x86_64` 和 `ONLY_ACTIVE_ARCH=NO`。日常开发继续使用 `bash Scripts/build.sh`。最低系统要求为 macOS 15。

打包前和上传前由 `Scripts/verify-universal.sh` 校验主程序、内嵌框架和辅助程序的所有 Mach-O 文件及应用签名。每个文件都必须通过 `lipo -verify_arch arm64 x86_64`。上传前只读挂载 DMG 复核，单独打包时也运行 `bash Scripts/verify-universal.sh "build/MoriCalendar-<版本>-universal.dmg"`。任一校验失败立即停止，修复后重新构建。核对清单与附件使用同一 Universal 文件名，发布说明注明 Apple Silicon 和 Intel。

脚本运行测试、构建 Release、校验 App 代码签名和 DMG 完整性，并使用钥匙串账户 `mori-calendar` 签署 DMG 及验证清单引用的签名。签名私钥留在钥匙串中。确认构建产物内 `PublicFeed` 为 `true`。核对 App 内 `CFBundleShortVersionString`、`CFBundleVersion`，以及清单中的版本、构建号、附件 URL、长度和签名。用 `shasum -a 256` 记录 DMG 的 SHA-256。当前脚本生成 Apple Development 签名的个人使用包，按实际状态报告公证和支持的架构。

仅打包时交付本地 DMG、版本、构建号和校验结果。新构建通过验证后，结束正在运行的本地构建进程并用 `open` 启动 `build/DD/Build/Products/Release/Mori Calendar.app`，确认新进程已运行。界面交互由用户手测。

## 发布与恢复

1. 上传前重新核对远端 `main` 指向构建提交，`updates` 和目标标签与发布前记录一致。运行 `bash Scripts/release.sh`。脚本核对源码、仓库和签名，创建指定提交的公开 Release，上传 DMG，再用已登录的 `gh` 下载并逐字节比对，通过后更新 `updates`。发布说明由脚本生成。
2. 确认远端标签指向构建提交。通过 `gh release view "v<版本>" -R w8y56f/mori-calendar` 核对 Release 和附件，通过 `gh api "repos/w8y56f/mori-calendar/contents/appcast.xml?ref=updates" -H "Accept: application/vnd.github.raw+json"` 读回清单，与已验证的 `build/appcast.xml` 比对。再用 `curl -fsSL` 匿名访问应用的 `SUFeedURL` 和清单中的 DMG 地址，分别与本地清单和安装包逐字节比对。若 GitHub API 已返回新清单但公开地址仍有缓存，按缓存有效期重试，避免重复发布。
3. 失败后先核实标签、Release、附件和清单已执行到哪一步。若同一次发布已上传附件，且标签提交正确、下载内容与本地已签名 DMG 完全一致、远端 `updates` 仍处于发布前记录的状态，可运行 `bash Scripts/publish-file.sh updates` 补发清单并复核。遇到附件内容不同或远端并发变更，报告差异和已完成步骤，保留已验证的本地产物。
4. 交付时报告版本、构建号、源提交、Release 和附件链接、DMG SHA-256、签名与公证状态，以及远端清单验证结果。
