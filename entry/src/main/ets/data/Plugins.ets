import { Prefs } from '../common/Prefs';
import { jObj, jStr, parseJson } from '../common/JsonUtil';
import { PluginMeta, PluginRepo } from './PluginRepo';

/** 插件展示信息（对应 Android Plugins.Plugin） */
export class Plugin {
  id: string;
  name: string;
  desc: string;
  icon: string;
  tone: string;
  remote: boolean;

  constructor(id: string, name: string, desc: string, icon: string, tone: string = 'ink',
    remote: boolean = false) {
    this.id = id;
    this.name = name;
    this.desc = desc;
    this.icon = icon;
    this.tone = tone;
    this.remote = remote;
  }
}

/**
 * 已安装插件集合 + 插件展示目录（对应 Android Plugins）。
 * 内置目录为空：所有功能入口都从在线插件仓库下载后登记到远程目录。
 */
export class Plugins {
  static readonly ID_LOCK: string = 'lock';
  static readonly ID_MAP: string = 'map';
  static readonly ID_PICKUP: string = 'pickup';
  static readonly ID_TAOBAO_PICKUP: string = 'taobao_pickup';
  static readonly ID_DEVTEST: string = 'devtest';
  static readonly ID_GRADES: string = 'grades';
  static readonly ID_HOMEWORK: string = 'homework';
  static readonly ID_VIRTUALLOCATION: string = 'virtuallocation';
  /** 内置插件：资料库（app 内原生页面，不走远端插件仓库） */
  static readonly ID_LIBRARY: string = 'library';

  /** 内置插件目录：随 app 提供，始终视为已安装，不可卸载 */
  private static readonly BUILTINS: Plugin[] = [
    new Plugin('library', '资料库', '十二大学科门类 · 同学共享资料', 'library', 'sage', false)
  ];

  private static readonly REMOVED_IDS: string[] = ['notes', 'countdown', 'timetable'];
  private static readonly K_INSTALLED: string = 'plugins:installed';
  private static readonly K_REMOTE: string = 'plugins:remote_catalog';
  private static readonly K_PURGED: string = 'plugins:purged_removed_ids';

  /** 远程网页插件的展示信息缓存（进程内） */
  private static remoteCatalog: Map<string, Plugin> = new Map<string, Plugin>();

  /** 从本地存储读回远程插件展示信息 */
  static syncRemote(): void {
    Plugins.purgeRemoved();
    const raw = Prefs.str(Plugins.K_REMOTE, '');
    if (raw.length === 0) {
      return;
    }
    const root = jObj(parseJson(raw));
    if (root === null) {
      return;
    }
    const seen: string[] = [];
    const keys = Object.keys(root);
    for (let i = 0; i < keys.length; i++) {
      const id = keys[i];
      if (Plugins.REMOVED_IDS.indexOf(id) >= 0) {
        continue;
      }
      const o = jObj(root[id]);
      if (o === null) {
        continue;
      }
      seen.push(id);
      const name = jStr(o['name']);
      const icon = jStr(o['icon']);
      const tone = jStr(o['tone']);
      Plugins.remoteCatalog.set(id, new Plugin(
        id,
        name.length > 0 ? name : id,
        jStr(o['desc']),
        icon.length > 0 ? icon : 'package',
        tone.length > 0 ? tone : 'ink',
        true
      ));
    }
    const all: string[] = [];
    Plugins.remoteCatalog.forEach((_v: Plugin, k: string) => {
      all.push(k);
    });
    for (let i = 0; i < all.length; i++) {
      if (seen.indexOf(all[i]) < 0) {
        Plugins.remoteCatalog.delete(all[i]);
      }
    }
  }

  private static decodeCsv(raw: string): string[] {
    const out: string[] = [];
    if (raw.length === 0) {
      return out;
    }
    const parts = raw.split(',');
    for (let i = 0; i < parts.length; i++) {
      const s = parts[i].trim();
      if (s.length > 0) {
        out.push(s);
      }
    }
    return out;
  }

  /** 清掉已下架插件在本机的残留 */
  private static purgeRemoved(): void {
    const done = Plugins.decodeCsv(Prefs.str(Plugins.K_PURGED, ''));
    const todo: string[] = [];
    for (let i = 0; i < Plugins.REMOVED_IDS.length; i++) {
      if (done.indexOf(Plugins.REMOVED_IDS[i]) < 0) {
        todo.push(Plugins.REMOVED_IDS[i]);
      }
    }
    if (todo.length === 0) {
      return;
    }
    for (let i = 0; i < todo.length; i++) {
      PluginRepo.remove(todo[i]);
      Plugins.remoteCatalog.delete(todo[i]);
    }
    const rootRaw = Prefs.str(Plugins.K_REMOTE, '');
    const root = jObj(parseJson(rootRaw.length > 0 ? rootRaw : '{}'));
    if (root !== null) {
      const next: Record<string, Object> = {};
      const rootKeys = Object.keys(root);
      for (let k = 0; k < rootKeys.length; k++) {
        const key = rootKeys[k];
        if (todo.indexOf(key) < 0) {
          next[key] = root[key];
        }
      }
      Prefs.putStr(Plugins.K_REMOTE, JSON.stringify(next));
    }
    const saved = Plugins.decodeCsv(Prefs.str(Plugins.K_INSTALLED, ''));
    const kept: string[] = [];
    for (let i = 0; i < saved.length; i++) {
      if (Plugins.REMOVED_IDS.indexOf(saved[i]) < 0) {
        kept.push(saved[i]);
      }
    }
    Prefs.putStr(Plugins.K_INSTALLED, kept.join(','));
    const allDone: string[] = [];
    for (let i = 0; i < done.length; i++) {
      allDone.push(done[i]);
    }
    for (let i = 0; i < todo.length; i++) {
      allDone.push(todo[i]);
    }
    Prefs.putStr(Plugins.K_PURGED, allDone.join(','));
  }

  /** 插件库下载网页插件后登记展示信息 */
  static registerRemote(meta: PluginMeta): void {
    Plugins.remoteCatalog.set(meta.id, new Plugin(meta.id, meta.name, meta.desc, meta.icon, meta.tone, true));
    Plugins.saveRemoteCatalog();
  }

  private static saveRemoteCatalog(): void {
    const root: Record<string, Object> = {};
    Plugins.remoteCatalog.forEach((p: Plugin, id: string) => {
      if (!p.remote) {
        return;
      }
      const o: Record<string, Object> = {
        'name': p.name,
        'desc': p.desc,
        'icon': p.icon,
        'tone': p.tone
      };
      root[id] = o;
    });
    Prefs.putStr(Plugins.K_REMOTE, JSON.stringify(root));
  }

  /** 是否为内置插件 */
  static isBuiltin(id: string): boolean {
    return Plugins.builtinOf(id) !== null;
  }

  static builtinOf(id: string): Plugin | null {
    for (let i = 0; i < Plugins.BUILTINS.length; i++) {
      if (Plugins.BUILTINS[i].id === id) {
        return Plugins.BUILTINS[i];
      }
    }
    return null;
  }

  /** 是否远程网页插件（决定走 WebPlugin 页面还是原生路由） */
  static isRemote(id: string): boolean {
    if (Plugins.isBuiltin(id)) {
      return false;
    }
    Plugins.syncRemote();
    const p = Plugins.remoteCatalog.get(id);
    return p !== undefined && p.remote;
  }

  /** 完整目录：内置插件 + 远程网页插件 */
  static catalog(): Map<string, Plugin> {
    Plugins.syncRemote();
    const all: Map<string, Plugin> = new Map<string, Plugin>();
    for (let i = 0; i < Plugins.BUILTINS.length; i++) {
      all.set(Plugins.BUILTINS[i].id, Plugins.BUILTINS[i]);
    }
    Plugins.remoteCatalog.forEach((v: Plugin, k: string) => {
      all.set(k, v);
    });
    return all;
  }

  /** 按 id 取展示名 */
  static nameOf(id: string): string {
    const b = Plugins.builtinOf(id);
    if (b !== null) {
      return b.name;
    }
    const p = Plugins.remoteCatalog.get(id);
    return p !== undefined ? p.name : id;
  }

  /** 已安装的插件 id：内置插件在前，其后为已获取的远程插件（过滤掉目录里不存在的旧数据） */
  static installed(): string[] {
    const all = Plugins.catalog();
    const out: string[] = [];
    for (let i = 0; i < Plugins.BUILTINS.length; i++) {
      out.push(Plugins.BUILTINS[i].id);
    }
    const raw = Prefs.str(Plugins.K_INSTALLED, '');
    if (raw.length === 0) {
      return out;
    }
    const ids = Plugins.decodeCsv(raw);
    for (let i = 0; i < ids.length; i++) {
      if (all.has(ids[i]) && out.indexOf(ids[i]) < 0) {
        out.push(ids[i]);
      }
    }
    return out;
  }

  static isInstalled(id: string): boolean {
    return Plugins.installed().indexOf(id) >= 0;
  }

  static install(id: string): void {
    const all = Plugins.catalog();
    if (!all.has(id) && PluginRepo.installedVersion(id) === 0) {
      return;
    }
    const cur = Plugins.installed();
    if (cur.indexOf(id) < 0) {
      cur.push(id);
    }
    Prefs.putStr(Plugins.K_INSTALLED, cur.join(','));
  }

  static uninstall(id: string): void {
    if (Plugins.isBuiltin(id)) {
      return;
    }
    const cur: string[] = [];
    const old = Plugins.installed();
    for (let i = 0; i < old.length; i++) {
      if (old[i] !== id) {
        cur.push(old[i]);
      }
    }
    Prefs.putStr(Plugins.K_INSTALLED, cur.join(','));
    Plugins.remoteCatalog.delete(id);
    Plugins.saveRemoteCatalog();
    PluginRepo.remove(id);
  }
}
