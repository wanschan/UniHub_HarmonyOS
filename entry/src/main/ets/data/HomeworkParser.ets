import { Homework, HomeworkStore } from './HomeworkStore';
import { jArr, jBool, jInt, jObj, jStr, jStrList, parseJson } from '../common/JsonUtil';

class HwReport {
  blocks: number;
  kept: number;
  detail: string;
  error: string;
  items: Homework[];
  frames: string[];
  navWorkUrls: string[];
  hasWorkTab: boolean;
  pageUrl: string;
  courseCards: number;

  constructor(blocks: number, kept: number, detail: string, error: string = '', items: Homework[] = [],
    frames: string[] = [], navWorkUrls: string[] = [], hasWorkTab: boolean = false, pageUrl: string = '',
    courseCards: number = 0) {
    this.blocks = blocks;
    this.kept = kept;
    this.detail = detail;
    this.error = error;
    this.items = items;
    this.frames = frames;
    this.navWorkUrls = navWorkUrls;
    this.hasWorkTab = hasWorkTab;
    this.pageUrl = pageUrl;
    this.courseCards = courseCards;
  }
}

const TITLE_NOISE: string[] = [
  '未交', '已完成', '已交', '已提交', '待批阅', '已批阅', '待完成', '未开始',
  '进行中', '已截止', '已过期', '去作答', '去完成', '查看', '作 答', '作业详情'
];

const JUNK_TITLES: string[] = [
  '课程已结束', '课程已开始', '课程结束', '已结束', '已截止', '已过期', '全部',
  '已完成', '未完成', '未交', '已交', '待批阅', '已批阅', '待评分', '已评分',
  '作业', '考试', '智能分析', '查看', '详情', '进入课程', '课程门户',
  '任务', '章节', '讨论', '资料'
];

const NO_YEAR = /(\d{1,2})\s*[-/月.]\s*(\d{1,2})\s*日?\s*(\d{1,2})[:：](\d{2})/;
const FULL_DATE = /(\d{4})\s*[-/年.]\s*(\d{1,2})\s*[-/月.]\s*(\d{1,2})\s*日?\s*(?:(\d{1,2})[:：](\d{2}))?/;
const LEFT_DAY = /(?:剩余|还有|剩)\s*(\d+)\s*天\s*(?:(\d+)\s*(?:小时|时))?/;
const LEFT_HOUR = /(?:剩余|还有|剩)\s*(\d+)\s*(?:小时|时)/;
const LEFT_MIN = /(?:剩余|还有|剩)\s*(\d+)\s*分钟/;
const REL_DAY = /(今天|明天|后天)\s*(\d{1,2})[:：](\d{2})/;
const SPACES = /\s+/g;

function toIntOr(s: string, def: number): number {
  const n = Number.parseInt(s, 10);
  return Number.isNaN(n) ? def : n;
}

/**
 * 学习通作业解析器（对应 Android HomeworkParser）。
 * 把 HOMEWORK_EXTRACT_JS 抓回的原始条目转成 Homework：
 * 标题清洗、时间归一、状态归一、去重、排序都在这里。
 */
export class HomeworkParser {
  /** 主入口：解析不出有效作业时返回空列表 */
  static parse(raw: string, now: number = Date.now()): Homework[] {
    return HomeworkParser.inspect(raw, now).items;
  }

  static inspect(raw: string, now: number = Date.now()): HwReport {
    const text = HomeworkParser.unwrap(raw);
    if (text.trim().length === 0) {
      return new HwReport(0, 0, '没有拿到页面数据', 'empty');
    }
    const root = jObj(parseJson(text));
    if (root === null) {
      return new HwReport(0, 0, text.substring(0, 600), 'json');
    }

    const error = jStr(root['error']);
    const diag = jObj(root['diag']);
    const blocks = diag === null ? 0 : jInt(diag['blocks'], 0);
    const pageText = jStr(root['pageText']);
    const rawItems = jArr(root['items']);
    const frames = jStrList(root['frames']);
    const navWork = jStrList(root['navWork']);
    const rawPageUrl = jStr(root['pageUrl']);
    const pageUrl = rawPageUrl.startsWith('http') ? rawPageUrl : '';
    const workTabRaw = root['workTab'];
    const hasWorkTab = jBool(workTabRaw, false) || jStr(workTabRaw) === '1' || jStr(workTabRaw) === 'true';
    let courseCards = jInt(root['courseCards'], 0);
    if (courseCards === 0 && diag !== null) {
      courseCards = jInt(diag['courseCards'], 0);
    }

    if (rawItems === null) {
      return new HwReport(blocks, 0, HomeworkParser.buildDetail(diag, pageText, null, frames, navWork),
        error.length > 0 ? error : 'noitems', [], frames, navWork, hasWorkTab, pageUrl, courseCards);
    }

    const seen: string[] = [];
    const kept: Homework[] = [];
    const samples: string[] = [];
    for (let i = 0; i < rawItems.length; i++) {
      const map = jObj(rawItems[i]);
      if (map === null) {
        continue;
      }
      const title = HomeworkParser.cleanTitle(jStr(map['title']));
      if (title.length === 0) {
        continue;
      }
      const course = HomeworkParser.cleanCourse(jStr(map['course']), title);
      const timeText = jStr(map['time']);
      const statusRaw = jStr(map['status']);
      const status = HomeworkStore.normalizeStatus(statusRaw);
      let href = jStr(map['href']);
      if (!href.startsWith('http')) {
        href = '';
      }
      if (href.length === 0) {
        href = pageUrl;
      }
      const key = (href.length > 0 ? href : course + '|' + title).toLowerCase();
      if (seen.indexOf(key) >= 0) {
        continue;
      }
      seen.push(key);
      kept.push(new Homework(course, title, HomeworkParser.parseDue(timeText, now), status, href));
      if (samples.length < 6) {
        samples.push('· ' + title + (timeText.length === 0 ? '' : ' | ' + timeText) +
          (status.length === 0 ? '' : ' | ' + status));
      }
    }

    // 有截止的在前（近的在上），没截止的按原顺序后置
    kept.sort((a: Homework, b: Homework) => {
      const az = a.dueAt === 0 ? 1 : 0;
      const bz = b.dueAt === 0 ? 1 : 0;
      if (az !== bz) {
        return az - bz;
      }
      const av = a.dueAt === 0 ? Number.MAX_SAFE_INTEGER : a.dueAt;
      const bv = b.dueAt === 0 ? Number.MAX_SAFE_INTEGER : b.dueAt;
      return av - bv;
    });
    return new HwReport(blocks, kept.length,
      HomeworkParser.buildDetail(diag, pageText, samples, frames, navWork),
      error, kept, frames, navWork, hasWorkTab, pageUrl, courseCards);
  }

  // ------------------------------------------------------------ 标题 / 课程清洗

  private static cleanTitle(raw: string): string {
    let t = raw.split('\u00a0').join(' ').replace(SPACES, ' ').trim();
    if (JUNK_TITLES.indexOf(t) >= 0) {
      return '';
    }
    if (t.indexOf('作业') < 0 && (t.indexOf('已结束') >= 0 || t.indexOf('已截止') >= 0)) {
      return '';
    }
    t = t.replace(/^[【\[（(]\s*(作业|任务)\s*[】\]）)]\s*/, '');
    for (let i = 0; i < TITLE_NOISE.length; i++) {
      const noise = TITLE_NOISE[i];
      if (t === noise) {
        return '';
      }
      if (t.startsWith(noise) && t.length > noise.length + 1) {
        t = t.substring(noise.length).trim();
      }
    }
    if (t.length > 60) {
      let cut = -1;
      const marks: string[] = ['。', '；', '\n'];
      for (let i = 0; i < marks.length; i++) {
        const idx = t.indexOf(marks[i]);
        if (idx >= 1 && idx <= 60 && (cut < 0 || idx < cut)) {
          cut = idx;
        }
      }
      t = cut >= 1 ? t.substring(0, cut) : t.substring(0, 60);
    }
    return t.trim();
  }

  private static cleanCourse(raw: string, title: string): string {
    const c = raw.split('\u00a0').join(' ').replace(SPACES, ' ').trim();
    if (c.length > 0 && c.length <= 40) {
      return c;
    }
    let head = title;
    const sp1 = title.indexOf(' ');
    const sp2 = title.indexOf('　');
    let cut = -1;
    if (sp1 >= 0) {
      cut = sp1;
    }
    if (sp2 >= 0 && (cut < 0 || sp2 < cut)) {
      cut = sp2;
    }
    if (cut >= 0) {
      head = title.substring(0, cut);
    }
    return head.length >= 3 && head.length <= 20 && head !== title ? head : '';
  }

  // ------------------------------------------------------------ 时间解析

  /** 把页面上的时间文案换成截止时间戳；认不出返回 0 */
  static parseDue(text: string, now: number = Date.now()): number {
    const t = text.split('\u00a0').join(' ').replace(SPACES, ' ').trim();
    if (t.length === 0) {
      return 0;
    }

    const mFull = FULL_DATE.exec(t);
    if (mFull !== null) {
      const y = toIntOr(mFull[1], -1);
      const mo = toIntOr(mFull[2], -1);
      const d = toIntOr(mFull[3], -1);
      if (y > 0 && mo > 0 && d > 0) {
        const h = mFull[4] !== undefined ? toIntOr(mFull[4], 23) : 23;
        const mi = mFull[5] !== undefined ? toIntOr(mFull[5], 59) : 59;
        return HomeworkParser.at(y, mo, d, h, mi);
      }
    }

    const mNoYear = NO_YEAR.exec(t);
    if (mNoYear !== null) {
      const mo = toIntOr(mNoYear[1], -1);
      const d = toIntOr(mNoYear[2], -1);
      const h = toIntOr(mNoYear[3], 23);
      const mi = toIntOr(mNoYear[4], 59);
      if (mo > 0 && d > 0) {
        const year = HomeworkParser.nearestYear(mo, d, h, mi, now);
        return HomeworkParser.at(year, mo, d, h, mi);
      }
    }

    const mRel = REL_DAY.exec(t);
    if (mRel !== null) {
      const base = new Date(now);
      if (mRel[1] === '明天') {
        base.setDate(base.getDate() + 1);
      } else if (mRel[1] === '后天') {
        base.setDate(base.getDate() + 2);
      }
      const h = toIntOr(mRel[2], 23);
      const mi = toIntOr(mRel[3], 59);
      return HomeworkParser.at(base.getFullYear(), base.getMonth() + 1, base.getDate(), h, mi);
    }

    const mLeftDay = LEFT_DAY.exec(t);
    if (mLeftDay !== null) {
      const days = toIntOr(mLeftDay[1], 0);
      const hours = mLeftDay[2] !== undefined ? toIntOr(mLeftDay[2], 0) : 0;
      return now + days * 86400000 + hours * 3600000;
    }
    const mLeftHour = LEFT_HOUR.exec(t);
    if (mLeftHour !== null) {
      const hours = toIntOr(mLeftHour[1], 0);
      return now + hours * 3600000;
    }
    const mLeftMin = LEFT_MIN.exec(t);
    if (mLeftMin !== null) {
      const minutes = toIntOr(mLeftMin[1], 0);
      return now + minutes * 60000;
    }
    return 0;
  }

  private static nearestYear(month: number, day: number, hour: number, minute: number, now: number): number {
    const year = new Date(now).getFullYear();
    const thisYear = HomeworkParser.at(year, month, day, hour, minute);
    if (thisYear <= 0) {
      return year;
    }
    return thisYear < now - 180 * 86400000 ? year + 1 : year;
  }

  private static at(year: number, month: number, day: number, hour: number, minute: number): number {
    if (month < 1 || month > 12 || day < 1 || day > 31 || hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      return 0;
    }
    const d = new Date(year, month - 1, day, hour, minute, 0, 0);
    // 校验非法日期（2 月 31 日之类会被 Date 滚到下个月）
    if (d.getMonth() !== month - 1 || d.getDate() !== day) {
      return 0;
    }
    return d.getTime();
  }

  // ------------------------------------------------------------ 诊断

  private static buildDetail(diag: Record<string, Object> | null, pageText: string, samples: string[] | null,
    frames: string[], navWork: string[]): string {
    let sb = '';
    if (diag !== null) {
      const keys = Object.keys(diag);
      for (let i = 0; i < keys.length; i++) {
        sb += keys[i] + ' = ' + jStr(diag[keys[i]]) + '\n';
      }
    } else {
      sb += '(脚本未返回诊断信息)\n';
    }
    if (samples !== null) {
      sb += '\n识别到的条目：\n';
      if (samples.length === 0) {
        sb += '(无)\n';
      } else {
        for (let i = 0; i < samples.length; i++) {
          sb += samples[i] + '\n';
        }
      }
    }
    if (frames.length > 0) {
      sb += '\n内嵌 frame（' + frames.length + ' 个）：\n';
      for (let i = 0; i < frames.length && i < 8; i++) {
        sb += '· ' + frames[i] + '\n';
      }
    }
    if (navWork.length > 0) {
      sb += '\n作业入口链接（' + navWork.length + ' 个）：\n';
      for (let i = 0; i < navWork.length && i < 8; i++) {
        sb += '· ' + navWork[i] + '\n';
      }
    }
    const text = pageText.replace(SPACES, ' ').trim();
    if (text.length > 0) {
      sb += '\n页面文字（前 600 字）：\n' + text.substring(0, 600);
    }
    return sb;
  }

  /** evaluateJavascript 返回的是被 JSON 编码的字符串，外层可能带引号 */
  private static unwrap(raw: string): string {
    const t = raw.trim();
    if (t.length >= 2 && t.charAt(0) === '"' && t.charAt(t.length - 1) === '"') {
      const v = parseJson(t);
      if (v !== null && typeof v === 'string') {
        return v as string;
      }
    }
    return t;
  }
}
