# 后端初始化（Supabase）

UniHub 的圈子、资料库、用户资料三个模块直接使用 Supabase 的 PostgREST 与 Storage，没有服务端中间层。本文档给出建表、RLS、授权与 Storage bucket 的初始化 SQL，全部幂等，可在 Supabase 控制台 **SQL Editor → New query → 全部粘贴 → Run** 重复执行。

HarmonyOS 版与 Android 版共用同一套后端对象，SQL 与 Android 工程 `supabase/migrations/` 下的三份迁移保持一致。

## 对象总览

| 对象 | 类型 | 用途 | 对应客户端 |
| --- | --- | --- | --- |
| `public.circles_posts` | 表 | 圈子动态（正文、图片、点赞数、评论数） | `data/CirclesApi.ets` |
| `public.circles_likes` | 表 | 点赞明细（`post_id` + `owner_id` 唯一） | `data/CirclesApi.ets` |
| `public.circles_comments` | 表 | 评论 | `data/CirclesApi.ets` |
| `public.library_items` | 表 | 资料库条目（文件元数据与服务端 URL） | `data/LibraryRemote.ets` |
| `public.profiles` | 表 | 用户资料（昵称、头像 URL） | `data/ProfileApi.ets` |
| `storage: circles` | bucket（public） | 动态图片 | `CirclesApi.uploadImage()` |
| `storage: library` | bucket（public） | 资料文件本体 | `LibraryRemote.upload()` |
| `storage: avatars` | bucket（public） | 用户头像 | `AvatarEditor.uploadAndSave()` |

> 说明：三个 bucket 均由下方 SQL 幂等创建并设为 public；如果控制台先手动建了同名 bucket，SQL 里的 `ON CONFLICT` 只会把 `public` 校正为 `true`。

## 客户端约定

- **身份**：没有服务端鉴权，`owner_id`（当前登录邮箱）由客户端在写入与删除时传入；删除按 URL 过滤 `id=eq.X&owner_id=eq.Y` 校验本人。RLS 对 `anon` / `authenticated` 开放。
- **更新已有行用 `PATCH`**：点赞计数、评论计数、资料与资料库更新一律 `PATCH /rest/v1/<table>?id=eq.<id>`；用 `POST` 会被 PostgREST 当成 INSERT，因缺少 `owner_id` 等非空列返回 400。HarmonyOS 端使用 `http.RequestMethod.PATCH`（API 26.0.0 起可用）。
- **插入用 `POST` + `Prefer: return=representation`**：需要取回生成的 `id` 或整行时加该 Prefer 头。
- **`profiles` 写入用 upsert**：`POST /rest/v1/profiles?on_conflict=owner_id`，`Prefer: resolution=merge-duplicates,return=minimal`。
- **正文标记**：动态正文在纯文本之后附加标记串，固定顺序为 `正文` → `\n\n[unihub:place] <地点>` → `\n\n[unihub:library]<资料 id>`；客户端用 `PlaceStore.splitPlace()` / `LibraryStore.splitLink()` 解析并只展示纯文本。
- **认证头**：`apikey: <SUPABASE_ANON_KEY>`，`Authorization: Bearer <SUPABASE_ANON_KEY>`。

---

## 1. 圈子：`20261215140000_init_circles.sql`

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

-- 幂等建策略：先 DROP 再 CREATE，重复执行本脚本不会报错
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
-- 删除靠 URL 过滤 ?id=eq.X&owner_id=eq.Y，RLS 放行；客户端持有 owner_id 即视为本人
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
-- 控制台另需：Storage → New bucket → 名称 circles → 勾 Public bucket。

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

---

## 2. 资料库：`20261220140000_library_items.sql`

```sql
-- UniHub 资料库后端：Supabase 初始化脚本
-- 用法：Supabase 控制台 → SQL Editor → New query → 全部粘贴 → Run
-- 与 circles 一样不做服务端鉴权：身份靠客户端传 owner_id，删除用 URL 过滤 owner_id 校验本人。

-- 1) 表结构 ---------------------------------------------------------------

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

-- 2) RLS ------------------------------------------------------------------

ALTER TABLE public.library_items ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "library_items_select" ON public.library_items;
DROP POLICY IF EXISTS "library_items_insert" ON public.library_items;
DROP POLICY IF EXISTS "library_items_update" ON public.library_items;
DROP POLICY IF EXISTS "library_items_delete" ON public.library_items;

CREATE POLICY "library_items_select" ON public.library_items FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "library_items_insert" ON public.library_items FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "library_items_update" ON public.library_items FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "library_items_delete" ON public.library_items FOR DELETE TO anon, authenticated USING (true);

-- 3) 授权 -----------------------------------------------------------------

GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.library_items TO anon, authenticated;

-- 4) Storage：资料文件 bucket ----------------------------------------------
-- 控制台另需：Storage → New bucket → 名称 library → 勾 Public bucket。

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

上传流程（`LibraryRemote.upload()`）：

1. `POST /storage/v1/object/library/<key>`，头带 `apikey`、`Authorization`、`Content-Type`、`x-upsert: true`，body 为文件二进制（`http.HttpDataType.ARRAY_BUFFER`）。
2. 公开访问 URL：`<SUPABASE_URL>/storage/v1/object/public/library/<key>`。
3. `POST /rest/v1/library_items?select=*`，`Prefer: return=representation`，body 含 `id / category / title / description / file_name / file_url / size / uploader / owner_id`。
4. 删除：先按 `id=eq.<id>&owner_id=eq.<ownerId>` 查行，再 `DELETE /rest/v1/library_items?id=eq.<id>&owner_id=eq.<ownerId>`，最后 `DELETE /storage/v1/object/library/<key>`。

---

## 3. 用户资料：`20261221190000_profiles.sql`

```sql
-- UniHub 用户资料：昵称 + 自定义头像
-- 用法：Supabase 控制台 → SQL Editor → New query → 全部粘贴 → Run
-- 本脚本可重复执行。

-- 1) 表结构 ---------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.profiles (
    owner_id     TEXT         PRIMARY KEY,
    display_name TEXT         NOT NULL DEFAULT '',
    avatar_url   TEXT         NOT NULL DEFAULT '',
    updated_at   TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profiles_display_name ON public.profiles (display_name);

-- 2) RLS：与 circles_posts 一致，anon key 公开读写（本项目没有服务端中间层） ----
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "profiles_select" ON public.profiles;
DROP POLICY IF EXISTS "profiles_insert" ON public.profiles;
DROP POLICY IF EXISTS "profiles_update" ON public.profiles;
DROP POLICY IF EXISTS "profiles_delete" ON public.profiles;

CREATE POLICY "profiles_select" ON public.profiles FOR SELECT TO anon, authenticated USING (true);
CREATE POLICY "profiles_insert" ON public.profiles FOR INSERT TO anon, authenticated WITH CHECK (true);
CREATE POLICY "profiles_update" ON public.profiles FOR UPDATE TO anon, authenticated USING (true) WITH CHECK (true);
CREATE POLICY "profiles_delete" ON public.profiles FOR DELETE TO anon, authenticated USING (true);

-- 3) 授权 -----------------------------------------------------------------
GRANT USAGE ON SCHEMA public TO anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO anon, authenticated;

-- 4) Storage：头像 bucket --------------------------------------------------
-- 控制台另需：Storage → New bucket → 名称 avatars → 勾 Public bucket。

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

头像流程（`AvatarEditor` + `ProfileApi`）：

1. `PhotoViewPicker` 选图 → `image.createImageSource(fd)` → `createPixelMap({ desiredSize })` 等比缩到最长边 512px（不放大）→ `image.createImagePacker().packToData(pixelMap, { format: 'image/jpeg', quality: 82 })`。
2. base64 上传到 `POST /storage/v1/object/avatars/<ownerId>-<timestamp>.jpg`，`x-upsert: true`。
3. 取得公开 URL 后 upsert `profiles`：`POST /rest/v1/profiles?on_conflict=owner_id`，`Prefer: resolution=merge-duplicates,return=minimal`，body `{ owner_id, display_name, avatar_url }`（同时 `updated_at` 由 `save()` 写入当前 ISO 时间）。
4. 恢复默认头像：把 `profiles.avatar_url` 置空，并清除本机 `auth-avatar`。
5. 登录时 `Login.syncProfileOnLogin()` 拉 `profiles?owner_id=eq.<email>`：有行则写回 `AuthStore` 昵称与 `auth-avatar`；无行则把本机已有昵称与头像 URL 推送上去。

---

## 4. 配置与验证

1. 在 `entry/src/main/ets/common/Config.ets` 填入 `SUPABASE_URL` 与 `SUPABASE_ANON_KEY`（公开仓库为占位符）。
2. 依次在 SQL Editor 执行上面三段 SQL。
3. 验证（把 `<PROJECT>`、`<ANON_KEY>` 换成实际值）：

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

# Storage public bucket 可读（任取一个已上传对象）
curl -I "https://<PROJECT>.supabase.co/storage/v1/object/public/library/<KEY>"
```

## 5. 安全说明

当前 RLS 对 `anon` 全部放行，`owner_id` 由客户端传入，只适合项目内部或演示环境。若要对外部署，应接入 Supabase Auth，并把策略改为基于 `auth.uid()` / JWT 的校验，同时收紧 Storage 的 INSERT / DELETE 策略。
