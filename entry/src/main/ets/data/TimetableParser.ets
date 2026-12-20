import { parseJson, jArr, jInt, jObj, jStr, jNum } from '../common/JsonUtil';
import { CourseItem, TimetableStore } from './TimetableStore';

/** 单元格（对应 Android TimetableParser.Cell） */
export class TtCell {
  row: number;
  col: number;
  rowSpan: number;
  colSpan: number;
  text: string;

  constructor(row: number, col: number, rowSpan: number, colSpan: number, text: string) {
    this.row = row;
    this.col = col;
    this.rowSpan = rowSpan;
    this.colSpan = colSpan;
    this.text = text;
  }
}

export class TtUrpRow {
  day: number;
  start: number;
  end: number;
  text: string;

  constructor(day: number, start: number, end: number, text: string) {
    this.day = day;
    this.start = start;
    this.end = end;
    this.text = text;
  }
}

export class TtTableInfo {
  index: number;
  rows: number;
  cols: number;
  filled: number;
  dayRow: number;
  raw: number;
  head: string;
  tds: number;
  withTd: number;
  html: number;
  sample: string;
  via: string;

  constructor(index: number, rows: number, cols: number, filled: number, dayRow: number = 0,
    raw: number = 0, head: string = '', tds: number = 0, withTd: number = 0, html: number = 0,
    sample: string = '', via: string = 'dom') {
    this.index = index;
    this.rows = rows;
    this.cols = cols;
    this.filled = filled;
    this.dayRow = dayRow;
    this.raw = raw;
    this.head = head;
    this.tds = tds;
    this.withTd = withTd;
    this.html = html;
    this.sample = sample;
    this.via = via;
  }
}

export class TtGrid {
  cells: TtCell[];
  rows: number;
  cols: number;
  tableCount: number;
  pickedTable: number;
  tables: TtTableInfo[];
  docs: number;
  pageText: number;
  docText: number[];
  jsVersion: number;
  domHtml: string;
  urpRows: TtUrpRow[];
  urpSeen: number;
  urpDbg: string;

  constructor(cells: TtCell[], rows: number, cols: number, tableCount: number = 0, pickedTable: number = -1,
    tables: TtTableInfo[] = [], docs: number = 0, pageText: number = -1, docText: number[] = [],
    jsVersion: number = 0, domHtml: string = '', urpRows: TtUrpRow[] = [], urpSeen: number = 0,
    urpDbg: string = '') {
    this.cells = cells;
    this.rows = rows;
    this.cols = cols;
    this.tableCount = tableCount;
    this.pickedTable = pickedTable;
    this.tables = tables;
    this.docs = docs;
    this.pageText = pageText;
    this.docText = docText;
    this.jsVersion = jsVersion;
    this.domHtml = domHtml;
    this.urpRows = urpRows;
    this.urpSeen = urpSeen;
    this.urpDbg = urpDbg;
  }
}

/** 课程三元组（对应 Kotlin Triple<name, place, weeks>） */
export class CourseTriple {
  name: string;
  place: string;
  weeks: string;

  constructor(name: string, place: string, weeks: string) {
    this.name = name;
    this.place = place;
    this.weeks = weeks;
  }
}

export class TtReport {
  courses: number;
  tableCount: number;
  cols: number;
  rows: number;
  filled: number;
  headerRow: number;
  courseCells: number;
  detail: string;
  pickedTable: number;
  maxFilled: number;

  constructor(courses: number, tableCount: number, cols: number, rows: number, filled: number,
    headerRow: number, courseCells: number, detail: string, pickedTable: number = -1,
    maxFilled: number = 0) {
    this.courses = courses;
    this.tableCount = tableCount;
    this.cols = cols;
    this.rows = rows;
    this.filled = filled;
    this.headerRow = headerRow;
    this.courseCells = courseCells;
    this.detail = detail;
    this.pickedTable = pickedTable;
    this.maxFilled = maxFilled;
  }

  ok(): boolean {
    return this.courses > 0;
  }
}

const MAX_PERIOD: number = 12;
const WEEKDAYS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

const WEEK_PATTERN = /[（(]?\s*\d+(?:\s*[-~,，]\s*\d+)*\s*周(?:\([单双]\)|（[单双]）|单|双)?\s*[)）]?/g;
const WEEK_PATTERN_ONE = /[（(]?\s*\d+(?:\s*[-~,，]\s*\d+)*\s*周(?:\([单双]\)|（[单双]）|单|双)?\s*[)）]?/;
const SLOT_WEEK_LINE = /^[（(]\s*\d{1,2}\s*[-~]\s*\d{1,2}\s*节\s*[)）]\s*(.+)$/;
const SLOT_NUMBER = /^第?\s*(\d{1,2})\s*[-~]?\s*(\d{0,2})\s*节?$/;
const SLOT_RANGE = /^第?\s*(\d{1,2})\s*[-~]\s*(\d{1,2})\s*节?$/;
const V_WEEKS = /周数\s*[:：]\s*(\S+)/;
const V_PLACE = /上课地点\s*[:：]\s*(.+?)(?:\s*教师|$)/;
const PLACE_HINT = /(楼|室|馆|场|机房|实验|校区|中心|基地|阶|教\d|\d+-\d+)/;
const PLACE_PREFIX = /(第[一二三四五六七八九十百零0-9]{1,3}|教[一二三四五六七八九十0-9]{1,2}|[一二三四五六七八九十]{1,2}号)$/;
const TEACHER_HINT = /(主讲|老师|教师|助教|教授)/;
const INLINE_SPLIT = new RegExp(
  '(?=[（(]\\s*\\d{1,2}\\s*[-~]\\s*\\d{1,2}\\s*节\\s*[)）])' +
    '|(?=周数\\s*[:：])|(?=上课地点\\s*[:：])|(?=校区\\s*[:：])|(?=教师\\s*[:：])' +
    '|(?=(?:本部|东校区|西校区|南校区|北校区|新校区|老校区)[\\s\\u00a0])' +
    '|(?=[\\u4e00-\\u9fa5]{2,4}\\s*[（(]\\s*(?:主讲|老师|教师|助教)\\s*[)）])'
);
const NAME_MARKS = /[★☆〇■◆◇●○\s]+$/g;
const NOISE_CLOCK = /^\d{1,2}[:：]\d{2}([-~]\d{1,2}[:：]\d{2})?$/;
const NOISE_WORD = /^(上午|下午|晚上|中午|早自习|晚自习)$/;
const TUNE_PREFIX = /^[【\[]\s*调\s*[】\]]/;
const MULTI_SPACE = /\s{2,}/g;

function intOf(v: Object | null | undefined, fallback: number = 0): number {
  return jInt(v, fallback);
}

function strOf(v: Object | null | undefined): string {
  return jStr(v);
}

/**
 * 教务系统课表解析（对应 Android TimetableParser）。
 * 抓取脚本只负责把页面上每张表按 rowspan / colspan 展开成网格，
 * 找表、认列、剥周次、猜地点都在这里。
 */
export class TimetableParser {
  static readonly MAX_PERIOD: number = MAX_PERIOD;

  /** 去掉 evaluateJavascript 结果外层的字符串引号与转义 */
  static unwrap(raw: string): string | null {
    const text = raw.trim();
    if (text.length === 0 || text === 'null') {
      return null;
    }
    const root = parseJson(text);
    if (root === null) {
      return null;
    }
    if (typeof root === 'string') {
      return root as string;
    }
    if (typeof root === 'object' && !Array.isArray(root)) {
      return text;
    }
    return null;
  }

  static parse(raw: string): CourseItem[] {
    const json = TimetableParser.unwrap(raw);
    if (json === null) {
      return [];
    }
    const grid = TimetableParser.decodeGrid(json);
    if (grid === null) {
      return [];
    }
    return TimetableParser.fromGrid(grid);
  }

  static inspect(raw: string): TtReport {
    const json = TimetableParser.unwrap(raw);
    const grid = json === null ? null : TimetableParser.decodeGrid(json);
    const courses = grid === null ? [] : TimetableParser.fromGrid(grid);
    const headerRow = grid === null ? -1 : TimetableParser.headerRowOf(grid);
    let courseCells = 0;
    if (grid !== null) {
      const dayCols: number[] = [];
      if (headerRow >= 0) {
        for (let i = 0; i < grid.cells.length; i++) {
          const c = grid.cells[i];
          if (c.row === headerRow && TimetableParser.dayOf(c.text) !== 0) {
            if (dayCols.indexOf(c.col) < 0) {
              dayCols.push(c.col);
            }
          }
        }
      }
      for (let i = 0; i < grid.cells.length; i++) {
        const c = grid.cells[i];
        if (c.row > headerRow && dayCols.indexOf(c.col) >= 0 &&
          TimetableParser.parseCellCourses(c.text).length > 0) {
          courseCells++;
        }
      }
    }
    let filled = 0;
    if (grid !== null) {
      for (let i = 0; i < grid.cells.length; i++) {
        if (grid.cells[i].text.trim().length > 0) {
          filled++;
        }
      }
    }
    let maxFilled = 0;
    if (grid !== null) {
      for (let i = 0; i < grid.tables.length; i++) {
        if (grid.tables[i].filled > maxFilled) {
          maxFilled = grid.tables[i].filled;
        }
      }
    }
    return new TtReport(
      courses.length,
      grid === null ? 0 : grid.tableCount,
      grid === null ? 0 : grid.cols,
      grid === null ? 0 : grid.rows,
      filled,
      headerRow,
      courseCells,
      TimetableParser.describe(raw),
      grid === null ? -1 : grid.pickedTable,
      maxFilled
    );
  }

  /** 失败时给用户看的一行人话：几张表、选中哪张、多大、抽几个格子 */
  static describe(raw: string): string {
    const json = TimetableParser.unwrap(raw);
    if (json === null) {
      return '页面没有返回任何数据（可能是空白页，或还没加载完）';
    }
    const grid = TimetableParser.decodeGrid(json);
    if (grid === null) {
      return '返回的数据不是课表网格';
    }
    let filled = 0;
    for (let i = 0; i < grid.cells.length; i++) {
      if (grid.cells[i].text.trim().length > 0) {
        filled++;
      }
    }
    let head = '表格 ' + grid.tableCount + ' 张';
    if (grid.pickedTable >= 0) {
      head += '，选中第 ' + (grid.pickedTable + 1) + ' 张';
    } else {
      head += '，一张都没选中';
    }
    head += '，' + grid.cols + ' 列 × ' + grid.rows + ' 行';
    head += '，有内容单元格 ' + filled + ' 个';
    if (grid.docs > 1) {
      head += '，扫描文档 ' + grid.docs + ' 个';
    }
    if (grid.pageText >= 0) {
      head += '，整页文字 ' + grid.pageText;
    }
    if (grid.docText.length > 0) {
      head += '，各文档字数 ' + grid.docText.join('/');
    }
    if (grid.jsVersion > 0) {
      head += '，抓取脚本 v' + grid.jsVersion;
    }
    if (grid.urpRows.length > 0) {
      head += '，URP纵排 ' + grid.urpRows.length + ' 行（每星期一个tbody）';
    }
    if (grid.urpSeen > 0) {
      head += '，URP识别 ' + grid.urpSeen + ' 个星期tbody';
      if (grid.urpDbg.trim().length > 0) {
        head += ' [' + grid.urpDbg + ']';
      }
    }
    let tableLines = '';
    if (grid.tables.length > 0) {
      tableLines = '\n\n各表规模（有字 = 取到的文字格子数，原文 = DOM 里的字数，星期行 = 同一行里最多几个「星期X」）：';
      for (let i = 0; i < grid.tables.length; i++) {
        const t = grid.tables[i];
        tableLines += '\n  #' + (t.index + 1) + '  ' + t.cols + '列×' + t.rows + '行  有字' + t.filled +
          '  原文' + t.raw + '  星期行' + t.dayRow;
        if (t.tds > 0 || t.html > 0) {
          tableLines += '\n       td' + t.tds + '个（textContent有字' + t.withTd + '个）  innerHTML' + t.html;
          if (t.sample.trim().length > 0) {
            tableLines += '  样本「' + t.sample.substring(0, 30) + '」';
          }
          if (t.via === 'html') {
            tableLines += '  ← 字符串重建';
          }
          if (t.via === 'geom') {
            tableLines += '  ← 坐标重建';
          }
        }
        if (t.index === grid.pickedTable) {
          tableLines += '  ← 选中';
        }
        if (t.head.trim().length > 0) {
          tableLines += '  | ' + t.head.split('\n').join(' ').substring(0, 30);
        }
      }
    }
    const sampleParts: string[] = [];
    for (let i = 0; i < grid.cells.length && sampleParts.length < 6; i++) {
      const c = grid.cells[i];
      if (c.text.trim().length > 0) {
        sampleParts.push('r' + c.row + 'c' + c.col + ': ' +
          c.text.split('\n').join('｜').substring(0, 48));
      }
    }
    const sampleText = sampleParts.length === 0 ? '' : '\n\n前几个单元格：\n' + sampleParts.join('\n');
    const domText = grid.domHtml.length === 0 ? '' :
      '\n\n真实DOM原文（前2000字）：\n' + grid.domHtml.substring(0, 2000);
    return head + tableLines + sampleText + domText;
  }

  private static headerRowOf(grid: TtGrid): number {
    let bestRow = -1;
    let bestCount = 0;
    const rows: number[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      const c = grid.cells[i];
      if (c.rowSpan === 1 && c.colSpan === 1 && rows.indexOf(c.row) < 0) {
        rows.push(c.row);
      }
    }
    for (let i = 0; i < rows.length; i++) {
      let cnt = 0;
      for (let j = 0; j < grid.cells.length; j++) {
        const c = grid.cells[j];
        if (c.rowSpan === 1 && c.colSpan === 1 && c.row === rows[i] && TimetableParser.dayOf(c.text) !== 0) {
          cnt++;
        }
      }
      if (cnt > bestCount) {
        bestCount = cnt;
        bestRow = rows[i];
      }
    }
    return bestCount >= 5 ? bestRow : -1;
  }

  private static decodeGrid(json: string): TtGrid | null {
    const root = jObj(parseJson(json));
    if (root === null) {
      return null;
    }
    const rawCells = jArr(root['cells']);
    if (rawCells === null) {
      return null;
    }
    const cells: TtCell[] = [];
    for (let i = 0; i < rawCells.length; i++) {
      const o = jObj(rawCells[i]);
      if (o === null) {
        continue;
      }
      const text = jStr(o['t']);
      if (text.length === 0) {
        continue;
      }
      cells.push(new TtCell(
        intOf(o['r'], 0),
        intOf(o['c'], 0),
        Math.max(1, intOf(o['rs'], 1)),
        Math.max(1, intOf(o['cs'], 1)),
        text
      ));
    }
    const diag = jObj(root['diag']);
    const tables: TtTableInfo[] = [];
    if (diag !== null) {
      const rawTables = jArr(diag['list']);
      if (rawTables !== null) {
        for (let i = 0; i < rawTables.length; i++) {
          const o = jObj(rawTables[i]);
          if (o === null) {
            continue;
          }
          let via = jStr(o['via']);
          if (via.length === 0) {
            via = 'dom';
          }
          tables.push(new TtTableInfo(
            intOf(o['i'], 0), intOf(o['rows'], 0), intOf(o['cols'], 0), intOf(o['filled'], 0),
            intOf(o['day'], 0), intOf(o['raw'], 0), jStr(o['head']), intOf(o['tds'], 0),
            intOf(o['withTd'], 0), intOf(o['html'], 0), jStr(o['sample']), via
          ));
        }
      }
    }
    const docText: number[] = [];
    if (diag !== null) {
      const rawDocText = jArr(diag['docText']);
      if (rawDocText !== null) {
        for (let i = 0; i < rawDocText.length; i++) {
          docText.push(intOf(rawDocText[i], -1));
        }
      }
    }
    const urpRows: TtUrpRow[] = [];
    const rawUrp = jArr(root['urpRows']);
    if (rawUrp !== null) {
      for (let i = 0; i < rawUrp.length; i++) {
        const o = jObj(rawUrp[i]);
        if (o === null) {
          continue;
        }
        urpRows.push(new TtUrpRow(intOf(o['d'], 0), intOf(o['s'], 0), intOf(o['e'], 0), jStr(o['t'])));
      }
    }
    return new TtGrid(
      cells,
      intOf(root['rows'], 0),
      intOf(root['cols'], 0),
      diag === null ? 0 : intOf(diag['tables'], 0),
      diag === null ? -1 : intOf(diag['picked'], -1),
      tables,
      diag === null ? 0 : intOf(diag['docs'], 0),
      diag === null ? -1 : intOf(diag['pageText'], -1),
      docText,
      diag === null ? 0 : intOf(diag['ver'], 0),
      diag === null ? '' : jStr(diag['domHtml']),
      urpRows,
      diag === null ? 0 : intOf(diag['urpSeen'], 0),
      diag === null ? '' : jStr(diag['urpDbg'])
    );
  }

  // ------------------------------------------------------------ 核心

  static fromGrid(grid: TtGrid): CourseItem[] {
    if (grid.urpRows.length > 0) {
      return TimetableParser.fromUrpRows(grid.urpRows);
    }
    if (grid.cells.length === 0) {
      return [];
    }
    // 1) 找表头行：含 5 个以上「星期X」的那一行
    const headerRow = TimetableParser.headerRowOf(grid);
    if (headerRow < 0) {
      return TimetableParser.fromVerticalList(grid);
    }

    const dayCols: number[] = [];
    const dayColVals: number[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      const cell = grid.cells[i];
      if (cell.row === headerRow) {
        const d = TimetableParser.dayOf(cell.text);
        if (d !== 0 && dayCols.indexOf(cell.col) < 0) {
          dayCols.push(cell.col);
          dayColVals.push(d);
        }
      }
    }
    let firstDayCol = -1;
    for (let i = 0; i < dayCols.length; i++) {
      if (firstDayCol < 0 || dayCols[i] < firstDayCol) {
        firstDayCol = dayCols[i];
      }
    }
    const bodyStart = headerRow + 1;
    const slots = TimetableParser.slotMap(grid, firstDayCol < 0 ? null : firstDayCol, bodyStart);

    const out: CourseItem[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      const cell = grid.cells[i];
      if (cell.row <= headerRow) {
        continue;
      }
      const colIdx = dayCols.indexOf(cell.col);
      if (colIdx < 0) {
        continue;
      }
      const day = dayColVals[colIdx];
      const slot = slots.get(cell.row);
      const start = slot !== undefined ? slot[0] : (cell.row - bodyStart + 1);
      if (start < 1 || start > MAX_PERIOD) {
        continue;
      }
      const slotSpan = slot !== undefined ? slot[1] : 1;
      let span = Math.max(cell.rowSpan, slotSpan);
      span = Math.min(MAX_PERIOD - start + 1, Math.max(1, span));

      const parsed = TimetableParser.parseCellCourses(cell.text);
      for (let j = 0; j < parsed.length; j++) {
        out.push(new CourseItem(day, start, span, parsed[j].name, parsed[j].place, parsed[j].weeks));
      }
    }
    return TimetableParser.dedupeSort(out);
  }

  /** 行号 → [起始节次, 持续节数]，来自「节次」列 */
  private static slotMap(grid: TtGrid, firstDayCol: number | null, bodyStart: number): Map<number, number[]> {
    const limit = firstDayCol === null ? 2 : firstDayCol;
    const hitCols: number[] = [];
    const hitCounts: number[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      const c = grid.cells[i];
      if (c.col < limit && c.row >= bodyStart && SLOT_NUMBER.test(c.text)) {
        const idx = hitCols.indexOf(c.col);
        if (idx < 0) {
          hitCols.push(c.col);
          hitCounts.push(1);
        } else {
          hitCounts[idx] = hitCounts[idx] + 1;
        }
      }
    }
    let bestCol = -1;
    let bestCnt = 0;
    for (let i = 0; i < hitCols.length; i++) {
      if (hitCounts[i] > bestCnt) {
        bestCnt = hitCounts[i];
        bestCol = hitCols[i];
      }
    }
    const map = new Map<number, number[]>();
    if (bestCol < 0) {
      return map;
    }
    for (let i = 0; i < grid.cells.length; i++) {
      const cell = grid.cells[i];
      if (cell.col !== bestCol || cell.row < bodyStart) {
        continue;
      }
      const m = SLOT_NUMBER.exec(cell.text);
      if (m === null || m[0] !== cell.text) {
        continue;
      }
      const a = Number.parseInt(m[1], 10);
      if (Number.isNaN(a)) {
        continue;
      }
      const b = m[2].length > 0 ? Number.parseInt(m[2], 10) : 0;
      const span = b > a ? b - a + 1 : 1;
      for (let r = cell.row; r < cell.row + cell.rowSpan; r++) {
        map.set(r, [a, span]);
      }
    }
    return map;
  }

  /** 纵排版课表：`星期 | 节次 | 课表信息` 三列 */
  static fromVerticalList(grid: TtGrid): CourseItem[] {
    if (grid.cells.length === 0) {
      return [];
    }
    const colList: number[] = [];
    const colDayCounts: number[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      const c = grid.cells[i];
      let idx = colList.indexOf(c.col);
      if (idx < 0) {
        colList.push(c.col);
        colDayCounts.push(0);
        idx = colList.length - 1;
      }
      if (TimetableParser.dayOf(c.text) !== 0) {
        colDayCounts[idx] = colDayCounts[idx] + 1;
      }
    }
    let dayCol = -1;
    let bestDayCnt = 0;
    for (let i = 0; i < colList.length; i++) {
      if (colDayCounts[i] >= 5 && colDayCounts[i] > bestDayCnt) {
        bestDayCnt = colDayCounts[i];
        dayCol = colList[i];
      }
    }
    if (dayCol < 0) {
      return [];
    }

    const others: TtCell[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      if (grid.cells[i].col !== dayCol) {
        others.push(grid.cells[i]);
      }
    }
    const slotCells: TtCell[] = [];
    for (let i = 0; i < others.length; i++) {
      if (SLOT_RANGE.test(others[i].text)) {
        slotCells.push(others[i]);
      }
    }
    // 按列挑 slot 单元格最多的那一列
    let slotColCol = -1;
    let slotColCnt = 0;
    for (let i = 0; i < slotCells.length; i++) {
      let cnt = 0;
      for (let j = 0; j < slotCells.length; j++) {
        if (slotCells[j].col === slotCells[i].col) {
          cnt++;
        }
      }
      if (cnt > slotColCnt) {
        slotColCnt = cnt;
        slotColCol = slotCells[i].col;
      }
    }
    const slotCol: TtCell[] = [];
    for (let i = 0; i < slotCells.length; i++) {
      if (slotCells[i].col === slotColCol) {
        slotCol.push(slotCells[i]);
      }
    }
    const courseCells: TtCell[] = [];
    for (let i = 0; i < others.length; i++) {
      const t = others[i].text;
      if (t.indexOf('上课地点') >= 0 || t.indexOf('周数') >= 0) {
        courseCells.push(others[i]);
      }
    }
    if (slotCol.length === 0 || courseCells.length === 0) {
      return [];
    }

    const slotOf = new Map<number, number[]>();
    for (let i = 0; i < slotCol.length; i++) {
      const cell = slotCol[i];
      const m = SLOT_RANGE.exec(cell.text);
      if (m === null || m[0] !== cell.text) {
        continue;
      }
      const a = Number.parseInt(m[1], 10);
      const b = Number.parseInt(m[2], 10);
      if (Number.isNaN(a) || Number.isNaN(b) || a < 1 || a > MAX_PERIOD) {
        continue;
      }
      const span = b > a ? b - a + 1 : 1;
      for (let r = cell.row; r < cell.row + cell.rowSpan; r++) {
        slotOf.set(r, [a, span]);
      }
    }

    const dayCells: TtCell[] = [];
    for (let i = 0; i < grid.cells.length; i++) {
      if (grid.cells[i].col === dayCol) {
        dayCells.push(grid.cells[i]);
      }
    }
    dayCells.sort((a: TtCell, b: TtCell) => a.row - b.row);

    const out: CourseItem[] = [];
    for (let i = 0; i < dayCells.length; i++) {
      const dayCell = dayCells[i];
      const day = TimetableParser.dayOf(dayCell.text);
      if (day === 0) {
        continue;
      }
      const endRow = i + 1 < dayCells.length
        ? dayCells[i + 1].row - 1
        : dayCell.row + dayCell.rowSpan - 1;
      for (let j = 0; j < courseCells.length; j++) {
        const cell = courseCells[j];
        if (cell.row < dayCell.row || cell.row > endRow) {
          continue;
        }
        const slot = slotOf.get(cell.row);
        if (slot === undefined) {
          continue;
        }
        const parsed = TimetableParser.parseVerticalCell(cell.text);
        if (parsed === null) {
          continue;
        }
        const span = Math.min(MAX_PERIOD - slot[0] + 1, Math.max(1, slot[1]));
        out.push(new CourseItem(day, slot[0], span, parsed.name, parsed.place, parsed.weeks));
      }
    }
    return TimetableParser.dedupeSort(out);
  }

  private static fromUrpRows(rows: TtUrpRow[]): CourseItem[] {
    const out: CourseItem[] = [];
    for (let i = 0; i < rows.length; i++) {
      const row = rows[i];
      const span = Math.min(MAX_PERIOD - row.start + 1, Math.max(1, row.end - row.start + 1));
      const parsed = TimetableParser.parseVerticalCell(row.text);
      if (parsed === null) {
        continue;
      }
      out.push(new CourseItem(row.day, row.start, span, parsed.name, parsed.place, parsed.weeks));
    }
    return TimetableParser.dedupeSort(out);
  }

  /** 纵排版的课程格：`课程名` + `周数：1-16周 校区:本部 上课地点：思源楼-210-智慧教室 教师 ：张三(主讲)` */
  static parseVerticalCell(raw: string): CourseTriple | null {
    const lines = TimetableParser.normalize(raw);
    if (lines.length === 0) {
      return null;
    }
    const name = TimetableParser.cleanName(lines[0]);
    if (name.length < 2) {
      return null;
    }
    const joined = lines.join(' ');
    const mw = V_WEEKS.exec(joined);
    const weeks = mw !== null ? mw[1].trim() : '';
    let place = '';
    const mp = V_PLACE.exec(joined);
    if (mp !== null) {
      const p = mp[1].trim();
      if (p.length > 0) {
        place = TimetableParser.tidy(p);
      }
    }
    if (place.length === 0) {
      for (let i = 1; i < lines.length; i++) {
        const line = lines[i];
        if (PLACE_HINT.test(line) && !TEACHER_HINT.test(line) &&
          line.indexOf('周数') < 0 && line.indexOf('上课地点') < 0) {
          place = TimetableParser.tidy(line);
          break;
        }
      }
    }
    return new CourseTriple(name, place, weeks);
  }

  /** 表头单元格 → 星期几；0 表示认不出 */
  static dayOf(text: string): number {
    let t = text.replace(/[\s\u00A0]/g, '');
    t = t.replace(/[（）()【】\[\]：:·.、]/g, '');
    t = t.split('上午').join('').split('下午').join('').split('中午').join('').split('晚上').join('');
    t = t.replace(/第?[一二三四五六七八九十\d]+节/g, '');
    const bare = t.split('星期').join('').split('礼拜').join('').split('周').join('');
    if (bare.length === 0 || bare.length > 1) {
      return 0;
    }
    if (bare === '天') {
      return 7;
    }
    for (let i = 0; i < WEEKDAYS.length; i++) {
      if (bare === WEEKDAYS[i]) {
        return i + 1;
      }
    }
    const low = bare.toLowerCase();
    if (low >= '1' && low <= '7') {
      return Number.parseInt(low, 10);
    }
    if (low === 'mon') {
      return 1;
    }
    if (low === 'tue') {
      return 2;
    }
    if (low === 'wed') {
      return 3;
    }
    if (low === 'thu') {
      return 4;
    }
    if (low === 'fri') {
      return 5;
    }
    if (low === 'sat') {
      return 6;
    }
    if (low === 'sun') {
      return 7;
    }
    return 0;
  }

  /** 一个单元格里可能有多门课（正方把同学期的两门课塞进同一格） */
  static parseCellCourses(raw: string): CourseTriple[] {
    const lines = TimetableParser.normalize(raw);
    if (lines.length === 0) {
      return [];
    }
    const slotIdx: number[] = [];
    for (let i = 0; i < lines.length; i++) {
      if (SLOT_WEEK_LINE.test(lines[i])) {
        slotIdx.push(i);
      }
    }
    if (slotIdx.length > 0) {
      const out: CourseTriple[] = [];
      for (let i = 0; i < slotIdx.length; i++) {
        const k = slotIdx[i];
        const titleIdx = k - 1;
        if (titleIdx < 0) {
          continue;
        }
        const name = TimetableParser.cleanName(lines[titleIdx]);
        if (name.length < 2) {
          continue;
        }
        const end = i + 1 < slotIdx.length ? slotIdx[i + 1] - 2 : lines.length - 1;
        const m = SLOT_WEEK_LINE.exec(lines[k]);
        const weeks = m !== null ? m[1].trim() : '';
        let place = '';
        for (let j = k + 1; j <= end && j < lines.length; j++) {
          if (PLACE_HINT.test(lines[j]) && !TEACHER_HINT.test(lines[j])) {
            place = TimetableParser.tidy(lines[j]);
            break;
          }
        }
        out.push(new CourseTriple(name, place, weeks));
      }
      if (out.length > 0) {
        return out;
      }
    }
    const single = TimetableParser.parseCellText(lines.join('\n'));
    return single === null ? [] : [single];
  }

  /** 单元格文本 → (课程名, 地点, 周次) */
  static parseCellText(raw: string): CourseTriple | null {
    const text = raw.split('\u00A0').join(' ').split('\r').join('\n').trim();
    if (text.length === 0 || TimetableParser.isNoise(text)) {
      return null;
    }
    const mw = WEEK_PATTERN_ONE.exec(text);
    const weeks = mw !== null ? mw[0].trim() : '';
    const withoutWeeks = text.replace(new RegExp(WEEK_PATTERN_ONE.source, 'g'), ' ');

    if (withoutWeeks.indexOf('@') >= 0) {
      const rawParts = withoutWeeks.split('@');
      const parts: string[] = [];
      for (let i = 0; i < rawParts.length; i++) {
        const s = rawParts[i].trim();
        if (s.length > 0) {
          parts.push(s);
        }
      }
      if (parts.length > 0) {
        const name = TimetableParser.cleanName(parts[0]);
        let place = '';
        for (let i = 1; i < parts.length; i++) {
          if (PLACE_HINT.test(parts[i])) {
            place = parts[i];
            break;
          }
        }
        if (place.length === 0 && parts.length > 1) {
          place = parts[1];
        }
        return new CourseTriple(name, TimetableParser.tidy(place), weeks);
      }
    }

    const lines = TimetableParser.normalize(withoutWeeks);
    if (lines.length === 0) {
      return null;
    }

    if (lines.length === 1) {
      const one = lines[0];
      const sp = one.indexOf(' ');
      if (sp > 1) {
        const head = one.substring(0, sp).trim();
        const tail = one.substring(sp + 1).trim();
        if (head.length >= 2 && PLACE_HINT.test(tail)) {
          return new CourseTriple(TimetableParser.cleanName(head), TimetableParser.tidy(tail), weeks);
        }
      }
      // 找第一个位置 > 1 的地点特征词
      const hitRe = new RegExp(PLACE_HINT.source, 'g');
      let hit: RegExpExecArray | null = null;
      let mm = hitRe.exec(one);
      while (mm !== null) {
        if (mm.index > 1) {
          hit = mm;
          break;
        }
        mm = hitRe.exec(one);
      }
      if (hit !== null) {
        let cut = hit.index;
        const pm = PLACE_PREFIX.exec(one.substring(0, cut));
        if (pm !== null && pm.index > 1) {
          cut = pm.index;
        }
        const head = one.substring(0, cut).trim();
        const tail = one.substring(cut).trim();
        if (head.length >= 2) {
          return new CourseTriple(TimetableParser.cleanName(head), TimetableParser.tidy(tail), weeks);
        }
      }
    }

    const name = TimetableParser.cleanName(lines[0]);
    if (name.length < 2) {
      return null;
    }
    let place = '';
    for (let i = 1; i < lines.length; i++) {
      if (PLACE_HINT.test(lines[i]) && !TEACHER_HINT.test(lines[i])) {
        place = lines[i];
        break;
      }
    }
    if (place.length === 0) {
      for (let i = 1; i < lines.length; i++) {
        if (lines[i].length >= 5 && !TEACHER_HINT.test(lines[i])) {
          place = lines[i];
          break;
        }
      }
    }
    return new CourseTriple(name, TimetableParser.tidy(place), weeks);
  }

  // ------------------------------------------------------------ 小工具

  private static normalize(raw: string): string[] {
    const text = raw.split('\u00A0').join(' ').split('\r').join('\n');
    const splitParts = text.split(new RegExp('[\n；;|]'));
    const out: string[] = [];
    for (let i = 0; i < splitParts.length; i++) {
      const t = splitParts[i].trim();
      if (t.length === 0 || t === '-' || t === '/' || TimetableParser.isNoise(t)) {
        continue;
      }
      const expanded = TimetableParser.expandInline(t);
      for (let j = 0; j < expanded.length; j++) {
        out.push(expanded[j]);
      }
    }
    return out;
  }

  private static expandInline(line: string): string[] {
    if (line.length < 10) {
      return [line];
    }
    const marked = line.indexOf('节') >= 0 || line.indexOf('周数') >= 0 ||
      line.indexOf('上课地点') >= 0 || line.indexOf('校区') >= 0;
    if (!marked) {
      return [line];
    }
    const rawParts = line.split(INLINE_SPLIT);
    const parts: string[] = [];
    for (let i = 0; i < rawParts.length; i++) {
      const s = rawParts[i].trim();
      if (s.length > 0) {
        parts.push(s);
      }
    }
    return parts.length > 1 ? parts : [line];
  }

  private static isNoise(s: string): boolean {
    if (NOISE_CLOCK.test(s)) {
      return true;
    }
    if (SLOT_NUMBER.test(s)) {
      return true;
    }
    return NOISE_WORD.test(s);
  }

  private static cleanName(s: string): string {
    return s.replace(TUNE_PREFIX, '').replace(NAME_MARKS, '').trim();
  }

  private static tidy(s: string): string {
    return s.replace(MULTI_SPACE, ' ').trim();
  }

  private static dedupeSort(list: CourseItem[]): CourseItem[] {
    const seen: string[] = [];
    const out: CourseItem[] = [];
    for (let i = 0; i < list.length; i++) {
      const c = list[i];
      const key = c.day + '-' + c.start + '-' + c.name + '-' + c.weeks;
      if (seen.indexOf(key) >= 0) {
        continue;
      }
      seen.push(key);
      out.push(c);
    }
    out.sort((a: CourseItem, b: CourseItem) => {
      if (a.day !== b.day) {
        return a.day - b.day;
      }
      if (a.start !== b.start) {
        return a.start - b.start;
      }
      if (a.name !== b.name) {
        return a.name < b.name ? -1 : 1;
      }
      return 0;
    });
    return out;
  }
}
