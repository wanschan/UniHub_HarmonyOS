# UniHub · HarmonyOS

> 一个把校园服务、学习工具与社区聚合到同一入口的 HarmonyOS 原生应用。由 Android 版 UniHub 迁移而来，使用 ArkTS / ArkUI（Stage 模型）重写。

![HarmonyOS](https://img.shields.io/badge/HarmonyOS-API%2026-blue)
![ArkTS](https://img.shields.io/badge/ArkTS-Stage%20Model-orange)
![Build](https://img.shields.io/badge/build-hvigor-green)

---

## 目录

- [这是什么](#这是什么)
- [功能一览](#功能一览)
- [技术栈](#技术栈)
- [目录结构](#目录结构)
- [构建与安装](#构建与安装)
- [配置说明](#配置说明)
- [插件机制](#插件机制)
- [数据存储](#数据存储)
- [已知限制](#已知限制)

---

## 这是什么

UniHub 是一个面向大学生的 HarmonyOS 应用，目标是把散落在教务、图书馆、校园卡、社团和各类网页里的服务收拢到一个 App 里。它采用「原生页面 + 远程网页插件」的混合形态：核心体验（课表、成绩、作业、圈子、AI 助手）用 ArkUI 原生实现，长尾服务通过插件仓库按需下载网页插件，装到首页九宫格里，和原生功能用同一套入口。

主界面是四个 Tab：**首页 / 课表 / 圈子 / 我**。首页顶部有 Today 页头与三段切换（工具启动 / NFC 前往 / 扫码前往），底部固定「获取插件」入口；点首页 Tab 会展开一层总览卡片，和 Android 版保持一致。

---

## 功能一览

### 学习服务

| 功能 | 页面 | 说明 |
| --- | --- | --- |
| 课表 | `TimetableView` / `pages/Calendar` | 周课表、今日/明日课程，支持导入与本地持久化 |
| 成绩单 | `pages/Grades` | 成绩解析与展示（`GradeParser` / `GradeStore`） |
| 作业 | `pages/Homework` | 作业解析、截止倒计时、完成状态（`HomeworkParser` / `HomeworkStore`） |
| 资料库 | `pages/Library` | 十二大学科门类，同学共享资料（内置插件，不可卸载） |
| 空教室 | `pages/EmptyRoom` | 查询空闲教室 |
| 校历 | `pages/Calendar` | 校历浏览 |

### 校园生活

| 功能 | 页面 | 说明 |
| --- | --- | --- |
| 取件码 | `pages/PickupCode` | 快递取件码 |
| 淘宝取件码 | `pages/TaobaoPickupCode` | 淘宝包裹取件码 |
| 智能门锁 | `pages/SmartLock` | 门锁相关能力 |
| 校园地图 | `pages/CampusMap` | 内置 `rawfile/map/campus.html` 地图页 |
| 虚拟位置 | `pages/VirtualLocation` | 位置模拟相关设置 |
| 浏览器 | `pages/Browser` | 内置 ArkWeb 浏览器，带注入脚本（`BrowserScripts`） |

### 社区与 AI

| 功能 | 页面 | 说明 |
| --- | --- | --- |
| 圈子 | `CirclesView` | 发帖、点赞、评论、图片动态，走 Supabase 后端（`CirclesApi`） |
| 发帖 / 详情 | `pages/ComposePost` / `pages/PostDetail` | 圈子的发布与详情 |
| AI 助手 | `pages/AiAssistant` | 代号 **CJIntelligence**，接 DeepSeek 流式接口；把本机课表、作业和时间作为系统上下文，未配置密钥或断网时退回本地规则回复 |
| PDF 阅读 | `pages/PdfViewer` | 基于 ArkWeb + `rawfile/pdfjs`（pdf.js 3.11.174 legacy） |

### 系统与工具

- 邮箱验证码登录（`pages/Login`、`AuthStore`、`BrevoMailer`），本机登录态持久化
- 深色 / 浅色主题切换（`Theme` / `ThemePrefs`）
- 启动页与目标页设置（`pages/Launch`、`StartPrefs`）
- 插件库与插件管理（`pages/Plugins`、`pages/WebPlugin`）
- 扫码入口（`ScanKit`）、NFC 入口占位
- 悬浮玻璃药丸导航、首页总览层

---

## 技术栈

| 层次 | 选型 |
| --- | --- |
| 语言 / UI | ArkTS、ArkUI 声明式（Stage 模型） |
| 构建 | hvigor（`hvigorw assembleHap`） |
| SDK | targetSdkVersion 26.0.0，compatibleSdkVersion 6.1.1(24)，runtimeOS HarmonyOS |
| 网络 | `@kit.NetworkKit`（含 SSE 流式请求） |
| 本地存储 | `@kit.ArkTS` Preferences（`Prefs`） |
| 文件 | `@kit.CoreFileKit` |
| 扫码 | `@kit.ScanKit` |
| Web | ArkWeb（`Browser` / `PdfViewer` / `WebPlugin`） |
| 后端 | Supabase（圈子、登录数据） |
| 邮件 | Brevo API（验证码邮件） |
| AI | DeepSeek `/chat/completions`，stream=true |
| 插件分发 | GitHub Pages 静态托管 + `manifest.json` |

应用标识：`com.wanschan.unihub`，版本 `1.0.0`（versionCode 1000000），当前版本串 `26w51e`。

---

## 目录结构

```
UniHub_HarmonyOS/
├── AppScope/                        # 应用级配置与图标
│   └── app.json5
├── entry/                           # 唯一 entry 模块
│   ├── oh-package.json5
│   ├── build-profile.json5
│   └── src/main/
│       ├── module.json5             # 权限、Ability、extensionAbilities
│       ├── ets/
│       │   ├── entryability/        # EntryAbility
│       │   ├── entrybackupability/  # EntryBackupAbility
│       │   ├── pages/               # 所有 @Entry 页面
│       │   ├── views/               # 复用视图（首页/课表/圈子/我/总览）
│       │   ├── common/              # Config、Http、Prefs、Theme、路由等
│       │   ├── data/                # 解析器、Store、API、AI、插件仓库
│       │   └── auth/                # 登录态与邮件
│       └── resources/
│           ├── base/                # 颜色、字符串、媒体图标
│           ├── dark/                # 深色主题颜色
│           └── rawfile/             # 内置 HTML、pdf.js、地图、插件说明页
├── hvigor/                          # hvigor 配置
├── build-profile.json5              # 产品与模块声明
├── oh-package.json5                 # 根依赖
└── README.md
```

权限声明见 `entry/src/main/module.json5`：INTERNET、GET_NETWORK_INFO、ACCESS_BLUETOOTH、CAMERA、APPROXIMATELY_LOCATION、LOCATION、VIBRATE。

---

## 构建与安装

### 用 DevEco Studio

1. 用 DevEco Studio 打开项目根目录。
2. 配置 HarmonyOS SDK（API 26 / 6.1.1）。
3. 先填好配置（见下一节），然后 `Build > Build Hap(s)`。
4. 产物在 `entry/build/default/outputs/default/entry-default-unsigned.hap`。

### 命令行

```bash
hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug
```

### 安装到设备 / 模拟器

```bash
hdc install -r entry/build/default/outputs/default/entry-default-unsigned.hap
```

---

## 配置说明

`entry/src/main/ets/common/Config.ets` 里放的是**本机密钥**，公开仓库中的版本已替换为占位符。要启用对应功能，把占位符换成自己的值即可（本地文件不要提交到公开仓库）。

| 常量 | 用途 | 占位符 |
| --- | --- | --- |
| `BREVO_API_KEY` | Brevo 邮件 API Key，用于验证码邮件 | 空串 |
| `BREVO_SENDER_EMAIL` | 发件邮箱 | `your-email@example.com` |
| `BREVO_SENDER_NAME` | 发件人显示名 | `UniHub` |
| `SUPABASE_URL` | Supabase 项目地址 | `https://your-project.supabase.co` |
| `SUPABASE_ANON_KEY` | Supabase publishable key | `your-supabase-anon-key` |
| `DEEPSEEK_API_KEY` | DeepSeek API Key，AI 助手 | 空串 |
| `DEEPSEEK_MODEL` | 模型名 | `deepseek-flash` |
| `DEEPSEEK_BASE_URL` | API 地址 | `https://api.deepseek.com` |
| `PLUGIN_REPO_BASE` | 插件仓库地址 | GitHub Pages 公开地址，可保留 |

行为约定：

- `DEEPSEEK_API_KEY` 为空时，`AiAssistant.isConfigured()` 返回 false，界面走 `localReply()` 本地规则回复，不联网也能回答课表 / 作业 / 时间相关问题。
- `BREVO_API_KEY` 为空时，邮件发送逻辑会直接跳过（`BrevoMailer` 有空串判断）。
- 密钥只应存在于本机，不要写进任何公开提交。

---

## 插件机制

插件系统由 `data/Plugins.ets`、`data/PluginRepo.ets`、`pages/Plugins.ets`、`pages/WebPlugin.ets` 组成：

1. **清单**：插件仓库在 GitHub Pages 上发布 `manifest.json`，`PluginRepo.fetchManifest()` 拉取列表。
2. **下载**：`PluginRepo.download()` 把插件 HTML 存到应用 `filesDir/plugin_repo/<id>/index.html`，并记录版本号。
3. **展示**：下载后由 `Plugins.registerRemote()` 登记到远程目录，缓存到 Preferences；内置插件（资料库）始终视为已安装、不可卸载。
4. **路由**：`common/Routes.ets` 的 `nativePageOf()` 把部分 id 映射到原生页面；其余走 `pages/WebPlugin` 宿主加载本地 HTML。
5. **更新**：manifest 里的 `version` 大于本地版本时，插件库按钮显示「更新」。
6. **下架**：`Plugins.REMOVED_IDS` 里的 id 会在 `syncRemote()` 时清理本机残留。

仓库里的 `rawfile/plugins.html` 与 `rawfile/plugins-dev.html` 是插件说明 / 开发文档页。

---

## 数据存储

- **Preferences**（`common/Prefs.ets`）：登录态、主题、首页分组与常用、已安装插件、插件版本、启动目标等。
- **本地文件**（`CoreFileKit`）：远程插件 HTML 落在 `filesDir/plugin_repo/`。
- **Supabase**（`data/CirclesApi.ets`）：圈子动态、点赞、评论等云端数据。
- **解析器**：`TimetableParser`、`GradeParser`、`HomeworkParser` 负责把外部页面 / 文本转成结构化数据，再由对应 Store 落地。

---

## 已知限制

- 仅适配 phone 设备（`module.json5` 的 `deviceTypes`）。
- NFC 面板目前是能力占位，文案为「功能逐步开放」。
- PDF 阅读依赖 ArkWeb + pdf.js，需保证 `rawfile/pdfjs/` 三个文件随包发布。
- 仓库构建产物（`.hap`）与本机 SDK 配置不包含在源码中。
- 密钥需自行配置；未配置时相关云服务功能不可用或降级。

---

## License

本项目代码仅供项目成员与授权协作者使用。第三方依赖（pdf.js、hypium、hamock 等）遵循各自许可证。
