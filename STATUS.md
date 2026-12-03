# OiOi ConfMap · 会议地图 iOS — 上线状态（v1.0.0 (3) · TestFlight 内部测试）

更新：2026-12-03 CST。仅内部 TestFlight；**未提交 App Review、未开外部测试、未发布**。网页仓库 oioi-confmap 未推送（不归本仓库）。

## 标识
- ASC App「OiOi ConfMap」，Apple ID **6842254026**，SKU oioi-confmap，主语言 English (U.S.)，2026-12-03 浏览器创建；版本 1.0 处于 Prepare for Submission（未动，元数据/价格/隐私均未填）
- Bundle ID（开发者门户浏览器注册，2026-12-03）：
  - `com.oioiacademy.confmap`「OiOi ConfMap」：App Groups（group.com.oioiacademy.confmap）、iCloud（Include CloudKit support 选项，未注册容器，仅用 KVS）、Time Sensitive Notifications；**未开 Push**（实时活动为本地启动）
  - `com.oioiacademy.confmap.widgets`「OiOi ConfMap Widgets」：App Groups（同一组）
  - App Group `group.com.oioiacademy.confmap`「OiOi ConfMap」
  - fastlane 日志确认：主 App = IN_APP_PURCHASE（默认）, USERNOTIFICATIONS_TIMESENSITIVE, ICLOUD, APP_GROUPS；小组件 = IN_APP_PURCHASE, APP_GROUPS。未丢弃任何 entitlement。
- Team Q363G77A3C；ASC API Key HVZY65836S，Issuer 73f0cdb5-90de-4e48-9354-549fdbba3611
- iPhone + iPad，iOS 18+

## 仓库与 CI
- 公开仓库 https://github.com/2023Anita/oioi-confmap-ios （本地 ios-app/ 即仓库根；作者 Lixin Yin <126993554+2023Anita@users.noreply.github.com>；代码 MIT（LICENSE），App 图标保留版权（ART_LICENSE.md），第三方数据/素材许可在 ConfMap/Resources/Licenses/）
- Workflows：`.github/workflows/ci.yml`（push：字符串/JSON 校验 → 模拟器 Debug 编译 → 39 个单测）、`ios-testflight.yml`（推 `ios-v*` tag 或手动 → fastlane beta → 上传 → 内部组/测试员/状态）、`asc-testflight.yml`（手动：group,status | invite）。原 ci-drafts/ 已移入 .github/workflows/ 并删除。
- Actions secrets（浏览器从保险库填入，2026-12-03）：ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 / IOS_DIST_P12_A / IOS_DIST_P12_B / IOS_DIST_P12_PASSWORD；Workflow permissions = Read and write
- 签名：沿用 Apple Distribution 证书 **J6DKR537D6**（与 Data Cosmos 相同的 .p12，SHA-256 8369f430…4b14）。App Store 描述文件 "OiOi ConfMap AppStore com.oioiacademy.confmap" / "… .widgets" 由 fastlane sigh 用 API key 创建/拉取。公开仓库无任何证书/私钥。
- **p12 secret 问题**：浏览器写入的 IOS_DIST_P12_A / _B 各自在第 2124 位之后多出 32 / 33 个字符（像是末尾被重打了一段）。tools/b64_diag.py 新增 `repair_runs`：用 DER 头算出真实长度（4248），每段各去掉一段连续字符，只接受 SHA-256 完全匹配的结果（日志出 ::warning::，不打印内容）。以后可重新保存这两个 secret 让警告消失。

## 提交 / 运行
- 4ade886 v1 全部代码 + workflows（tag ios-v1.0.0）→ ec46e57 p12 结构诊断 → **e7b2287** p12 双段修复（tag **ios-v1.0.0-b2**）
- CI 绿：run 47019829851（4ade886）——**模拟器 Debug 第一次编译即通过，0 条编译警告**（Xcode 26.6，macos-26 runner），39/39 单测通过；e7b2287 的 CI run 47020979192 也绿
- TestFlight 成功：run **47020981473**（tag ios-v1.0.0-b2，CURRENT_PROJECT_VERSION=3），签名、Release 归档、导出、上传一次通过
- 前 2 次 TestFlight 失败（47020467837、47020680111）都在解码 p12 证书步骤，不是代码
- 编译期代码修改：**无**（Linux 上写的 Swift 在 Xcode 26.6 上直接通过）

## TestFlight（仅内部）
- Build **1.0.0 (3)**（build id 3d68db33-784b-4959-9009-958613385f00，上传 2026-12-03 10:46 CST）：processing **VALID**，internal **IN_BETA_TESTING**（Ready to Test），已在内部组；external 为默认 READY_FOR_BETA_SUBMISSION，未提交。状态查询 run 47023869995
- 上传警告 90725：用 iOS 26.5 SDK 构建；2027 年 4 月起上传/提交需 Xcode 27 / iOS 27 SDK
- 内部组「Internal」（id e716a15f-c1a9-43ac-a924-334a21fcbfd6，hasAccessToAllBuilds = true）；测试员 Lixin Yin 524607986@qq.com 由 API 创建并加入
- 状态查询：workflow_dispatch asc-testflight.yml（status 还会列出尚未成为 build 的 buildUploads）

## 已知问题 / 未验证
- 未在真机/模拟器上看过运行效果：SceneKit 地球（贴图 V 方向/东西向、徽章投影对齐、帧率、大气着色器）、全息卡（光束终点、扫描显现、Metal 色差）、iOS 26 Liquid Glass 与 iOS 18 材质降级、iPad 布局、Dynamic Type、zh/en/ja 文案长度。
- 实时活动 / 灵动岛、小组件时间线、截稿通知送达（含 Time Sensitive）、iCloud KVS 两机同步、Spotlight、Siri 短语、分享图、EventKit 只写权限弹窗，都只验证了能编译和签名。
- 单测只覆盖 Core（解码、时区、筛选、聚类、提醒/实时活动/时间线计划、收藏合并、小组件快照）。
- CONFMAP_API_BASE 仍为默认值；网页 API 部署后若地址不同需改 Config/ConfMap.xcconfig。
- App Store 元数据、截图、隐私问卷、隐私/支持页、价格与地区、送审均未做。
