import { http } from '@kit.NetworkKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { Config } from '../common/Config';
import { httpText } from '../common/Http';
import { jArr, jInt, jObj, jStr, parseJson } from '../common/JsonUtil';

/** 与 library_items 表一一对应的一行（对应 Android LibraryRemote.Row） */
export class LibraryRow {
  id: string;
  category: string;
  title: string;
  description: string;
  fileName: string;
  fileUrl: string;
  size: number;
  uploader: string;
  ownerId: string;
  createdAt: number;

  constructor(id: string, category: string, title: string, description: string, fileName: string,
    fileUrl: string, size: number, uploader: string, ownerId: string, createdAt: number) {
    this.id = id;
    this.category = category;
    this.title = title;
    this.description = description;
    this.fileName = fileName;
    this.fileUrl = fileUrl;
    this.size = size;
    this.uploader = uploader;
    this.ownerId = ownerId;
    this.createdAt = createdAt;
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
  return http.RequestMethod.GET;
}

/** Supabase timestamptz（如 2026-12-20T05:30:00.123456+00:00）→ 毫秒时间戳 */
function parseIsoTime(raw: string): number {
  const s = raw.trim();
  if (s.length < 19) {
    return 0;
  }
  const t = new Date(s.substring(0, 19) + (s.endsWith('Z') || s.length < 20 ? 'Z' : s.substring(19))).getTime();
  return Number.isNaN(t) ? 0 : t;
}

function extOfName(fileName: string): string {
  const dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot >= fileName.length - 1) {
    return '';
  }
  let e = fileName.substring(dot + 1).replace(new RegExp('[^A-Za-z0-9]', 'g'), '');
  return e.length > 8 ? e.substring(0, 8) : e;
}

/**
 * 资料库服务端（对应 Android LibraryRemote）：
 * 表：public.library_items；文件：storage bucket `library`（public）。
 */
export class LibraryRemote {
  private static readonly base: string = Config.SUPABASE_URL.trim().replace(/\/+$/, '');
  private static readonly anonKey: string = Config.SUPABASE_ANON_KEY.trim();

  private static restBase(): string {
    return LibraryRemote.base + '/rest/v1';
  }

  private static storageBase(): string {
    return LibraryRemote.base + '/storage/v1';
  }

  private static ensureConfigured(): void {
    if (LibraryRemote.base.length === 0 || LibraryRemote.base === 'https://YOUR_PROJECT.supabase.co') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_URL');
    }
    if (LibraryRemote.anonKey.length === 0 || LibraryRemote.anonKey === 'YOUR_SUPABASE_ANON_KEY') {
      throw new Error('未配置 Supabase：请在 Config.ets 写 SUPABASE_ANON_KEY');
    }
  }

  private static describeError(text: string): string {
    const o = jObj(parseJson(text));
    if (o === null) {
      return text;
    }
    const keys: string[] = ['message', 'hint', 'details', 'error'];
    for (let i = 0; i < keys.length; i++) {
      const s = jStr(o[keys[i]]);
      if (s.length > 0) {
        return s;
      }
    }
    return text;
  }

  /** 把「没跑建库 SQL」的原始报错翻译成一句能照做的提示 */
  private static explainError(text: string): string {
    const msg = LibraryRemote.describeError(text);
    const lower = msg.toLowerCase();
    if (lower.indexOf('bucket not found') >= 0 || lower.indexOf('nosuchbucket') >= 0) {
      return '服务端缺少 library 存储桶：请在 Supabase SQL Editor 运行 supabase/migrations/20261220140000_library_items.sql';
    }
    if (msg.indexOf('library_items') >= 0 || text.indexOf('PGRST205') >= 0) {
      return '服务端缺少 library_items 表：请在 Supabase SQL Editor 运行 supabase/migrations/20261220140000_library_items.sql';
    }
    return msg;
  }

  private static async request(method: string, path: string, body: string | undefined = undefined,
    prefer: string | undefined = undefined): Promise<string> {
    LibraryRemote.ensureConfigured();
    const headers: Record<string, string> = {
      'apikey': LibraryRemote.anonKey,
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8'
    };
    if (prefer !== undefined) {
      headers['Prefer'] = prefer;
    }
    const resp = await httpText(LibraryRemote.restBase() + path, methodOf(method), headers, body, 20000);
    if (resp.code < 200 || resp.code >= 300) {
      throw new Error('Supabase 返回 ' + resp.code + ': ' + LibraryRemote.explainError(resp.body).substring(0, 300));
    }
    return resp.body;
  }

  private static parseRow(o: Record<string, Object>): LibraryRow {
    return new LibraryRow(
      jStr(o['id']),
      jStr(o['category']),
      jStr(o['title']),
      jStr(o['description']),
      jStr(o['file_name']),
      jStr(o['file_url']),
      jInt(o['size'], 0),
      jStr(o['uploader']),
      jStr(o['owner_id']),
      parseIsoTime(jStr(o['created_at']))
    );
  }

  /** 拉取全部上传资料（按上传时间倒序） */
  static async list(limit: number = 200): Promise<LibraryRow[]> {
    const text = await LibraryRemote.request('GET',
      '/library_items?select=*&order=created_at.desc&limit=' + limit);
    const arr = jArr(parseJson(text));
    const out: LibraryRow[] = [];
    if (arr === null) {
      return out;
    }
    for (let i = 0; i < arr.length; i++) {
      const o = jObj(arr[i]);
      if (o === null) {
        continue;
      }
      const row = LibraryRemote.parseRow(o);
      if (row.id.length === 0) {
        continue;
      }
      out.push(row);
    }
    return out;
  }

  /**
   * 上传文件到 Storage 并登记元数据。
   * sourcePath 是已复制到沙箱的本地文件路径。
   */
  static async upload(id: string, category: string, title: string, description: string,
    sourcePath: string, fileName: string, mime: string, uploader: string, ownerId: string): Promise<LibraryRow> {
    LibraryRemote.ensureConfigured();
    const safeMime = mime.trim().length === 0 ? 'application/octet-stream' : mime;
    const ext = extOfName(fileName);
    const key = ext.length === 0 ? id : id + '.' + ext;
    const publicUrl = LibraryRemote.storageBase() + '/object/public/library/' + key;

    let len = 0;
    try {
      len = fs.statSync(sourcePath).size;
    } catch (err) {
      throw new Error('文件内容为空');
    }
    if (len <= 0) {
      throw new Error('文件内容为空');
    }

    // 1) 文件本体 → Storage bucket `library`
    const buf = new ArrayBuffer(len);
    const f = fs.openSync(sourcePath, fs.OpenMode.READ_ONLY);
    try {
      const n = fs.readSync(f.fd, buf);
      if (n < len) {
        throw new Error('读取文件失败');
      }
    } finally {
      fs.closeSync(f);
    }
    const req = http.createHttp();
    try {
      const opts: http.HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: {
          'apikey': LibraryRemote.anonKey,
          'Content-Type': safeMime,
          'x-upsert': 'true'
        },
        extraData: buf,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 15000,
        readTimeout: 300000
      };
      const res = await req.request(
        LibraryRemote.storageBase() + '/object/library/' + encodeURIComponent(key), opts);
      if (res.responseCode < 200 || res.responseCode >= 300) {
        const err = typeof res.result === 'string' ? res.result : JSON.stringify(res.result);
        throw new Error('文件上传失败（HTTP ' + res.responseCode + '）：' +
          LibraryRemote.explainError(err).substring(0, 300));
      }
    } finally {
      req.destroy();
    }

    // 2) 元数据 → library_items 表
    const body: Record<string, Object> = {
      'id': id,
      'category': category,
      'title': title,
      'description': description,
      'file_name': fileName,
      'file_url': publicUrl,
      'size': len,
      'uploader': uploader,
      'owner_id': ownerId
    };
    const text = await LibraryRemote.request('POST', '/library_items?select=*', JSON.stringify(body),
      'return=representation');
    const arr = jArr(parseJson(text));
    if (arr !== null && arr.length > 0) {
      const o = jObj(arr[0]);
      if (o !== null) {
        const row = LibraryRemote.parseRow(o);
        return new LibraryRow(
          row.id.length > 0 ? row.id : id,
          row.category.length > 0 ? row.category : category,
          row.title.length > 0 ? row.title : title,
          row.description,
          row.fileName.length > 0 ? row.fileName : fileName,
          row.fileUrl.length > 0 ? row.fileUrl : publicUrl,
          row.size > 0 ? row.size : len,
          row.uploader.length > 0 ? row.uploader : uploader,
          row.ownerId.length > 0 ? row.ownerId : ownerId,
          row.createdAt > 0 ? row.createdAt : Date.now()
        );
      }
    }
    return new LibraryRow(id, category, title, description, fileName, publicUrl, len, uploader,
      ownerId, Date.now());
  }

  /** 删除资料：表行按 id + owner_id 过滤（本人校验），再删 Storage 里的文件 */
  static async delete(id: string, ownerId: string, fileUrl: string): Promise<void> {
    const rowsRaw = await LibraryRemote.request('GET',
      '/library_items?id=eq.' + encodeURIComponent(id) + '&owner_id=eq.' + encodeURIComponent(ownerId) +
        '&select=id');
    const rows = jArr(parseJson(rowsRaw));
    if (rows === null || rows.length === 0) {
      throw new Error('无权删除该资料或资料不存在');
    }
    await LibraryRemote.request('DELETE',
      '/library_items?id=eq.' + encodeURIComponent(id) + '&owner_id=eq.' + encodeURIComponent(ownerId));
    const marker = '/object/public/library/';
    const idx = fileUrl.indexOf(marker);
    if (idx >= 0) {
      const key = fileUrl.substring(idx + marker.length);
      if (key.length > 0) {
        try {
          await LibraryRemote.deleteObject(key);
        } catch (err) {
        }
      }
    }
  }

  private static async deleteObject(key: string): Promise<void> {
    const headers: Record<string, string> = {
      'apikey': LibraryRemote.anonKey
    };
    await httpText(LibraryRemote.storageBase() + '/object/library/' + encodeURIComponent(key),
      http.RequestMethod.DELETE, headers, undefined, 20000);
  }
}
