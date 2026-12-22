# UniHub · HarmonyOS

> 把校园服务、学习工具与社区聚合到同一入口的 HarmonyOS 原生应用。由 Android 版 UniHub 迁移而来，使用 ArkTS / ArkUI（Stage 模型）重写。

![HarmonyOS](https://img.shields.io/badge/HarmonyOS-API%2026-blue)
![ArkTS](https://img.shields.io/badge/ArkTS-Stage%20Model-orange)
![Build](https://img.shields.io/badge/build-hvigor-green)
![Version](https://img.shields.io/badge/version-26w52b-purple)

---

## 目录

- [这是什么](#这是什么)
- [功能一览](#功能一览)
- [版本更新](#版本更新)
- [技术栈](#技术栈)
- [目录结构](#目录结构)
- [构建与安装](#构建与安装)
- [配置说明](#配置说明)
- [后端（Supabase）](#后端supabase)
- [插件机制](#插件机制)
- [数据存储](#数据存储)
- [权限](#权限)
- [已知限制](#已知限制)
- [License](#license)

---

## 这是什么

UniHub 是一个面向大学生的 HarmonyOS 应用，把散落在教务、图书馆、校园卡、社团和各类网页里的服务收拢到一个 App 里。整体是「原生页面 + 远程网页插件」的混合形态：核心体验（课表、成绩、作业、圈子、资料库、AI 助手）用 ArkUI 原生实现，长尾服务通过插件仓库按需下载网页插件，装进首页九宫格，与原生功能共用同一入口。

主界面是四个 Tab：**首页 / 课表 / 圈子 / 我**。首页顶部是 Today 页头与三段切换（工具启动 / NFC 前往 / 扫码前往），下方是「常用」与「插件」九宫格；点首页 Tab 会展开一层总览卡片。

当前版本串：**`26w52b`**，应用标识 `com.wanschan.unihub`，`versionName 1.0.0`（`versionCode 1000000`）。

---

## 功能一览

### 学习服务

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 课表 | `TimetableView` / `pages/Calendar` | 周课表、今日 / 明日课程，支持导入与本地持久化 |
| 成绩单 | `pages/Grades` | 成绩解析与展示（`GradeParser` / `GradeStore`） |
| 作业 | `pages/Homework` | 作业解析、截止倒计时、完成状态（`HomeworkParser` / `HomeworkStore`） |
| 资料库 | `pages/Library` | 内置插件（不可卸载），十二大学科门类，数据走服务端（`library_items` + `library` bucket），支持上传 / 下载 / 删除 / 应用内阅读 |
| PDF 阅读器 | `pages/PdfViewer` | ArkWeb + `rawfile/pdfjs`（pdf.js 3.11.174 legacy），按需分块读取并懒渲染页面 |
| 空教室 | `pages/EmptyRoom` | 查询空闲教室 |
| 校历 | `pages/Calendar` | 校历浏览 |

### 校园生活

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 实景地图 | `pages/CampusMap` | 离线单文件 `rawfile/map/campus.html`：Three.js 加载沧州交通学院图书馆 GLB 模型，拖动旋转、双指缩放、轻点看构件；WebGL 不可用时给出降级提示 |
| 取件码 | `pages/PickupCode` | 快递取件码 |
| 淘宝取件码 | `pages/TaobaoPickupCode` | 淘宝包裹取件码 |
| 智能门锁 | `pages/SmartLock` | 门锁相关能力 |
| 虚拟位置 | `pages/VirtualLocation` | 位置模拟相关设置 |
| 浏览器 | `pages/Browser` | 内置 ArkWeb 浏览器，带注入脚本（`BrowserScripts`） |

### 社区与 AI

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 圈子 | `CirclesView` | 四个圈子：学习互助 / 二手书市 / 美食探店 / 电竞开黑；发帖、点赞、图片动态，走 Supabase 后端（`CirclesApi`） |
| 发帖 | `pages/ComposePost` | 选圈子、写正文、选图（最多 9 张）；「学习互助」可关联一份资料库资料；「美食探店」可挂地点（带常用地点建议） |
| 动态详情 | `pages/PostDetail` | 正文、地点标签、关联资料卡片、点赞、评论、删除本人动态 |
| 发帖人主页 | `pages/UserProfile` | 头像、用户名、动态数与 TA 的全部动态；本人可从主页换头像 |
| AI 助手 | `pages/AiAssistant` | 接 DeepSeek 流式接口，把本机课表、作业和时间作为系统上下文；未配置密钥或断网时退回本地规则回复 |

### 账户与个人资料

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 登录 / 注册 | `pages/Login`、`AuthStore`、`BrevoMailer` | 邮箱验证码登录，本机登录态持久化；登录成功后从 `profiles` 同步昵称与头像（服务端无资料行则把本机资料推上去） |
| 头像 | `AvatarView`、`AvatarEditor`、`ProfileApi`、`MeView` | 「我」页点头像 → 从相册选图 → 本地压缩到最长边 512px（JPEG q82）→ 上传 `avatars` bucket → 写 `profiles` 表；支持恢复默认头像（首字占位） |

### 系统与工具

- 深色 / 浅色主题切换（`Theme` / `ThemePrefs`）
- 启动页与目标页设置（`pages/Launch`、`StartPrefs`）
- 插件库与插件管理（`pages/Plugins`、`pages/WebPlugin`）
- 扫码入口（ScanKit）、NFC 入口占位

---

## 版本更新

完整记录见 [CHANGELOG.md](./CHANGELOG.md)。

| 版本 | 日期 | 摘要 |
| --- | --- | --- |
| `26w52b` | 2026-12-22 | 同步 Android 26w51f–26w52b：资料库服务端化、内置 PDF 查看器、圈子关联资料 / 地点 / 发帖人主页 / 头像与登录同步、图书馆 3D 地图 |
| `26w51e` | 2026-12-20 | HarmonyOS 版首次发布（ArkTS / ArkUI） |

---

## 技术栈

| 层次 | 选型 |
| --- | --- |
| 语言 / UI | ArkTS、ArkUI 声明式（Stage 模型） |
| 构建 | hvigor（`hvigorw assembleHap`） |
| SDK | targetSdkVersion 26.0.0，compatibleSdkVersion 6.1.1(24)，runtimeOS HarmonyOS |
| 网络 | `@kit.NetworkKit`（含 SSE 流式请求） |
| 本地存储 | `@kit.ArkTS` Preferences（`Prefs`） |
| 文件 | `@kit.CoreFileKit`（分块复制、`.part` 临时文件） |
| 图片处理 | `@kit.ImageKit`（`ImageSource` / `PixelMap` / `ImagePacker` 压缩） |
| 媒体选择 | `@kit.MediaLibraryKit`（`PhotoViewPicker`、`DocumentViewPicker`） |
| 扫码 | `@kit.ScanKit` |
| Web | ArkWeb（`Browser` / `PdfViewer` / `WebPlugin` / `CampusMap`） |
| 后端 | Supabase（PostgREST + Storage） |
| 邮件 | Brevo API（验证码邮件） |
| AI | DeepSeek `/chat/completions`，`stream=true` |
| 插件分发 | GitHub Pages 静态托管 + `manifest.json` |

---

## 目录结构

```
UniHub_HarmonyOS/
├── AppScope/                             # 应用级配置与图标
│   └── app.json5
├── entry/                                # 唯一 entry 模块
│   ├── oh-package.json5
│   ├── build-profile.json5
│   └── src/main/
│       ├── module.json5                  # 权限、Ability、extensionAbilities
│       ├── ets/
│       │   ├── entryability/             # EntryAbility
│       │   ├── entrybackupability/       # EntryBackupAbility
│       │   ├── auth/                     # AuthStore / AuthConfig / BrevoMailer
│       │   ├── common/                   # Config / Http / Prefs / Theme / Routes / Ui 等
│       │   ├── data/
│       │   │   ├── CirclesApi.ets        # 圈子（circles_posts / likes / comments，图片上传）
│       │   │   ├── LibraryStore.ets      # 资料库本地缓存 + 示例资料 + 关联标记
│       │   │   ├── LibraryRemote.ets     # 资料库服务端（library_items + library bucket）
│       │   │   ├── ProfileApi.ets        # 用户资料（profiles 表 + avatars bucket）
│       │   │   ├── AvatarEditor.ets      # 头像压缩 / 上传 / 清除
│       │   │   ├── PlaceStore.ets        # 地点标记与常用地点
│       │   │   ├── AiAssistant.ets       # DeepSeek 会话与本机上下文
│       │   │   ├── PluginRepo.ets        # 插件仓库（manifest / 下载）
│       │   │   ├── Plugins.ets           # 内置 + 远程插件登记
│       │   │   └── ...Parser / ...Store  # 课表 / 成绩 / 作业解析与持久化
│       │   ├── pages/                    # @Entry 页面（见 main_pages.json）
│       │   ├── views/                    # HomeView / TimetableView / CirclesView / MeView / AvatarView 等
│       │   └── ...
│       └── resources/
│           ├── base/                     # 颜色、字符串、媒体图标、页面路由表
│           ├── dark/                     # 深色主题颜色
│           └── rawfile/
│               ├── map/campus.html       # 离线 3D 校园地图（Three.js + GLB 内联）
│               ├── pdfjs/                # viewer.html + pdf.min.js + pdf.worker.min.js
│               └── *.html                # 浏览器主页、插件说明页、课表样例页
├── hvigor/                               # hvigor 配置
├── build-profile.json5                   # 产品与模块声明
├── oh-package.json5                      # 根依赖
├── CHANGELOG.md
├── docs/SUPABASE.md                      # 后端建表 / Storage 初始化 SQL
└── README.md
```

页面路由登记在 `entry/src/main/resources/base/profile/main_pages.json`：
`Launch / Login / Index / Grades / Calendar / EmptyRoom / Materials / Homework / Browser / Plugins / WebPlugin / CampusMap / AiAssistant / PickupCode / TaobaoPickupCode / SmartLock / VirtualLocation / DevTest / ComposePost / PostDetail / Library / PdfViewer / UserProfile`。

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

Windows 下若 `hvigorw` 因系统策略拦截 `wmic` 启动失败，可给环境变量 `PATH` 前置一个同名占位命令，或直接调用 Node 入口：

```powershell
node "D:\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js" assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

### 安装到设备 / 模拟器

```bash
hdc install -r entry/build/default/outputs/default/entry-default-unsigned.hap
```

> 圈子点赞更新使用 `PATCH /circles_posts?id=eq.<id>`，该枚举从 API 26.0.0 起提供。模拟器 / 真机系统需为 HarmonyOS 7.0.0（API 26）或更高；在 `compatibleSdkVersion 6.1.1(24)` 下编译会出现一条 `'PATCH' API is supported since SDK version 26.0.0` 的兼容警告，不影响产物运行。

---

## 配置说明

`entry/src/main/ets/common/Config.ets` 存放**本机密钥**。公开仓库中的版本已替换为占位符；本地开发时把它换成自己的值即可，不要提交真实密钥。

| 常量 | 用途 | 公开仓库占位符 |
| --- | --- | --- |
| `BREVO_API_KEY` | Brevo 邮件 API Key（验证码邮件） | 空串 |
| `BREVO_SENDER_EMAIL` | 发件邮箱 | `your-email@example.com` |
| `BREVO_SENDER_NAME` | 发件人显示名 | `UniHub` |
| `SUPABASE_URL` | Supabase 项目地址 | `https://your-project.supabase.co` |
| `SUPABASE_ANON_KEY` | Supabase publishable key | `your-supabase-anon-key` |
| `DEEPSEEK_API_KEY` | DeepSeek API Key（AI 助手） | 空串 |
| `DEEPSEEK_MODEL` | 模型名 | `deepseek-flash` |
| `DEEPSEEK_BASE_URL` | API 地址 | `https://api.deepseek.com` |
| `PLUGIN_REPO_BASE` | 插件仓库地址 | `https://wanschan.github.io/unihub/plugins` |
| `VERSION_NAME` | 界面显示的版本串 | `26w52b` |

行为约定：

- `DEEPSEEK_API_KEY` 为空时，`AiAssistant.isConfigured()` 返回 false，界面走 `localReply()` 本地规则回复，不联网也能回答课表 / 作业 / 时间相关问题。
- `BREVO_API_KEY` 为空时，`BrevoMailer` 跳过发送；调试构建会把生成的验证码直接显示在错误提示里。
- `SUPABASE_URL` / `SUPABASE_ANON_KEY` 未配置时，圈子、资料库服务端同步、头像与登录资料同步均不可用。

---

## 后端（Supabase）

建表与 Storage 初始化 SQL 见 **[docs/SUPABASE.md](./docs/SUPABASE.md)**，可直接粘到 Supabase 控制台 SQL Editor 执行（幂等）。

| 对象 | 类型 | 用途 |
| --- | --- | --- |
| `public.circles_posts` | 表 | 圈子动态（`owner_id` / `author_name` / `circle` / `content` / `images` / `like_count` / `comment_count`） |
| `public.circles_likes` | 表 | 点赞明细（`post_id` + `owner_id` 唯一） |
| `public.circles_comments` | 表 | 评论 |
| `public.library_items` | 表 | 资料库条目（`id` 文本主键、`category`、`title`、`file_name`、`file_url`、`size`、`owner_id` 等） |
| `public.profiles` | 表 | 用户资料（`owner_id` 主键、`display_name`、`avatar_url`、`updated_at`） |
| `storage: circles` | bucket（public） | 动态图片 |
| `storage: library` | bucket（public） | 资料文件本体 |
| `storage: avatars` | bucket（public） | 用户头像 |

客户端约定：

- 无服务端中间层，RLS 对 anon 开放，身份靠客户端传 `owner_id`（删除时用 URL 过滤 `owner_id` 校验本人）。
- 更新已有行（点赞计数）必须用 `PATCH`，`POST` 是 INSERT 会因缺少 `owner_id` 触发非空约束报错。
- 圈子动态正文里用标记串关联资源：`[unihub:library]<id>`（关联资料）、`[unihub:place] <地点>`（地点，固定在资料标记之前），读取时由 `LibraryStore.splitLink()` / `PlaceStore.splitPlace()` 解析，正文只展示纯文本。

---

## 插件机制

插件系统由 `data/Plugins.ets`、`data/PluginRepo.ets`、`pages/Plugins.ets`、`pages/WebPlugin.ets` 组成：

1. **清单**：插件仓库在 GitHub Pages 上发布 `manifest.json`，`PluginRepo.fetchManifest()` 拉取列表。
2. **下载**：`PluginRepo.download()` 把插件 HTML 存到应用 `filesDir/plugin_repo/<id>/index.html`，并记录版本号。
3. **展示**：下载后由 `Plugins.registerRemote()` 登记到远程目录，缓存到 Preferences；内置插件（资料库）始终视为已安装、不可卸载。
4. **路由**：`common/Routes.ets` 的 `nativePageOf()` 把部分 id 映射到原生页面；其余走 `pages/WebPlugin` 宿主加载本地 HTML。
5. **更新**：manifest 里的 `version` 大于本地版本时，插件库按钮显示「更新」。
6. **下架**：`Plugins.REMOVED_IDS` 里的 id 会在 `syncRemote()` 时清理本机残留。

`rawfile/plugins.html` 与 `rawfile/plugins-dev.html` 是插件说明 / 开发文档页。

---

## 数据存储

- **Preferences**（`common/Prefs.ets`）：登录态（`auth-*`，含 `auth-avatar`）、主题、首页分组与常用、已安装插件与版本、启动目标、资料库本机缓存（`library:items`）等。
- **本地文件**（`CoreFileKit`）：
  - `filesDir/plugin_repo/<id>/index.html`：远程插件 HTML；
  - `filesDir/library/`：资料本机副本（下载时先写 `.part` 再 `renameSync` 落盘）；
  - PDF 远端文件下载到 `filesDir/library/pdf-<timestamp>.pdf` 后交给内置查看器。
- **Supabase**：见上一节；`CirclesApi` 负责动态 / 点赞 / 评论 / 图片上传，`LibraryRemote` 负责资料条目与文件，`ProfileApi` 负责昵称与头像。
- **解析器**：`TimetableParser`、`GradeParser`、`HomeworkParser` 把外部页面 / 文本转成结构化数据，由对应 Store 落地。

---

## 权限

声明在 `entry/src/main/module.json5`：`INTERNET`、`GET_NETWORK_INFO`、`ACCESS_BLUETOOTH`、`CAMERA`、`APPROXIMATELY_LOCATION`、`LOCATION`、`VIBRATE`。

---

## 已知限制

- **模拟器没有 WebGL / 3D 渲染**：HarmonyOS 模拟器的 ArkWeb 中 `canvas.getContext('webgl')` 返回 `null`，`campus.html` 会显示「当前设备不支持 WebGL / 3D 图书馆模型需要真机查看（模拟器暂不支持 3D 渲染）」；3D 地图的完整渲染路径需在真机上验证（本仓库未在真机实测）。
- 仅声明 `phone` 设备类型。
- NFC 面板目前是能力占位，文案为「功能逐步开放」。
- 圈子点赞更新依赖 API 26 的 `http.RequestMethod.PATCH`，低版本系统运行时会失败。
- PDF 阅读依赖 ArkWeb + `rawfile/pdfjs/` 三个文件随包发布；PDF 页数较多时首屏需等待分块传输完成。
- 后端没有服务端鉴权，`owner_id` 由客户端传入；正式部署应换成带 Auth 的 RLS 策略。
- 仓库不包含构建产物（`.hap`）与本机 SDK 配置（`local.properties`、真实密钥）。

---

## License

本项目代码仅供项目成员与授权协作者使用。第三方依赖（pdf.js、hypium、hamock 等）遵循各自许可证。
