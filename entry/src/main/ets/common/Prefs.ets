import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';

/**
 * 本地键值存储（对应 Android 版的 SharedPreferences）。
 * 进程内单例，EntryAbility.onCreate 里初始化一次，其余代码直接同步读写。
 */
export class Prefs {
  private static store: preferences.Preferences | null = null;

  static init(ctx: common.Context): void {
    if (Prefs.store === null) {
      Prefs.store = preferences.getPreferencesSync(ctx, { name: 'unihub' });
    }
  }

  static str(key: string, def: string = ''): string {
    const s = Prefs.store;
    if (s === null) {
      return def;
    }
    try {
      const v = s.getSync(key, def);
      return typeof v === 'string' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static num(key: string, def: number = 0): number {
    const s = Prefs.store;
    if (s === null) {
      return def;
    }
    try {
      const v = s.getSync(key, def);
      return typeof v === 'number' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static bool(key: string, def: boolean = false): boolean {
    const s = Prefs.store;
    if (s === null) {
      return def;
    }
    try {
      const v = s.getSync(key, def);
      return typeof v === 'boolean' ? v : def;
    } catch (err) {
      return def;
    }
  }

  static putStr(key: string, value: string): void {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    try {
      s.putSync(key, value);
      s.flush();
    } catch (err) {
    }
  }

  static putNum(key: string, value: number): void {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    try {
      s.putSync(key, value);
      s.flush();
    } catch (err) {
    }
  }

  static putBool(key: string, value: boolean): void {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    try {
      s.putSync(key, value);
      s.flush();
    } catch (err) {
    }
  }

  static del(key: string): void {
    const s = Prefs.store;
    if (s === null) {
      return;
    }
    try {
      s.deleteSync(key);
      s.flush();
    } catch (err) {
    }
  }
}
