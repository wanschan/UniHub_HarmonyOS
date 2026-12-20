import { common } from '@kit.AbilityKit';
import { ConfigurationConstant } from '@kit.AbilityKit';
import { Prefs } from './Prefs';

/** 主题色板（字段与 Android 版 res/values/colors.xml 一一对应） */
export interface Pal {
  white: string;
  bg: string;
  ink: string;
  ink2: string;
  ink3: string;
  ink4: string;
  line: string;
  card: string;
  card2: string;
  segTrack: string;
  accent: string;
  tabFg: string;
  onInk: string;
  hairline: string;
  hairline2: string;
  toastBg: string;
  splashBg: string;
  vipText: string;
  vipText2: string;
  vipMore: string;
}

export const LIGHT: Pal = {
  white: '#FFFFFF',
  bg: '#F7F8FA',
  ink: '#111214',
  ink2: '#40444A',
  ink3: '#8A8F97',
  ink4: '#A8ADB5',
  line: '#D3D7DE',
  card: '#EDEEF1',
  card2: '#E6E8EC',
  segTrack: '#EBECF0',
  accent: '#E8663A',
  tabFg: '#3C3F45',
  onInk: '#FFFFFF',
  hairline: '#1F000000',
  hairline2: '#26000000',
  toastBg: '#F0181A1E',
  splashBg: '#15161A',
  vipText: '#F4F5F7',
  vipText2: '#E8E9EC',
  vipMore: '#C9CCD2'
};

export const DARK: Pal = {
  white: '#FFFFFF',
  bg: '#0B0D11',
  ink: '#F4F5F7',
  ink2: '#B0B5BD',
  ink3: '#7E838C',
  ink4: '#787D85',
  line: '#353A43',
  card: '#181B21',
  card2: '#20252C',
  segTrack: '#20252C',
  accent: '#FF7A4D',
  tabFg: '#A3A8B0',
  onInk: '#0D0F13',
  hairline: '#22FFFFFF',
  hairline2: '#22FFFFFF',
  toastBg: '#F01E2229',
  splashBg: '#15161A',
  vipText: '#F4F5F7',
  vipText2: '#E8E9EC',
  vipMore: '#C9CCD2'
};

export function pal(dark: boolean): Pal {
  return dark ? DARK : LIGHT;
}

/** 固定色板：课表 / 圈子标签（亮暗主题一致） */
export const TINT_BG: string[] = ['#DFE7F5', '#ECE1F6', '#FDF0CD', '#FBE2DA', '#DCECDF', '#F8DBE4'];
export const TINT_FG: string[] = ['#26374F', '#463264', '#6A530D', '#7A3823', '#255034', '#7A2740'];

/** 全局字号阶梯（对应 Android Ui.Type） */
export class Ty {
  static readonly DISPLAY: number = 30;
  static readonly TITLE: number = 21;
  static readonly SECTION: number = 16;
  static readonly BODY: number = 14;
  static readonly LABEL: number = 12;
  static readonly CAPTION: number = 11;
  static readonly MICRO: number = 10;
}

/**
 * 主题偏好：亮色 / 暗色 / 跟随系统，持久化在本地。
 * 当前是否暗色放在 AppStorage('isDark')，组件用 @StorageProp 订阅。
 */
export class ThemePrefs {
  static readonly LIGHT: string = 'light';
  static readonly DARK: string = 'dark';
  static readonly AUTO: string = 'auto';

  static theme(): string {
    return Prefs.str('cl-theme', ThemePrefs.LIGHT);
  }

  static lang(): string {
    return Prefs.str('cl-lang', ThemePrefs.AUTO);
  }

  static setTheme(value: string): void {
    Prefs.putStr('cl-theme', value);
    ThemePrefs.apply();
  }

  static setLang(value: string): void {
    Prefs.putStr('cl-lang', value);
  }

  static resolveDark(): boolean {
    const t = ThemePrefs.theme();
    if (t === ThemePrefs.DARK) {
      return true;
    }
    if (t === ThemePrefs.LIGHT) {
      return false;
    }
    return AppStorage.get<boolean>('systemDark') === true;
  }

  static apply(): void {
    AppStorage.setOrCreate<boolean>('isDark', ThemePrefs.resolveDark());
  }

  /** EntryAbility 在系统深浅色变化时调用 */
  static onSystemColorMode(colorMode: ConfigurationConstant.ColorMode): void {
    AppStorage.setOrCreate<boolean>('systemDark', colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
    ThemePrefs.apply();
  }

  static isDark(): boolean {
    return AppStorage.get<boolean>('isDark') === true;
  }

  static themeText(): string {
    const t = ThemePrefs.theme();
    if (t === ThemePrefs.DARK) {
      return '暗色';
    }
    if (t === ThemePrefs.AUTO) {
      return '跟随系统';
    }
    return '亮色';
  }

  static langText(): string {
    const l = ThemePrefs.lang();
    if (l === 'zh') {
      return '中文';
    }
    if (l === 'en') {
      return 'English';
    }
    return '跟随系统';
  }

  static initContext(ctx: common.Context): void {
    ThemePrefs.apply();
  }
}
