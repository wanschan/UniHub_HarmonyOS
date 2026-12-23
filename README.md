# UniHub · HarmonyOS

> 把校园服务、学习工具与社区聚合到同一入口的 HarmonyOS 原生应用。使用 ArkTS / ArkUI（Stage 模型）编写，由 Android 版 UniHub 迁移并同步演进，当前版本 **`26w52b`**。

![HarmonyOS](https://img.shields.io/badge/HarmonyOS-API%2026-blue)
![ArkTS](https://img.shields.io/badge/ArkTS-Stage%20Model-orange)
![Build](https://img.shields.io/badge/build-hvigor-green)
![Version](https://img.shields.io/badge/version-26w52b-purple)

[效果预览](#效果预览) · [功能一览](#功能一览) · [运行环境](#运行环境) · [安装说明](#安装说明) · [项目结构](#项目结构) · [云数据库设计](#云数据库设计) · [云函数设计](#云函数设计) · [更新日志](./CHANGELOG.md)

---

## 效果预览

> 以下均为模拟器（Huawei_TripleFold，HarmonyOS 7.0.0 / API 26）横屏实机截图，**3184 × 2232**，非设计稿。

### 资料库与内置 PDF 阅读器

| 资料库（十二大学科门类 · 服务端 29 份资料） | 资料详情底部弹层 |
| --- | --- |
| <img src="docs/screenshots/09-library.jpeg" width="420"/> | <img src="docs/screenshots/10-library-detail.jpeg" width="420"/> |

| 应用内 PDF 阅读（ArkWeb + pdf.js，1 / 16 页，100%） | 校园圈 · 动态挂载资料卡片 |
| --- | --- |
| <img src="docs/screenshots/11-pdf-viewer.jpeg" width="420"/> | <img src="docs/screenshots/04-circles.jpeg" width="420"/> |

### 圈子社区、发帖人主页与个人资料

| 动态详情（资料卡片 / 点赞 / 评论 / 主页入口） | 发帖人主页（头像、动态数、TA 的全部动态） |
| --- | --- |
| <img src="docs/screenshots/05-post-detail.jpeg" width="420"/> | <img src="docs/screenshots/06-user-profile.jpeg" width="420"/> |

| 我 · 个人中心（自定义头像） | 设置头像弹层（相册选图 / 恢复默认） |
| --- | --- |
| <img src="docs/screenshots/07-me.jpeg" width="420"/> | <img src="docs/screenshots/08-avatar-menu.jpeg" width="420"/> |

### 首页、课表、AI 助手与插件体系

| 首页 · 工具启动（作业倒计时 / 今日明日课程 / 插件九宫格） | 首页 · 总览（Today、常用、插件） |
| --- | --- |
| <img src="docs/screenshots/01-home.jpeg" width="420"/> | <img src="docs/screenshots/02-home-overview.jpeg" width="420"/> |

| 课表（导入自教务，23 门课周视图） | AI 助手（携带本机课表 / 作业 / 时间上下文） |
| --- | --- |
| <img src="docs/screenshots/03-timetable.jpeg" width="420"/> | <img src="docs/screenshots/13-ai-assistant.jpeg" width="420"/> |

| AI 实际回答（按本机课表回答「今天有什么课」） | 智能门锁（BLE 特征枚举 / 握手 / 开门测试台） |
| --- | --- |
| <img src="docs/screenshots/14-ai-chat.jpeg" width="420"/> | <img src="docs/screenshots/15-smart-lock.jpeg" width="420"/> |

| 插件库（社区扩展 · 按需下载 · 已获取 8 个） | 实景地图（模拟器无 WebGL 时的降级提示） |
| --- | --- |
| <img src="docs/screenshots/16-plugins.jpeg" width="420"/> | <img src="docs/screenshots/12-campus-map.jpeg" width="420"/> |

> 实景地图的离线单文件 `rawfile/map/campus.html` 内置 Three.js 与图书馆 GLB 模型（4.07 MB）。HarmonyOS 模拟器 ArkWeb 不支持 WebGL / 3D 渲染，页面会显示「当前设备不支持 WebGL」；完整 3D 渲染需真机验证，详见[已知限制](#已知限制)。

---

## 这是什么

UniHub 是一个面向大学生的 HarmonyOS 应用，把散落在教务、图书馆、校园卡、社团和各类网页里的服务收拢到一个 App。整体是「**原生页面 + 远程网页插件**」的混合形态：

- 核心体验（课表、成绩、作业、圈子、资料库、PDF 阅读、AI 助手、头像）用 ArkUI 原生实现；
- 长尾服务通过插件仓库（GitHub Pages 上的 `manifest.json`）按需下载网页插件，装进首页九宫格；
- 云端能力全部走 **Supabase（PostgREST + Storage）**、**Brevo**（验证码邮件）、**DeepSeek**（AI 对话），当前版本没有自建服务端 / 云函数（设计见[云函数设计](#云函数设计)）。

主界面四个 Tab：**首页 / 课表 / 圈子 / 我**。首页顶部是 Today 页头与三段切换（工具启动 / NFC 前往 / 扫码前往），下方是「常用」与「插件」卡片；再次点击「首页」Tab 展开总览层。

应用标识 `com.wanschan.unihub`，`versionName 1.0.0`，`versionCode 1000000`，界面版本串由 `Config.VERSION_NAME` 提供（`26w52b`）。当前源码约 1.9 万行 ArkTS（`entry/src/main/ets` 下 68 个 `.ets` 文件）。

---

## 功能一览

### 学习服务

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 课表 | `views/TimetableView.ets`、`pages/Calendar.ets` | 周课表、今日 / 明日课程、导入教务课表（`TimetableParser` / `TimetableStore`） |
| 成绩单 | `pages/Grades.ets` | 成绩解析与展示（`GradeParser` / `GradeStore`） |
| 作业 | `pages/Homework.ets` | 作业解析、截止倒计时、完成状态（`HomeworkParser` / `HomeworkStore`） |
| 资料库 | `pages/Library.ets`、`data/LibraryStore.ets`、`data/LibraryRemote.ets` | 内置插件（不可卸载），十二大学科门类；数据直连 Supabase `library_items` + `library` bucket；支持上传 / 下载 / 删除 / 应用内阅读 |
| PDF 阅读器 | `pages/PdfViewer.ets`、`rawfile/pdfjs/` | ArkWeb + pdf.js 3.11.174 legacy，按需分块读取并懒渲染页面，支持翻页与缩放 |
| 空教室 | `pages/EmptyRoom.ets` | 查询空闲教室 |
| 校历 | `pages/Calendar.ets` | 校历浏览 |

### 校园生活与工具

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 实景地图 | `pages/CampusMap.ets`、`rawfile/map/campus.html` | 离线单文件 3D 图书馆模型（Three.js + GLTFLoader，GLB 内联）；拖动旋转、双指缩放、轻点看构件；WebGL 不可用时优雅降级 |
| 智能门锁 | `pages/SmartLock.ets` | BLE 测试台：枚举特征值、握手、开门指令、收发日志 |
| 取件码 | `pages/PickupCode.ets` | 多多取件码 |
| 淘宝取件码 | `pages/TaobaoPickupCode.ets` | 淘宝 / 菜鸟取件码 |
| 虚拟位置 | `pages/VirtualLocation.ets` | 位置模拟相关设置 |
| 内置浏览器 | `pages/Browser.ets`、`data/BrowserScripts.ets` | ArkWeb 浏览器，带页面注入脚本，用于导入课表 / 成绩 / 作业 |
| 插件库 | `pages/Plugins.ets`、`pages/WebPlugin.ets` | 社区扩展按需下载、更新、打开 |
| 扫码 / NFC | 首页三段切换 | 扫码入口接 ScanKit；NFC 面板为能力占位 |

### 社区与 AI

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 圈子 | `views/CirclesView.ets`、`data/CirclesApi.ets` | 四个圈子：学习互助 / 二手书市 / 美食探店 / 电竞开黑；发帖、点赞、评论、删除，走 Supabase `circles_posts` / `circles_likes` / `circles_comments` + `circles` bucket |
| 发帖 | `pages/ComposePost.ets` | 选圈子、写正文、选图（最多 9 张）；「学习互助」可关联一份资料库资料；「美食探店」可挂地点（含 6 个常用地点建议） |
| 动态详情 | `pages/PostDetail.ets` | 正文、地点标签、资料卡片、点赞、评论、删除本人动态、作者主页入口 |
| 发帖人主页 | `pages/UserProfile.ets` | 头像、用户名、动态数与 TA 的全部动态；本人可从弹层换头像 / 恢复默认 |
| AI 助手 | `pages/AiAssistant.ets`、`data/AiAssistant.ets` | DeepSeek `/chat/completions` 流式（`stream=true`），系统提示附本机课表、作业、当前时间；未配置 Key 或断网时退回 `localReply()` 本地规则 |

### 账户与个人资料

| 功能 | 页面 / 模块 | 说明 |
| --- | --- | --- |
| 登录 / 注册 | `pages/Login.ets`、`auth/AuthStore.ets`、`auth/BrevoMailer.ets` | 邮箱 6 位验证码登录（Brevo 事务邮件），登录态持久化；登录后从 `profiles` 同步昵称与头像，服务端无资料行则把本机资料推送上去 |
| 自定义头像 | `views/AvatarView.ets`、`data/AvatarEditor.ets`、`data/ProfileApi.ets` | 相册选图 → `ImageKit` 等比压缩到最长边 512px（JPEG q82）→ 上传 `avatars` bucket → 写 `profiles`；无头像时显示首字与稳定配色 |
| 主题 / 启动设置 | `common/Theme.ets`、`common/StartPrefs.ets`、`pages/Launch.ets` | 深浅色主题、启动页与目标页设置 |

---

## 运行环境

### 构建与运行环境

| 项目 | 要求 / 实际值 |
| --- | --- |
| 操作系统 | Windows 10/11、macOS（DevEco Studio 支持的系统） |
| 开发工具 | DevEco Studio（安装 HarmonyOS SDK） |
| HarmonyOS SDK | API 26（`targetSdkVersion 26.0.0`） |
| 兼容 SDK | `compatibleSdkVersion 6.1.1(24)`；工程 `modelVersion 26.0.0` |
| 运行系统（实测） | HarmonyOS 7.0.0（API 26.0.0），模拟器 `Huawei_TripleFold` |
| 设备类型 | `phone`（含折叠屏横屏布局；仅声明 phone） |
| 构建命令 | `hvigorw assembleHap`（或 `node <DevEco>/tools/hvigor/bin/hvigorw.js ...`） |
| 安装 / 调试工具 | `hdc`（随 SDK 提供，`sdk/default/openharmony/toolchains/hdc.exe`） |
| 测试依赖 | `@ohos/hypium 1.0.25`、`@ohos/hamock 1.0.0`（`devDependencies`） |
| 网络 | 需可访问 Supabase、Brevo、DeepSeek、GitHub Pages；纯本机功能可离线运行 |

> **API 26 说明**：更新已有行（点赞计数）使用 `http.RequestMethod.PATCH`，该枚举从 API 26.0.0 起提供。在 `compatibleSdkVersion 6.1.1(24)` 下编译会出现一条 `'PATCH' API is supported since SDK version 26.0.0` 的兼容警告，不影响构建；但运行时系统需为 API 26 及以上，否则点赞计数更新会失败。

### 运行时权限

在 `entry/src/main/module.json5` 声明：

| 权限 | 用途 |
| --- | --- |
| `ohos.permission.INTERNET` | 访问 Supabase / Brevo / DeepSeek / 插件仓库 |
| `ohos.permission.GET_NETWORK_INFO` | 网络状态判断 |
| `ohos.permission.ACCESS_BLUETOOTH` | 智能门锁 BLE 扫描、连接、读写特征 |
| `ohos.permission.CAMERA` | 扫码入口 |
| `ohos.permission.APPROXIMATELY_LOCATION`、`ohos.permission.LOCATION` | 虚拟位置 / 定位相关 |
| `ohos.permission.VIBRATE` | AI 助手呼出等触觉反馈 |

### 外部服务

| 服务 | 用途 | 是否必需 | 未配置时行为 |
| --- | --- | --- | --- |
| Supabase | 圈子、资料库、用户资料、头像 | 圈子 / 资料库 / 头像必需 | 相关功能提示配置缺失；课表、AI 本地回复等本机功能可用 |
| Brevo | 发送登录验证码邮件 | 正式登录必需 | 提示「未配置 Brevo API Key」；debug 包把验证码直接显示在提示中 |
| DeepSeek | AI 助手流式回复 | 可选 | `AiAssistant.isConfigured()` 为 false，走本地规则回复 |
| GitHub Pages | 远程插件仓库 `manifest.json` 与插件 HTML | 可选 | 已安装插件与内置插件仍可用 |

---

## 安装说明

### 1. 获取代码

```bash
git clone https://github.com/wanschan/UniHub_HarmonyOS.git
cd UniHub_HarmonyOS
```

也可直接下载 ZIP 或使用 GitHub 的 `Code → Download ZIP`。

### 2. 配置本机密钥

`entry/src/main/ets/common/Config.ets` 存放密钥，**公开仓库是占位符版本**。本地开发时改成自己的值（该文件不要提交真实密钥）：

```ts
export class Config {
  static readonly BREVO_API_KEY: string = "";                                   // Brevo API Key（Transactional email）
  static readonly BREVO_SENDER_EMAIL: string = "your-email@example.com";        // Brevo 已验证发件邮箱
  static readonly BREVO_SENDER_NAME: string = "UniHub";
  static readonly SUPABASE_URL: string = "https://your-project.supabase.co";   // Supabase 项目地址
  static readonly SUPABASE_ANON_KEY: string = "your-supabase-anon-key";        // Supabase publishable / anon key
  static readonly PLUGIN_REPO_BASE: string = "https://wanschan.github.io/unihub/plugins";
  static readonly DEEPSEEK_API_KEY: string = "";                                // DeepSeek API Key
  static readonly DEEPSEEK_MODEL: string = "deepseek-flash";
  static readonly DEEPSEEK_BASE_URL: string = "https://api.deepseek.com";
  static readonly VERSION_NAME: string = "26w52b";
}
```

- 只调界面：`BREVO_API_KEY` 留空也能构建运行，debug 包会把本次生成的验证码直接显示在错误提示里。
- 调试直通：登录页邮箱框输入 `unihub`（debug 构建）可直接以 `dev@unihub.local` / `测试同学` 身份进入主界面，不生成验证码、不发邮件。

### 3. 初始化云数据库

在 Supabase 控制台 **SQL Editor** 中执行 [docs/SUPABASE.md](./docs/SUPABASE.md) 第 9 节的三份幂等 SQL（或粘贴到 SQL Editor 依次 Run）：

1. `20261215140000_init_circles.sql` — `circles_posts` / `circles_likes` / `circles_comments` + `circles` bucket
2. `20261220140000_library_items.sql` — `library_items` + `library` bucket
3. `20261221190000_profiles.sql` — `profiles` + `avatars` bucket

SQL 会幂等创建三个公开 Storage bucket 及策略，无需手工建表。完成后确认 `circles`、`library`、`avatars` 三个 bucket 的 Public 开关为开启。

### 4. 用 DevEco Studio 构建

1. 用 DevEco Studio 打开项目根目录（`build-profile.json5` 所在目录）。
2. 确认已安装 HarmonyOS SDK API 26，并配置签名（`File → Project Structure → Signing Configs`；模拟器调试可用自动签名）。
3. 等待 hvigor 同步完成，执行 `Build → Build Hap(s)`。
4. 产物：`entry/build/default/outputs/default/entry-default-unsigned.hap`（未签名）/ 签名配置下的 `entry-default-signed.hap`。

### 5. 命令行构建

```bash
# 通用（已把 hvigorw 加入 PATH 或使用工程包装器）
hvigorw assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

Windows 下如果安全策略拦截 `hvigorw` 启动时调用的 `wmic.exe`（表现为构建进程无输出退出），可直接调用 DevEco 自带入口并预置 SDK 路径：

```powershell
$env:DEVECO_SDK_HOME = "D:\Huawei\DevEco Studio\sdk"
node "D:\Huawei\DevEco Studio\tools\hvigor\bin\hvigorw.js" assembleHap --mode module -p product=default -p module=entry@default -p buildMode=debug --no-daemon
```

更彻底的绕法是在 `PATH` 最前面放一个同名 `wmic.cmd` 占位脚本，让 `hvigorw.js` 的语言探测调用走该占位：

```bat
@echo off
echo Locale
```

### 6. 安装到模拟器 / 真机

```powershell
# 确认设备在线
hdc list targets

# 安装（路径用 Windows 反斜杠，避免 hdc 路径解析拼接错误）
hdc install -r "D:\workspace\UniHub_HarmonyOS\entry\build\default\outputs\default\entry-default-unsigned.hap"
```

模拟器可在 DevEco Studio 的 **Device Manager** 启动（本项目实测设备名 `Huawei_TripleFold`），随后：

```powershell
hdc tconn 127.0.0.1:5555
hdc shell power-shell wakeup
hdc shell aa start -a EntryAbility -b com.wanschan.unihub
```

### 7. 首次运行

1. 启动页动画结束后进入登录页，输入邮箱点击「获取验证码」；
2. 邮件收到 6 位验证码后填入并登录（或在 debug 包输入 `unihub` 直通）；
3. 进入主界面后，课表 / 成绩 / 作业可通过内置浏览器打开教务页导入；
4. 圈子、资料库、头像需要先在 Supabase 完成第 3 步建表。

### 8. 可选：替换 3D 校园地图

`entry/src/main/resources/rawfile/map/campus.html` 是离线单文件页，内联 Three.js、GLTFLoader 与图书馆 GLB（base64）。替换为新的 GLB 或调整模型时，用 Android 工程 `tools/model/` 的流水线生成：

```bash
cd tools/model
python gen_campus.py          # 生成 out/campus.glb
python make_app_asset.py      # 产出单文件 campus.html
```

---

## 项目结构

```text
UniHub_HarmonyOS/
├── AppScope/
│   ├── app.json5                        # bundleName com.wanschan.unihub / 版本 / 应用图标
│   └── resources/                       # 应用名称、图标、layered_image
├── entry/                               # 唯一 entry 模块
│   ├── build-profile.json5
│   ├── oh-package.json5
│   └── src/main/
│       ├── module.json5                 # 权限、EntryAbility、备份扩展能力
│       ├── ets/
│       │   ├── entryability/            # EntryAbility：窗口、状态栏、启动路由
│       │   ├── entrybackupability/      # EntryBackupAbility：备份扩展
│       │   ├── auth/
│       │   │   ├── AuthConfig.ets       # 验证码有效期 / 长度等登录配置
│       │   │   ├── AuthStore.ets        # 本机登录态（邮箱、昵称、头像、登录方式）
│       │   │   └── BrevoMailer.ets      # Brevo /v3/smtp/email 发送验证码
│       │   ├── common/
│       │   │   ├── AppCtx.ets           # filesDir / 首选项等全局上下文
│       │   │   ├── Config.ets           # 本机密钥与版本串（公开仓库为占位符）
│       │   │   ├── Http.ets             # HTTP 封装（GET / POST / 流式读取）
│       │   │   ├── JsonUtil.ets         # JSON 解析辅助
│       │   │   ├── Prefs.ets            # Preferences 简单 KV 封装
│       │   │   ├── Routes.ets           # 插件 id → 原生页路由映射
│       │   │   ├── StartPrefs.ets       # 启动页 / 目标页设置
│       │   │   ├── Theme.ets            # 深浅色色板与主题状态
│       │   │   ├── ToolVisuals.ets      # 工具图标配色与文案
│       │   │   └── Ui.ets               # toast / confirmDialog / goWith 等 UI 工具
│       │   ├── data/
│       │   │   ├── AiAssistant.ets      # DeepSeek 流式会话、SSE 解析、本地规则回复
│       │   │   ├── AvatarEditor.ets     # ImageKit 压缩头像（512px / JPEG q82）并上传
│       │   │   ├── BrowserScripts.ets   # 浏览器注入脚本（教务页解析 / 事件钩子）
│       │   │   ├── CirclesApi.ets       # 圈子 PostgREST / Storage 客户端、资料聚合
│       │   │   ├── FluidCloud.ets       # 通知栏「流体云」卡片数据
│       │   │   ├── GradeParser.ets      # 成绩页 HTML → 结构化成绩
│       │   │   ├── GradeStore.ets       # 成绩本地持久化
│       │   │   ├── HomeGroups.ets       # 首页分组 / 常用工具顺序
│       │   │   ├── HomeworkParser.ets   # 作业页解析（标题、截止时间、状态）
│       │   │   ├── HomeworkStore.ets    # 作业持久化与完成状态
│       │   │   ├── LibraryRemote.ets    # Supabase library_items + library bucket
│       │   │   ├── LibraryStore.ets     # 资料库缓存、示例资料、分块复制、关联标记
│       │   │   ├── PlaceStore.ets       # 地点标记、常用地点建议
│       │   │   ├── PluginRepo.ets       # 插件仓库 manifest 拉取与 HTML 下载
│       │   │   ├── Plugins.ets          # 内置 + 远程插件登记、下架清理
│       │   │   ├── ProfileApi.ets       # Supabase profiles + avatars bucket
│       │   │   ├── TimetableParser.ets  # 教务课表解析
│       │   │   └── TimetableStore.ets   # 课表持久化
│       │   ├── pages/                   # @Entry 页面（与 main_pages.json 一一对应）
│       │   │   ├── Launch.ets           # 启动页（动画 → 首页或登录）
│       │   │   ├── Login.ets            # 邮箱验证码登录 / 调试直通 / 登录资料同步
│       │   │   ├── Index.ets            # 四 Tab 主框架（首页 / 课表 / 圈子 / 我）
│       │   │   ├── Grades.ets           # 成绩单
│       │   │   ├── Calendar.ets         # 校历
│       │   │   ├── EmptyRoom.ets        # 空教室
│       │   │   ├── Materials.ets        # 学习资料聚合入口
│       │   │   ├── Homework.ets         # 作业列表与倒计时
│       │   │   ├── Browser.ets          # ArkWeb 教务浏览器
│       │   │   ├── Plugins.ets          # 插件库（下载 / 更新 / 打开）
│       │   │   ├── WebPlugin.ets        # 远程插件网页宿主
│       │   │   ├── CampusMap.ets        # 实景地图（Web + campus.html）
│       │   │   ├── AiAssistant.ets      # AI 助手会话页
│       │   │   ├── PickupCode.ets       # 多多取件码
│       │   │   ├── TaobaoPickupCode.ets # 淘宝取件码
│       │   │   ├── SmartLock.ets        # 智能门锁 BLE 测试台
│       │   │   ├── VirtualLocation.ets  # 虚拟位置
│       │   │   ├── DevTest.ets          # 开发调试页
│       │   │   ├── ComposePost.ets      # 发帖（圈子 / 正文 / 选图 / 关联资料 / 地点）
│       │   │   ├── PostDetail.ets       # 动态详情（点赞 / 评论 / 资料卡片 / 地点筛选）
│       │   │   ├── Library.ets          # 资料库（列表 / 上传 / 详情 / 打开文件）
│       │   │   ├── PdfViewer.ets        # 内置 PDF 阅读器（ArkWeb + pdf.js）
│       │   │   └── UserProfile.ets      # 发帖人主页（换头像 / TA 的动态）
│       │   ├── views/
│       │   │   ├── HomeView.ets         # 首页「工具启动」与三段切换
│       │   │   ├── HomeOverviewView.ets # 首页总览层（Today / 常用 / 插件）
│       │   │   ├── TimetableView.ets    # 课表 Tab
│       │   │   ├── CirclesView.ets      # 圈子 Tab（动态流 / 地点筛选 / 发帖入口）
│       │   │   ├── MeView.ets           # 我 Tab（头像菜单 / 昵称 / 设置入口）
│       │   │   ├── AvatarView.ets       # 圆形头像（URL 图片或首字占位）
│       │   │   └── PageHeader.ets       # 通用页头（返回 / 标题 / 副标题 / 右侧操作）
│       │   └── ...
│       └── resources/
│           ├── base/
│           │   ├── element/             # 颜色、尺寸、字符串（含权限原因文案）
│           │   ├── media/               # 应用图标与工具图标 SVG
│           │   └── profile/
│           │       ├── main_pages.json  # 页面路由注册表
│           │       └── backup_config.json
│           ├── dark/element/color.json  # 深色主题颜色
│           └── rawfile/
│               ├── map/campus.html      # 离线 3D 校园地图（Three.js + GLB 内联，4.07 MB）
│               ├── pdfjs/               # viewer.html + pdf.min.js + pdf.worker.min.js（pdf.js 3.11.174 legacy）
│               ├── browser_home.html    # 内置浏览器主页
│               ├── grade_home.html      # 成绩导入入口页
│               ├── timetable_sample.html / timetable_zf_sample.html  # 课表样例页
│               └── plugins.html / plugins-dev.html                   # 插件说明 / 开发文档页
├── hvigor/                              # hvigor 版本与插件配置
├── docs/
│   ├── screenshots/                     # 实机截图（16 张，3184 × 2232）
│   ├── SUPABASE.md                      # 云数据库设计 + 三份初始化 SQL
│   └── CLOUD_FUNCTIONS.md               # 云函数设计（历史 CloudBase + 可选 Edge Functions）
├── build-profile.json5                  # 产品 SDK 版本、模块声明
├── oh-package.json5                     # 根依赖（hypium / hamock）
├── code-linter.json5
├── CHANGELOG.md                         # 版本更新日志
└── README.md
```

### 分层说明

| 层 | 目录 | 职责 |
| --- | --- | --- |
| 入口与宿主 | `entryability/`、`pages/Index.ets`、`pages/Launch.ets` | Ability 生命周期、首启动路由、四 Tab 容器 |
| 页面层 | `pages/*.ets` | 每个路由一个页面；负责交互、状态、调用 data 层 |
| 视图层 | `views/*.ets` | 可复用 UI 块：首页、课表、圈子、我、头像、页头 |
| 数据层 | `data/*.ets` | 解析器、Store、Supabase / DeepSeek 客户端、插件仓库 |
| 登录层 | `auth/*.ets` | 登录配置、登录态、Brevo 验证码邮件 |
| 公共层 | `common/*.ets` | 配置、HTTP、Preferences、主题、路由、UI 工具 |
| 静态资源 | `resources/rawfile/` | 离线 HTML 应用（地图、PDF 阅读器、插件页） |

### 页面路由

登记在 `entry/src/main/resources/base/profile/main_pages.json`：

```text
Launch / Login / Index / Grades / Calendar / EmptyRoom / Materials / Homework / Browser /
Plugins / WebPlugin / CampusMap / AiAssistant / PickupCode / TaobaoPickupCode / SmartLock /
VirtualLocation / DevTest / ComposePost / PostDetail / Library / PdfViewer / UserProfile
```

页面跳转统一使用 `common/Ui.ets` 的 `goWith(path, params)`（封装 `router.pushUrl`），参数放在 `params` 中传递，目标页在 `aboutToAppear()` 中读取：

| 目标页 | 入参 |
| --- | --- |
| `PdfViewer` | `path`（本机文件）、`url`（远端 fileUrl）、`title`、`fileName` |
| `Library` | `openId`（圈子动态挂的资料条目 id，本地无则拉服务端） |
| `UserProfile` | `ownerId`、`authorName`、`avatarUrl` |
| `ComposePost` | `circle`（可选，预选圈子） |
| `PostDetail` | `postId`（动态 id） |

### 关键实现要点

- **PDF 查看**：`PdfViewer.ets` 打开本机 PDF 文件句柄，经 `javaScriptProxy` 注入 `uniPdfBridge`（`getSize` / `readChunk`）；`rawfile/pdfjs/viewer.html` 分块读取 base64 → `Uint8Array` → `pdfjsLib.getDocument({ data })`；`IntersectionObserver` 控制页面懒渲染，最多保留 6 页；工具栏提供上一页 / 下一页 / 缩放。
- **上传文件复制**：`DocumentViewPicker` 返回的 `file://docs/...` URI 不能用 `fs.accessSync` / `fs.copyFileSync`（报 400/ENOENT），统一走 `LibraryStore.copyUriTo()`：`fs.openSync` + `readSync` + `writeSync` 分块写入 `.part`，再 `renameSync` 落盘。
- **头像压缩**：`AvatarEditor.encode()` 用 `image.createImageSource(fd)` → `createPixelMap({ desiredSize })` 等比缩放（不放大）→ `image.createImagePacker().packToData(pm, { format: 'image/jpeg', quality: 82 })` → base64。
- **App 内页面状态**：主框架 `Index.ets` 持有四个 Tab，切 Tab 不销毁；子页面入栈后返回时保留原状态。
- **主题跟随**：`@StorageProp('isDark')` 驱动 `common/Theme.ets` 的 `pal(isDark)` 色板，`CampusMap` 还会把 `?dark=0/1` 传给 `campus.html`。
- **WebGL 降级**：`campus.html` 先尝试 `new THREE.WebGLRenderer(...)`，失败后 `renderer = null`，只更新 `#loading` 文案并隐藏底部按钮条，不再执行后续 Three.js 逻辑，也不会产生未捕获 JS 异常。

---

## 云数据库设计

详细设计、字段字典、RLS 策略、索引、数据流与完整 SQL 见 **[docs/SUPABASE.md](./docs/SUPABASE.md)**。这里给出速览。

### 对象一览

| 对象 | 类型 | 用途 | 客户端 |
| --- | --- | --- | --- |
| `public.circles_posts` | 表 | 圈子动态：`id`、`owner_id`、`author_name`、`circle`、`content`、`images`（JSONB）、`like_count`、`comment_count`、`created_at` | `data/CirclesApi.ets` |
| `public.circles_likes` | 表 | 点赞明细，唯一约束 `(post_id, owner_id)` | `data/CirclesApi.ets` |
| `public.circles_comments` | 表 | 评论：`post_id`、`owner_id`、`author_name`、`content` | `data/CirclesApi.ets` |
| `public.library_items` | 表 | 资料元数据：`id`（TEXT 主键）、`category`、`title`、`description`、`file_name`、`file_url`、`size`、`uploader`、`owner_id` | `data/LibraryRemote.ets` / `LibraryStore.ets` |
| `public.profiles` | 表 | 用户资料：`owner_id`（主键）、`display_name`、`avatar_url`、`updated_at` | `data/ProfileApi.ets` / `AvatarEditor.ets` |
| `storage: circles` | bucket（public） | 动态图片 | `CirclesApi.uploadImage()` |
| `storage: library` | bucket（public） | 资料文件本体 | `LibraryRemote.upload()` |
| `storage: avatars` | bucket（public） | 头像 JPEG | `AvatarEditor.uploadAndSave()` |

### 设计要点

1. **无服务端鉴权**：RLS 对 `anon` / `authenticated` 开放；身份靠客户端传 `owner_id`（当前为登录邮箱），删除用 `?id=eq.<id>&owner_id=eq.<ownerId>` 过滤校验归属。对外部署时应改为 Supabase Auth + `auth.uid()` RLS。
2. **无外键约束**：删除动态由客户端依次删除 `circles_likes`、`circles_comments`、`circles_posts`；资料删除先删表行再删 Storage 对象。后续可用云函数合并为原子流程（见 [CLOUD_FUNCTIONS.md](./CLOUD_FUNCTIONS.md)）。
3. **冗余计数**：`like_count` / `comment_count` 直接存在动态行，更新必须使用 `PATCH /circles_posts?id=eq.<id>`（`POST` 是 INSERT，会因缺 `owner_id` 触发 400）。
4. **正文标记协议**：动态正文存储为 `纯文本 + [unihub:place] <地点> + [unihub:library]<资料 id>`，固定顺序 `正文 → 地点 → 资料`；展示时由 `PlaceStore.splitPlace()` 与 `LibraryStore.splitLink()` 解析，只渲染纯文本与资源卡片。
5. **资料与头像文件**：表里只存公开 URL；资料上传先 `POST /storage/v1/object/library/<key>`（`x-upsert: true`）再写 `library_items`；头像压缩后上传 `avatars/<ownerId>-<timestamp>.jpg` 并 upsert `profiles`（`on_conflict=owner_id`）。
6. **资料聚合**：`CirclesApi.enrich()` 用 `ProfileApi.getMap()` 批量查 `profiles`，覆盖动态里的昵称与头像，无行时回退 `author_name` / 空头像（首字占位）。
7. **幂等迁移**：三份 SQL 均为 `CREATE TABLE IF NOT EXISTS` + `DROP POLICY IF EXISTS` + `CREATE POLICY`，可重复执行。

---

## 云函数设计

详细设计（历史 CloudBase 函数源码说明、路由表、可选 Edge Functions 接口与示例代码）见 **[docs/CLOUD_FUNCTIONS.md](./docs/CLOUD_FUNCTIONS.md)**。速览如下。

### 现状：无云函数，客户端直连

| 能力 | 客户端 | 外部服务 | 说明 |
| --- | --- | --- | --- |
| 圈子 / 资料库 / 用户资料 | `CirclesApi` / `LibraryRemote` / `ProfileApi` | Supabase PostgREST + Storage | anon key 直连，RLS 控制 |
| 登录验证码 | `auth/BrevoMailer.ets` | `https://api.brevo.com/v3/smtp/email` | 验证码客户端生成与校验 |
| AI 助手 | `data/AiAssistant.ets` | DeepSeek `/chat/completions`（SSE） | 未配置 Key 时走本地规则 |

当前 HarmonyOS 仓库不包含已部署的云函数；这一形态部署最简，但 `BREVO_API_KEY` / `DEEPSEEK_API_KEY` 在客户端，且缺少服务端身份校验与限流。

### 历史方案：CloudBase HTTP 云函数 `circles-api`

Android 版曾用腾讯云开发 CloudBase 的 HTTP 云函数（`cloudbase/functions/circles-api/index.js`，源码保留在 Android 仓库）做圈子中间层：

- Node 原生 `http.createServer`，监听 `9000`；
- 环境变量 `TCB_ENV`、`CLOUDBASE_APIKEY`（service_role 级别），服务端以高权限访问 PostgREST 与 pgstore；
- 路由：`GET /health`、`GET /posts`、`POST /posts`、`POST /delete`、`POST /like`（幂等点赞并重算 `like_count`）、`POST /upload`（≤ 8 MB 图片上传）；
- 客户端不持有数据库密钥；后续迁移到 Supabase 直连以省掉中间层与部署链路。

### 可选演进：Supabase Edge Functions（设计稿，未部署）

| 函数 | 接口 | 作用 |
| --- | --- | --- |
| `mail-code` | `POST /functions/v1/mail-code`，`{action: "send"｜"verify", email, code?}` | 服务端生成 / 校验验证码、60 秒频控、Brevo 发信；`mail_codes` 表存 `code_hash` / `expires_at` / `attempts` / `used_at` |
| `ai-proxy` | `POST /functions/v1/ai-proxy`，`{messages}` | 代理 DeepSeek 流式响应，隐藏 `DEEPSEEK_API_KEY`，可加配额 |
| `library-cleanup` | `POST /functions/v1/library-cleanup`，`{id}` | 校验 JWT 归属后依次删 Storage 对象与 `library_items` 行 |
| `circles-api` | 迁移历史 6 个路由 | 需要服务端校验时再把圈子写操作收进函数 |

统一约定：客户端请求带 `apikey` 与 `Authorization: Bearer <JWT>`；写操作开启 `verify_jwt`；服务端密钥只存 `supabase secrets`；错误格式 `{ "error": { "code": "...", "message": "..." } }`。部署命令示例：

```bash
supabase secrets set BREVO_API_KEY=<KEY> DEEPSEEK_API_KEY=<KEY> MAIL_CODE_SALT=<RANDOM>
supabase functions deploy mail-code
supabase functions deploy ai-proxy
```

---

## 插件机制

插件系统由 `data/Plugins.ets`、`data/PluginRepo.ets`、`pages/Plugins.ets`、`pages/WebPlugin.ets` 组成：

1. **清单**：插件仓库在 GitHub Pages 发布 `manifest.json`，`PluginRepo.fetchManifest()` 拉取列表。
2. **下载**：`PluginRepo.download()` 把插件 HTML 存到 `filesDir/plugin_repo/<id>/index.html`，并记录版本号。
3. **展示**：下载后由 `Plugins.registerRemote()` 登记到远程目录，缓存到 Preferences；内置插件「资料库」始终视为已安装、不可卸载。
4. **路由**：`common/Routes.ets` 的 `nativePageOf()` 把部分 id 映射到原生页面；其余走 `pages/WebPlugin.ets` 宿主加载本地 HTML。
5. **更新**：manifest 里的 `version` 大于本地版本时，插件库按钮显示「更新」。
6. **下架**：`Plugins.REMOVED_IDS` 里的 id 会在 `syncRemote()` 时清理本机残留。

`rawfile/plugins.html` 与 `rawfile/plugins-dev.html` 是插件说明 / 开发文档页。

---

## 数据存储

- **Preferences**（`common/Prefs.ets`）：登录态（`auth-*`，含 `auth-avatar`）、主题、首页分组与常用、已安装插件与版本、启动目标、资料库本机缓存（`library:items`）等。
- **本地文件**（`CoreFileKit`）：
  - `filesDir/plugin_repo/<id>/index.html`：远程插件 HTML；
  - `filesDir/library/`：资料本机副本（先写 `.part` 再 `renameSync` 落盘）；
  - PDF 远端文件下载到 `filesDir/library/pdf-<timestamp>.pdf` 后交给内置查看器。
- **Supabase**：圈子 / 资料库 / 用户资料 / 头像，见[云数据库设计](#云数据库设计)。
- **DeepSeek / Brevo**：客户端直连，见[云函数设计](#云函数设计)。

---

## 已知限制

- **模拟器没有 WebGL / 3D 渲染**：HarmonyOS 模拟器 ArkWeb 中 `canvas.getContext('webgl')` 返回 `null`，`campus.html` 会显示「当前设备不支持 WebGL / 3D 图书馆模型需要真机查看（模拟器暂不支持 3D 渲染）」；完整 3D 地图未在真机实测。
- **PATCH 依赖 API 26**：点赞计数更新使用 `http.RequestMethod.PATCH`，低版本系统运行时失败。
- **PDF 首屏延迟**：页数较多时需等待分块读取与 pdf.js 解析；已用懒渲染控制内存。
- **仅声明 `phone`**：NFC 面板为能力占位（「功能逐步开放」）。
- **后端无鉴权**：`owner_id` 由客户端传入，RLS 全放行；正式部署应接入 Supabase Auth。
- **跨设备同步未双机回归**：登录资料同步链路通过编译与单机回归；资料库删除服务端对象、非 PDF 文件下载后外部打开未做完整 UI 回归。
- **仓库不含构建产物**：`.hap`、`local.properties`、真实密钥不入库。

---

## 版本更新

完整记录见 [CHANGELOG.md](./CHANGELOG.md)。

| 版本 | 日期 | 摘要 |
| --- | --- | --- |
| `26w52b` | 2026-12-22 | 同步 Android 26w51f–26w52b：资料库服务端化、内置 PDF 查看器、圈子关联资料 / 地点 / 发帖人主页 / 头像与登录同步、图书馆 3D 地图 |
| `26w51e` | 2026-12-20 | HarmonyOS 版首次发布（ArkTS / ArkUI） |

---

## License

本项目代码仅供项目成员与授权协作者使用。第三方依赖（pdf.js、hypium、hamock 等）遵循各自许可证。
