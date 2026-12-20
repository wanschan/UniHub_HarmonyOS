import { Prefs } from '../common/Prefs';
import { jArr, jNum, jObj, jStr, parseJson } from '../common/JsonUtil';

function pad2(v: number): string {
  return v < 10 ? '0' + v : '' + v;
}

/** 一门课的原始成绩记录（对应 Android GradeStore.GradeItem） */
export class GradeItem {
  year: string;
  term: string;
  code: string;
  name: string;
  nature: string;
  credit: number;
  score: string;
  point: number;
  remark: string;
  examType: string;
  teacher: string;
  xfjd: number;

  constructor(year: string = '', term: string = '', code: string = '', name: string = '',
    nature: string = '', credit: number = 0, score: string = '', point: number = -1,
    remark: string = '', examType: string = '', teacher: string = '', xfjd: number = -1) {
    this.year = year;
    this.term = term;
    this.code = code;
    this.name = name;
    this.nature = nature;
    this.credit = credit;
    this.score = score;
    this.point = point;
    this.remark = remark;
    this.examType = examType;
    this.teacher = teacher;
    this.xfjd = xfjd;
  }

  /** 分数数值；非数字成绩（等级制）返回 -1 */
  scoreNumber(): number {
    const s = this.score.trim();
    if (s.length === 0) {
      return -1;
    }
    const n = Number.parseFloat(s);
    return Number.isNaN(n) ? -1 : n;
  }

  /** 是否不及格；等级制成绩不参与判断 */
  isFail(): boolean {
    const s = this.scoreNumber();
    return s >= 0 && s < 60;
  }
}

/** 学期对（学年, 学期） */
export class TermPair {
  year: string;
  term: string;

  constructor(year: string, term: string) {
    this.year = year;
    this.term = term;
  }
}

/** 成绩仓库（对应 Android GradeStore） */
export class GradeStore {
  private static readonly K_ITEMS: string = 'grades:items-json';
  private static readonly K_UPDATED: string = 'grades:updated-at';
  private static readonly K_SOURCE: string = 'grades:source';

  static isEmpty(): boolean {
    return Prefs.str(GradeStore.K_ITEMS, '').trim().length === 0;
  }

  static load(): GradeItem[] {
    const raw = Prefs.str(GradeStore.K_ITEMS, '');
    if (raw.length === 0) {
      return [];
    }
    const parsed = parseJson(raw);
    const arr = jArr(parsed);
    if (arr === null) {
      return [];
    }
    const out: GradeItem[] = [];
    for (let i = 0; i < arr.length; i++) {
      const o = jObj(arr[i]);
      if (o === null) {
        continue;
      }
      const name = jStr(o['n']);
      if (name.length === 0) {
        continue;
      }
      out.push(new GradeItem(
        jStr(o['y']), jStr(o['t']), jStr(o['c']), name, jStr(o['na']),
        jNum(o['cr'], 0), jStr(o['s']), jNum(o['p'], -1), jStr(o['r']),
        jStr(o['et']), jStr(o['te']), jNum(o['xj'], -1)
      ));
    }
    return out;
  }

  static save(items: GradeItem[], source: string): void {
    const arr: Record<string, Object>[] = [];
    for (let i = 0; i < items.length; i++) {
      const g = items[i];
      const o: Record<string, Object> = {
        'y': g.year, 't': g.term, 'c': g.code, 'n': g.name, 'na': g.nature,
        'cr': g.credit, 's': g.score, 'p': g.point, 'r': g.remark,
        'et': g.examType, 'te': g.teacher, 'xj': g.xfjd
      };
      arr.push(o);
    }
    Prefs.putStr(GradeStore.K_ITEMS, JSON.stringify(arr));
    Prefs.putStr(GradeStore.K_UPDATED, '' + Date.now());
    Prefs.putStr(GradeStore.K_SOURCE, source);
  }

  static clear(): void {
    Prefs.del(GradeStore.K_ITEMS);
    Prefs.del(GradeStore.K_UPDATED);
    Prefs.del(GradeStore.K_SOURCE);
  }

  static updatedAt(): number {
    return Prefs.num(GradeStore.K_UPDATED, 0);
  }

  static source(): string {
    return Prefs.str(GradeStore.K_SOURCE, '');
  }

  static summary(): string {
    const at = GradeStore.updatedAt();
    if (at <= 0) {
      return '未导入成绩';
    }
    const d = new Date(at);
    return '导入于 ' + pad2(d.getMonth() + 1) + '-' + pad2(d.getDate()) + ' ' +
      pad2(d.getHours()) + ':' + pad2(d.getMinutes());
  }

  /** 数据里出现过的学期，按学年+学期倒序去重 */
  static terms(): TermPair[] {
    const all = GradeStore.load();
    const out: TermPair[] = [];
    for (let i = 0; i < all.length; i++) {
      const y = all[i].year.trim();
      const t = all[i].term.trim();
      if (y.length === 0 && t.length === 0) {
        continue;
      }
      let dup = false;
      for (let j = 0; j < out.length; j++) {
        if (out[j].year === y && out[j].term === t) {
          dup = true;
          break;
        }
      }
      if (!dup) {
        out.push(new TermPair(y, t));
      }
    }
    out.sort((a: TermPair, b: TermPair) => {
      if (a.year !== b.year) {
        return a.year < b.year ? 1 : -1;
      }
      if (a.term !== b.term) {
        return a.term < b.term ? 1 : -1;
      }
      return 0;
    });
    return out;
  }
}
