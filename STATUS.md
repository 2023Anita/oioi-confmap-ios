# OiOi ConfMap · 会议地图 iOS — 上线状态（v1.0.0 (8) · 已提交 App Store 审核，Waiting for Review，审核通过后自动发布）

更新：2026-12-03 14:56 CST（14:54 提交）。版本 1.0.0 = **WAITING_FOR_REVIEW**，build **1.0.0 (8)**，releaseType **AFTER_APPROVAL**（用户 2026-12-03 12:49 批准，仅 1.0.0）。网页仓库 oioi-confmap 未动。

## 送审进度（续跑记录，2026-12-03 14:10 CST 起）
- 已完成（前一个 worker）：ASC meta 步骤 run 47039099398（7 个商店语言 name/subtitle/描述/关键词/推广文本、支持/隐私 URL、类别 Reference/Education、年龄 4+、版权 2026 Lixin Yin、releaseType AFTER_APPROVAL、审核联系人与备注）；版本 1.0.0 PREPARE_FOR_SUBMISSION，当时挂 build 5；截图 0 张；无 reviewSubmission。
- build 6（fd103b6, tag b5）、build 7（144fc6a, tag b6, TestFlight run 47046008212 success）已上传。
- 浏览器（14:05）核对：App 隐私 Data Not Collected 已发布；免费；仅美国；Mac/Vision Pro 关；App Compliance 新声明“非受监管医疗器械”。
- diag run 47046027613（build 7 代码 144fc6a）：ko/zh-acl27 卡片能出来，但 en/zh-euroanaesthesia 10–12 s 后仍半透明；main thread 采样 ~99% 卡在 GlobeSceneController.project()（cameraNode.presentation / convertPosition / projectPoint 每帧在主线程等 SceneKit 渲染锁）。ISO8601 缓存只是次要优化。
- **真正修复 fea3acb**：徽章投影移到渲染线程（renderer(_:didApplyAnimationsAtTime:)），主线程每帧只做朝向 step，两次 hop 都合并（不排队）。CI 47048058928 绿；diag run 47048068406：5 种 case 在 5 s 时卡片全部完整显示，主线程采样全在 mach_msg（空闲）。
- tag ios-v1.0.0-b7 → TestFlight run 47050366816 = **build 8**；metadata build 改 8。截图 run 47048071760（fea3acb）。
- 截图 run 47048071760 已检查（6.9" 1320×2868、13" 2064×2752，无调试叠层，卡片完整），每语言 5 张（01-globe/02-card/03-deadlines/04-mine/05-disciplines）转 RGB 后提交到 appstore/screenshots/{iphone,ipad}/<lang>/（commit fde74c2）。build 8 上传 14:33 CST，14:53 仍 PROCESSING。
- ASC 截图已上传：asc-submit run 47052404890（shots），7 个商店语言 × (iPhone 6.9" 5 张 + iPad 13" 5 张) = 70 张，全部 COMPLETE（es-MX/es-ES 共用 es）。
- build 8（id a2c11c6c-36df-43a8-824f-1196a27243ea）约 14:52 VALID（14:33 上传，处理约 20 分钟），加密 = No，仅警告 90725。
- asc-submit run 47053531724（meta,check）：版本挂 build 8，7 语言元数据/审核信息重写一致，每语言 iPhone 6.9" 5 张 + iPad 13" 5 张全部 COMPLETE。
- **已提交**：asc-submit run 47053662735（submit）→ reviewSubmission **59c858cf-001f-4dca-8b2b-a54c4208dd4d** = WAITING_FOR_REVIEW；版本 1.0.0 WAITING_FOR_REVIEW，release AFTER_APPROVAL（复核 run 见下一条 check）。只有这一个 reviewSubmission。
- 隐私 https://2023anita.github.io/oioi-confmap-ios/privacy.html 、支持 https://2023anita.github.io/oioi-confmap-ios/support.html 均 200（GitHub Pages main /docs）。
- 若需撤回：asc-submit steps=cancel（会取消 reviewSubmission 并等版本可编辑）。审核通过后自动上架，无需 release 步骤。

## 标识
- ASC App「OiOi ConfMap」，Apple ID **6842254026**，SKU oioi-confmap，主语言 English (U.S.)，2026-12-03 浏览器创建；版本 1.0 处于 Prepare for Submission（未动，元数据/价格/隐私均未填）
- Bundle ID（开发者门户浏览器注册，2026-12-03）：
  - `com.oioiacademy.confmap`「OiOi ConfMap」：App Groups（group.com.oioiacademy.confmap）、iCloud（Include CloudKit support 选项，未注册容器，仅用 KVS）、Time Sensitive Notifications；**未开 Push**（实时活动为本地启动）
  - `com.oioiacademy.confmap.widgets`「OiOi ConfMap Widgets」：App Groups（同一组）
  - App Group `group.com.oioiacademy.confmap`「OiOi ConfMap」
  - fastlane 日志确认：主 App = IN_APP_PURCHASE（默认）, USERNOTIFICATIONS_TIMESENSITIVE, ICLOUD, APP_GROUPS；小组件 = IN_APP_PURCHASE, APP_GROUPS。未丢弃任何 entitlement。
- Team Q363G77A3C；ASC API Key HVZY65836S，Issuer 73f0cdb5-90de-4e48-9354-549fdbba3611
- iPhone + iPad，iOS 18+
- 界面语言 6 种：中文（简体）/ English / 日本語 / 한국어 / Español / Français（CFBundleLocalizations + knownRegions 均含 6 种）

## 多语言（build 4 起）
- String Catalog：Localizable 164 键 × 6 语言、InfoPlist 3 键 × 6 语言；app 与小组件扩展共用同一个 Localizable.xcstrings（小组件、实时活动、通知、App Intents 文案都在里面）。ko/es/fr 在 tools/strings_table_more.py，`build_strings.py --check` 要求 6 种语言齐全、占位符一致、文件同步。
- App Shortcuts 短语内联 6 种语言（Siri 按系统语言匹配）。学科名 ko/es/fr 来自 Core/Logic/Languages.swift 的 DisciplineNameTable（API 只有 zh/en/ja，API 有值时优先）；会议名保持原文，ko/es/fr 的会议全称用英文。
- 切换：设置 → 显示 → 语言（跟随系统 + 6 种语言各以本语言显示），首启学科选择页右上角也有语言菜单。选择存 App Group `confmap.language`；Bundle.main 换类读所选 .lproj，根视图 `.id(language)` 重建并注入 `\.locale`（语言 + 设备地区），日期/星期/数字/国家名随之变化；同时重排已排程通知、强制刷新小组件、替换正在运行的实时活动；另写本 App 的 AppleLanguages，系统弹窗等下次启动跟随。
- 解析逻辑在 Core（AppLanguage.resolve：显式选择优先，否则按设备首选语言匹配，zh-Hant 归为简体，其他回落英文），LanguageTests 8 个测试。
- CI 新增检查：编译产物 ConfMap.app 与 ConfMapWidgets.appex 中 6 个 .lproj 的 Localizable、app 的 InfoPlist.strings 都存在（run 47026802722 全部 ok）。

## 数据源（build 5 起）
- 背景：build 4 设置 → 数据显示“上次更新失败：HTTP 404”，因为默认 API https://oioi-academy.com/conferences/api/v1/ 尚未部署（网页部署不归本仓库，未动 oioi-confmap）。
- **公开镜像**：本仓库 `data/api/v1/`（all.json + meta.json + ics/16 个 .ics，与内置快照同一份，generated 2026-12-02T22:22:41Z，973 场会议），经 https://raw.githubusercontent.com/2023Anita/oioi-confmap-ios/main/data/api/v1/ 提供；2026-12-03 curl 验证 all.json / meta.json / ics/cs.ics 均 200 且 JSON 有效。刷新：`WEB=../oioi-confmap tools/update_mirror.sh`（拒绝比现有镜像旧的构建）→ 提交 data/ 推 main；说明见 data/README.md。CI 检查镜像 JSON 有效且不比内置快照旧。
- **顺序**：CONFMAP_API_BASE（官网接口）→ CONFMAP_API_MIRROR（GitHub 镜像，xcconfig + Info.plist `ConfMapAPIMirror`）→ 本机缓存 → 内置快照。每个源请求超时 10 s、整次下载 25 s；整个刷新另有 45 s 硬上限（task group 竞速），`defer` 保证转圈在任何路径（含取消/超时）都会停。
- **校验**：能解码、api_version 1、不少于现有一半、`generated` 不早于当前数据（FeedValidator → FeedError.stale）；generated 相同视为“已是最新”不重写缓存。ETag 按源分别保存，只在当前数据是缓存时才发 If-None-Match。缓存比新版内置快照旧时改用内置快照。
- **界面**：来源显示 官网接口 / GitHub 镜像 / 本机缓存 / 内置快照；按钮下一行灰色状态：“已更新：GitHub 镜像 · 时间”/“已是最新：…”/全部失败时“在线数据暂不可用，正在使用内置数据（日期）”（或本机缓存），不再显示原始 HTTP 错误；数据版本按所选语言格式化；去掉原始 URL，改为说明脚注。学科日历订阅（.ics）跟随上次成功的源。状态（源 + 时间）存 UserDefaults，重启后保留；“恢复为内置数据”会清掉。隐私页文案加上“或它在 GitHub 上的公开镜像”。新增/改动 9 个字符串 × 6 语言（Localizable 共 170 键）。
- **Tab 栏遮挡**：设置（Form）、订阅日历、隐私、数据来源与许可/许可证全文、截稿、我的 的滚动内容都加 `.tabBarClearance()`（`contentMargins(.bottom, 64, for: .scrollContent)`），最后一行和页脚可滚到浮动 Tab 栏上方。地球页不是滚动视图，未改。

## 仓库与 CI
- 公开仓库 https://github.com/2023Anita/oioi-confmap-ios （本地 ios-app/ 即仓库根；作者 Lixin Yin <126993554+2023Anita@users.noreply.github.com>；代码 MIT（LICENSE），App 图标保留版权（ART_LICENSE.md），第三方数据/素材许可在 ConfMap/Resources/Licenses/）
- Workflows：`.github/workflows/ci.yml`（push：字符串/JSON 校验 → 模拟器 Debug 编译 → 39 个单测）、`ios-testflight.yml`（推 `ios-v*` tag 或手动 → fastlane beta → 上传 → 内部组/测试员/状态）、`asc-testflight.yml`（手动：group,status | invite）。原 ci-drafts/ 已移入 .github/workflows/ 并删除。
- Actions secrets（浏览器从保险库填入，2026-12-03）：ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 / IOS_DIST_P12_A / IOS_DIST_P12_B / IOS_DIST_P12_PASSWORD；Workflow permissions = Read and write
- 签名：沿用 Apple Distribution 证书 **J6DKR537D6**（与 Data Cosmos 相同的 .p12，SHA-256 8369f430…4b14）。App Store 描述文件 "OiOi ConfMap AppStore com.oioiacademy.confmap" / "… .widgets" 由 fastlane sigh 用 API key 创建/拉取。公开仓库无任何证书/私钥。
- **p12 secret 问题**：浏览器写入的 IOS_DIST_P12_A / _B 各自在第 2124 位之后多出 32 / 33 个字符（像是末尾被重打了一段）。tools/b64_diag.py 新增 `repair_runs`：用 DER 头算出真实长度（4248），每段各去掉一段连续字符，只接受 SHA-256 完全匹配的结果（日志出 ::warning::，不打印内容）。以后可重新保存这两个 secret 让警告消失。

## 提交 / 运行
- 4ade886 v1 全部代码 + workflows（tag ios-v1.0.0）→ ec46e57 p12 结构诊断 → **e7b2287** p12 双段修复（tag **ios-v1.0.0-b2**）→ **1ef9f8b** 6 种界面语言 + App 内即时切换（tag **ios-v1.0.0-b3** → build 4）
- CI 绿：run 47019829851（4ade886）——**模拟器 Debug 第一次编译即通过，0 条编译警告**（Xcode 26.6，macos-26 runner），39/39 单测通过；e7b2287 的 CI run 47020979192 也绿
- TestFlight 成功：run **47020981473**（tag ios-v1.0.0-b2，CURRENT_PROJECT_VERSION=3），签名、Release 归档、导出、上传一次通过
- 前 2 次 TestFlight 失败（47020467837、47020680111）都在解码 p12 证书步骤，不是代码
- 编译期代码修改：**无**（Linux 上写的 Swift 在 Xcode 26.6 上直接通过；1ef9f8b 也是一次通过）
- **a6d3e18** 数据镜像回退 + 平静的离线状态 + Tab 栏底部留白（tag **ios-v1.0.0-b4** → build 5）：CI run 47031508855 绿（0 编译警告，50/50 单测；Linux check 50/50），TestFlight run 47032415836（CURRENT_PROJECT_VERSION=5）一次通过
- 1ef9f8b：CI run 47026802722 绿（0 编译警告，47/47 单测，6 语言 lproj 检查通过）；TestFlight run 47027527973（CURRENT_PROJECT_VERSION=4）一次通过

## TestFlight（仅内部）
- Build **1.0.0 (5)**（build id bec5a662-66e3-4079-9c58-36b513756c24，上传 2026-12-03 12:07 CST，12:14 成为 build）：processing **VALID**，internal **IN_BETA_TESTING**，已在内部组（hasAccessToAllBuilds 自动加入）；external READY_FOR_BETA_SUBMISSION，未提交。状态查询 run 47034252395（asc status 现在也列出最近 3 个 buildUploads）
- Build **1.0.0 (4)**（build id 3d91890c-b235-43f6-a6d3-6e594f1691c3，上传 2026-12-03 11:31 CST）：processing **VALID**，internal **IN_BETA_TESTING**，已在内部组（组 hasAccessToAllBuilds，自动加入；脚本显式添加返回“Cannot add internal group to a build”属正常）；external READY_FOR_BETA_SUBMISSION，未提交。状态查询 run 47028652082
- Build 1.0.0 (3)（build id 3d68db33-784b-4959-9009-958613385f00，上传 2026-12-03 10:46 CST）：processing **VALID**，internal **IN_BETA_TESTING**（Ready to Test），已在内部组；external 为默认 READY_FOR_BETA_SUBMISSION，未提交。状态查询 run 47023869995
- 上传警告 90725：用 iOS 26.5 SDK 构建；2027 年 4 月起上传/提交需 Xcode 27 / iOS 27 SDK
- 内部组「Internal」（id e716a15f-c1a9-43ac-a924-334a21fcbfd6，hasAccessToAllBuilds = true）；测试员 Lixin Yin 524607986@qq.com 由 API 创建并加入
- 状态查询：workflow_dispatch asc-testflight.yml（status 还会列出尚未成为 build 的 buildUploads）

## 已知问题 / 未验证
- 未在真机/模拟器上看过运行效果：SceneKit 地球（贴图 V 方向/东西向、徽章投影对齐、帧率、大气着色器）、全息卡（光束终点、扫描显现、Metal 色差）、iOS 26 Liquid Glass 与 iOS 18 材质降级、iPad 布局、Dynamic Type、6 种语言文案长度（法/西语已加缩放/换行，未真机看）；App 内切换语言的实际效果（Bundle 换类 + `.id` 重建、全屏首启页重新呈现、TabView 标题）也未在设备上看过。
- App Intents / Shortcuts 的标题与描述由系统按设备语言取（不跟 App 内选择）；Siri 短语 ko/es/fr 未实测。
- 实时活动 / 灵动岛、小组件时间线、截稿通知送达（含 Time Sensitive）、iCloud KVS 两机同步、Spotlight、Siri 短语、分享图、EventKit 只写权限弹窗，都只验证了能编译和签名。
- 单测只覆盖 Core（解码、时区、筛选、聚类、提醒/实时活动/时间线计划、收藏合并、小组件快照）。
- CONFMAP_API_BASE 仍为默认值（目前 404，App 自动用 GitHub 镜像）；网页 API 部署后若地址不同需改 Config/ConfMap.xcconfig。镜像需随网页数据手动刷新（tools/update_mirror.sh）。
- build 5 的镜像回退、状态行、Tab 栏留白都只在 CI 编译/单测验证，未在真机看过；build 4 转圈不停的确切原因未在设备上复现，已用 45 s 硬上限 + defer 兜底。
- App Store 元数据、截图、隐私问卷（Data Not Collected 已发布）、隐私/支持页、价格（免费）与地区（仅美国，Mac/Vision Pro 关）、送审均已完成（见“送审进度”）。
- App Compliance 中中国大陆的安全评估/AI 生成内容两项显示 Missing Info，只与中国大陆分发有关（未开）。
- 内容权利声明为“拥有第三方内容所需权利”（App 用了 MIT/CC BY/公有领域数据，符合实际）。

- watch（定时任务 5b9db346）：2026-12-05 19:19 CST run 47513791337 — 1.0.1 (10) WAITING_FOR_REVIEW；欧盟 27 国 AVAILABLE（已汇报用户）；1.0.2 未开始。
- 2026-12-05 19:40 CST 用户同意撤回 1.0.1 (10)、改送 1.0.2 (11)：cancel 成功；同一 ASC 版本 53a9ce4f 改名 1.0.2、绑 build 11、七语 whatsNew（1.0.2 新功能+新图标），ReviewSubmission 24600e03 WAITING_FOR_REVIEW，AFTER_APPROVAL。commit 163de1a。
- watch（定时任务 5b9db346）：2026-12-05 19:40 CST — 1.0.2 (11) WAITING_FOR_REVIEW（已告知用户送审）；欧盟 27 国 AVAILABLE（已汇报）。
