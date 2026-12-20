import { GradeItem } from './GradeStore';
import { jArr, jObj, jStr, parseJson } from '../common/JsonUtil';

export class GradeReport {
  rows: number;
  tableCount: number;
  picked: number;
  detail: string;
  error: string;
  items: GradeItem[];

  constructor(rows: number, tableCount: number, picked: number, detail: string, error: string = '',
    items: GradeItem[] = []) {
    this.rows = rows;
    this.tableCount = tableCount;
    this.picked = picked;
    this.detail = detail;
    this.error = error;
    this.items = items;
  }
}

class KeyAlias {
  std: string;
  aliases: string[];

  constructor(std: string, aliases: string[]) {
    this.std = std;
    this.aliases = aliases;
  }
}

const K_NAME = 'name';
const K_CODE = 'code';
const K_YEAR = 'year';
const K_TERM = 'term';
const K_NATURE = 'nature';
const K_CREDIT = 'credit';
const K_SCORE = 'score';
const K_POINT = 'point';
const K_XFJD = 'xfjd';
const K_REMARK = 'remark';
const K_EXAM = 'exam';
const K_TEACHER = 'teacher';

/** 标准字段 → 可接受的输入键（正方 jqGrid 名 + 常见中文表头），顺序即优先级 */
const KEYS: KeyAlias[] = [
  new KeyAlias(K_NAME, ['kcmc', '课程名称', '课程名', '课程']),
  new KeyAlias(K_CODE, ['kch', 'kcdm', '课程代码', '课程编号']),
  new KeyAlias(K_YEAR, ['xnmmc', 'xnm', '学年']),
  new KeyAlias(K_TERM, ['xqmmc', 'xqm', '学期']),
  new KeyAlias(K_NATURE, ['kcxzmc', 'kcxz', '课程性质']),
  new KeyAlias(K_CREDIT, ['xf', '学分']),
  new KeyAlias(K_SCORE, ['cj', '成绩', '分数', '考试结果']),
  new KeyAlias(K_POINT, ['jd', '绩点', '课程绩点']),
  new KeyAlias(K_XFJD, ['xfjd', '学分绩点']),
  new KeyAlias(K_REMARK, ['cjbz', '成绩备注', '备注']),
  new KeyAlias(K_EXAM, ['ksxz', 'ksxzmc', '考试性质', '成绩性质', '考核方式']),
  new KeyAlias(K_TEACHER, ['jsxm', '任课教师', '教师'])
];

function toDoubleOr(s: string, def: number): number {
  if (s.trim().length === 0) {
    return def;
  }
  const n = Number.parseFloat(s);
  return Number.isNaN(n) ? def : n;
}

function toIntOr(s: string, def: number): number {
  const n = Number.parseInt(s, 10);
  return Number.isNaN(n) ? def : n;
}

/**
 * 成绩解析器（对应 Android GradeParser）。
 * 把 GRADE_EXTRACT_JS 抓回的原始字段行转成 GradeItem：
 * 字段名归一、学分/绩点容错、诊断都在这里。
 */
export class GradeParser {
  /** 主入口：返回可存入仓库的成绩条目；解析不出有效行返回空列表 */
  static parse(raw: string): GradeItem[] {
    return GradeParser.inspect(raw).items;
  }

  /**
   * 解析并给出诊断。抓取脚本返回 `{rows:[{字段名:值}],diag:{...}}`。
   * 只有「有课名且有成绩」的行算有效；表头行、空行会被丢弃。
   */
  static inspect(raw: string): GradeReport {
    const text = GradeParser.unwrap(raw);
    if (text.trim().length === 0) {
      return new GradeReport(0, 0, -1, '没有拿到页面数据', 'empty');
    }
    const root = jObj(parseJson(text));
    if (root === null) {
      return new GradeReport(0, 0, -1, text.substring(0, 600), 'json');
    }

    const error = jStr(root['error']);
    const diag = jObj(root['diag']);
    const tableCount = diag === null ? 0 : toIntOr(jStr(diag['tables']), 0);
    const picked = diag === null ? -1 : toIntOr(jStr(diag['picked']), -1);
    const rawRows = jArr(root['rows']);
    if (rawRows === null) {
      return new GradeReport(0, tableCount, picked, GradeParser.dump(diag),
        error.length > 0 ? error : 'norows');
    }

    const items: GradeItem[] = [];
    const samples: string[] = [];
    for (let i = 0; i < rawRows.length; i++) {
      const map = jObj(rawRows[i]);
      if (map === null) {
        continue;
      }
      const all = GradeParser.normKeys(map);
      const name = jStr(all[K_NAME]);
      if (name.length === 0) {
        continue;
      }
      const score = jStr(all[K_SCORE]);
      if (score.length === 0) {
        continue;
      }
      items.push(new GradeItem(
        jStr(all[K_YEAR]),
        jStr(all[K_TERM]),
        jStr(all[K_CODE]),
        name,
        jStr(all[K_NATURE]),
        toDoubleOr(jStr(all[K_CREDIT]), 0),
        score,
        toDoubleOr(jStr(all[K_POINT]), -1),
        jStr(all[K_REMARK]),
        jStr(all[K_EXAM]),
        jStr(all[K_TEACHER]),
        toDoubleOr(jStr(all[K_XFJD]), -1)
      ));
      if (samples.length < 4) {
        samples.push(name + ' / ' + score + ' / ' + jStr(all[K_CREDIT]) + ' 学分');
      }
    }

    let detail = '识别成绩行 ' + items.length + ' 条；页面表格 ' + tableCount + ' 张，选中第 ' +
      (picked + 1) + ' 张\n';
    if (samples.length > 0) {
      detail += '样例：\n';
      for (let i = 0; i < samples.length; i++) {
        detail += '  · ' + samples[i] + '\n';
      }
    }
    if (items.length === 0 && error.length > 0) {
      detail += '错误：' + error + '\n';
    }
    detail += GradeParser.dump(diag);
    return new GradeReport(
      items.length, tableCount, picked, detail,
      items.length === 0 ? (error.length > 0 ? error : 'empty') : '',
      items
    );
  }

  private static normKeys(map: Record<string, Object>): Record<string, Object> {
    const out: Record<string, Object> = {};
    const existing = Object.keys(map);
    for (let i = 0; i < KEYS.length; i++) {
      const ka = KEYS[i];
      for (let j = 0; j < ka.aliases.length; j++) {
        const a = ka.aliases[j];
        if (existing.indexOf(a) >= 0) {
          out[ka.std] = map[a];
          break;
        }
      }
    }
    return out;
  }

  private static dump(diag: Record<string, Object> | null): string {
    if (diag === null) {
      return '(脚本未返回诊断信息)';
    }
    let sb = '';
    const keys = Object.keys(diag);
    for (let i = 0; i < keys.length; i++) {
      sb += keys[i] + ' = ' + jStr(diag[keys[i]]) + '\n';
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
