import { pal } from '../common/Theme';
import { PageHeader } from '../views/PageHeader';
import { back, toast } from '../common/Ui';

const TERM_START: number = new Date(2026, 8, 7, 0, 0, 0, 0).getTime();
const TOTAL_WEEKS: number = 20;
const MONTH_NAMES: string[] = ['1 月', '2 月', '3 月', '4 月', '5 月', '6 月', '7 月', '8 月', '9 月', '10 月', '11 月', '12 月'];
const WEEK_HEAD: string[] = ['一', '二', '三', '四', '五', '六', '日'];
const HOLIDAY_MONTHS: number[] = [10, 11, 12, 1];
const HOLIDAY_DAYS: number[][] = [[1, 2, 3, 4, 5, 6, 7], [], [25], [1]];
const MILESTONES: string[][] = [
  ['9 月 7 日', '开学 · 第 1 教学周'],
  ['10 月 1–7 日', '国庆假期'],
  ['11 月 9–13 日', '期中教学检查'],
  ['12 月 12 日', '全国大学英语四六级'],
  ['1 月 4–15 日', '期末考试周'],
  ['1 月 18 日', '寒假开始']
];

/** 校历（对应 Android CalendarActivity） */
@Entry
@Component
struct CalendarPage {
  @StorageProp('isDark') isDark: boolean = false;
  @State shownYear: number = new Date().getFullYear();
  @State shownMonth: number = new Date().getMonth();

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

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private currentWeek(): number {
    const diff = Math.floor((Date.now() - TERM_START) / 86400000);
    const w = Math.floor(diff / 7) + 1;
    return Math.min(TOTAL_WEEKS, Math.max(0, w));
  }

  private weekProgress(): number {
    return Math.min(1, Math.max(0.02, this.currentWeek() / TOTAL_WEEKS));
  }

  private monthTitle(): string {
    return this.shownYear + ' 年 ' + MONTH_NAMES[this.shownMonth];
  }

  private shiftMonth(delta: number): void {
    let y = this.shownYear;
    let m = this.shownMonth + delta;
    if (m < 0) {
      m = 11;
      y = y - 1;
    } else if (m > 11) {
      m = 0;
      y = y + 1;
    }
    this.shownYear = y;
    this.shownMonth = m;
  }

  /** 当月按周分组的日号（0 = 空白格） */
  private monthRows(): number[][] {
    const first = new Date(this.shownYear, this.shownMonth, 1);
    const daysInMonth = new Date(this.shownYear, this.shownMonth + 1, 0).getDate();
    const dow = first.getDay(); // 0 周日
    const leading = (dow + 6) % 7; // 周一为一周第一天
    const cells: number[] = [];
    for (let i = 0; i < leading; i++) {
      cells.push(0);
    }
    for (let d = 1; d <= daysInMonth; d++) {
      cells.push(d);
    }
    while (cells.length % 7 !== 0) {
      cells.push(0);
    }
    const rows: number[][] = [];
    for (let i = 0; i < cells.length; i += 7) {
      const row: number[] = [];
      for (let j = 0; j < 7; j++) {
        row.push(cells[i + j]);
      }
      rows.push(row);
    }
    return rows;
  }

  private isToday(year: number, month: number, day: number): boolean {
    const now = new Date();
    return now.getFullYear() === year && now.getMonth() === month && now.getDate() === day;
  }

  private isHoliday(month: number, day: number): boolean {
    const idx = HOLIDAY_MONTHS.indexOf(month + 1);
    if (idx < 0) {
      return false;
    }
    return HOLIDAY_DAYS[idx].indexOf(day) >= 0;
  }

  private weekOf(day: number): number {
    const d = new Date(this.shownYear, this.shownMonth, day);
    const diff = Math.floor((d.getTime() - TERM_START) / 86400000);
    return Math.max(1, Math.floor(diff / 7) + 1);
  }

  build() {
    Column() {
      PageHeader({ title: '校历', subtitle: '2026-2027 学年第一学期 · 共 ' + TOTAL_WEEKS + ' 教学周' })
      Scroll() {
        Column() {
          // 教学周卡片
          Column() {
            Text('TEACHING WEEK')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Row() {
              Text('' + Math.max(1, this.currentWeek()))
                .fontSize(40)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
              Text(' / ' + TOTAL_WEEKS + ' 周')
                .fontSize(13)
                .fontColor('#99FFFFFF')
                .margin({ left: 4, bottom: 8 })
            }
            .alignItems(VerticalAlign.Bottom)
            .margin({ top: 4 })

            // 进度条
            Stack({ alignContent: Alignment.Start }) {
              Row()
                .width('100%')
                .height(6)
                .borderRadius(999)
                .backgroundColor('#33FFFFFF')
              Row()
                .width((this.weekProgress() * 100) + '%')
                .height(6)
                .borderRadius(999)
                .backgroundColor('#FFFFFF')
            }
            .width('100%')
            .height(6)
            .margin({ top: 12 })

            Text('距期末考试周还有 ' + Math.max(0, TOTAL_WEEKS - this.currentWeek()) + ' 周 · 寒假 1 月 18 日开始')
              .fontSize(10.5)
              .fontColor('#99FFFFFF')
              .margin({ top: 12 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .backgroundColor('#15171C')
          .borderRadius(20)
          .margin({ top: 14 })

          // 月历卡片
          Column() {
            Row() {
              Text(this.monthTitle())
                .fontSize(16)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.ink())
                .layoutWeight(1)
              Text('‹')
                .fontSize(17)
                .fontColor(this.ink())
                .textAlign(TextAlign.Center)
                .width(32)
                .height(32)
                .borderRadius(999)
                .border({ width: 1.4, color: pal(this.isDark).line })
                .onClick(() => {
                  this.shiftMonth(-1);
                })
              Text('›')
                .fontSize(17)
                .fontColor(this.ink())
                .textAlign(TextAlign.Center)
                .width(32)
                .height(32)
                .borderRadius(999)
                .border({ width: 1.4, color: pal(this.isDark).line })
                .margin({ left: 8 })
                .onClick(() => {
                  this.shiftMonth(1);
                })
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)

            Row() {
              ForEach(WEEK_HEAD, (label: string, i: number) => {
                Text(label)
                  .fontSize(10.5)
                  .fontColor(i >= 5 ? this.ink4() : this.ink3())
                  .textAlign(TextAlign.Center)
                  .layoutWeight(1)
              }, (label: string, i: number) => label + i)
            }
            .width('100%')
            .margin({ top: 12, bottom: 4 })

            ForEach(this.monthRows(), (row: number[], rIdx: number) => {
              Row() {
                ForEach(row, (day: number, cIdx: number) => {
                  Column() {
                    if (day > 0) {
                      Text('' + day)
                        .fontSize(12.5)
                        .fontColor(this.isToday(this.shownYear, this.shownMonth, day)
                          ? pal(this.isDark).onInk : this.ink())
                        .textAlign(TextAlign.Center)
                        .width(30)
                        .height(30)
                        .borderRadius(15)
                        .backgroundColor(this.isToday(this.shownYear, this.shownMonth, day)
                          ? this.ink() : Color.Transparent)
                      if (this.isHoliday(this.shownMonth, day)) {
                        Row()
                          .width(4)
                          .height(4)
                          .borderRadius(2)
                          .backgroundColor(this.accent())
                          .margin({ top: 2 })
                      }
                    }
                  }
                  .layoutWeight(1)
                  .height(42)
                  .justifyContent(FlexAlign.Center)
                  .onClick(() => {
                    if (day > 0) {
                      toast((this.shownMonth + 1) + ' 月 ' + day + ' 日 · 第 ' + this.weekOf(day) + ' 教学周');
                    }
                  })
                }, (day: number, cIdx: number) => rIdx + '-' + cIdx + '-' + day)
              }
              .width('100%')
            }, (row: number[], rIdx: number) => 'row-' + rIdx + '-' + row.join('-'))
          }
          .width('100%')
          .padding({ left: 14, right: 14, top: 14, bottom: 10 })
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(18)
          .margin({ top: 16 })

          // 图例
          Row() {
            Row()
              .width(7)
              .height(7)
              .borderRadius(4)
              .backgroundColor(this.ink())
            Text('今天')
              .fontSize(10.5)
              .fontColor(this.ink3())
              .margin({ left: 5 })
            Row()
              .width(7)
              .height(7)
              .borderRadius(4)
              .backgroundColor(this.accent())
              .margin({ left: 16 })
            Text('假期')
              .fontSize(10.5)
              .fontColor(this.ink3())
              .margin({ left: 5 })
          }
          .width('100%')
          .margin({ top: 14 })

          Text('学期节点')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 22, bottom: 8 })

          Column() {
            ForEach(MILESTONES, (m: string[], idx: number) => {
              Column() {
                if (idx > 0) {
                  Divider()
                    .color(pal(this.isDark).hairline)
                    .strokeWidth(1)
                }
                Row() {
                  Text(m[0])
                    .fontSize(11.5)
                    .fontColor(this.ink3())
                    .width(96)
                  Text(m[1])
                    .fontSize(14)
                    .fontColor(this.ink())
                    .layoutWeight(1)
                }
                .width('100%')
                .padding({ top: 13, bottom: 13 })
              }
              .width('100%')
            }, (m: string[]) => m[0])
          }
          .width('100%')
          .padding({ left: 16, right: 16, top: 4, bottom: 4 })
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(16)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 6, bottom: 32 })
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(pal(this.isDark).bg)
  }
}