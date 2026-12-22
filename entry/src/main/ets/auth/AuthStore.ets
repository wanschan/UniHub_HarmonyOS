import { Prefs } from '../common/Prefs';

/** 本地登录态（对应 Android AuthStore） */
export class AuthStore {
  static isLoggedIn(): boolean {
    return AuthStore.email().trim().length > 0;
  }

  static email(): string {
    return Prefs.str('auth-email', '');
  }

  static since(): number {
    return Prefs.num('auth-since', 0);
  }

  static method(): string {
    return Prefs.str('auth-method', '邮箱验证码');
  }

  /** 昵称：优先用注册时填的，没有就从邮箱前缀推导 */
  static displayName(): string {
    const saved = Prefs.str('auth-name', '');
    if (saved.length > 0) {
      return saved;
    }
    const mail = AuthStore.email();
    const at = mail.indexOf('@');
    const prefix = at > 0 ? mail.substring(0, at) : mail;
    if (prefix.length === 0) {
      return '';
    }
    const parts: string[] = prefix.split(new RegExp('[._-]'));
    const out: string[] = [];
    for (let i = 0; i < parts.length; i++) {
      const p = parts[i].trim();
      if (p.length === 0) {
        continue;
      }
      const first = p.charAt(0);
      if (/[A-Za-z]/.test(first)) {
        out.push(first.toUpperCase() + p.substring(1));
      } else {
        out.push(p);
      }
    }
    return out.length > 0 ? out.join(' ') : prefix;
  }

  static initial(): string {
    const name = AuthStore.displayName().trim();
    if (name.length === 0) {
      return '?';
    }
    return name.substring(0, 1).toUpperCase();
  }

  static signIn(email: string, name: string | undefined = undefined, method: string = '邮箱验证码'): void {
    Prefs.putStr('auth-email', email.trim().toLowerCase());
    Prefs.putStr('auth-name', name === undefined ? '' : name.trim());
    Prefs.putStr('auth-method', method);
    Prefs.putNum('auth-since', Date.now());
  }

  static setName(name: string): void {
    Prefs.putStr('auth-name', name.trim());
  }

  /** 自定义头像的公开 URL（服务端 profiles 表的本地缓存，换设备后由 profiles 重新取） */
  static avatarUrl(): string {
    return Prefs.str('auth-avatar', '');
  }

  static setAvatarUrl(url: string): void {
    Prefs.putStr('auth-avatar', url.trim());
  }

  static signOut(): void {
    Prefs.del('auth-email');
    Prefs.del('auth-name');
    Prefs.del('auth-method');
    Prefs.del('auth-since');
    Prefs.del('auth-avatar');
  }
}
