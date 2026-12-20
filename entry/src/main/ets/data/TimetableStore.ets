import { Prefs } from '../common/Prefs';
import { TINT_BG, TINT_FG } from '../common/Theme';

export class CourseItem {
  day: number;
  start: number;
  span: number;
  name: string;
  place: string;
  weeks: string;

  constructor(day: number, start: number, span: number, name: string, place: string, weeks: string = '') {
    this.day = day;
    this.start = start;
    this.span = span;
    this.name = name;
    this.place = place;
    this.weeks = weeks;
  }
}

export class PeriodSlot {
  startMin: number;
  endMin: number;

  constructor(startMin: number, endMin: number) {
    this.startMin = startMin;
    this.endMin = endMin;
  }
}

export class Upcoming {
  dayOffset: number;
  course: CourseItem;
  dayLabel: string;
  startMin: number;

  constructor(dayOffset: number, course: CourseItem, dayLabel: string, startMin: number) {
    this.dayOffset = dayOffset;
    this.course = course;
    this.dayLabel = dayLabel;
    this.startMin = startMin;
  }
}

interface CourseJson {
  d?: number;
  s?: number;
  n?: number;
  name?: string;
  place?: string;
  weeks?: string;
}

function pad2(v: number): string {
  return v < 10 ? '0' + v : '' + v;
}

/** 课表数据仓库（对应 Android TimetableStore） */
export class TimetableStore {
  static readonly DEFAULT_TOTAL_WEEKS: number = 20;
  static readonly MAX_PERIOD: number = 12;

  static colorBg(index: number): string {
    const i = ((index % TINT_BG.length) + TINT_BG.length) % TINT_BG.length;
    return TINT_BG[i];
  }

  static colorFg(index: number): string {
    const i = ((index % TINT_FG.length) + TINT_FG.length) % TINT_FG.length;
    return TINT_FG[i];
  }

  static isEmpty(): boolean {
    return Prefs.str('tt-courses', '').length === 0;
  }

  static load(): CourseItem[] {
    const raw = Prefs.str('tt-courses', '');
    if (raw.length === 0) {
      return [];
    }
    try {
      const arr = JSON.parse(raw) as CourseJson[];
      const out: CourseItem[] = [];
      for (let i = 0; i < arr.length; i++) {
        const o = arr[i];
        const name = typeof o.name === 'string' ? o.name.trim() : '';
        if (name.length === 0) {
          continue;
        }
        const day = typeof o.d === 'number' ? Math.min(7, Math.max(1, o.d)) : 1;
        const start = typeof o.s === 'number' ? Math.min(TimetableStore.MAX_PERIOD, Math.max(1, o.s)) : 1;
        const span = typeof o.n === 'number' ? Math.min(TimetableStore.MAX_PERIOD, Math.max(1, o.n)) : 1;
        out.push(new CourseItem(day, start, span, name,
          typeof o.place === 'string' ? o.place.trim() : '',
          typeof o.weeks === 'string' ? o.weeks.trim() : ''));
      }
      return out;
    } catch (err) {
      return [];
    }
  }

  static save(courses: CourseItem[], source: string): void {
    const arr: CourseJson[] = [];
    for (let i = 0; i < courses.length; i++) {
      const c = courses[i];
      arr.push({ d: c.day, s: c.start, n: c.span, name: c.name, place: c.place, weeks: c.weeks });
    }
    Prefs.putStr('tt-courses', JSON.stringify(arr));
    Prefs.putStr('tt-updated', '' + Date.now());
    Prefs.putStr('tt-source', source);
  }

  static clear(): void {
    Prefs.del('tt-courses');
    Prefs.del('tt-updated');
    Prefs.del('tt-source');
  }

  static updatedAt(): number {
    const raw = Prefs.str('tt-updated', '');
    const v = Number.parseInt(raw, 10);
    return Number.isNaN(v) ? 0 : v;
  }

  static source(): string {
    return Prefs.str('tt-source', '');
  }

  static summary(): string {
    const at = TimetableStore.updatedAt();
    if (at <= 0) {
      return '未导入课表';
    }
    return '导入于 ' + TimetableStore.formatDateTime(at);
  }

  static formatDateTime(ms: number): string {
    const d = new Date(ms);
    return pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes());
  }

  // ------------------------------------------------------------ 周数

  static currentWeek(): number {
    const saved = Prefs.num('tt-cur-week', 0);
    if (saved > 0) {
      return Math.min(TimetableStore.totalWeeks(), Math.max(1, saved));
    }
    const derived = TimetableStore.weekOfToday();
    return derived > 0 ? Math.min(TimetableStore.totalWeeks(), derived) : 1;
  }

  static setCurrentWeek(week: number): void {
    Prefs.putNum('tt-cur-week', Math.min(TimetableStore.totalWeeks(), Math.max(1, week)));
  }

  static totalWeeks(): number {
    return Math.min(30, Math.max(1, Prefs.num('tt-total-weeks', TimetableStore.DEFAULT_TOTAL_WEEKS)));
  }

  static setTotalWeeks(weeks: number): void {
    Prefs.putNum('tt-total-weeks', Math.min(30, Math.max(1, weeks)));
  }

  static startDate(): string {
    return Prefs.str('tt-start-date', '');
  }

  static setStartDate(date: string): void {
    Prefs.putStr('tt-start-date', date);
  }

  static weekOfToday(): number {
    const start = TimetableStore.parseDate(TimetableStore.startDate());
    if (start <= 0) {
      return 0;
    }
    const diffDays = Math.floor((Date.now() - start) / 86400000);
    return diffDays < 0 ? 0 : Math.floor(diffDays / 7) + 1;
  }

  static mondayThisWeek(now: number = Date.now()): Date {
    const d = new Date(now);
    const dow = d.getDay(); // 0 = 周日
    const offset = dow === 0 ? -6 : 1 - dow;
    d.setDate(d.getDate() + offset);
    d.setHours(0, 0, 0, 0);
    return d;
  }

  static mondayOfWeek(week: number): Date {
    const start = TimetableStore.parseDate(TimetableStore.startDate());
    let base: Date;
    if (start > 0) {
      base = new Date(start);
      base.setDate(base.getDate() + (week - 1) * 7);
    } else {
      base = TimetableStore.mondayThisWeek();
      base.setDate(base.getDate() + (week - TimetableStore.currentWeek()) * 7);
    }
    base.setHours(0, 0, 0, 0);
    return base;
  }

  static parseDate(raw: string): number {
    const text = raw.trim();
    const m = new RegExp('^(\\d{4})-(\\d{1,2})-(\\d{1,2})$').exec(text);
    if (m === null) {
      return 0;
    }
    const y = Number.parseInt(m[1], 10);
    const mo = Number.parseInt(m[2], 10);
    const d = Number.parseInt(m[3], 10);
    if (mo < 1 || mo > 12 || d < 1 || d > 31) {
      return 0;
    }
    return new Date(y, mo - 1, d, 0, 0, 0, 0).getTime();
  }

  // ------------------------------------------------------------ 节次作息

  static defaultSlots(): PeriodSlot[] {
    return [
      new PeriodSlot(8 * 60, 8 * 60 + 50),
      new PeriodSlot(9 * 60, 9 * 60 + 50),
      new PeriodSlot(10 * 60 + 10, 10 * 60 + 50),
      new PeriodSlot(11 * 60 + 10, 11 * 60 + 50),
      new PeriodSlot(14 * 60, 14 * 60 + 50),
      new PeriodSlot(15 * 60, 15 * 60 + 50),
      new PeriodSlot(16 * 60 + 10, 16 * 60 + 50),
      new PeriodSlot(17 * 60 + 10, 17 * 60 + 50),
      new PeriodSlot(19 * 60, 19 * 60 + 50),
      new PeriodSlot(20 * 60, 20 * 60 + 50),
      new PeriodSlot(21 * 60, 21 * 60 + 50),
      new PeriodSlot(22 * 60, 22 * 60 + 50)
    ];
  }

  static periodTotal(): number {
    return TimetableStore.defaultSlots().length;
  }

  static periodSlots(): PeriodSlot[] {
    const raw = Prefs.str('tt-period-slots', '');
    const def = TimetableStore.defaultSlots();
    if (raw.length === 0) {
      return def;
    }
    try {
      const parts = raw.split(',');
      if (parts.length !== def.length) {
        return def;
      }
      const out: PeriodSlot[] = [];
      for (let i = 0; i < parts.length; i++) {
        const seg = parts[i].trim().split('-');
        if (seg.length < 2) {
          return def;
        }
        const s = Number.parseInt(seg[0].trim(), 10);
        const e = Number.parseInt(seg[1].trim(), 10);
        if (Number.isNaN(s) || Number.isNaN(e)) {
          return def;
        }
        out.push(new PeriodSlot(s, e));
      }
      return out;
    } catch (err) {
      return def;
    }
  }

  static setPeriodSlots(slots: PeriodSlot[]): void {
    const def = TimetableStore.defaultSlots();
    const fixed: PeriodSlot[] = [];
    for (let i = 0; i < def.length; i++) {
      const g = i < slots.length ? slots[i] : null;
      const fb = def[i];
      const ok = g !== null && g.startMin >= 0 && g.startMin < 24 * 60 &&
        g.endMin >= 1 && g.endMin <= 24 * 60 && g.endMin > g.startMin;
      fixed.push(ok && g !== null ? new PeriodSlot(g.startMin, g.endMin) : new PeriodSlot(fb.startMin, fb.endMin));
    }
    let mono = true;
    for (let i = 1; i < fixed.length; i++) {
      if (fixed[i].startMin < fixed[i - 1].endMin) {
        mono = false;
        break;
      }
    }
    const clean = mono ? fixed : def;
    const texts: string[] = [];
    for (let i = 0; i < clean.length; i++) {
      texts.push(clean[i].startMin + '-' + clean[i].endMin);
    }
    Prefs.putStr('tt-period-slots', texts.join(','));
  }

  static resetPeriodSlots(): void {
    Prefs.del('tt-period-slots');
  }

  static periodSlot(period: number): PeriodSlot {
    const list = TimetableStore.periodSlots();
    const idx = Math.min(list.length - 1, Math.max(0, period - 1));
    return list[idx];
  }

  static periodStartMin(period: number): number {
    return TimetableStore.periodSlot(period).startMin;
  }

  static periodEndMin(period: number): number {
    return TimetableStore.periodSlot(period).endMin;
  }

  static formatHhmm(min: number): string {
    const m = Math.min(24 * 60, Math.max(0, min));
    return pad2(Math.floor(m / 60)) + ':' + pad2(m % 60);
  }

  static parseHhmm(text: string): number {
    const t = text.trim();
    if (t.length === 0) {
      return -1;
    }
    if (t.indexOf(':') >= 0) {
      const parts = t.split(':');
      const h = Number.parseInt(parts[0].trim(), 10);
      const mi = parts.length > 1 ? Number.parseInt(parts[1].trim(), 10) : 0;
      if (Number.isNaN(h) || Number.isNaN(mi) || h < 0 || h > 24 || mi < 0 || mi > 59) {
        return -1;
      }
      const v = h * 60 + mi;
      return v >= 0 && v <= 24 * 60 ? v : -1;
    }
    if (!/^\d{1,4}$/.test(t)) {
      return -1;
    }
    const digits = Number.parseInt(t, 10);
    if (digits < 0 || digits > 2359) {
      return -1;
    }
    return Math.floor(digits / 100) * 60 + (digits % 100);
  }

  static dayName(day: number): string {
    const d = Math.min(7, Math.max(1, day));
    const names: string[] = ['一', '二', '三', '四', '五', '六', '日'];
    return names[d - 1];
  }

  /** 今天周几，1 = 周一 … 7 = 周日 */
  static todayDay(now: number = Date.now()): number {
    const dow = new Date(now).getDay();
    return dow === 0 ? 7 : dow;
  }

  static nowMinute(now: number = Date.now()): number {
    const d = new Date(now);
    return d.getHours() * 60 + d.getMinutes();
  }

  static upcoming(limit: number = 4, now: number = Date.now()): Upcoming[] {
    const courses = TimetableStore.load();
    if (courses.length === 0) {
      return [];
    }
    const today = TimetableStore.todayDay(now);
    const nowMin = TimetableStore.nowMinute(now);
    const week = TimetableStore.currentWeek();
    const slots = TimetableStore.periodSlots();
    const out: Upcoming[] = [];

    for (let offset = 0; offset <= 6; offset++) {
      const abs = today - 1 + offset;
      const day = (abs % 7) + 1;
      const targetWeek = week + Math.floor(abs / 7);
      let label = '周' + TimetableStore.dayName(day) + '课程';
      if (offset === 0) {
        label = '今日课程';
      } else if (offset === 1) {
        label = '明日课程';
      }
      const list: CourseItem[] = [];
      for (let i = 0; i < courses.length; i++) {
        const c = courses[i];
        if (c.day !== day || !TimetableStore.weekMatches(c.weeks, targetWeek)) {
          continue;
        }
        const endIdx = Math.min(slots.length - 1, Math.max(0, c.start + c.span - 2));
        if (offset === 0 && slots[endIdx].endMin <= nowMin) {
          continue;
        }
        list.push(c);
      }
      list.sort((a: CourseItem, b: CourseItem) => a.start - b.start);
      for (let i = 0; i < list.length; i++) {
        const c = list[i];
        const sIdx = Math.min(slots.length - 1, Math.max(0, c.start - 1));
        out.push(new Upcoming(offset, c, label, slots[sIdx].startMin));
        if (out.length >= limit) {
          break;
        }
      }
      if (out.length >= limit) {
        break;
      }
    }
    return out;
  }

  static weekMatches(weeks: string, week: number): boolean {
    const w = weeks.trim();
    if (w.length === 0) {
      return true;
    }
    const oddOnly = w.indexOf('单') >= 0 && w.indexOf('双') < 0;
    const evenOnly = w.indexOf('双') >= 0;
    if (oddOnly && week % 2 === 0) {
      return false;
    }
    if (evenOnly && week % 2 === 1) {
      return false;
    }
    // 区间：数字-数字 / 数字~数字
    const rangeRe = new RegExp('(\\d+)\\s*[-~]\\s*(\\d+)', 'g');
    let m = rangeRe.exec(w);
    let hasRange = false;
    while (m !== null) {
      hasRange = true;
      const a = Number.parseInt(m[1], 10);
      const b = Number.parseInt(m[2], 10);
      if (week >= a && week <= b) {
        return true;
      }
      m = rangeRe.exec(w);
    }
    if (hasRange) {
      return false;
    }
    // 离散：1,3,5周
    const numRe = new RegExp('\\d+', 'g');
    let n = numRe.exec(w);
    let hasNum = false;
    while (n !== null) {
      hasNum = true;
      if (Number.parseInt(n[0], 10) === week) {
        return true;
      }
      n = numRe.exec(w);
    }
    if (hasNum) {
      return false;
    }
    return true;
  }
}
