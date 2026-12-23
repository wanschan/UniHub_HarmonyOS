# 更新日志（CHANGELOG）

本文件记录 UniHub HarmonyOS 版的版本变更，与 Android 版保持同一版本节奏（`YYwWWx`）。

---

## 26w52b — 2026-12-22

同步 Android `26w51f` / `26w52a` / `26w52b` 三个版本的功能：校园 3D 地图、内置 PDF 阅读器、资料库服务端存储、圈子关联资料与地点、发帖人主页与自定义头像。

### 新增

- **内置 PDF 查看器**：新增 `pages/PdfViewer.ets` 与随包资源 `rawfile/pdfjs/`（pdf.js 3.11.174 legacy），通过 ArkWeb + JS 桥接分块读取本地文件，按页懒渲染（`IntersectionObserver`，最多保留 6 页），支持翻页与缩放。模拟器缺少 `@kit.PDFKit` 原生模块（`@hms:officeservice.PdfView`、`officeservice.pdfservice`），因此改为内置 pdf.js 方案。
- **资料库服务端存储**：新增 `data/LibraryRemote.ets`，对接 Supabase `library_items` 表与 Storage bucket `library`；`LibraryStore` 新增 `fileUrl`、`refresh()`、`download()`、`hasLocal()`、`localFile()`，上传先传 Storage 再写表，删除先删表行再删对象；远端 PDF 无本地副本时由查看器按 `url` 下载后阅读。
- **圈子关联资料**：发帖页在「学习互助」圈子下可从资料库选一份资料挂到动态上，正文写入 `[unihub:library]<id>` 标记；动态流与动态详情渲染资料卡片，点击带 `openId` 跳转 `pages/Library` 打开对应资料详情。
- **美食探店地点**：新增 `data/PlaceStore.ets`，提供常用地点建议（一食堂 / 二食堂 / 三食堂 / 校内美食街 / 东门小吃街 / 图书馆咖啡厅）；发帖可挂地点，正文写入 `[unihub:place] <地点>`（固定在资料标记之前）；动态卡片显示地点标签，点击按地点筛选当前圈子的动态，并显示「清空筛选」。
- **发帖人主页**：新增 `pages/UserProfile.ets`，展示头像、用户名、动态数与 TA 的全部动态（`CirclesApi.listPostsByOwner()`），可点进动态详情；本人可在主页弹层换头像或恢复默认头像。
- **自定义头像**：新增 `data/ProfileApi.ets`（Supabase `profiles` 表与 `avatars` bucket）、`data/AvatarEditor.ets`（`ImageKit` 等比压缩到最长边 512px、JPEG q82、base64 上传）、`views/AvatarView.ets`（圆形头像，无图或加载失败时显示首字与稳定配色）。「我」页点击头像弹出「设置头像 / 从相册选择 / 恢复默认头像 / 取消」。
- **图书馆 3D 地图**：替换 `rawfile/map/campus.html` 为 Android 26w52b 同款离线单文件版（Three.js + GLTFLoader，图书馆 GLB 模型 base64 内联，4.07 MB），`pages/CampusMap.ets` 副标题改为「拖动旋转 · 双指缩放 · 轻点看构件」，并按主题传入 `?dark=` 参数。
- **登录资料同步**：`Login.ets` 新增 `finishLogin()` 与 `syncProfileOnLogin()`；登录后从 `profiles` 拉取昵称与头像写回本地（`AuthStore.setAvatarUrl()` / `auth-avatar`），服务端无资料行时把本机资料推送上去；等待最多 2.5 秒后进入主界面。
- **发帖人资料聚合**：`CirclesApi` 新增 `enrich()`，拉取动态后用 `ProfileApi.getMap()` 补齐作者昵称与头像；`RemotePost` 新增 `authorAvatar`，本地缓存序列化同步兼容。
- **文档**：重写 `README.md`；新增 `CHANGELOG.md` 与 `docs/SUPABASE.md`（后端建表与 Storage 初始化 SQL）；后续补充 `docs/CLOUD_FUNCTIONS.md` 与 `docs/screenshots/` 实机截图（见下方「文档补充」）。

### 文档补充（2026-12-23）

- **截图**：新增 `docs/screenshots/` 16 张模拟器实机截图（3184 × 2232，HarmonyOS 7.0.0 / API 26）：首页、首页总览、课表、圈子、动态详情、发帖人主页、我、设置头像、资料库、资料详情、内置 PDF 阅读器、实景地图降级提示、AI 助手、AI 对话、智能门锁、插件库。
- **README**：重写为完整项目文档，新增效果预览（截图表格）、运行环境（SDK / 权限 / 外部服务）、安装说明（配置、建表、构建、安装、首次运行）、详细项目结构与分层说明、路由入参表、云数据库设计速览、云函数设计速览、已知限制。
- **云数据库设计**：`docs/SUPABASE.md` 扩充为完整设计文档：总体架构图、ER 图、五张表字段字典与索引、RLS / 授权策略、三个 Storage bucket、客户端数据流（动态 / 点赞 PATCH / 资料上传下载删除 / 头像与登录同步）、查询参数速查、正文标记协议、上线步骤与三份幂等 SQL、curl 验证命令。
- **云函数设计**：新增 `docs/CLOUD_FUNCTIONS.md`：现状直连形态与取舍、外部调用点清单、Android 版遗留 CloudBase HTTP 云函数 `circles-api` 的运行时 / 环境变量 / 路由表 / 迁移原因，以及可选 Supabase Edge Functions 设计稿（`mail-code`、`ai-proxy`、`library-cleanup`、`circles-api`：接口、表设计、示例代码、部署命令、客户端接入顺序）。

### 改进

- **圈子改名**：圈子页「考研互助」改为「学习互助」；读取旧数据与旧查询时对「考研互助」做归一化兼容。
- **圈子分区收口**：删除「最新 / 最热」排序切换，动态按时间倒序展示；发帖页按所选圈子显示对应可选项（学习互助显示关联资料，美食探店显示地点）。
- **地图 WebGL 降级**：`campus.html` 在 WebGL 上下文创建失败时不抛未捕获异常，`#loading` 显示「当前设备不支持 WebGL / 3D 图书馆模型需要真机查看（模拟器暂不支持 3D 渲染）」并隐藏底部按钮条；WebGL 可用时走原有 Three.js 渲染流程。
- **首页插件「资料库」**：保持内置不可卸载；`Library.ets` 支持接收路由参数 `openId`，本地找不到时向服务端查询后打开详情。
- **头像组件属性命名**：`AvatarView` 的尺寸属性命名为 `avatarSize`，避免与 ArkUI `CustomComponent.size` 冲突。

### 修复

- **PDF 上传失败**：`DocumentViewPicker` 返回的 `file://docs/...` URI 不能用 `fs.accessSync` / `fs.copyFileSync` 直接复制（报 ENOENT），改为 `fs.openSync` + `readSync` + `writeSync` 分块复制（`LibraryStore.copyUriTo()`），并写入 `.part` 临时文件后 `renameSync` 落盘。
- **圈子点赞计数更新报错**：点赞与取消点赞更新 `circles_posts.like_count` / `comment_count` 由 `POST` 改为 `PATCH /circles_posts?id=eq.<postId>`（`POST` 会尝试插入缺少 `owner_id` 的新行触发非空约束 400）；`http.RequestMethod.PATCH` 自 API 26.0.0 起提供，当前 SDK 编译会有一条兼容警告，运行环境 HarmonyOS 7.0.0（API 26.0.0）实测返回 204。
- **登录模式保留昵称**：邮箱验证码登录时不传昵称会保留本机已有昵称，与 Android 行为一致。
- **资料库删除**：删除资料时同时删除服务端 Storage 对象、`library_items` 行（按 `id` + `owner_id` 过滤）与本机文件。
- **动态详情空值编译错误**：`PostDetail.ets` 闭包内 `RemotePost | null` 窄化丢失，改用显式断言。
- **退出登录清理**：`AuthStore.signOut()` 一并清除 `auth-avatar`。

### 已知限制

- HarmonyOS 模拟器的 ArkWeb 不支持 WebGL / 3D 渲染，`campus.html` 在模拟器只显示降级提示；3D 地图完整渲染需真机验证（本版本未在真机实测）。
- 圈子点赞更新依赖 API 26 的 `PATCH` 枚举，低版本系统运行时会失败。
- PDF 首屏需等待分块读取完成；页数多时按需懒渲染。
- 后端无服务端鉴权，`owner_id` 由客户端传入；生产部署应替换为带 Auth 的 RLS 策略。
- 跨设备同邮箱登录资料同步链路仅通过编译与单机回归，未做双设备实测。
- 资料库删除服务端对象、非 PDF 文件下载后外部打开未做完整 UI 回归。
- 仅支持 `phone` 设备类型；NFC 面板为能力占位。

---

## 26w51e — 2026-12-20

首次发布 HarmonyOS 版 UniHub（ArkTS / ArkUI Stage 模型），对应 Android 版功能基线。

### 新增

- 应用框架：Stage 模型单 `entry` 模块、`EntryAbility`、启动页与目标页设置、深浅色主题。
- 主界面四个 Tab：首页 / 课表 / 圈子 / 我；首页三段切换（工具启动 / NFC 前往 / 扫码前往）与「常用 / 插件」九宫格。
- 学习服务：课表、成绩单、作业（解析、倒计时、本地持久化）、空教室、校历。
- 资料库内置插件（本地存储版本）、浏览器（ArkWeb，含注入脚本）、取件码、淘宝取件码、智能门锁、虚拟位置。
- AI 助手：接入 DeepSeek `/chat/completions` 流式接口，携带本机课表 / 作业 / 时间上下文；未配置密钥或断网时走本地规则回复。
- 圈子：四个圈子（考研互助 / 二手书市 / 美食探店 / 电竞开黑），发帖（最多 9 图）、点赞、评论、删除，对接 Supabase `circles_posts` / `circles_likes` / `circles_comments` 与 Storage bucket `circles`。
- 账户：邮箱验证码登录 / 注册（Brevo API 发信），登录态持久化。
- 插件机制：GitHub Pages 托管 `manifest.json`，按需下载远程插件 HTML 到应用目录，内置插件不可卸载。

### 修复

- 无（首次发布）。
