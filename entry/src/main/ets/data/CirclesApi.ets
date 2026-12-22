import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { Config } from '../common/Config';
import { httpText } from '../common/Http';
import { jArr, jBool, jInt, jObj, jStr, parseJson } from '../common/JsonUtil';
import { ProfileApi, UserProfile } from './ProfileApi';

/** 圈子动态（对应 Android CirclesApi.RemotePost） */
export class RemotePost {
  id: number;
  circle: string;
  authorName: string;
  ownerId: string;
  content: string;
  images: string[];
  likeCount: number;
  commentCount: number;
  createdAt: string;
  likedByMe: boolean;
  authorAvatar: string;

  constructor(id: number, circle: string, authorName: string, ownerId: string, content: string,
    images: string[], likeCount: number, commentCount: number, createdAt: string,
    likedByMe: boolean = false, authorAvatar: string = '') {
    this.id = id;
    this.circle = circle;
    this.authorName = authorName;
    this.ownerId = ownerId;
    this.content = content;
    this.images = images;
    this.likeCount = likeCount;
    this.commentCount = commentCount;
    this.createdAt = createdAt;
    this.likedByMe = likedByMe;
    this.authorAvatar = authorAvatar;
  }
}

/** 圈子名称统一：旧数据里的「考研互助」视作改名后的「学习互助」 */
export function normalizeCircle(name: string): string {
  const s = name.trim();
  return s === '考研互助' ? '学习互助' : s;
}

/** 某圈子在库里可能存在的历史名称（改名前后的值都查） */
function circleAliases(name: string): string[] {
  const s = name.trim();
  if (s === '学习互助') {
    return ['学习互助', '考研互助'];
  }
  return [s];
}

function methodOf(m: string): http.RequestMethod {
  if (m === 'POST') {
    return http.RequestMethod.POST;
  }
  if (m === 'DELETE') {
    return http.RequestMethod.DELETE;
  }
  if (m === 'PATCH') {
    return http.RequestMethod.PATCH;
  }
  return http.RequestMethod.GET;
}

/**
 * 圈子数据客户端 —— Supabase 版（PostgREST + Storage）。
 * 对应 Android CirclesApi，仍用 @kit.NetworkKit 手写请求。
 */
export class CirclesApi {
  private static readonly base: string = Config.SUPABASE_URL.trim().replace(/\/+$/, '');
  private static readonly anonKey: string = Config.SUPABASE_ANON_KEY.trim();

  private static restBase(): string {
    return CirclesApi.base + '/rest/v1';
  }

  private static storageBase(): string {
    return CirclesApi.base + '/storage/v1';
  }

  private static ensureConfigured(): void {
    if (CirclesApi.base.length === 0 || CirclesApi.base === 'https://YOUR_PROJECT.supabase.co') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_URL');
    }
    if (CirclesApi.anonKey.length === 0 || CirclesApi.anonKey === 'YOUR_SUPABASE_ANON_KEY') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_ANON_KEY');
    }
  }

  private static describeError(text: string): string {
    const o = jObj(parseJson(text));
    if (o === null) {
      return text;
    }
    const keys = ['message', 'hint', 'details', 'code'];
    for (let i = 0; i < keys.length; i++) {
      const s = jStr(o[keys[i]]);
      if (s.length > 0) {
        return s;
      }
    }
    return text;
  }

  /** 通用 PostgREST 请求。prefer 传 return=representation / resolution=ignore-duplicates / return=minimal */
  private static async request(method: string, path: string, body: string | undefined = undefined,
    prefer: string | undefined = undefined): Promise<string> {
    CirclesApi.ensureConfigured();
    const headers: Record<string, string> = {
      'apikey': CirclesApi.anonKey,
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8'
    };
    if (prefer !== undefined) {
      headers['Prefer'] = prefer;
    }
    const resp = await httpText(CirclesApi.restBase() + path, methodOf(method), headers, body, 15000);
    if (resp.code < 200 || resp.code >= 300) {
      const d = CirclesApi.describeError(resp.body);
      throw new Error('Supabase 返回 ' + resp.code + ': ' + d.substring(0, 200));
    }
    return resp.body;
  }

  private static post(path: string, body: Record<string, Object>, prefer: string = 'return=minimal'): Promise<string> {
    return CirclesApi.request('POST', path, JSON.stringify(body), prefer);
  }

  private static parsePosts(arr: Object[]): RemotePost[] {
    const out: RemotePost[] = [];
    for (let i = 0; i < arr.length; i++) {
      const o = jObj(arr[i]);
      if (o === null) {
        continue;
      }
      const imgs: string[] = [];
      const imgArr = jArr(o['images']);
      if (imgArr !== null) {
        for (let j = 0; j < imgArr.length; j++) {
          const u = jStr(imgArr[j]);
          if (u.length > 0) {
            imgs.push(u);
          }
        }
      }
      out.push(new RemotePost(
        jInt(o['id'], 0),
        normalizeCircle(jStr(o['circle'])),
        jStr(o['author_name']),
        jStr(o['owner_id']),
        jStr(o['content']),
        imgs,
        jInt(o['like_count'], 0),
        jInt(o['comment_count'], 0),
        jStr(o['created_at'])
      ));
    }
    return out;
  }

  /** 动态序列化成路由参数用的 JSON */
  static encodePost(p: RemotePost): string {
    const dto: Record<string, Object> = {
      'id': p.id,
      'circle': p.circle,
      'authorName': p.authorName,
      'ownerId': p.ownerId,
      'content': p.content,
      'images': p.images,
      'likeCount': p.likeCount,
      'commentCount': p.commentCount,
      'createdAt': p.createdAt,
      'likedByMe': p.likedByMe,
      'authorAvatar': p.authorAvatar
    };
    return JSON.stringify(dto);
  }

  /** 从路由参数 JSON 还原动态 */
  static decodePost(text: string): RemotePost | null {
    if (text.trim().length === 0) {
      return null;
    }
    const o = jObj(parseJson(text));
    if (o === null) {
      return null;
    }
    const imgs: string[] = [];
    const arr = jArr(o['images']);
    if (arr !== null) {
      for (let i = 0; i < arr.length; i++) {
        const u = jStr(arr[i]);
        if (u.length > 0) {
          imgs.push(u);
        }
      }
    }
    return new RemotePost(
      jInt(o['id'], 0),
      normalizeCircle(jStr(o['circle'])),
      jStr(o['authorName']),
      jStr(o['ownerId']),
      jStr(o['content']),
      imgs,
      jInt(o['likeCount'], 0),
      jInt(o['commentCount'], 0),
      jStr(o['createdAt']),
      jBool(o['likedByMe'], false),
      jStr(o['authorAvatar'])
    );
  }

  /** 用 profiles 表补齐头像与最新昵称；表未建或查询失败时原样返回，保证圈子流不中断 */
  private static async enrich(posts: RemotePost[]): Promise<RemotePost[]> {
    if (posts.length === 0) {
      return posts;
    }
    const ids: string[] = [];
    for (let i = 0; i < posts.length; i++) {
      const id = posts[i].ownerId.trim();
      if (id.length > 0 && ids.indexOf(id) < 0) {
        ids.push(id);
      }
    }
    if (ids.length === 0) {
      return posts;
    }
    let profiles: Map<string, UserProfile>;
    try {
      profiles = await ProfileApi.getMap(ids);
    } catch (e) {
      return posts;
    }
    for (let i = 0; i < posts.length; i++) {
      const pf = profiles.get(posts[i].ownerId);
      if (pf !== undefined) {
        if (pf.displayName.trim().length > 0) {
          posts[i].authorName = pf.displayName;
        }
        posts[i].authorAvatar = pf.avatarUrl;
      }
    }
    return posts;
  }

  /** 拉动态列表。circle 为空表示全部；sort = latest | hot；ownerId 用于返回「我是否点过赞」 */
  static async listPosts(circle: string, sort: string, ownerId: string = '', limit: number = 30,
    offset: number = 0): Promise<RemotePost[]> {
    let qs = 'select=*';
    qs += '&order=' + (sort === 'hot' ? 'like_count.desc,created_at.desc' : 'created_at.desc');
    qs += '&limit=' + limit + '&offset=' + offset;
    const cName = normalizeCircle(circle);
    if (cName.length > 0) {
      const aliases = circleAliases(cName);
      if (aliases.length === 1) {
        qs += '&circle=eq.' + encodeURIComponent(aliases[0]);
      } else {
        qs += '&circle=in.(' + encodeURIComponent('"' + aliases.join('","') + '"') + ')';
      }
    }

    const rows = jArr(parseJson(await CirclesApi.request('GET', '/circles_posts?' + qs)));
    const posts = CirclesApi.parsePosts(rows === null ? [] : rows);

    if (ownerId.trim().length > 0 && posts.length > 0) {
      const ids: string[] = [];
      for (let i = 0; i < posts.length; i++) {
        ids.push('' + posts[i].id);
      }
      const likedRaw = await CirclesApi.request('GET',
        '/circles_likes?post_id=in.(' + ids.join(',') + ')&owner_id=eq.' + encodeURIComponent(ownerId) +
          '&select=post_id');
      const likedRows = jArr(parseJson(likedRaw));
      const likedSet: number[] = [];
      if (likedRows !== null) {
        for (let i = 0; i < likedRows.length; i++) {
          const o = jObj(likedRows[i]);
          if (o !== null) {
            likedSet.push(jInt(o['post_id'], 0));
          }
        }
      }
      for (let i = 0; i < posts.length; i++) {
        posts[i].likedByMe = likedSet.indexOf(posts[i].id) >= 0;
      }
    }
    return CirclesApi.enrich(posts);
  }

  /** 某个用户发表的全部动态（发帖人主页用），按时间倒序 */
  static async listPostsByOwner(ownerId: string, limit: number = 100): Promise<RemotePost[]> {
    const id = ownerId.trim();
    if (id.length === 0) {
      return [];
    }
    let qs = 'select=*&owner_id=eq.' + encodeURIComponent(id);
    qs += '&order=created_at.desc&limit=' + limit;
    const rows = jArr(parseJson(await CirclesApi.request('GET', '/circles_posts?' + qs)));
    const posts = CirclesApi.parsePosts(rows === null ? [] : rows);
    return CirclesApi.enrich(posts);
  }

  /** 发布动态，返回新建的 post id */
  static async publish(circle: string, content: string, authorName: string, ownerId: string,
    images: string[]): Promise<number> {
    const body: Record<string, Object> = {
      'circle': circle,
      'content': content,
      'author_name': authorName,
      'owner_id': ownerId,
      'images': images
    };
    const text = await CirclesApi.post('/circles_posts?select=*', body, 'return=representation');
    const arr = jArr(parseJson(text));
    if (arr !== null && arr.length > 0) {
      const o = jObj(arr[0]);
      return o === null ? 0 : jInt(o['id'], 0);
    }
    return 0;
  }

  /** 点赞 / 取消点赞，返回最新 likeCount */
  static async like(postId: number, ownerId: string, like: boolean): Promise<number> {
    const exRaw = await CirclesApi.request('GET',
      '/circles_likes?post_id=eq.' + postId + '&owner_id=eq.' + encodeURIComponent(ownerId) + '&select=id');
    const exArr = jArr(parseJson(exRaw));
    const existing = exArr === null ? 0 : exArr.length;
    if (like && existing === 0) {
      const body: Record<string, Object> = { 'post_id': postId, 'owner_id': ownerId };
      await CirclesApi.post('/circles_likes', body, 'resolution=ignore-duplicates');
    } else if (!like && existing > 0) {
      await CirclesApi.request('DELETE',
        '/circles_likes?post_id=eq.' + postId + '&owner_id=eq.' + encodeURIComponent(ownerId));
    }

    const cntRaw = await CirclesApi.request('GET', '/circles_likes?post_id=eq.' + postId + '&select=id');
    const cntArr = jArr(parseJson(cntRaw));
    const likeCount = cntArr === null ? 0 : cntArr.length;
    // 更新已有动态的 like_count 必须用 PATCH（POST 是 INSERT，会插入一条缺 owner_id 的新行报 400）
    const patch: Record<string, Object> = { 'like_count': likeCount };
    await CirclesApi.request('PATCH', '/circles_posts?id=eq.' + postId, JSON.stringify(patch), 'return=minimal');
    return likeCount;
  }

  /** 删除自己的动态（URL 过滤 owner_id 实现本人校验） */
  static async deletePost(postId: number, ownerId: string): Promise<void> {
    const rowsRaw = await CirclesApi.request('GET',
      '/circles_posts?id=eq.' + postId + '&owner_id=eq.' + encodeURIComponent(ownerId) + '&select=id');
    const rows = jArr(parseJson(rowsRaw));
    if (rows === null || rows.length === 0) {
      throw new Error('无权删除该动态或动态不存在');
    }
    await CirclesApi.request('DELETE', '/circles_likes?post_id=eq.' + postId);
    await CirclesApi.request('DELETE', '/circles_comments?post_id=eq.' + postId);
    await CirclesApi.request('DELETE',
      '/circles_posts?id=eq.' + postId + '&owner_id=eq.' + encodeURIComponent(ownerId));
  }

  /** 上传图片（base64）到 Supabase Storage 的 circles bucket，返回公开 URL */
  static async uploadImage(base64: string, mime: string, name: string): Promise<string> {
    CirclesApi.ensureConfigured();
    const safeMime = (mime.trim().length === 0 ? 'image/jpeg' : mime).toLowerCase();
    let ext = 'jpg';
    if (safeMime === 'image/png') {
      ext = 'png';
    } else if (safeMime === 'image/webp') {
      ext = 'webp';
    } else if (safeMime === 'image/gif') {
      ext = 'gif';
    }
    let stem = name.replace(new RegExp('[^a-zA-Z0-9_-]', 'g'), '');
    if (stem.length > 24) {
      stem = stem.substring(0, 24);
    }
    if (stem.length === 0) {
      stem = 'img';
    }
    const key = Date.now() + '-' + Math.floor(Math.random() * 1e9) + '-' + stem + '.' + ext;

    const helper = new util.Base64Helper();
    const buf = helper.decodeSync(base64);
    if (buf.length === 0) {
      throw new Error('empty image');
    }
    if (buf.length > 8 * 1024 * 1024) {
      throw new Error('image too large (max 8MB)');
    }

    const req = http.createHttp();
    try {
      const opts: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: {
          'apikey': CirclesApi.anonKey,
          'Content-Type': safeMime,
          'x-upsert': 'false'
        },
        extraData: buf.buffer as ArrayBuffer,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000
      };
      const res = await req.request(CirclesApi.storageBase() + '/object/circles/' + key, opts);
      if (res.responseCode < 200 || res.responseCode >= 300) {
        const err = typeof res.result === 'string' ? res.result : JSON.stringify(res.result);
        throw new Error('Supabase Storage 返回 ' + res.responseCode + ': ' +
          CirclesApi.describeError(err).substring(0, 200));
      }
    } finally {
      req.destroy();
    }
    return CirclesApi.storageBase() + '/object/public/circles/' + key;
  }
}
