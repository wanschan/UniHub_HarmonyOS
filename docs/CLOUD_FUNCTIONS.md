# 云函数设计（Cloud Functions）

本文档说明 UniHub 的**服务端函数层设计**：当前 HarmonyOS 版为什么没有云函数、外部请求如何直连、Android 版遗留的 CloudBase HTTP 云函数 `circles-api` 长什么样，以及需要把密钥和校验收回服务端时，推荐用 Supabase Edge Functions 怎么拆、每个函数的接口与数据表怎么设计。

> 现状标注：**当前 HarmonyOS 仓库不包含已部署的云函数**，`entry/` 下没有任何云函数调用；圈子 / 资料库 / 用户资料直连 Supabase，验证码邮件直连 Brevo，AI 助手直连 DeepSeek。下文第 3 节是历史实现说明，第 4 节是可选演进设计稿（未部署）。

---

## 1. 当前架构：无云函数直连

```mermaid
flowchart LR
    subgraph App["HarmonyOS 客户端（ArkTS）"]
        C[CirclesApi / LibraryRemote / ProfileApi]
        M[BrevoMailer]
        A[AiAssistant]
    end
    SB[Supabase PostgREST + Storage]
    BR[Brevo Transactional Email API]
    DS[DeepSeek /chat/completions]

    C -->|anon key| SB
    M -->|Brevo API Key| BR
    A -->|DeepSeek API Key| DS
```

| 能力 | 客户端模块 | 外部服务 | 凭据所在位置 | 备注 |
| --- | --- | --- | --- | --- |
| 圈子 / 资料库 / 用户资料 | `CirclesApi.ets`、`LibraryRemote.ets`、`ProfileApi.ets` | Supabase `/rest/v1`、`/storage/v1` | `Config.SUPABASE_URL`、`Config.SUPABASE_ANON_KEY` | RLS 对 anon 放行，`owner_id` 客户端传入 |
| 邮箱验证码 | `auth/BrevoMailer.ets` | `https://api.brevo.com/v3/smtp/email` | `Config.BREVO_API_KEY` | 验证码在客户端生成并校验，`BREVO_API_KEY` 为空时 debug 包直接显示验证码 |
| AI 助手 | `data/AiAssistant.ets` | `<DEEPSEEK_BASE_URL>/chat/completions`（`stream=true`） | `Config.DEEPSEEK_API_KEY` | 未配置密钥时退回 `localReply()` 本地规则回复 |

### 这种形态的取舍

| 维度 | 直连（当前） | 云函数中间层 |
| --- | --- | --- |
| 部署复杂度 | 只需 Supabase 建表 / 建 bucket | 多一套函数运行时与部署流程 |
| 密钥暴露 | `BREVO_API_KEY`、`DEEPSEEK_API_KEY` 打包进客户端，可被逆向 | 密钥只存在服务端环境变量 |
| 身份与鉴权 | 无登录态校验，`owner_id` 可伪造 | 可校验 Supabase JWT / 自签 token |
| 频率与内容校验 | 依赖 Supabase 配额，无业务限流 | 可在函数内做验证码频控、尺寸 / 内容校验 |
| 删除一致性 | 客户端分多步删，中途失败会残留 | 函数内一次完成多表 + Storage 清理 |

结论：内部使用 / 演示场景保持直连即可；要对外发布，把「验证码、AI 代理、写操作与删除」上收到云函数。

---

## 2. 外部调用点清单（改造成云函数时要动的位置）

| 调用点 | 当前请求 | 改成云函数后的请求 |
| --- | --- | --- |
| 发送验证码 | `BrevoMailer.sendCode()` → `POST https://api.brevo.com/v3/smtp/email` | `POST <SUPABASE_URL>/functions/v1/mail-code`，body `{email, purpose}` |
| 校验验证码 | `AuthStore` / `Login.ets` 本地比对 | 合并进 `mail-code` 的 `verify` 动作或单独的 `verify-code` |
| AI 对话 | `AiAssistant.stream()` → `POST <DEEPSEEK_BASE_URL>/chat/completions` | `POST <SUPABASE_URL>/functions/v1/ai-proxy`，转发 SSE |
| 圈子写 / 删 | `CirclesApi.publish / deletePost / like / uploadImage` | 可选 `POST <SUPABASE_URL>/functions/v1/circles-api/<action>` |
| 资料库删 | `LibraryRemote.delete()` 先删行再删对象 | 合并为 `POST .../library-api/delete`，函数内用 service_role 清理 |

除上述调用点外，读操作（列表、详情、搜索）保持直连 PostgREST，避免把只读流量绕进函数。

---

## 3. 历史实现：CloudBase HTTP 云函数 `circles-api`

Android 版在切换到 Supabase 直连之前，曾用腾讯云开发 CloudBase 的 **HTTP 云函数** 做圈子中间层。源码保留在 Android 仓库 `cloudbase/functions/circles-api/index.js`（另有 `package.json`、`scf_bootstrap`），HarmonyOS 仓库未引入该目录。

### 3.1 运行模型

- 运行时：Node.js 原生 `http.createServer`，监听 `9000`（CloudBase HTTP 访问服务约定端口）。
- 身份：以 `service_role` 级别 API Key 访问 **CloudBase PG HTTP API**（`https://<TCB_ENV>.api.tcloudbasegateway.com/v1/rdb/rest`，PostgREST 兼容）与 **pgstore HTTP API**（`.../v1/storages/object/...`），客户端不持有数据库 / 存储密钥。
- 环境变量（部署时注入，不写源码）：

| 变量 | 说明 |
| --- | --- |
| `TCB_ENV` | CloudBase 环境 ID |
| `CLOUDBASE_APIKEY` | service_role 级别 API Key |

- CORS：不自行设置 `Access-Control-Allow-Origin`，交给 CloudBase HTTP 网关从安全域名白名单补全，避免拼出 `<origin>,*` 被浏览器拒绝。
- 请求体：`readJsonBody()` 限制 12 MB（上传图片 base64 可能较大）；上传函数内再限制图片 ≤ 8 MB。

### 3.2 路由设计

| 方法 | 路径 | 请求体 / 查询 | 行为 | 成功响应 |
| --- | --- | --- | --- | --- |
| `GET` | `/health` | — | 健康检查 | `200 {ok: true, ts}` |
| `GET` | `/posts` | `circle?`、`sort=latest\|hot`、`limit`（≤100，默认 20）、`offset`、`ownerId?` | 查 `circles_posts`；`hot` 按 `like_count.desc,created_at.desc`；带 `ownerId` 时补 `likedByMe` | `200 {posts: [...]}` |
| `POST` | `/posts` | `{circle, content, authorName, ownerId, images[]}` | 校验圈子合法（原四圈子集合）、内容与 `ownerId` 非空，插入 `circles_posts` | `201 {post}` |
| `POST` | `/delete` | `{postId, ownerId}` | 查行 → 校验 `row.owner_id === ownerId` → 依次删 likes、comments、post | `200 {postId, deleted: true}` |
| `POST` | `/like` | `{postId, ownerId, like}` | 确认帖子存在；`like=true` 时幂等插入 `circles_likes`（已存在不重复插）；`like=false` 删除该用户点赞；随后统计 `circles_likes` 行数并 `PATCH circles_posts.like_count` | `200 {postId, liked, likeCount}` |
| `POST` | `/upload` | `{base64, mime, name}` | base64 解码（≤ 8 MB），按 mime 定扩展名，key = `<Date.now>-<rand10>-<safeName>.<ext>`，上传到 `circles` 存储并返回 URL | `200 {key, url}` |
| 其它 | — | — | — | `404 {error: "Not Found"}` |

统一错误结构：`{error: "描述"}`；未捕获异常返回 `500`。`rowToPost()` 把数据库下划线字段（`owner_id / author_name / like_count / comment_count / created_at`）转成客户端 camelCase 结构。

### 3.3 为什么迁到 Supabase 直连

1. Supabase 原生提供 PostgREST 与 Storage public URL，读多写少的场景不需要中间层转发。
2. 减少一次云函数冷启动与部署链路，HarmonyOS 端直接 `http.createHttp()` 即可完成列表、发帖、点赞、上传。
3. 圈子、资料库、资料与头像三套 SQL 迁移统一在 Supabase 维护，Android / HarmonyOS 共用。

迁到直连后专门修复的问题：更新 `like_count` 必须用 `PATCH`（`POST /circles_posts` 是 INSERT，会因缺 `owner_id` 报 400），见 [SUPABASE.md](./SUPABASE.md) 第 6.2 节。

---

## 4. 可选演进设计：Supabase Edge Functions

当需要隐藏密钥与服务端校验时，用 Supabase Edge Functions（Deno / TypeScript）承接。**以下为设计稿，当前仓库未创建 `supabase/functions/`，也未部署。**

### 4.1 通用约定

| 项 | 约定 |
| --- | --- |
| 路径 | `https://<PROJECT>.supabase.co/functions/v1/<name>` |
| 请求头 | `apikey: <ANON_KEY>`、`Authorization: Bearer <JWT 或 ANON_KEY>`、`Content-Type: application/json` |
| 鉴权 | 写操作与 AI 代理开启 `verify_jwt`（接入 Supabase Auth 后校验用户 JWT，从 `auth.uid()` 取身份，不再信任 body 里的 `owner_id`） |
| 响应 | 成功：业务 JSON；失败：HTTP 4xx/5xx + `{ "error": { "code": "RATE_LIMITED", "message": "..." } }` |
| 跨域 | 函数内统一返回 `Access-Control-Allow-Origin: *` 与 `OPTIONS 204` |
| 服务端密钥 | 只放 `supabase secrets set`：`SUPABASE_SERVICE_ROLE_KEY`、`BREVO_API_KEY`、`BREVO_SENDER_EMAIL`、`BREVO_SENDER_NAME`、`DEEPSEEK_API_KEY`、`DEEPSEEK_MODEL`、`DEEPSEEK_BASE_URL`；不下发客户端 |
| 数据库访问 | 函数内用 `SUPABASE_SERVICE_ROLE_KEY` 访问 PostgREST（绕过 RLS）；用户态校验仍以 JWT 为准 |

### 4.2 函数清单

| 函数名 | 职责 | 客户端替代点 | 是否必须 |
| --- | --- | --- | --- |
| `mail-code` | 生成并发送邮箱验证码、校验验证码、频控 | `BrevoMailer.sendCode()`、`Login.ets` 本地比对 | 对外发布建议 |
| `ai-proxy` | 代理 DeepSeek 流式对话，隐藏 Key，可选配额 | `AiAssistant.stream()` | 对外发布建议 |
| `library-cleanup` | 资料删除：校验归属 → 删 Storage 对象 → 删表行 | `LibraryRemote.delete()` | 可选 |
| `circles-api` | 动态删除 / 图片上传的服务端版本（迁移第 3 节遗留实现） | `CirclesApi.deletePost()` 等 | 可选 |

### 4.3 `mail-code` 设计

接口：

```http
POST /functions/v1/mail-code
Content-Type: application/json

{ "action": "send", "email": "user@example.com", "purpose": "login" }
```

```http
POST /functions/v1/mail-code
{ "action": "verify", "email": "user@example.com", "code": "123456", "purpose": "login" }
```

| 动作 | 成功响应 | 失败响应 |
| --- | --- | --- |
| `send` | `200 { "ok": true, "ttl": 300 }` | `429 RATE_LIMITED`（同邮箱 60 秒内重复 / 单日超限）、`400 INVALID_EMAIL`、`502 MAIL_FAILED` |
| `verify` | `200 { "ok": true, "verified": true, "token": "<短期会话 JWT 或自定义签名>" }` | `400 CODE_EXPIRED`、`400 CODE_INVALID`、`429 TOO_MANY_ATTEMPTS` |

服务端流程（`send`）：

1. 校验邮箱格式；按 `email + purpose` 查 60 秒内是否已有未过期验证码，有则 `429`。
2. `crypto.getRandomValues` 生成 6 位数字码（不落明文），存 `code_hash = sha256(code + salt)`。
3. 写入 `mail_codes` 表（见 4.6），发送 Brevo 事务邮件；发送失败删除本次记录并返回 `502`。
4. 验证时取最新一条未过期记录，比较哈希，`attempts + 1`；成功后标记 `used_at`，超过 5 次错误直接作废。

环境变量：`BREVO_API_KEY`、`BREVO_SENDER_EMAIL`、`BREVO_SENDER_NAME`、`MAIL_CODE_SALT`、`SUPABASE_SERVICE_ROLE_KEY`。

客户端改造：`BrevoMailer.sendCode()` 改为请求 `.../functions/v1/mail-code`，客户端不再持有 Brevo Key，也不再在本地保存 / 比对验证码。

参考实现骨架（设计示例，文件未创建）：

```ts
// supabase/functions/mail-code/index.ts（设计示例，未部署）
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

const admin = createClient(
  Deno.env.get('SUPABASE_URL')!,
  Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
);

async function sha256Hex(text: string): Promise<string> {
  const buf = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, '0')).join('');
}

function genCode(): string {
  const arr = new Uint32Array(1);
  crypto.getRandomValues(arr);
  return String(100000 + (arr[0] % 900000));
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
  if (req.method !== 'POST') return json(405, { error: { code: 'METHOD_NOT_ALLOWED', message: 'POST only' } });

  const { action, email, purpose = 'login', code } = await req.json().catch(() => ({}));
  const mail = String(email || '').trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)) {
    return json(400, { error: { code: 'INVALID_EMAIL', message: '邮箱格式不正确' } });
  }
  const salt = Deno.env.get('MAIL_CODE_SALT') || 'unihub';
  const now = new Date();

  if (action === 'send') {
    const since = new Date(now.getTime() - 60_000).toISOString();
    const { data: recent } = await admin.from('mail_codes')
      .select('id').eq('email', mail).eq('purpose', purpose).gte('created_at', since).limit(1);
    if (recent && recent.length > 0) {
      return json(429, { error: { code: 'RATE_LIMITED', message: '发送过于频繁，请稍后再试' } });
    }
    const plain = genCode();
    const expires = new Date(now.getTime() + 300_000).toISOString();
    await admin.from('mail_codes').insert({
      email: mail, purpose, code_hash: await sha256Hex(plain + salt), expires_at: expires,
    });
    const res = await fetch('https://api.brevo.com/v3/smtp/email', {
      method: 'POST',
      headers: {
        'api-key': Deno.env.get('BREVO_API_KEY')!,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({
        sender: {
          email: Deno.env.get('BREVO_SENDER_EMAIL')!,
          name: Deno.env.get('BREVO_SENDER_NAME') || 'UniHub',
        },
        to: [{ email: mail }],
        subject: 'UniHub 登录验证码',
        htmlContent: `<p>你的验证码是 <b>${plain}</b>，5 分钟内有效。</p>`,
      }),
    });
    if (!res.ok) return json(502, { error: { code: 'MAIL_FAILED', message: '验证码发送失败' } });
    return json(200, { ok: true, ttl: 300 });
  }

  if (action === 'verify') {
    const { data: rows } = await admin.from('mail_codes')
      .select('id, code_hash, attempts, expires_at, used_at')
      .eq('email', mail).eq('purpose', purpose).is('used_at', null)
      .order('created_at', { ascending: false }).limit(1);
    const row = rows && rows[0];
    if (!row) return json(400, { error: { code: 'CODE_EXPIRED', message: '验证码已过期' } });
    if (row.attempts >= 5) return json(429, { error: { code: 'TOO_MANY_ATTEMPTS', message: '尝试次数过多' } });
    if (new Date(row.expires_at).getTime() < now.getTime()) {
      return json(400, { error: { code: 'CODE_EXPIRED', message: '验证码已过期' } });
    }
    if (String(code || '') !== '' && (await sha256Hex(String(code) + salt)) === row.code_hash) {
      await admin.from('mail_codes').update({ used_at: now.toISOString() }).eq('id', row.id);
      return json(200, { ok: true, verified: true });
    }
    await admin.from('mail_codes').update({ attempts: row.attempts + 1 }).eq('id', row.id);
    return json(400, { error: { code: 'CODE_INVALID', message: '验证码不正确' } });
  }

  return json(400, { error: { code: 'INVALID_ACTION', message: '支持 send / verify' } });
});
```

### 4.4 `ai-proxy` 设计

```http
POST /functions/v1/ai-proxy
Authorization: Bearer <用户 JWT 或 ANON_KEY>
Content-Type: application/json

{ "messages": [ { "role": "user", "content": "今天有什么课" } ] }
```

- 函数把 `messages` 转发到 `${DEEPSEEK_BASE_URL}/chat/completions`，固定 `stream: true`、`model: DEEPSEEK_MODEL`、`thinking: {type: "disabled"}`，把上游 SSE 原样透传（`Content-Type: text/event-stream`）。
- 客户端 `AiAssistant.stream()` 只需把 URL 换成函数地址、请求头换成 `apikey` + `Authorization`，不用再带 DeepSeek Key；SSE 解析逻辑不变。
- 限流：按 JWT 用户（或 `x-forwarded-for`）做每分钟请求数上限，超出返回 `429`；无登录态时回退本地规则回复不变。
- 环境变量：`DEEPSEEK_API_KEY`、`DEEPSEEK_MODEL`、`DEEPSEEK_BASE_URL`；不再向客户端打包 `DEEPSEEK_API_KEY`。

### 4.5 `library-cleanup` 设计

输入：`{ "id": "<library_items.id>" }`，用户身份取自校验过的 JWT（`email`）。

1. `GET /rest/v1/library_items?id=eq.<id>&select=id,owner_id,file_url`；不存在 → `404`，`owner_id !== email` → `403`。
2. 解析 `file_url` 中 `/object/public/library/<key>` 得到对象 key，`DELETE /storage/v1/object/library/<key>`（service_role）。
3. `DELETE /rest/v1/library_items?id=eq.<id>&owner_id=eq.<email>`。
4. 返回 `200 { ok: true }`。客户端成功后删除本机缓存文件。

### 4.6 新增表（仅云函数方案需要）

`mail_codes`（验证码存储，取代客户端本地生成）：

| 字段 | 类型 | 约束 / 默认 | 说明 |
| --- | --- | --- | --- |
| `id` | `BIGINT` | `GENERATED ALWAYS AS IDENTITY PRIMARY KEY` | 记录 ID |
| `email` | `TEXT` | `NOT NULL` | 目标邮箱（小写归一） |
| `purpose` | `TEXT` | `NOT NULL DEFAULT 'login'` | 用途：`login` / `bind` 等 |
| `code_hash` | `TEXT` | `NOT NULL` | `sha256(code + MAIL_CODE_SALT)` |
| `attempts` | `INTEGER` | `NOT NULL DEFAULT 0` | 校验失败次数 |
| `expires_at` | `TIMESTAMPTZ` | `NOT NULL` | 过期时间（默认 5 分钟） |
| `used_at` | `TIMESTAMPTZ` | `NULL` | 使用时间，非空即作废 |
| `created_at` | `TIMESTAMPTZ` | `NOT NULL DEFAULT now()` | 创建时间 |

```sql
CREATE TABLE IF NOT EXISTS public.mail_codes (
    id          BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    email       TEXT         NOT NULL,
    purpose     TEXT         NOT NULL DEFAULT 'login',
    code_hash   TEXT         NOT NULL,
    attempts    INTEGER      NOT NULL DEFAULT 0,
    expires_at  TIMESTAMPTZ  NOT NULL,
    used_at     TIMESTAMPTZ,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS idx_mail_codes_email ON public.mail_codes (email, created_at DESC);

-- 不对 anon 开放，函数用 service_role 读写
ALTER TABLE public.mail_codes ENABLE ROW LEVEL SECURITY;
GRANT ALL ON public.mail_codes TO service_role;
GRANT USAGE, SELECT ON SEQUENCE public.mail_codes_id_seq TO service_role;
```

### 4.7 部署命令（设计稿，未执行）

```bash
# 安装并登录 Supabase CLI
npm install -g supabase
supabase login
supabase link --project-ref <PROJECT_REF>

# 写入服务端密钥（不进入仓库）
supabase secrets set \
  BREVO_API_KEY=<BREVO_KEY> \
  BREVO_SENDER_EMAIL=<SENDER_EMAIL> \
  BREVO_SENDER_NAME=UniHub \
  MAIL_CODE_SALT=<RANDOM_SALT> \
  DEEPSEEK_API_KEY=<DEEPSEEK_KEY> \
  DEEPSEEK_MODEL=deepseek-flash \
  DEEPSEEK_BASE_URL=https://api.deepseek.com

# 部署函数（mail-code / ai-proxy 建议开启 JWT 校验；调试期可加 --no-verify-jwt）
supabase functions deploy mail-code
supabase functions deploy ai-proxy
supabase functions deploy library-cleanup
```

### 4.8 客户端接入顺序（建议）

1. 先上 `mail-code`：删掉客户端 `BREVO_API_KEY` 与本地验证码比对，`BrevoMailer` 改为调用函数。
2. 再上 `ai-proxy`：`AiAssistant` 切换 URL，客户端移除 `DEEPSEEK_API_KEY`。
3. 接入 Supabase Auth 后启用 `verify_jwt`，把圈子 / 资料库的 RLS 从 `USING (true)` 收紧为基于 `auth.uid()` 的策略。
4. 最后把删除类多步操作迁到 `library-cleanup` / `circles-api`，保证多表与 Storage 的一致性。
