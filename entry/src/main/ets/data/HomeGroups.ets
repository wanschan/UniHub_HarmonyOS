import { Prefs } from '../common/Prefs';
import { Plugins } from './Plugins';

/** 首页「组」（对应 Android HomeGroups.Group） */
export class HomeGroup {
  id: string;
  title: string;
  items: string[];

  constructor(id: string, title: string, items: string[]) {
    this.id = id;
    this.title = title;
    this.items = items;
  }
}

/**
 * 首页「组」的持久化配置（对应 Android HomeGroups）。
 * 只存用户改动过的顺序 / 增删结果；没动过的部分用内置默认值兜底。
 */
export class HomeGroups {
  static readonly ITEM_VPN: string = 'vpn';
  static readonly ITEM_MATERIALS: string = 'materials';
  static readonly ITEM_PACKAGE: string = 'package';
  static readonly ITEM_MAP: string = 'map';
  static readonly ITEM_GEO: string = 'geo';
  static readonly ITEM_GRADES: string = 'grades';
  static readonly ITEM_CALENDAR: string = 'calendar';
  static readonly ITEM_ROOMS: string = 'rooms';
  static readonly ITEM_BROWSER: string = 'browser';

  /** 内置功能目录（id → 展示名）。功能一律从插件库获取后出现，路由常量保留 */
  static readonly CATALOG: string[] = [];

  private static readonly K_FAVORITES: string = 'homegroups:favorites';
  private static readonly K_GROUPS: string = 'homegroups:groups';
  private static readonly K_HIDDEN: string = 'homegroups:hidden';

  static title(id: string): string {
    if (id === HomeGroups.ITEM_VPN) {
      return '科学上网';
    }
    if (id === HomeGroups.ITEM_MATERIALS) {
      return '资料';
    }
    if (id === HomeGroups.ITEM_PACKAGE) {
      return '取件码';
    }
    if (id === HomeGroups.ITEM_MAP) {
      return '实景地图';
    }
    if (id === HomeGroups.ITEM_GEO) {
      return '虚拟位置';
    }
    if (id === HomeGroups.ITEM_GRADES) {
      return '成绩单';
    }
    if (id === HomeGroups.ITEM_CALENDAR) {
      return '校历';
    }
    if (id === HomeGroups.ITEM_ROOMS) {
      return '空闲教室';
    }
    if (id === HomeGroups.ITEM_BROWSER) {
      return '课表浏览器';
    }
    return Plugins.nameOf(id);
  }

  static isKnown(id: string): boolean {
    return HomeGroups.CATALOG.indexOf(id) >= 0 || Plugins.isInstalled(id);
  }

  /** 「新建组 / 编辑常用」里能勾选的功能目录：内置功能 + 已获取插件 */
  static selectableCatalog(): string[] {
    const out: string[] = [];
    for (let i = 0; i < HomeGroups.CATALOG.length; i++) {
      out.push(HomeGroups.CATALOG[i]);
    }
    const plugins = Plugins.installed();
    for (let i = 0; i < plugins.length; i++) {
      if (out.indexOf(plugins[i]) < 0) {
        out.push(plugins[i]);
      }
    }
    return out;
  }

  // ------------------------------------------------------------ 常用

  static favorites(): string[] {
    const saved = Prefs.str(HomeGroups.K_FAVORITES, '');
    if (saved.length === 0) {
      return [];
    }
    const raw = HomeGroups.decode(saved);
    const out: string[] = [];
    for (let i = 0; i < raw.length; i++) {
      if (HomeGroups.isKnown(raw[i])) {
        out.push(raw[i]);
      }
    }
    return out;
  }

  static saveFavorites(items: string[]): void {
    Prefs.putStr(HomeGroups.K_FAVORITES, HomeGroups.encode(items));
  }

  // ------------------------------------------------------------ 组

  static groups(): HomeGroup[] {
    const saved = Prefs.str(HomeGroups.K_GROUPS, '');
    const hidden = HomeGroups.decode(Prefs.str(HomeGroups.K_HIDDEN, ''));
    const built: HomeGroup[] = saved.length === 0 ? [] : HomeGroups.decodeGroups(saved);
    const out: HomeGroup[] = [];
    for (let i = 0; i < built.length; i++) {
      const g = built[i];
      if (hidden.indexOf(g.id) >= 0) {
        continue;
      }
      const kept: string[] = [];
      for (let j = 0; j < g.items.length; j++) {
        if (HomeGroups.isKnown(g.items[j])) {
          kept.push(g.items[j]);
        }
      }
      out.push(new HomeGroup(g.id, g.title, kept));
    }
    return out;
  }

  static saveGroups(groups: HomeGroup[]): void {
    Prefs.putStr(HomeGroups.K_GROUPS, HomeGroups.encodeGroups(groups));
  }

  static isHidden(id: string): boolean {
    return HomeGroups.decode(Prefs.str(HomeGroups.K_HIDDEN, '')).indexOf(id) >= 0;
  }

  static setHidden(id: string, hide: boolean): void {
    const cur = HomeGroups.decode(Prefs.str(HomeGroups.K_HIDDEN, ''));
    if (hide) {
      if (cur.indexOf(id) < 0) {
        cur.push(id);
      }
    } else {
      const idx = cur.indexOf(id);
      if (idx >= 0) {
        cur.splice(idx, 1);
      }
    }
    Prefs.putStr(HomeGroups.K_HIDDEN, HomeGroups.encode(cur));
  }

  // ------------------------------------------------------------ 编解码

  private static encode(items: string[]): string {
    return items.join(',');
  }

  private static decode(raw: string): string[] {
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

  private static encodeGroups(groups: HomeGroup[]): string {
    const parts: string[] = [];
    for (let i = 0; i < groups.length; i++) {
      const g = groups[i];
      parts.push(g.id + ':' + g.title + ':' + g.items.join(','));
    }
    return parts.join('|');
  }

  private static decodeGroups(raw: string): HomeGroup[] {
    const out: HomeGroup[] = [];
    const parts = raw.split('|');
    for (let i = 0; i < parts.length; i++) {
      const seg = parts[i].split(':');
      if (seg.length < 3) {
        continue;
      }
      const items: string[] = [];
      const itemParts = seg[2].split(',');
      for (let j = 0; j < itemParts.length; j++) {
        if (itemParts[j].length > 0) {
          items.push(itemParts[j]);
        }
      }
      out.push(new HomeGroup(seg[0], seg[1], items));
    }
    return out;
  }
}
