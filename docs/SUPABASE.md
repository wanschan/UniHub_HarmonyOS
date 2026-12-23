# 云数据库设计（Supabase）

UniHub 的圈子、资料库、用户资料三个模块共用一套 **Supabase（PostgreSQL + PostgREST + Storage）** 后端。HarmonyOS 客户端不经过自建服务端，直接以 `apikey` + `Authorization: Bearer <SUPABASE_ANON_KEY>` 访问 PostgREST 与 Storage。本文档包含：架构与实体关系、表结构、索引、RLS 策略、Storage、客户端数据流、正文标记协议、上线步骤与验证命令，以及可直接执行的幂等 SQL。

> HarmonyOS 版与 Android 版共用同一套后端对象，SQL 与 Android 工程 `supabase/migrations/` 下的三份迁移保持一致。

---

## 1. 总体架构

```mermaid
flowchart LR
    subgraph Device["HarmonyOS 设备（ArkTS）"]
        A[CirclesApi.ets]
        B[LibraryRemote.ets / LibraryStore.ets]
        C[ProfileApi.ets / AvatarEditor.ets]
        D[AuthStore / Login]
    end

    subgraph Supabase["Supabase 项目"]
        P[PostgREST /rest/v1]
        S[Storage /storage/v1]
        DB[(PostgreSQL)]
        FS[(对象存储)]
    end

    A -->|GET/POST/PATCH/DELETE| P
    B -->|表读写 + 文件上传下载| P
    C -->|profiles 读写 + avatar 上传| P
    D -->|登录后拉取/回写 profiles| P
    P --> DB
    B --> S
    A --> S
    C --> S
    S --> FS
```

- **无中间层**：客户端持有 `SUPABASE_ANON_KEY`（publishable key），数据库访问控制完全由 RLS + GRANT 决定。
- **身份模型**：当前版本没有接入 Supabase Auth；用户身份使用登录邮箱（`owner_id = email`），由客户端在写入 / 删除时传入，删除类请求同时在 URL 中带 `owner_id=eq.<email>` 过滤条件。
- **文件模型**：文件本体放 Storage 公共 bucket，表里只存元数据与公开 URL（`file_url` / `avatar_url`），客户端直接 `GET` 公开 URL 下载或展示。

---

## 2. 实体关系

```mermaid
erDiagram
    circles_posts {
        BIGINT id PK
        TEXT owner_id
        TEXT author_name
        TEXT circle
        TEXT content
        JSONB images
        INTEGER like_count
        INTEGER comment_count
        TIMESTAMPTZ created_at
    }
    circles_likes {
        BIGINT id PK
        BIGINT post_id FK
        TEXT owner_id
        TIMESTAMPTZ created_at
    }
    circles_comments {
        BIGINT id PK
        BIGINT post_id FK
        TEXT owner_id
        TEXT author_name
        TEXT content
        TIMESTAMPTZ created_at
    }
    library_items {
        TEXT id PK
        TEXT category
        TEXT title
        TEXT description
        TEXT file_name
        TEXT file_url
        BIGINT size
        TEXT uploader
        TEXT owner_id
        TIMESTAMPTZ created_at
    }
    profiles {
        TEXT owner_id PK
        TEXT display_name
        TEXT avatar_url
        TIMESTAMPTZ updated_at
    }
    storage_circles {
        TEXT bucket "circles (public)"
    }
    storage_library {
        TEXT bucket "library (public)"
    }
    storage_avatars {
        TEXT bucket "avatars (public)"
    }

    circles_posts ||--o{ circles_likes : "post_id"
    circles_posts ||--o{ circles_comments : "post_id"
    circles_posts }o..o{ storage_circles : "images[] URL"
    library_items }o..o{ storage_library : "file_url"
    profiles }o..o{ storage_avatars : "avatar_url"
    circles_posts }o..o| profiles : "owner_id = profiles.owner_id"
```

说明：

- 数据库层没有创建外键约束：删除动态时由客户端按 `post_id` 依次删除 `circles_likes` / `circles_comments` 再删 `circles_posts`；资料库删除由客户端先删行再删 Storage 对象；`profiles` 与动态 / 资料 / 动态内容之间的关联均为逻辑关联（`owner_id` 文本相等）。
- `owner_id` 不设外键，是因为登录和后端初始化脚本可以在用户尚未写 `profiles` 时先发帖 / 传资料。

---

## 3. 表结构

### 3.1 `public.circles_posts` — 圈子动态

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | `BIGINT` | `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` | 动态 ID，自增 |
| `owner_id` | `TEXT` | `NOT NULL` | 发布者身份（当前为登录邮箱） |
| `author_name` | `TEXT` | `NOT NULL DEFAULT ''` | 发布时昵称快照；列表展示前由 `CirclesApi.enrich()` 用 `profiles` 覆盖 |
| `circle` | `TEXT` | `NOT NULL` | 圈子名：`学习互助` / `二手书市` / `美食探店` / `电竞开黑`（旧值 `考研互助` 读取时归一为 `学习互助`） |
| `content` | `TEXT` | `NOT NULL` | 正文 + 资源标记串（见第 8 节） |
| `images` | `JSONB` | `NOT NULL DEFAULT '[]'::jsonb` | 图片公开 URL 数组，最多 9 张 |
| `like_count` | `INTEGER` | `NOT NULL DEFAULT 0` | 点赞数（冗余计数，由客户端 `PATCH` 更新） |
| `comment_count` | `INTEGER` | `NOT NULL DEFAULT 0` | 评论数（冗余计数） |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 发布时间，列表按 `created_at.desc` 排序 |

索引：

| 索引 | 字段 | 用途 |
| --- | --- | --- |
| `idx_circles_posts_created` | `created_at DESC` | 动态流时间倒序 |
| `idx_circles_posts_circle` | `circle` | 按圈子筛选 |

### 3.2 `public.circles_likes` — 点赞明细

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | `BIGINT` | `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` | 点赞记录 ID |
| `post_id` | `BIGINT` | `NOT NULL` | 动态 ID |
| `owner_id` | `TEXT` | `NOT NULL` | 点赞者身份 |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 点赞时间 |

约束与索引：

- `CONSTRAINT uq_circles_likes UNIQUE (post_id, owner_id)`：同一用户对同一动态只能有一条点赞记录。
- `idx_circles_likes_post (post_id)`：按动态查点赞 / 统计。

### 3.3 `public.circles_comments` — 评论

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | `BIGINT` | `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` | 评论 ID |
| `post_id` | `BIGINT` | `NOT NULL` | 所属动态 |
| `owner_id` | `TEXT` | `NOT NULL` | 评论者身份 |
| `author_name` | `TEXT` | `NOT NULL DEFAULT ''` | 评论者昵称快照 |
| `content` | `TEXT` | `NOT NULL` | 评论正文 |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 评论时间 |

索引：`idx_circles_comments_post (post_id, created_at DESC)`。

### 3.4 `public.library_items` — 资料库条目

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | `TEXT` | `PRIMARY KEY` | 客户端生成条目 ID（时间戳 + 随机串） |
| `category` | `TEXT` | `NOT NULL` | 十二大学科门类之一（哲学 / 经济学 / 法学 / 教育学 / 文学 / 历史学 / 理学 / 工学 / 农学 / 医学 / 管理学 / 艺术学） |
| `title` | `TEXT` | `NOT NULL` | 资料标题 |
| `description` | `TEXT` | `NOT NULL DEFAULT ''` | 资料说明 |
| `file_name` | `TEXT` | `NOT NULL` | 原始文件名 |
| `file_url` | `TEXT` | `NOT NULL` | Storage 公开 URL：`<url>/storage/v1/object/public/library/<key>` |
| `size` | `BIGINT` | `NOT NULL DEFAULT 0` | 文件字节数 |
| `uploader` | `TEXT` | `NOT NULL DEFAULT ''` | 上传者显示名 |
| `owner_id` | `TEXT` | `NOT NULL` | 上传者身份（登录邮箱） |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 上传时间 |

索引：

| 索引 | 字段 | 用途 |
| --- | --- | --- |
| `idx_library_items_created` | `created_at DESC` | 资料列表时间倒序 |
| `idx_library_items_category` | `category` | 按学科门类筛选 |

补充：本地缓存里内置示例资料用 `sample = true` 标记（不写入服务端）；只有真实上传的资料才有 `library_items` 行与 Storage 对象。

### 3.5 `public.profiles` — 用户资料

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `owner_id` | `TEXT` | `PRIMARY KEY` | 用户身份（登录邮箱） |
| `display_name` | `TEXT` | `NOT NULL DEFAULT ''` | 昵称 |
| `avatar_url` | `TEXT` | `NOT NULL DEFAULT ''` | 头像公开 URL；空串表示使用首字占位头像 |
| `updated_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 最近更新时间（`ProfileApi.save()` 写入当前 ISO 时间） |

索引：`idx_profiles_display_name (display_name)`。

---

## 4. RLS 与授权策略

当前策略面向「无服务端中间层、客户端传 `owner_id`」的部署方式：

| 表 | SELECT | INSERT | UPDATE | DELETE |
| --- | --- | --- | --- | --- |
| `circles_posts` | anon / authenticated，`USING (true)` | anon / authenticated，`WITH CHECK (true)` | anon / authenticated，`USING/WITH CHECK (true)` | anon / authenticated，`USING (true)` |
| `circles_likes` | 同上 | 同上 | — | 同上 |
| `circles_comments` | 同上 | 同上 | — | 同上 |
| `library_items` | 同上 | 同上 | 同上 | 同上 |
| `profiles` | 同上 | 同上 | 同上 | 同上 |

授权：

```sql
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circles_posts, public.circles_likes,
  public.circles_comments, public.library_items, public.profiles TO anon, authenticated;
```

要点：

- 所有策略均为 **先 `DROP POLICY IF EXISTS` 再 `CREATE POLICY`**，SQL 可重复执行。
- 表使用 `GENERATED ALWAYS AS IDENTITY` 时，自增序列权限已由默认权限 / 迁移脚本中的 `GRANT USAGE, SELECT ON SEQUENCE ...` 授予（见下方 SQL）。
- `owner_id` 校验在客户端完成：`DELETE /rest/v1/<table>?id=eq.<id>&owner_id=eq.<ownerId>`；RLS 本身不限制行归属。

---

## 5. Storage 设计

| Bucket | 公开访问 | 路径 / key 约定 | 用途 |
| --- | --- | --- | --- |
| `circles` | 是（public） | `<timestamp>-<rand>-<name>.<ext>` | 动态图片（jpg / png / webp / gif） |
| `library` | 是（public） | `<timestamp>-<rand>-<safeName>.<ext>` | 资料库文件本体（PDF 等） |
| `avatars` | 是（public） | `<ownerId>-<timestamp>.jpg` | 用户头像（JPEG） |

三个 bucket 与 `storage.objects` 策略都写在迁移 SQL 中（`INSERT ... ON CONFLICT DO UPDATE SET public = true` + `SELECT/INSERT/(UPDATE)/DELETE` 放行对应 `bucket_id`）。公开 URL 形态：

```text
https://<PROJECT>.supabase.co/storage/v1/object/public/<bucket>/<key>
```

上传时带 `x-upsert: true`，`Content-Type` 使用文件真实 MIME（头像固定 `image/jpeg`）。

---

## 6. 客户端数据流

### 6.1 动态流

1. `CirclesApi.listPosts(circle, sort, ownerId, limit)`：
   - `GET /rest/v1/circles_posts?select=*&order=created_at.desc&limit=30`，按圈子加 `circle=eq.学习互助`（若圈子为「学习互助」同时兼容旧值 `circle=in.(学习互助,考研互助)`）。
   - `ownerId` 非空时再查 `circles_likes` 标记 `likedByMe`。
   - `enrich(posts)`：收集所有 `owner_id`，`ProfileApi.getMap()` 拉取 `profiles` 覆盖昵称与头像；无资料行时回退 `author_name` 与空头像（首字占位）。
2. 发布：`POST /rest/v1/circles_posts?select=*`，`Prefer: return=representation`，body 含 `owner_id / author_name / circle / content / images`。
3. 删除：依次 `DELETE circles_likes?post_id=eq.<id>`、`DELETE circles_comments?post_id=eq.<id>`、`DELETE circles_posts?id=eq.<id>&owner_id=eq.<ownerId>`。
4. 评论计数：发布评论后 `PATCH /rest/v1/circles_posts?id=eq.<id>` 写入新的 `comment_count`；删除评论同理回写。

### 6.2 点赞（关键：必须用 PATCH）

```text
POST   /rest/v1/circles_likes?select=id          body {post_id, owner_id}     点赞
DELETE /rest/v1/circles_likes?post_id=eq.<id>&owner_id=eq.<ownerId>           取消
PATCH  /rest/v1/circles_posts?id=eq.<postId>     body {"like_count": N}        更新计数
```

`POST /circles_posts` 是 **INSERT**：若用来更新已有动态会因缺少 `owner_id`、`circle`、`content` 等非空列触发 400。因此计数回写必须使用 `PATCH`（`http.RequestMethod.PATCH`，自 HarmonyOS API 26.0.0 提供）。

### 6.3 资料库上传 / 下载 / 删除

```text
上传：
  1) POST /storage/v1/object/library/<key>       body=文件二进制，x-upsert: true
  2) POST /rest/v1/library_items?select=*        Prefer: return=representation
下载：
  1) GET  /rest/v1/library_items?select=*&order=created_at.desc&limit=200  → 合并本地缓存
  2) GET  <file_url>（PDF 查看器下载到 filesDir/library/pdf-<ts>.pdf 后交给 pdf.js）
删除：
  1) GET    /rest/v1/library_items?id=eq.<id>&owner_id=eq.<ownerId>&select=*  校验归属
  2) DELETE /rest/v1/library_items?id=eq.<id>&owner_id=eq.<ownerId>
  3) DELETE /storage/v1/object/library/<key>
  4) 删除本机 filesDir/library/<file>
```

### 6.4 头像与登录同步

```text
换头像：
  PhotoViewPicker 选图 → AvatarEditor.encode(uri, 512)（ImageKit 等比缩到最长边 512px，
  JPEG q82，base64）→ ProfileApi.uploadAvatar() 上传 avatars/<ownerId>-<ts>.jpg
  → POST /rest/v1/profiles?on_conflict=owner_id  Prefer: resolution=merge-duplicates,return=minimal
  → AuthStore.setAvatarUrl(url)

登录同步：
  1) GET /rest/v1/profiles?owner_id=eq.<email>&select=*
  2) 有行：AuthStore 写回昵称 + avatarUrl
     无行：POST /rest/v1/profiles?on_conflict=owner_id 推送本机昵称与已有头像
```

`profiles` 写入采用 upsert（`on_conflict=owner_id` + `merge-duplicates`），不区分首次创建与更新。

---

## 7. 查询参数速查

| 操作 | 方法与路径 | 关键参数 / Header |
| --- | --- | --- |
| 拉取列表 | `GET /rest/v1/library_items` | `select=*`、`order=created_at.desc`、`limit=200` |
| 按圈子筛选 | `GET /rest/v1/circles_posts` | `circle=eq.<name>` 或 `circle=in.(学习互助,考研互助)` |
| 按作者查动态 | `GET /rest/v1/circles_posts` | `owner_id=eq.<email>&order=created_at.desc` |
| 插入并返回整行 | `POST /rest/v1/<table>` | `Prefer: return=representation` |
| 局部更新 | `PATCH /rest/v1/<table>?id=eq.<id>` | `Prefer: return=minimal`，body 只带变更字段 |
| 删除本人资源 | `DELETE /rest/v1/<table>?id=eq.<id>&owner_id=eq.<ownerId>` | — |
| 批量取用户资料 | `GET /rest/v1/profiles` | `owner_id=in.(a,b,c)&select=owner_id,display_name,avatar_url` |
| 上传对象 | `POST /storage/v1/object/<bucket>/<key>` | `Content-Type`、`x-upsert: true`，body 二进制 |
| 删除对象 | `DELETE /storage/v1/object/<bucket>/<key>` | `apikey`、`Authorization` |

所有请求统一带：

```http
apikey: <SUPABASE_ANON_KEY>
Authorization: Bearer <SUPABASE_ANON_KEY>
```

---

## 8. 正文标记协议（资源关联）

动态正文 `content` 由「纯文本 + 固定标记」组成，客户端展示前剥离标记、按标记渲染资源卡片：

```text
<用户输入的纯文本>

[unihub:place] <地点>

[unihub:library]<资料条目 id>
```

| 标记 | 写入位置 | 解析方法 | 渲染 |
| --- | --- | --- | --- |
| `[unihub:library]<id>` | `LibraryStore.attachLink(content, id, title)` | `LibraryStore.splitLink(content)` → `{ body, id, title }` | 动态卡片底部「资料」卡片；点击带 `openId` 跳 `pages/Library` |
| `[unihub:place] <地点>` | `PlaceStore.attachPlace(content, place)` | `PlaceStore.splitPlace(content)` → `{ body, place }` | 卡片地点 chip；点击按地点筛选 |

顺序约束：`attachPlace()` 检测到已有 `[unihub:library]` 时，把地点标记插在资料标记之前，保证顺序恒为 **正文 → 地点 → 资料**。只有「学习互助」发布页显示关联资料，只有「美食探店」显示地点；切换圈子时对应字段自动清空。

---

## 9. 上线步骤

1. 在 `entry/src/main/ets/common/Config.ets` 填入自己的 `SUPABASE_URL` 与 `SUPABASE_ANON_KEY`（公开仓库为占位符）。
2. 在 Supabase 控制台 **SQL Editor → New query** 依次执行下方三份 SQL（可任意重复执行）。
3. 打开 Storage 确认 `circles`、`library`、`avatars` 三个 bucket 存在且 Public = on（SQL 已幂等创建）。
4. 重新编译应用。

### 9.1 圈子初始化 SQL（`20261215140000_init_circles.sql`）

```sql
-- UniHub 圈子后端：Supabase 初始化脚本
-- 用法：Supabase 控制台 → SQL Editor → New query → 全部粘贴 → Run

-- 1) 表结构 ---------------------------------------------------------------

CREATE TABLE IF NOT EXISTS public.circles_posts (
    id            BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    owner_id      TEXT         NOT NULL,
    author_name   TEXT         NOT NULL DEFAULT '',
    circle        TEXT         NOT NULL,
    content       TEXT         NOT NULL,
    images        JSONB        NOT NULL DEFAULT '[]'::jsonb,
    like_count    INTEGER      NOT NULL DEFAULT 0,
    comment_count INTEGER      NOT NULL DEFAULT 0,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_circles_posts_created ON public.circles_posts (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_circles_posts_circle  ON public.circles_posts (circle);

CREATE TABLE IF NOT EXISTS public.circles_likes (
    id         BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    post_id    BIGINT       NOT NULL,
    owner_id   TEXT         NOT NULL,
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_circles_likes UNIQUE (post_id, owner_id)
);
CREATE INDEX IF NOT EXISTS idx_circles_likes_post ON public.circles_likes (post_id);

CREATE TABLE IF NOT EXISTS public.circles_comments (
    id          BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    post_id     BIGINT       NOT NULL,
    owner_id    TEXT         NOT NULL,
    author_name TEXT         NOT NULL DEFAULT '',
    content     TEXT         NOT NULL,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_circles_comments_post ON public.circles_comments (post_id, created_at DESC);

-- 2) RLS：anon key 可公开读写（本项目没有服务端中间层，身份靠客户端传 owner_id） ----

ALTER TABLE public.circles_posts    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circles_likes    ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.circles_comments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "circles_posts_select" ON public.circles_posts;
DROP POLICY IF EXISTS "circles_posts_insert" ON public.circles_posts;
DROP POLICY IF EXISTS "circles_posts_delete" ON public.circles_posts;
DROP POLICY IF EXISTS "circles_posts_update" ON public.circles_posts;
DROP POLICY IF EXISTS "circles_likes_select" ON public.circles_likes;
DROP POLICY IF EXISTS "circles_likes_insert" ON public.circles_likes;
DROP POLICY IF EXISTS "circles_likes_delete" ON public.circles_likes;
DROP POLICY IF EXISTS "circles_comments_select" ON public.circles_comments;
DROP POLICY IF EXISTS "circles_comments_insert" ON public.circles_comments;
DROP POLICY IF EXISTS "circles_comments_delete" ON public.circles_comments;

CREATE POLICY "circles_posts_select" ON public.circles_posts FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "circles_posts_insert" ON public.circles_posts FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "circles_posts_delete" ON public.circles_posts FOR DELETE TO anon, authenticated USING (true);
CREATE POLICY "circles_posts_update" ON public.circles_posts FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);

CREATE POLICY "circles_likes_select" ON public.circles_likes FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "circles_likes_insert" ON public.circles_likes FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "circles_likes_delete" ON public.circles_likes FOR DELETE TO anon, authenticated USING (true);

CREATE POLICY "circles_comments_select" ON public.circles_comments FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "circles_comments_insert" ON public.circles_comments FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "circles_comments_delete" ON public.circles_comments FOR DELETE TO anon, authenticated USING (true);

-- 3) 授权：PostgREST 以 anon / authenticated 角色访问 -----------------------

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circles_posts    TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circles_likes    TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.circles_comments TO anon, authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.circles_posts_id_seq    TO anon, authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.circles_likes_id_seq    TO anon, authenticated;
GRANT USAGE, SELECT ON SEQUENCE public.circles_comments_id_seq TO anon, authenticated;

-- 4) Storage：图片 bucket --------------------------------------------------

INSERT INTO storage.buckets (id, name, public)
VALUES ('circles', 'circles', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "circles_storage_read" ON storage.objects;
DROP POLICY IF EXISTS "circles_storage_insert" ON storage.objects;
DROP POLICY IF EXISTS "circles_storage_delete" ON storage.objects;

CREATE POLICY "circles_storage_read" ON storage.objects
    FOR SELECT TO anon, authenticated USING (bucket_id = 'circles');
CREATE POLICY "circles_storage_insert" ON storage.objects
    FOR INSERT TO anon, authenticated WITH CHECK (bucket_id = 'circles');
CREATE POLICY "circles_storage_delete" ON storage.objects
    FOR DELETE TO anon, authenticated USING (bucket_id = 'circles');
```

### 9.2 资料库初始化 SQL（`20261220140000_library_items.sql`）

```sql
-- UniHub 资料库后端：Supabase 初始化脚本

CREATE TABLE IF NOT EXISTS public.library_items (
    id          TEXT         PRIMARY KEY,
    category    TEXT         NOT NULL,
    title       TEXT         NOT NULL,
    description TEXT         NOT NULL DEFAULT '',
    file_name   TEXT         NOT NULL,
    file_url    TEXT         NOT NULL,
    size        BIGINT       NOT NULL DEFAULT 0,
    uploader    TEXT         NOT NULL DEFAULT '',
    owner_id    TEXT         NOT NULL,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_library_items_created  ON public.library_items (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_library_items_category ON public.library_items (category);

ALTER TABLE public.library_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "library_items_select" ON public.library_items;
DROP POLICY IF EXISTS "library_items_insert" ON public.library_items;
DROP POLICY IF EXISTS "library_items_update" ON public.library_items;
DROP POLICY IF EXISTS "library_items_delete" ON public.library_items;

CREATE POLICY "library_items_select" ON public.library_items FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "library_items_insert" ON public.library_items FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "library_items_update" ON public.library_items FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "library_items_delete" ON public.library_items FOR DELETE TO anon, authenticated USING (true);

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.library_items TO anon, authenticated;

INSERT INTO storage.buckets (id, name, public)
VALUES ('library', 'library', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "library_storage_read"   ON storage.objects;
DROP POLICY IF EXISTS "library_storage_insert" ON storage.objects;
DROP POLICY IF EXISTS "library_storage_delete" ON storage.objects;

CREATE POLICY "library_storage_read" ON storage.objects
    FOR SELECT TO anon, authenticated USING (bucket_id = 'library');
CREATE POLICY "library_storage_insert" ON storage.objects
    FOR INSERT TO anon, authenticated WITH CHECK (bucket_id = 'library');
CREATE POLICY "library_storage_delete" ON storage.objects
    FOR DELETE TO anon, authenticated USING (bucket_id = 'library');
```

### 9.3 用户资料初始化 SQL（`20261221190000_profiles.sql`）

```sql
-- UniHub 用户资料：昵称 + 自定义头像

CREATE TABLE IF NOT EXISTS public.profiles (
    owner_id     TEXT         PRIMARY KEY,
    display_name TEXT         NOT NULL DEFAULT '',
    avatar_url   TEXT         NOT NULL DEFAULT '',
    updated_at   TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profiles_display_name ON public.profiles (display_name);

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update" ON public.profiles;
DROP POLICY IF EXISTS "profiles_delete" ON public.profiles;

CREATE POLICY "profiles_select" ON public.profiles FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "profiles_insert" ON public.profiles FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "profiles_delete" ON public.profiles FOR DELETE TO anon, authenticated USING (true);

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO anon, authenticated;

INSERT INTO storage.buckets (id, name, public)
VALUES ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET public = true;

DROP POLICY IF EXISTS "avatars_storage_read"   ON storage.objects;
DROP POLICY IF EXISTS "avatars_storage_insert" ON storage.objects;
DROP POLICY IF EXISTS "avatars_storage_update" ON storage.objects;
DROP POLICY IF EXISTS "avatars_storage_delete" ON storage.objects;

CREATE POLICY "avatars_storage_read" ON storage.objects
    FOR SELECT TO anon, authenticated USING (bucket_id = 'avatars');
CREATE POLICY "avatars_storage_insert" ON storage.objects
    FOR INSERT TO anon, authenticated WITH CHECK (bucket_id = 'avatars');
CREATE POLICY "avatars_storage_update" ON storage.objects
    FOR UPDATE TO anon, authenticated USING (bucket_id = 'avatars') WITH CHECK (bucket_id = 'avatars');
CREATE POLICY "avatars_storage_delete" ON storage.objects
    FOR DELETE TO anon, authenticated USING (bucket_id = 'avatars');
```

---

## 10. 验证

把 `<PROJECT>`、`<ANON_KEY>` 换成实际值：

```bash
# 圈子动态可读
curl -s "https://<PROJECT>.supabase.co/rest/v1/circles_posts?select=*&limit=1" \
  -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>"

# 资料库可读
curl -s "https://<PROJECT>.supabase.co/rest/v1/library_items?select=*&limit=1" \
  -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>"

# 用户资料可读
curl -s "https://<PROJECT>.supabase.co/rest/v1/profiles?select=*&limit=1" \
  -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>"

# 用 PATCH 更新点赞计数应返回 204（用实际存在的动态 id）
curl -s -o /dev/null -w "%{http_code}\n" -X PATCH \
  "https://<PROJECT>.supabase.co/rest/v1/circles_posts?id=eq.1" \
  -H "apikey: <ANON_KEY>" -H "Authorization: Bearer <ANON_KEY>" \
  -H "Content-Type: application/json" -H "Prefer: return=minimal" \
  -d '{"like_count": 0}'

# 头像 / 资料 / 资料文件 bucket 公开可读（任取已上传对象）
curl -I "https://<PROJECT>.supabase.co/storage/v1/object/public/avatars/<KEY>"
curl -I "https://<PROJECT>.supabase.co/storage/v1/object/public/library/<KEY>"
```

---

## 11. 安全说明

当前 RLS 对 `anon` 全部放行，`owner_id` 由客户端传入，只适合项目内部或演示环境。对外部署时应接入 Supabase Auth（邮箱 OTP），把策略改为基于 `auth.uid()` / JWT 的校验，并收紧 Storage 的 INSERT / UPDATE / DELETE 策略。可选的服务端中间层（云函数）设计见 [CLOUD_FUNCTIONS.md](./CLOUD_FUNCTIONS.md)。
