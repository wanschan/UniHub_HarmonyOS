import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { Config } from '../common/Config';
import { httpText } from '../common/Http';
import { jArr, jObj, jStr, parseJson } from '../common/JsonUtil';

/** 用户资料（对应 Android ProfileApi.UserProfile） */
export class UserProfile {
  ownerId: string;
  displayName: string;
  avatarUrl: string;

  constructor(ownerId: string, displayName: string = '', avatarUrl: string = '') {
    this.ownerId = ownerId;
    this.displayName = displayName;
    this.avatarUrl = avatarUrl;
  }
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
  if (m === 'PUT') {
    return http.RequestMethod.PUT;
  }
  return http.RequestMethod.GET;
}

function describeError(text: string): string {
  const o = jObj(parseJson(text));
  if (o === null) {
    return text;
  }
  const keys: string[] = ['message', 'hint', 'details', 'code'];
  for (let i = 0; i < keys.length; i++) {
    const s = jStr(o[keys[i]]);
    if (s.length > 0) {
      return s;
    }
  }
  return text;
}

/**
 * 用户资料客户端 —— Supabase 版（对应 Android ProfileApi）。
 * 表：public.profiles（owner_id / display_name / avatar_url）
 * 图片：storage bucket `avatars`（public）
 */
export class ProfileApi {
  private static readonly base: string = Config.SUPABASE_URL.trim().replace(/\/+$/, '');
  private static readonly anonKey: string = Config.SUPABASE_ANON_KEY.trim();

  private static restBase(): string {
    return ProfileApi.base + '/rest/v1';
  }

  private static storageBase(): string {
    return ProfileApi.base + '/storage/v1';
  }

  private static ensureConfigured(): void {
    if (ProfileApi.base.length === 0 || ProfileApi.base === 'https://YOUR_PROJECT.supabase.co') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_URL');
    }
    if (ProfileApi.anonKey.length === 0 || ProfileApi.anonKey === 'YOUR_SUPABASE_ANON_KEY') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_ANON_KEY');
    }
  }

  private static async request(method: string, path: string, body: string | undefined = undefined,
    prefer: string | undefined = undefined): Promise<string> {
    ProfileApi.ensureConfigured();
    const headers: Record<string, string> = {
      'apikey': ProfileApi.anonKey,
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8'
    };
    if (prefer !== undefined) {
      headers['Prefer'] = prefer;
    }
    const resp = await httpText(ProfileApi.restBase() + path, methodOf(method), headers, body, 15000);
    if (resp.code < 200 || resp.code >= 300) {
      throw new Error('Supabase 返回 ' + resp.code + ': ' + describeError(resp.body).substring(0, 200));
    }
    return resp.body;
  }

  private static parse(o: Record<string, Object>): UserProfile {
    return new UserProfile(jStr(o['owner_id']), jStr(o['display_name']), jStr(o['avatar_url']));
  }

  /** 读单个用户资料；表不存在或没有该行时返回 null */
  static async get(ownerId: string): Promise<UserProfile | null> {
    const id = ownerId.trim();
    if (id.length === 0) {
      return null;
    }
    const raw = await ProfileApi.request('GET',
      '/profiles?owner_id=eq.' + encodeURIComponent(id) + '&select=*&limit=1');
    const rows = jArr(parseJson(raw));
    if (rows === null || rows.length === 0) {
      return null;
    }
    const o = jObj(rows[0]);
    return o === null ? null : ProfileApi.parse(o);
  }

  /** 按 owner_id 批量读，供动态流一次补齐头像 / 最新昵称；失败时返回空表（降级） */
  static async getMap(ownerIds: string[]): Promise<Map<string, UserProfile>> {
    const out: Map<string, UserProfile> = new Map<string, UserProfile>();
    const ids: string[] = [];
    for (let i = 0; i < ownerIds.length; i++) {
      const id = ownerIds[i].trim();
      if (id.length > 0 && ids.indexOf(id) < 0) {
        ids.push(id);
      }
    }
    if (ids.length === 0) {
      return out;
    }
    let inList = '';
    for (let i = 0; i < ids.length; i++) {
      if (i > 0) {
        inList += ',';
      }
      inList += '"' + ids[i].replace(new RegExp('"', 'g'), '\\"') + '"';
    }
    try {
      const raw = await ProfileApi.request('GET',
        '/profiles?owner_id=in.(' + encodeURIComponent(inList) + ')&select=*');
      const rows = jArr(parseJson(raw));
      if (rows !== null) {
        for (let i = 0; i < rows.length; i++) {
          const o = jObj(rows[i]);
          if (o === null) {
            continue;
          }
          const p = ProfileApi.parse(o);
          if (p.ownerId.length > 0) {
            out.set(p.ownerId, p);
          }
        }
      }
    } catch (err) {
      return new Map<string, UserProfile>();
    }
    return out;
  }

  /** 写入 / 更新资料（PostgREST upsert）。avatarUrl 传空串等于恢复默认头像。 */
  static save(ownerId: string, displayName: string, avatarUrl: string): Promise<string> {
    const id = ownerId.trim();
    if (id.length === 0) {
      return Promise.resolve('');
    }
    const body: Record<string, Object> = {
      'owner_id': id,
      'display_name': displayName,
      'avatar_url': avatarUrl
    };
    return ProfileApi.request('POST', '/profiles?on_conflict=owner_id', JSON.stringify(body),
      'resolution=merge-duplicates,return=minimal');
  }

  /** 上传头像到 avatars bucket，返回公开 URL */
  static async uploadAvatar(base64: string, mime: string, ownerId: string): Promise<string> {
    ProfileApi.ensureConfigured();
    const safeMime = (mime.trim().length === 0 ? 'image/jpeg' : mime).toLowerCase();
    let ext = 'jpg';
    if (safeMime === 'image/png') {
      ext = 'png';
    } else if (safeMime === 'image/webp') {
      ext = 'webp';
    } else if (safeMime === 'image/gif') {
      ext = 'gif';
    }
    const helper = new util.Base64Helper();
    const bytes = helper.decodeSync(base64);
    if (bytes.length === 0) {
      throw new Error('empty image');
    }
    if (bytes.length > 4 * 1024 * 1024) {
      throw new Error('image too large (max 4MB)');
    }
    let h = 0;
    for (let i = 0; i < ownerId.length; i++) {
      h = (h * 31 + ownerId.charCodeAt(i)) % 2147483647;
    }
    h = h < 0 ? -h : h;
    const key = 'avatar-' + h + '-' + Date.now() + '.' + ext;

    const req = http.createHttp();
    try {
      const opts: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: {
          'apikey': ProfileApi.anonKey,
          'Content-Type': safeMime,
          'x-upsert': 'true'
        },
        extraData: bytes.buffer as ArrayBuffer,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 30000
      };
      const res = await req.request(ProfileApi.storageBase() + '/object/avatars/' + encodeURIComponent(key), opts);
      if (res.responseCode < 200 || res.responseCode >= 300) {
        const err = typeof res.result === 'string' ? res.result : JSON.stringify(res.result);
        throw new Error('Supabase Storage 返回 ' + res.responseCode + ': ' +
          describeError(err).substring(0, 200));
      }
    } finally {
      req.destroy();
    }
    return ProfileApi.storageBase() + '/object/public/avatars/' + key;
  }
}
