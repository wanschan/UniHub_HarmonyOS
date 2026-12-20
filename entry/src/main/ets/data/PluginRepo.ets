import { fileIo as fs } from '@kit.CoreFileKit';
import { http } from '@kit.NetworkKit';
import { Config } from '../common/Config';
import { Prefs } from '../common/Prefs';
import { AppCtx } from '../common/AppCtx';
import { httpText } from '../common/Http';
import { jArr, jInt, jObj, jStr, jStrList, parseJson } from '../common/JsonUtil';

/** 远程插件元信息（对应 Android PluginRepo.PluginMeta） */
export class PluginMeta {
  id: string;
  name: string;
  desc: string;
  icon: string;
  tone: string;
  version: number;
  entry: string;
  dev: string;
  cat: string;
  date: string;
  tags: string[];

  constructor(id: string, name: string, desc: string, icon: string, tone: string, version: number,
    entry: string, dev: string = 'UniHub 官方', cat: string = '实用工具', date: string = '',
    tags: string[] = []) {
    this.id = id;
    this.name = name;
    this.desc = desc;
    this.icon = icon;
    this.tone = tone;
    this.version = version;
    this.entry = entry;
    this.dev = dev;
    this.cat = cat;
    this.date = date;
    this.tags = tags;
  }
}

/**
 * 远程插件仓库：插件内容放在 GitHub Pages 上，客户端按需下载到本地 filesDir。
 * 对应 Android PluginRepo。
 */
export class PluginRepo {
  static readonly BASE: string = Config.PLUGIN_REPO_BASE.trim().replace(/\/+$/, '') + '/';

  private static readonly K_VERSION_PREFIX: string = 'plugin_repo:v:';

  static parseManifest(text: string): PluginMeta[] {
    const root = jObj(parseJson(text));
    if (root === null) {
      return [];
    }
    const arr = jArr(root['plugins']);
    if (arr === null) {
      return [];
    }
    const out: PluginMeta[] = [];
    for (let i = 0; i < arr.length; i++) {
      const o = jObj(arr[i]);
      if (o === null) {
        continue;
      }
      const id = jStr(o['id']);
      const entry = jStr(o['entry']);
      if (id.length === 0 || entry.length === 0) {
        continue;
      }
      const tags = jStrList(o['tags']);
      out.push(new PluginMeta(
        id,
        jStr(o['name']).length > 0 ? jStr(o['name']) : id,
        jStr(o['desc']),
        jStr(o['icon']).length > 0 ? jStr(o['icon']) : 'package',
        jStr(o['tone']).length > 0 ? jStr(o['tone']) : 'ink',
        jInt(o['version'], 1),
        entry,
        jStr(o['dev']).length > 0 ? jStr(o['dev']) : 'UniHub 官方',
        jStr(o['cat']).length > 0 ? jStr(o['cat']) : '实用工具',
        jStr(o['date']),
        tags
      ));
    }
    return out;
  }

  /** 拉取远端 manifest */
  static async fetchManifest(): Promise<PluginMeta[]> {
    const resp = await httpText(PluginRepo.BASE + 'manifest.json', http.RequestMethod.GET,
      { 'Accept': 'application/json' }, undefined, 15000);
    if (resp.code < 200 || resp.code >= 300) {
      throw new Error('仓库返回 ' + resp.code);
    }
    return PluginRepo.parseManifest(resp.body);
  }

  // ------------------------------------------------------------ 本地文件

  private static pluginDir(id: string): string {
    return AppCtx.filesDir() + '/plugin_repo/' + id;
  }

  static pluginFilePath(id: string): string {
    return PluginRepo.pluginDir(id) + '/index.html';
  }

  static hasLocal(id: string): boolean {
    try {
      return fs.accessSync(PluginRepo.pluginFilePath(id));
    } catch (err) {
      return false;
    }
  }

  /** 下载插件 HTML 到本地，返回本地文件路径 */
  static async download(meta: PluginMeta): Promise<string> {
    const url = meta.entry.indexOf('://') >= 0 ? meta.entry : PluginRepo.BASE + meta.entry;
    const resp = await httpText(url, http.RequestMethod.GET, {}, undefined, 20000);
    if (resp.code < 200 || resp.code >= 300) {
      throw new Error('下载失败 ' + resp.code);
    }
    const text = resp.body;
    if (text.length === 0) {
      throw new Error('插件内容为空');
    }
    if (text.toLowerCase().indexOf('<html') < 0) {
      throw new Error('插件内容不是网页');
    }
    const dir = PluginRepo.pluginDir(meta.id);
    try {
      fs.mkdirSync(dir, true);
    } catch (err) {
    }
    const target = dir + '/index.html';
    try {
      fs.unlinkSync(target);
    } catch (err) {
    }
    const file = fs.openSync(target, fs.OpenMode.CREATE | fs.OpenMode.READ_WRITE | fs.OpenMode.TRUNC);
    try {
      fs.writeSync(file.fd, text);
    } finally {
      fs.closeSync(file);
    }
    PluginRepo.recordVersion(meta.id, meta.version);
    return target;
  }

  static remove(id: string): void {
    const dir = PluginRepo.pluginDir(id);
    try {
      fs.unlinkSync(dir + '/index.html');
    } catch (err) {
    }
    try {
      fs.rmdirSync(dir);
    } catch (err) {
    }
    PluginRepo.recordVersion(id, 0);
  }

  // ------------------------------------------------------------ 版本

  static recordVersion(id: string, version: number): void {
    Prefs.putNum(PluginRepo.K_VERSION_PREFIX + id, version);
  }

  /** 本地已装版本；0 表示未下载 */
  static installedVersion(id: string): number {
    return Prefs.num(PluginRepo.K_VERSION_PREFIX + id, 0);
  }
}
