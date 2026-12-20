import { CourseItem, PeriodSlot, TimetableStore } from '../data/TimetableStore';
import { pal } from '../common/Theme';
import { go, toast, todayText } from '../common/Ui';

const CELL_H: number = 64;
const TIME_COL_W: number = 40;
const WEEKDAYS: string[] = ['一', '二', '三', '四', '五', '六', '日'];
const DAY_NUMS: number[] = [1, 2, 3, 4, 5, 6, 7];

/** 某个课程块里的一门课 */
class BlockCourse {
  course: CourseItem;
  colorIdx: number;
  compact: boolean;

  constructor(course: CourseItem, colorIdx: number, compact: boolean) {
    this.course = course;
    this.colorIdx = colorIdx;
    this.compact = compact;
  }
}

/** 同一格（星期 + 起始节次）的课程块 */
class CourseBlock {
  key: string;
  day: number;
  start: number;
  span: number;
  items: BlockCourse[];

  constructor(key: string, day: number, start: number, span: number, items: BlockCourse[]) {
    this.key = key;
    this.day = day;
    this.start = start;
    this.span = span;
    this.items = items;
  }
}

/** 课表页（对应 Android TimetablePage）：Today 页头 + 来源条 + 7 天网格 + 上课时间条 + 周数条 + 今日状态 */
@Component
export struct TimetableView {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop @Watch('onTickChange') tick: number = 0;
  @State courses: CourseItem[] = [];
  @State week: number = 1;
  @State totalWeeks: number = 20;
  @State slots: PeriodSlot[] = [];
  @State nowDay: number = 1;
  @State nowMin: number = 0;
  @State statusOnTop: boolean = false;
  @State gridW: number = 0;
  @State showWeekSheet: boolean = false;
  @State showPeriodSheet: boolean = false;
  @State inputWeek: string = '';
  @State inputTotal: string = '';
  @State inputStartDate: string = '';
  @State editStarts: string[] = [];
  @State editEnds: string[] = [];

  aboutToAppear(): void {
    this.reload();
  }

  onTickChange(): void {
    this.reload();
  }

  // ------------------------------------------------------------ 数据

  private firstWeekWithCourses(): number {
    for (let w = 1; w <= this.totalWeeks; w++) {
      for (let i = 0; i < this.courses.length; i++) {
        if (TimetableStore.weekMatches(this.courses[i].weeks, w)) {
          return w;
        }
      }
    }
    return 0;
  }

  private reload(): void {
    this.courses = TimetableStore.load();
    this.week = TimetableStore.currentWeek();
    this.totalWeeks = TimetableStore.totalWeeks();
    this.slots = TimetableStore.periodSlots();
    const now = Date.now();
    this.nowDay = TimetableStore.todayDay(now);
    this.nowMin = TimetableStore.nowMinute(now);
    if (this.courses.length > 0 && this.weekCourses().length === 0) {
      const found = this.firstWeekWithCourses();
      if (found > 0) {
        this.week = found;
      }
    }
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink2(): string {
    return pal(this.isDark).ink2;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private ink4(): string {
    return pal(this.isDark).ink4;
  }

  private weekCourses(): CourseItem[] {
    const out: CourseItem[] = [];
    for (let i = 0; i < this.courses.length; i++) {
      if (TimetableStore.weekMatches(this.courses[i].weeks, this.week)) {
        out.push(this.courses[i]);
      }
    }
    return out;
  }

  private periodCount(): number {
    let maxEnd = 8;
    for (let i = 0; i < this.courses.length; i++) {
      const end = this.courses[i].start + this.courses[i].span - 1;
      if (end > maxEnd) {
        maxEnd = end;
      }
    }
    return Math.min(TimetableStore.MAX_PERIOD, Math.max(8, maxEnd));
  }

  private periodIndexes(): number[] {
    const out: number[] = [];
    const n = this.periodCount();
    for (let i = 0; i < n; i++) {
      out.push(i);
    }
    return out;
  }

  private gridLine(): string {
    return this.isDark ? pal(true).line : '#80D3D7DE';
  }

  // ------------------------------------------------------------ 表头日期

  private monday(): Date {
    return TimetableStore.mondayOfWeek(this.week);
  }

  private monthLabel(): string {
    return (this.monday().getMonth() + 1) + '\n月';
  }

  private dayNum(d: number): number {
    const base = this.monday();
    const day = new Date(base.getTime());
    day.setDate(day.getDate() + d);
    return day.getDate();
  }

  private sameDay(a: Date, b: Date): boolean {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
  }

  /** 今天列索引（0=周一），只有正在看本周时才高亮；否则 -1 */
  private todayCol(): number {
    if (!this.sameDay(this.monday(), TimetableStore.mondayThisWeek())) {
      return -1;
    }
    const dow = new Date().getDay();
    return dow === 0 ? 6 : dow - 1;
  }

  private slotRange(i: number): string {
    const s = i < this.slots.length ? this.slots[i] : TimetableStore.defaultSlots()[i];
    return TimetableStore.formatHhmm(s.startMin) + '\n' + TimetableStore.formatHhmm(s.endMin);
  }

  // ------------------------------------------------------------ 状态板块

  private todayCourses(): CourseItem[] {
    const out: CourseItem[] = [];
    const list = this.weekCourses();
    for (let i = 0; i < list.length; i++) {
      if (list[i].day === this.nowDay) {
        out.push(list[i]);
      }
    }
    out.sort((a: CourseItem, b: CourseItem) => a.start - b.start);
    return out;
  }

  private periodTag(period: number): string {
    if (period <= 4) {
      return '今天上午';
    }
    if (period <= 8) {
      return '今天下午';
    }
    return '今天晚上';
  }

  private ongoingCourse(): CourseItem | null {
    const todays = this.todayCourses();
    for (let i = 0; i < todays.length; i++) {
      const c = todays[i];
      const s = TimetableStore.periodStartMin(c.start);
      const e = TimetableStore.periodEndMin(c.start + c.span - 1);
      if (this.nowMin >= s && this.nowMin < e) {
        return c;
      }
    }
    return null;
  }

  private upcomingCourse(): CourseItem | null {
    const todays = this.todayCourses();
    for (let i = 0; i < todays.length; i++) {
      const c = todays[i];
      const s = TimetableStore.periodStartMin(c.start);
      if (this.nowMin < s) {
        return c;
      }
    }
    return null;
  }

  private statusTitleVisible(): boolean {
    const todays = this.todayCourses();
    return todays.length > 0;
  }

  private statusSubVisible(): boolean {
    if (this.ongoingCourse() !== null) {
      return true;
    }
    return this.todayCourses().length === 0;
  }

  private statusTitle(): string {
    const on = this.ongoingCourse();
    if (on !== null) {
      return '正在上课 · ' + on.name;
    }
    const up = this.upcomingCourse();
    if (up !== null) {
      const left = TimetableStore.periodStartMin(up.start) - this.nowMin;
      if (left <= 30) {
        return '还有 ' + left + ' 分钟上 ' + up.name;
      }
      return this.periodTag(up.start) + ' 上 ' + up.name;
    }
    const todays = this.todayCourses();
    if (todays.length > 0) {
      return this.periodTag(todays[0].start) + ' 上 ' + todays[0].name;
    }
    return '';
  }

  private statusSub(): string {
    const on = this.ongoingCourse();
    if (on !== null) {
      const e = TimetableStore.periodEndMin(on.start + on.span - 1);
      const left = Math.max(0, e - this.nowMin);
      return '距下课还有 ' + left + ' 分钟';
    }
    return '今日无课程';
  }

  // ------------------------------------------------------------ 课程块

  private blocks(): CourseBlock[] {
    const list = this.weekCourses();
    const map = new Map<string, CourseBlock>();
    const out: CourseBlock[] = [];
    for (let i = 0; i < list.length; i++) {
      const c = list[i];
      const key = c.day + '-' + c.start;
      const found = map.get(key);
      if (found !== undefined) {
        found.items.push(new BlockCourse(c, i, false));
      } else {
        const b = new CourseBlock(key, c.day, c.start, c.span, [new BlockCourse(c, i, false)]);
        map.set(key, b);
        out.push(b);
      }
    }
    for (let i = 0; i < out.length; i++) {
      if (out[i].items.length > 1) {
        for (let j = 0; j < out[i].items.length; j++) {
          out[i].items[j].compact = true;
        }
      }
    }
    return out;
  }

  private blockKey(b: CourseBlock): string {
    let names = '';
    for (let i = 0; i < b.items.length; i++) {
      names += b.items[i].course.name + ',';
    }
    return 'w' + this.week + '-' + b.key + '-' + names;
  }

  private courseTip(c: CourseItem): string {
    const extra = c.weeks.length === 0 ? '' : ' · ' + c.weeks;
    return c.name + ' · ' + c.place + extra;
  }

  // ------------------------------------------------------------ 操作

  private selectWeek(w: number): void {
    const next = Math.min(this.totalWeeks, Math.max(1, w));
    this.week = next;
    TimetableStore.setCurrentWeek(next);
  }

  private openWeekSheet(): void {
    this.inputWeek = '' + this.week;
    this.inputTotal = '' + this.totalWeeks;
    this.inputStartDate = TimetableStore.startDate();
    this.showWeekSheet = true;
  }

  private applyWeekSheet(): void {
    let total = Number.parseInt(this.inputTotal.trim(), 10);
    if (Number.isNaN(total)) {
      total = this.totalWeeks;
    }
    total = Math.min(30, Math.max(1, total));
    let cur = Number.parseInt(this.inputWeek.trim(), 10);
    if (Number.isNaN(cur)) {
      cur = this.week;
    }
    cur = Math.min(total, Math.max(1, cur));
    const date = this.inputStartDate.trim();
    if (date.length > 0 && TimetableStore.parseDate(date) <= 0) {
      toast('开学日期格式：如 2026-09-07');
      return;
    }
    TimetableStore.setTotalWeeks(total);
    TimetableStore.setStartDate(date);
    this.totalWeeks = TimetableStore.totalWeeks();
    this.showWeekSheet = false;
    this.selectWeek(cur);
    toast('已切换到第 ' + this.week + ' 周');
  }

  private openPeriodSheet(): void {
    const list = TimetableStore.periodSlots();
    const starts: string[] = [];
    const ends: string[] = [];
    for (let i = 0; i < list.length; i++) {
      starts.push(TimetableStore.formatHhmm(list[i].startMin));
      ends.push(TimetableStore.formatHhmm(list[i].endMin));
    }
    this.editStarts = starts;
    this.editEnds = ends;
    this.showPeriodSheet = true;
  }

  private resetPeriods(): void {
    const def = TimetableStore.defaultSlots();
    const starts: string[] = [];
    const ends: string[] = [];
    for (let i = 0; i < def.length; i++) {
      starts.push(TimetableStore.formatHhmm(def[i].startMin));
      ends.push(TimetableStore.formatHhmm(def[i].endMin));
    }
    this.editStarts = starts;
    this.editEnds = ends;
  }

  private setEditStart(idx: number, v: string): void {
    const next = this.editStarts.slice();
    next[idx] = v;
    this.editStarts = next;
  }

  private setEditEnd(idx: number, v: string): void {
    const next = this.editEnds.slice();
    next[idx] = v;
    this.editEnds = next;
  }

  private applyPeriodSheet(): void {
    const parsed: PeriodSlot[] = [];
    for (let i = 0; i < this.editStarts.length; i++) {
      const s = TimetableStore.parseHhmm(this.editStarts[i]);
      const e = TimetableStore.parseHhmm(this.editEnds[i]);
      if (s < 0 || e < 0) {
        toast('第 ' + (i + 1) + ' 节格式不对，按 08:00 这样填');
        return;
      }
      if (e <= s) {
        toast('第 ' + (i + 1) + ' 节结束要晚于开始');
        return;
      }
      parsed.push(new PeriodSlot(s, e));
    }
    for (let i = 1; i < parsed.length; i++) {
      if (parsed[i].startMin < parsed[i - 1].endMin) {
        toast('第 ' + (i + 1) + ' 节和上一节时间重叠了');
        return;
      }
    }
    TimetableStore.setPeriodSlots(parsed);
    this.slots = TimetableStore.periodSlots();
    this.showPeriodSheet = false;
    toast('上课时间已更新');
  }

  // ------------------------------------------------------------ 组件

  @Builder
  head() {
    Column() {
      Text('Today')
        .fontSize(30)
        .fontColor(this.ink())
        .letterSpacing(-0.6)
      Text(todayText())
        .fontFamily('monospace')
        .fontSize(16)
        .letterSpacing(1.1)
        .fontColor(this.ink2())
        .margin({ top: 10 })
    }
    .alignItems(HorizontalAlign.Start)
    .width('100%')
    .padding({ left: 20, right: 20, top: 56 })
  }

  @Builder
  statusCard() {
    Column() {
      if (this.statusTitleVisible()) {
        Text(this.statusTitle())
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .textAlign(TextAlign.Center)
          .lineHeight(21)
          .width('100%')
      }
      if (this.statusSubVisible()) {
        Text(this.statusSub())
          .fontSize(12)
          .fontColor(this.ink3())
          .textAlign(TextAlign.Center)
          .width('100%')
          .margin({ top: this.statusTitleVisible() ? 6 : 0 })
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .padding({ left: 18, right: 18, top: 44, bottom: 44 })
    .gesture(
      LongPressGesture({ repeat: false })
        .onAction(() => {
          this.statusOnTop = !this.statusOnTop;
          toast(this.statusOnTop ? '状态已置顶' : '状态已移到底部');
        })
    )
  }

  @Builder
  sourceBar() {
    Row() {
      Column() {
        Text(TimetableStore.summary())
          .fontFamily('monospace')
          .fontSize(12)
          .fontColor(this.ink())
        Text('共 ' + this.courses.length + ' 门课 · 长按导入课表清空')
          .fontFamily('monospace')
          .fontSize(10)
          .fontColor(this.ink4())
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('导入课表')
        .fontSize(12)
        .fontColor(pal(this.isDark).onInk)
        .textAlign(TextAlign.Center)
        .padding({ left: 15, right: 15, top: 8, bottom: 8 })
        .backgroundColor(this.ink())
        .borderRadius(999)
        .onClick(() => {
          go('pages/Browser');
        })
        .gesture(
          LongPressGesture({ repeat: false })
            .onAction(() => {
              TimetableStore.clear();
              this.reload();
              toast('已清空课表');
            })
        )
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
  }

  @Builder
  weekHeader() {
    Row() {
      Text(this.monthLabel())
        .fontFamily('monospace')
        .fontSize(12)
        .fontColor(this.ink3())
        .textAlign(TextAlign.Center)
        .lineHeight(13)
        .width(TIME_COL_W)
        .padding({ bottom: 4 })

      ForEach(WEEKDAYS, (wd: string, i: number) => {
        Column() {
          Text(wd)
            .fontFamily('monospace')
            .fontSize(12)
            .fontWeight(i === this.todayCol() ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(i === this.todayCol() ? this.ink() : this.ink3())
          Text('' + this.dayNum(i))
            .fontFamily('monospace')
            .fontSize(14)
            .fontWeight(i === this.todayCol() ? FontWeight.Bold : FontWeight.Normal)
            .fontColor(i === this.todayCol() ? this.ink() : this.ink2())
            .margin({ top: 2 })
            .padding({ bottom: 4 })
        }
        .layoutWeight(1)
        .alignItems(HorizontalAlign.Center)
      }, (wd: string, i: number) => wd + '-' + i + '-' + this.week)
    }
    .width('100%')
    .alignItems(VerticalAlign.Bottom)
    .padding({ top: 12, bottom: 8 })
  }

  @Builder
  courseCard(bc: BlockCourse, idx: number) {
    Column() {
      Text(bc.course.name)
        .fontSize(bc.compact ? 10 : 11)
        .fontWeight(FontWeight.Bold)
        .fontColor(TimetableStore.colorFg(bc.colorIdx))
        .textAlign(TextAlign.Center)
        .maxLines(bc.compact ? 3 : 5)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .lineHeight(bc.compact ? 13 : 14)
        .width('100%')

      if (!bc.compact) {
        Text('★')
          .fontSize(10)
          .fontColor(TimetableStore.colorFg(bc.colorIdx))
          .opacity(0.6)
          .textAlign(TextAlign.Center)
          .margin({ top: 2 })
      }

      Text(bc.course.place)
        .fontSize(10)
        .fontColor(TimetableStore.colorFg(bc.colorIdx))
        .opacity(0.78)
        .textAlign(TextAlign.Center)
        .maxLines(bc.compact ? 1 : 3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .width('100%')
    }
    .width('100%')
    .layoutWeight(1)
    .justifyContent(FlexAlign.Center)
    .padding({ left: 2, right: 2, top: bc.compact ? 3 : 5, bottom: bc.compact ? 3 : 5 })
    .borderRadius(9)
    .backgroundColor(TimetableStore.colorBg(bc.colorIdx))
    .margin({ top: idx > 0 ? 2 : 0 })
    .onClick(() => {
      toast(this.courseTip(bc.course));
    })
  }

  @Builder
  gridBlock(b: CourseBlock) {
    Column() {
      ForEach(b.items, (bc: BlockCourse, idx: number) => {
        this.courseCard(bc, idx)
      }, (bc: BlockCourse, idx: number) => idx + '-' + bc.course.name + '-' + bc.course.place)
    }
    .width(this.gridW / 7 - 3)
    .height(b.span * CELL_H - 3)
    .position({ x: (b.day - 1) * (this.gridW / 7) + 1.5, y: (b.start - 1) * CELL_H + 1.5 })
  }

  @Builder
  timetableGrid() {
    Row() {
      // 左侧节次时间轴
      Column() {
        ForEach(this.periodIndexes(), (i: number) => {
          Column() {
            Text('' + (i + 1))
              .fontFamily('monospace')
              .fontSize(12)
              .fontColor(this.ink2())
            Text(this.slotRange(i))
              .fontFamily('monospace')
              .fontSize(10)
              .fontColor(this.ink4())
              .textAlign(TextAlign.Center)
              .lineHeight(10.5)
          }
          .width('100%')
          .height(CELL_H)
          .justifyContent(FlexAlign.Center)
        }, (i: number) => 't' + i + '-' + this.slotRange(i))
      }
      .width(TIME_COL_W)

      // 右侧 7 天网格
      Stack() {
        Column() {
          ForEach(this.periodIndexes(), (i: number) => {
            Column()
              .width('100%')
              .height(CELL_H)
              .border({ width: { bottom: 1 }, color: this.gridLine() })
          }, (i: number) => 'line' + i)
        }
        .width('100%')

        if (this.gridW > 0) {
          ForEach(this.blocks(), (b: CourseBlock) => {
            this.gridBlock(b)
          }, (b: CourseBlock) => this.blockKey(b))
        }
      }
      .width('100%')
      .height(this.periodCount() * CELL_H)
      .layoutWeight(1)
      .onAreaChange((oldValue: Area, newValue: Area) => {
        const w = Number(newValue.width);
        if (!Number.isNaN(w) && w !== this.gridW) {
          this.gridW = w;
        }
      })
    }
    .width('100%')
    .alignItems(VerticalAlign.Top)
  }

  @Builder
  periodBar() {
    Row() {
      Column() {
        Text('上课时间')
          .fontFamily('monospace')
          .fontSize(12)
          .fontColor(this.ink())
        Text(this.periodSpanText())
          .fontFamily('monospace')
          .fontSize(10)
          .fontColor(this.ink4())
          .margin({ top: 4 })
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Text('调整')
        .fontSize(12)
        .fontColor(this.ink3())
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ left: 16, right: 14, top: 11, bottom: 11 })
    .borderRadius(16)
    .backgroundColor(pal(this.isDark).card)
    .onClick(() => {
      this.openPeriodSheet();
    })
  }

  private periodSpanText(): string {
    const first = this.slots.length > 0 ? this.slots[0] : TimetableStore.defaultSlots()[0];
    const lastIdx = Math.min(this.periodCount() - 1, this.slots.length - 1);
    const last = lastIdx >= 0 && lastIdx < this.slots.length ? this.slots[lastIdx] : TimetableStore.defaultSlots()[8];
    return TimetableStore.formatHhmm(first.startMin) + ' – ' + TimetableStore.formatHhmm(last.endMin) +
      ' · 共 ' + this.periodCount() + ' 节 · 点按改每节起止';
  }

  @Builder
  weekBar() {
    Row() {
      Text('◀')
        .fontSize(16)
        .fontColor(this.ink())
        .textAlign(TextAlign.Center)
        .padding({ left: 14, right: 14, top: 9, bottom: 9 })
        .backgroundColor(pal(this.isDark).card)
        .borderRadius(999)
        .onClick(() => {
          if (this.week > 1) {
            this.selectWeek(this.week - 1);
          }
        })

      Text('第 ' + this.week + ' 周 · ' + this.weekCourses().length + ' 门课')
        .fontFamily('monospace')
        .fontSize(12)
        .fontColor(this.ink())
        .textAlign(TextAlign.Center)
        .padding({ left: 18, right: 18, top: 9, bottom: 9 })
        .backgroundColor(pal(this.isDark).card)
        .borderRadius(999)
        .layoutWeight(1)
        .margin({ left: 10, right: 10 })
        .onClick(() => {
          this.openWeekSheet();
        })

      Text('▶')
        .fontSize(16)
        .fontColor(this.ink())
        .textAlign(TextAlign.Center)
        .padding({ left: 14, right: 14, top: 9, bottom: 9 })
        .backgroundColor(pal(this.isDark).card)
        .borderRadius(999)
        .onClick(() => {
          if (this.week < this.totalWeeks) {
            this.selectWeek(this.week + 1);
          }
        })
    }
    .width('100%')
    .alignItems(VerticalAlign.Center)
    .padding({ bottom: 10 })
  }

  // ------------------------------------------------------------ 弹层

  @Builder
  sheetHandle() {
    Column()
      .width(40)
      .height(4)
      .borderRadius(4)
      .backgroundColor(pal(this.isDark).ink4)
      .margin({ bottom: 16 })
  }

  @Builder
  sheetLabel(text: string, topGap: number) {
    Text(text)
      .fontFamily('monospace')
      .fontSize(10.5)
      .letterSpacing(1.2)
      .fontColor(this.ink3())
      .width('100%')
      .padding({ top: topGap, bottom: 9 })
  }

  @Builder
  weekSheet() {
    Column() {
      Column() {
        this.sheetHandle()

        Text('周数设置')
          .fontSize(19)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .width('100%')
        Text('课表会按周次显示对应课程，周数可自定义')
          .fontSize(13)
          .fontColor(this.ink3())
          .width('100%')
          .margin({ top: 5, bottom: 16 })

        this.sheetLabel('当前周', 0)
        Row() {
          Text('当前是第几周')
            .fontSize(14.5)
            .fontColor(this.ink())
            .layoutWeight(1)
          TextInput({ text: this.inputWeek, placeholder: '1' })
            .width(120)
            .height(40)
            .fontSize(15)
            .fontColor(this.ink())
            .placeholderColor(this.ink3())
            .textAlign(TextAlign.Center)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(12)
            .padding({ left: 10, right: 10 })
            .type(InputType.Number)
            .onChange((v: string) => {
              this.inputWeek = v;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        this.sheetLabel('总周数', 18)
        Row() {
          Text('本学期共几周')
            .fontSize(14.5)
            .fontColor(this.ink())
            .layoutWeight(1)
          TextInput({ text: this.inputTotal, placeholder: '20' })
            .width(120)
            .height(40)
            .fontSize(15)
            .fontColor(this.ink())
            .placeholderColor(this.ink3())
            .textAlign(TextAlign.Center)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(12)
            .padding({ left: 10, right: 10 })
            .type(InputType.Number)
            .onChange((v: string) => {
              this.inputTotal = v;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        this.sheetLabel('开学日期', 18)
        Row() {
          Text('开学日期（可选）')
            .fontSize(14.5)
            .fontColor(this.ink())
            .layoutWeight(1)
          TextInput({ text: this.inputStartDate, placeholder: '开学那周的周一' })
            .width(140)
            .height(40)
            .fontSize(14)
            .fontColor(this.ink())
            .placeholderColor(this.ink3())
            .textAlign(TextAlign.Center)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(12)
            .padding({ left: 10, right: 10 })
            .onChange((v: string) => {
              this.inputStartDate = v;
            })
        }
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Text('设了开学日期后，当前周会自动按日期推算；没设就手动选周。')
          .fontSize(12)
          .fontColor(this.ink4())
          .lineHeight(18)
          .width('100%')
          .margin({ top: 10, bottom: 16 })

        Text('确定')
          .fontSize(15)
          .fontColor(pal(this.isDark).onInk)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(this.ink())
          .borderRadius(14)
          .margin({ top: 8 })
          .onClick(() => {
            this.applyWeekSheet();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10, bottom: 28 })
      .backgroundColor(pal(this.isDark).bg)
      .borderRadius({ topLeft: 26, topRight: 26 })
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .backgroundColor('#66000000')
    .onClick(() => {
      this.showWeekSheet = false;
    })
  }

  @Builder
  periodSheet() {
    Column() {
      Column() {
        this.sheetHandle()

        Text('上课时间')
          .fontSize(19)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.ink())
          .width('100%')
        Text('按学校作息改每一节的起止，课表左侧时间轴和「正在上课」会同步')
          .fontSize(13)
          .fontColor(this.ink3())
          .width('100%')
          .margin({ top: 5, bottom: 10 })

        Scroll() {
          Column() {
            ForEach(this.editStarts, (s: string, i: number) => {
              Row() {
                Text('第 ' + (i + 1) + ' 节')
                  .fontSize(14.5)
                  .fontColor(this.ink())
                  .layoutWeight(1)
                TextInput({ text: s })
                  .width(72)
                  .height(38)
                  .fontSize(15)
                  .fontColor(this.ink())
                  .textAlign(TextAlign.Center)
                  .backgroundColor(pal(this.isDark).card)
                  .borderRadius(12)
                  .padding({ left: 6, right: 6 })
                  .onChange((v: string) => {
                    this.setEditStart(i, v);
                  })
                Text('–')
                  .fontSize(14)
                  .fontColor(this.ink4())
                  .textAlign(TextAlign.Center)
                  .width(20)
                TextInput({ text: this.editEnds.length > i ? this.editEnds[i] : '' })
                  .width(72)
                  .height(38)
                  .fontSize(15)
                  .fontColor(this.ink())
                  .textAlign(TextAlign.Center)
                  .backgroundColor(pal(this.isDark).card)
                  .borderRadius(12)
                  .padding({ left: 6, right: 6 })
                  .onChange((v: string) => {
                    this.setEditEnd(i, v);
                  })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
              .padding({ top: 5, bottom: 5 })
            }, (s: string, i: number) => 'slot' + i)
          }
          .width('100%')
        }
        .width('100%')
        .height(330)
        .scrollBar(BarState.Off)

        Row() {
          Text('恢复默认')
            .fontSize(14)
            .fontColor(this.ink3())
            .padding({ left: 4, right: 4, top: 6, bottom: 6 })
            .onClick(() => {
              this.resetPeriods();
            })
        }
        .width('100%')
        .padding({ top: 18, bottom: 10 })

        Text('确定')
          .fontSize(15)
          .fontColor(pal(this.isDark).onInk)
          .textAlign(TextAlign.Center)
          .width('100%')
          .padding({ top: 14, bottom: 14 })
          .backgroundColor(this.ink())
          .borderRadius(14)
          .onClick(() => {
            this.applyPeriodSheet();
          })
      }
      .width('100%')
      .padding({ left: 20, right: 20, top: 10, bottom: 28 })
      .backgroundColor(pal(this.isDark).bg)
      .borderRadius({ topLeft: 26, topRight: 26 })
      .alignItems(HorizontalAlign.Start)
      .onClick(() => {
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.End)
    .backgroundColor('#66000000')
    .onClick(() => {
      this.showPeriodSheet = false;
    })
  }

  build() {
    Stack() {
      Column() {
        // 固定页头
        this.head()

        Scroll() {
          Column() {
            Column() {
              if (this.statusOnTop) {
                this.statusCard()
              }

              this.sourceBar()

              this.weekHeader()

              this.timetableGrid()

              Column() {
                this.periodBar()
              }
              .width('100%')
              .margin({ top: 12 })

              Column() {
                this.weekBar()
              }
              .width('100%')
              .margin({ top: 12 })

              if (!this.statusOnTop) {
                this.statusCard()
              }
            }
            .width('100%')
            .alignItems(HorizontalAlign.Start)
            .padding({ top: 14 })
          }
          .width('100%')
          .padding({ left: 10, right: 10, top: 8, bottom: 106 })
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .align(Alignment.Top)
      }
      .width('100%')
      .height('100%')

      if (this.showWeekSheet) {
        this.weekSheet()
      }
      if (this.showPeriodSheet) {
        this.periodSheet()
      }
    }
    .width('100%')
    .height('100%')
  }
}
