import { Prefs } from '../common/Prefs';
import { jArr, jInt, jObj, jStr, parseJson } from '../common/JsonUtil';

function pad2(v: number): string {
  return v < 10 ? '0' + v : '' + v;
}

function formatMmDdHm(ms: number): string {
  const d = new Date(ms);
  return pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' + pad2(d.getHours()) + ':' + pad2(d.getMinutes());
}

/** 一条作业（对应 Android HomeworkStore.Homework） */
export class Homework {
  course: string;
  title: string;
  dueAt: number;
  status: string;
  url: string;

  constructor(course: string, title: string, dueAt: number, status: string = '', url: string = '') {
    this.course = course;
    this.title = title;
    this.dueAt = dueAt;
    this.status = status;
    this.url = url;
  }

  /** 卡片副标题：「概率论与数理统计A 的作业」 */
  displayName(): string {
    return this.title.trim().length === 0 ? this.course + ' 的作业' : this.title;
  }

  isDone(): boolean {
    return this.status === HomeworkStore.STATUS_DONE || this.status === HomeworkStore.STATUS_MARKING;
  }

  isOverdue(now: number = Date.now()): boolean {
    return this.dueAt > 0 && this.dueAt <= now && !this.isDone();
  }
}

const JUNK_TEXT: string[] = [
  '课程已结束', '课程已开始', '课程结束', '已结束', '已截止', '已过期', '全部',
  '已完成', '未完成', '未交', '已交', '待批阅', '已批阅', '待评分', '已评分',
  '作业', '考试', '智能分析', '查看', '详情', '进入课程', '课程门户',
  '任务', '章节', '讨论', '资料'
];

function inJunk(s: string): boolean {
  return JUNK_TEXT.indexOf(s) >= 0;
}

function isJunkEntry(course: string, title: string): boolean {
  if (title.length > 0) {
    if (inJunk(title)) {
      return true;
    }
    if (title.indexOf('作业') < 0 && (title.indexOf('已结束') >= 0 || title.indexOf('已截止') >= 0)) {
      return true;
    }
  }
  if (inJunk(course)) {
    return true;
  }
  if (title.length === 0 && (course.indexOf('已结束') >= 0 || course.indexOf('已截止') >= 0)) {
    return true;
  }
  return false;
}

/** 作业数据仓库（对应 Android HomeworkStore） */
export class HomeworkStore {
  static readonly STATUS_TODO: string = 'todo';
  static readonly STATUS_DONE: string = 'done';
  static readonly STATUS_MARKING: string = 'marking';

  private static readonly K_ITEMS: string = 'hw:items';
  private static readonly K_UPDATED: string = 'hw:updated-at';
  private static readonly K_SOURCE: string = 'hw:source';

  static load(): Homework[] {
    const raw = Prefs.str(HomeworkStore.K_ITEMS, '');
    if (raw.length === 0) {
      return [];
    }
    const parsed = parseJson(raw);
    const arr = jArr(parsed);
    if (arr === null) {
      return [];
    }
    const out: Homework[] = [];
    for (let i = 0; i < arr.length; i++) {
      const o = jObj(arr[i]);
      if (o === null) {
        continue;
      }
      const course = jStr(o['course']);
      const title = jStr(o['title']);
      const due = jInt(o['due'], 0);
      const status = jStr(o['status']);
      const url = jStr(o['url']);
      if (course.length === 0 && title.length === 0) {
        continue;
      }
      if (isJunkEntry(course, title)) {
        continue;
      }
      out.push(new Homework(course, title, due, status, url));
    }
    return out;
  }

  static save(items: Homework[], source: string = ''): void {
    HomeworkStore.writeItems(items);
    Prefs.putStr(HomeworkStore.K_UPDATED, '' + Date.now());
    Prefs.putStr(HomeworkStore.K_SOURCE, source);
  }

  /** 合并导入：按「链接 / 课程+标题」覆盖旧条目，这次没抓到的旧条目不删 */
  static merge(items: Homework[], source: string = ''): Homework[] {
    const merged: Homework[] = [];
    const keys: string[] = [];

    const keyOf = (h: Homework): string => {
      return h.url.length > 0 ? h.url.toLowerCase() : (h.course + '|' + h.title).toLowerCase();
    };
    const put = (h: Homework): void => {
      const k = keyOf(h);
      const idx = keys.indexOf(k);
      if (idx >= 0) {
        merged[idx] = h;
      } else {
        keys.push(k);
        merged.push(h);
      }
    };

    const old = HomeworkStore.load();
    for (let i = 0; i < old.length; i++) {
      put(old[i]);
    }
    for (let i = 0; i < items.length; i++) {
      put(items[i]);
    }
    HomeworkStore.save(merged, source);
    return merged;
  }

  /** 删掉一条（只改清单，不动导入时间） */
  static remove(item: Homework): void {
    const all = HomeworkStore.load();
    const kept: Homework[] = [];
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (h.course === item.course && h.title === item.title && h.dueAt === item.dueAt &&
        h.status === item.status && h.url === item.url) {
        continue;
      }
      kept.push(h);
    }
    HomeworkStore.writeItems(kept);
  }

  private static writeItems(items: Homework[]): void {
    const arr: Record<string, Object>[] = [];
    for (let i = 0; i < items.length; i++) {
      const h = items[i];
      const o: Record<string, Object> = {
        'course': h.course,
        'title': h.title,
        'due': h.dueAt,
        'status': h.status,
        'url': h.url
      };
      arr.push(o);
    }
    Prefs.putStr(HomeworkStore.K_ITEMS, JSON.stringify(arr));
  }

  static clear(): void {
    Prefs.del(HomeworkStore.K_ITEMS);
    Prefs.del(HomeworkStore.K_UPDATED);
    Prefs.del(HomeworkStore.K_SOURCE);
  }

  static updatedAt(): number {
    return Prefs.num(HomeworkStore.K_UPDATED, 0);
  }

  static source(): string {
    return Prefs.str(HomeworkStore.K_SOURCE, '');
  }

  /** 列表页副标题：`12 条 · 3 条待交` */
  static summary(now: number = Date.now()): string {
    const all = HomeworkStore.load();
    if (all.length === 0) {
      return '从学习通导入 · 只做截止提醒';
    }
    let pending = 0;
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (!h.isDone() && (h.dueAt === 0 || h.dueAt > now)) {
        pending++;
      }
    }
    return all.length + ' 条 · ' + pending + ' 条待交';
  }

  static importedText(): string {
    const at = HomeworkStore.updatedAt();
    if (at <= 0) {
      return '尚未导入';
    }
    return formatMmDdHm(at) + ' 导入';
  }

  /** 最近要交的一条 */
  static nearest(now: number = Date.now()): Homework | null {
    const all = HomeworkStore.load();
    if (all.length === 0) {
      return null;
    }
    let pending: Homework | null = null;
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (!h.isDone() && h.dueAt > now) {
        if (pending === null || h.dueAt < pending.dueAt) {
          pending = h;
        }
      }
    }
    if (pending !== null) {
      return pending;
    }
    let overdue: Homework | null = null;
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (!h.isDone()) {
        if (overdue === null || h.dueAt > overdue.dueAt) {
          overdue = h;
        }
      }
    }
    if (overdue !== null) {
      return overdue;
    }
    let latest: Homework | null = null;
    for (let i = 0; i < all.length; i++) {
      const h = all[i];
      if (latest === null || h.dueAt > latest.dueAt) {
        latest = h;
      }
    }
    return latest;
  }

  /** 兜底示例：截止「明天 14:29」 */
  static demo(now: number = Date.now()): Homework {
    const d = new Date(now);
    d.setDate(d.getDate() + 1);
    d.setHours(14, 29, 0, 0);
    return new Homework('概率论与数理统计A', '概率论与数理统计A 的作业', d.getTime());
  }

  static countdownText(dueAt: number, now: number = Date.now()): string {
    if (dueAt <= 0) {
      return '无截止时间';
    }
    const left = dueAt - now;
    if (left <= 0) {
      return '已截止';
    }
    const day = Math.floor(left / 86400000);
    const hour = Math.floor((left % 86400000) / 3600000);
    const minute = Math.floor((left % 3600000) / 60000);
    if (day > 0) {
      return '还有' + day + '天' + hour + '小时截止';
    }
    if (hour > 0) {
      return '还有' + hour + '小时' + minute + '分截止';
    }
    if (minute > 0) {
      return '还有' + minute + '分钟截止';
    }
    return '还有不到1分钟截止';
  }

  static dueText(dueAt: number): string {
    if (dueAt <= 0) {
      return '无截止时间';
    }
    return formatMmDdHm(dueAt);
  }

  static statusLabel(status: string): string {
    if (status === HomeworkStore.STATUS_DONE) {
      return '已交';
    }
    if (status === HomeworkStore.STATUS_MARKING) {
      return '待批阅';
    }
    if (status === HomeworkStore.STATUS_TODO) {
      return '待交';
    }
    return '';
  }

  static normalizeStatus(text: string): string {
    const t = text.split(' ').join('');
    if (t.indexOf('待批') >= 0 || t.indexOf('批阅中') >= 0 || t.indexOf('评分中') >= 0) {
      return HomeworkStore.STATUS_MARKING;
    }
    if (t.indexOf('已完成') >= 0 || t.indexOf('已交') >= 0 || t.indexOf('已提交') >= 0 ||
      t.indexOf('已批阅') >= 0 || t.indexOf('已评分') >= 0) {
      return HomeworkStore.STATUS_DONE;
    }
    if (t.indexOf('未交') >= 0 || t.indexOf('未完成') >= 0 || t.indexOf('待完成') >= 0 ||
      t.indexOf('未开始') >= 0 || t.indexOf('进行中') >= 0 || t.indexOf('待做') >= 0) {
      return HomeworkStore.STATUS_TODO;
    }
    return '';
  }
}
