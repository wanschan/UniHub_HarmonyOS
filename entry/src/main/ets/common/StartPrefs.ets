import { Prefs } from './Prefs';

export class StartTarget {
  label: string;
  value: string;

  constructor(label: string, value: string) {
    this.label = label;
    this.value = value;
  }
}

/** 启动页偏好（对应 Android StartPrefs） */
export class StartPrefs {
  static readonly MODE_TIMETABLE: string = 'timetable';
  static readonly MODE_TOOLS: string = 'tools';
  static readonly MODE_CUSTOM: string = 'custom';

  static readonly TAB_HOME: string = 'tab:0';
  static readonly TAB_TIMETABLE: string = 'tab:1';
  static readonly TAB_CIRCLES: string = 'tab:2';
  static readonly TAB_ME: string = 'tab:3';

  static readonly PAGE_GRADES: string = 'page:grades';
  static readonly PAGE_CALENDAR: string = 'page:calendar';
  static readonly PAGE_ROOMS: string = 'page:rooms';
  static readonly PAGE_MATERIALS: string = 'page:materials';
  static readonly PAGE_BROWSER: string = 'page:browser';

  static mode(): string {
    return Prefs.str('start-mode', StartPrefs.MODE_TOOLS);
  }

  static target(): string {
    return Prefs.str('start-target', StartPrefs.TAB_HOME);
  }

  static resolve(): string {
    const m = StartPrefs.mode();
    if (m === StartPrefs.MODE_TIMETABLE) {
      return StartPrefs.TAB_TIMETABLE;
    }
    if (m === StartPrefs.MODE_TOOLS) {
      return StartPrefs.TAB_HOME;
    }
    return StartPrefs.target();
  }

  static setMode(mode: string): void {
    Prefs.putStr('start-mode', mode);
  }

  static setTarget(target: string): void {
    Prefs.putStr('start-target', target);
    Prefs.putStr('start-mode', StartPrefs.MODE_CUSTOM);
  }

  static modeText(): string {
    const m = StartPrefs.mode();
    if (m === StartPrefs.MODE_TIMETABLE) {
      return '课表';
    }
    if (m === StartPrefs.MODE_CUSTOM) {
      return '自定义 · ' + StartPrefs.targetText(StartPrefs.target());
    }
    return '工具';
  }

  static targetText(target: string): string {
    if (target === StartPrefs.TAB_TIMETABLE) {
      return '课表';
    }
    if (target === StartPrefs.TAB_CIRCLES) {
      return '圈子';
    }
    if (target === StartPrefs.TAB_ME) {
      return '我';
    }
    if (target === StartPrefs.PAGE_GRADES) {
      return '成绩单';
    }
    if (target === StartPrefs.PAGE_CALENDAR) {
      return '校历';
    }
    if (target === StartPrefs.PAGE_ROOMS) {
      return '空闲教室';
    }
    if (target === StartPrefs.PAGE_MATERIALS) {
      return '学习资料';
    }
    if (target === StartPrefs.PAGE_BROWSER) {
      return '浏览器';
    }
    return '首页';
  }

  static customTargets(): StartTarget[] {
    return [
      new StartTarget('首页', StartPrefs.TAB_HOME),
      new StartTarget('课表', StartPrefs.TAB_TIMETABLE),
      new StartTarget('圈子', StartPrefs.TAB_CIRCLES),
      new StartTarget('我', StartPrefs.TAB_ME),
      new StartTarget('成绩单', StartPrefs.PAGE_GRADES),
      new StartTarget('校历', StartPrefs.PAGE_CALENDAR),
      new StartTarget('空闲教室', StartPrefs.PAGE_ROOMS),
      new StartTarget('学习资料', StartPrefs.PAGE_MATERIALS)
    ];
  }
}
