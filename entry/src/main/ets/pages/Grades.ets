import { GradeItem, GradeStore, TermPair } from '../data/GradeStore';
import { PageHeader } from '../views/PageHeader';
import { pal } from '../common/Theme';
import { back, go } from '../common/Ui';

/** 成绩单（对应 Android GradesActivity） */
@Entry
@Component
struct Grades {
  @StorageProp('isDark') isDark: boolean = false;
  @State items: GradeItem[] = [];
  @State terms: TermPair[] = [];
  @State selected: string = 'all';
  @State summary: string = '';

  aboutToAppear(): void {
    this.reload();
  }

  onPageShow(): void {
    this.reload();
  }

  private reload(): void {
    this.items = GradeStore.load();
    this.terms = GradeStore.terms();
    this.summary = GradeStore.summary();
    if (this.selected !== 'all') {
      let found = false;
      for (let i = 0; i < this.terms.length; i++) {
        if (this.terms[i].year + '|' + this.terms[i].term === this.selected) {
          found = true;
          break;
        }
      }
      if (!found) {
        this.selected = 'all';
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

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private visible(): GradeItem[] {
    if (this.selected === 'all') {
      return this.items;
    }
    const out: GradeItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const g = this.items[i];
      if (g.year.trim() + '|' + g.term.trim() === this.selected) {
        out.push(g);
      }
    }
    return out;
  }

  private gpaOf(score: number): number {
    if (score >= 90) {
      return 4.0;
    }
    if (score >= 85) {
      return 3.7;
    }
    if (score >= 82) {
      return 3.3;
    }
    if (score >= 78) {
      return 3.0;
    }
    if (score >= 75) {
      return 2.7;
    }
    if (score >= 72) {
      return 2.3;
    }
    if (score >= 68) {
      return 2.0;
    }
    if (score >= 64) {
      return 1.5;
    }
    if (score >= 60) {
      return 1.0;
    }
    return 0;
  }

  private pointOf(g: GradeItem): number {
    if (g.point >= 0) {
      return g.point;
    }
    const s = g.scoreNumber();
    return s >= 0 ? this.gpaOf(s) : -1;
  }

  private weightedGpa(list: GradeItem[]): string {
    let sum = 0;
    let credits = 0;
    for (let i = 0; i < list.length; i++) {
      const p = this.pointOf(list[i]);
      if (p >= 0 && list[i].credit > 0) {
        sum += p * list[i].credit;
        credits += list[i].credit;
      }
    }
    if (credits <= 0) {
      return '—';
    }
    return (sum / credits).toFixed(2);
  }

  private totalCredits(list: GradeItem[]): string {
    let credits = 0;
    for (let i = 0; i < list.length; i++) {
      credits += list[i].credit;
    }
    return credits > 0 ? credits.toFixed(1) : '—';
  }

  private termLabel(term: string): string {
    if (term === '1') {
      return '第一学期';
    }
    if (term === '2') {
      return '第二学期';
    }
    if (term === '3') {
      return '第三学期';
    }
    return term + ' 学期';
  }

  private termName(p: TermPair): string {
    if (p.year.length === 0) {
      return this.termLabel(p.term);
    }
    return p.year + ' ' + this.termLabel(p.term);
  }

  @Builder
  statCell(label: string, value: string) {
    Column() {
      Text(value)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
      Text(label)
        .fontSize(10)
        .fontColor('#99FFFFFF')
        .margin({ top: 3 })
    }
    .alignItems(HorizontalAlign.Start)
    .layoutWeight(1)
  }

  build() {
    Column() {
      PageHeader({ title: '成绩单', subtitle: this.summary })
      Scroll() {
        Column() {
          // 概览卡
          Column() {
            Text('WEIGHTED GPA')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Text(this.weightedGpa(this.visible()))
              .fontSize(40)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .margin({ top: 4 })
            Row() {
              this.statCell('已修学分', this.totalCredits(this.visible()))
              this.statCell('课程数', this.visible().length > 0 ? '' + this.visible().length : '—')
              this.statCell('不及格', this.visible().length > 0 ? '' + this.visible().filter((g: GradeItem) => g.isFail()).length : '—')
            }
            .width('100%')
            .margin({ top: 12 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding(20)
          .backgroundColor('#15171C')
          .borderRadius(20)
          .margin({ top: 14 })

          // 导入栏
          Row() {
            Column() {
              Text(this.items.length > 0 ? this.summary : '尚未导入')
                .fontSize(13)
                .fontColor(this.ink())
              Text('数据只存在本机')
                .fontSize(11)
                .fontColor(this.ink3())
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text(this.items.length > 0 ? '重新导入' : '从教务系统导入')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(pal(this.isDark).onInk)
              .padding({ left: 14, right: 14, top: 9, bottom: 9 })
              .backgroundColor(this.ink())
              .borderRadius(12)
              .onClick(() => {
                go('pages/Browser');
              })
          }
          .width('100%')
          .padding(14)
          .backgroundColor(pal(this.isDark).card)
          .borderRadius(16)
          .margin({ top: 12 })

          // 学期筛选
          if (this.terms.length > 0) {
            Scroll() {
              Row() {
                Text('全部')
                  .fontSize(12)
                  .fontWeight(this.selected === 'all' ? FontWeight.Bold : FontWeight.Normal)
                  .fontColor(this.selected === 'all' ? pal(this.isDark).onInk : this.ink2())
                  .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                  .backgroundColor(this.selected === 'all' ? this.ink() : pal(this.isDark).segTrack)
                  .borderRadius(999)
                  .margin({ right: 8 })
                  .onClick(() => {
                    this.selected = 'all';
                  })
                ForEach(this.terms, (t: TermPair) => {
                  Text(this.termName(t))
                    .fontSize(12)
                    .fontWeight(this.selected === t.year + '|' + t.term ? FontWeight.Bold : FontWeight.Normal)
                    .fontColor(this.selected === t.year + '|' + t.term ? pal(this.isDark).onInk : this.ink2())
                    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
                    .backgroundColor(this.selected === t.year + '|' + t.term ? this.ink() : pal(this.isDark).segTrack)
                    .borderRadius(999)
                    .margin({ right: 8 })
                    .onClick(() => {
                      this.selected = t.year + '|' + t.term;
                    })
                }, (t: TermPair) => t.year + '|' + t.term)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .margin({ top: 14 })
          }

          // 列表 / 空态
          if (this.items.length === 0) {
            Column() {
              Text('还没有成绩')
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.ink())
              Text('登录教务系统，打开成绩查询页点查询，\n再回到「内置浏览器」点「导入成绩」。数据只存在本机。')
                .fontSize(12)
                .fontColor(this.ink3())
                .textAlign(TextAlign.Center)
                .lineHeight(19)
                .margin({ top: 10 })
              Text('去教务系统导入')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(pal(this.isDark).onInk)
                .padding({ left: 18, right: 18, top: 10, bottom: 10 })
                .backgroundColor(this.ink())
                .borderRadius(12)
                .margin({ top: 16 })
                .onClick(() => {
                  go('pages/Browser');
                })
            }
            .width('100%')
            .padding({ top: 44, bottom: 30 })
          } else {
            Column() {
              ForEach(this.visible(), (g: GradeItem, idx: number) => {
                Column() {
                  Row() {
                    Column() {
                      Text(g.name)
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.ink())
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(this.termName(new TermPair(g.year, g.term)) + ' · ' +
                        (g.nature.length > 0 ? g.nature + ' · ' : '') + g.credit + ' 学分' +
                        (g.teacher.length > 0 ? ' · ' + g.teacher : ''))
                        .fontSize(10.5)
                        .fontColor(this.ink3())
                        .margin({ top: 4 })
                        .maxLines(1)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)

                    Column() {
                      Text(g.score)
                        .fontSize(16)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(g.isFail() ? this.accent() : this.ink())
                      Text(this.pointOf(g) >= 0 ? '绩点 ' + this.pointOf(g).toFixed(1) : '—')
                        .fontSize(10)
                        .fontColor(this.ink3())
                        .margin({ top: 3 })
                    }
                    .alignItems(HorizontalAlign.End)
                    .margin({ left: 10 })
                  }
                  .width('100%')

                  if (idx < this.visible().length - 1) {
                    Divider()
                      .color(pal(this.isDark).hairline)
                      .strokeWidth(1)
                      .margin({ top: 12 })
                  }
                }
                .width('100%')
                .padding({ top: 12, bottom: 12 })
              }, (g: GradeItem, idx: number) => idx + '-' + g.code + '-' + g.name + '-' + g.score)
            }
            .width('100%')
            .padding({ left: 14, right: 14 })
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(16)
            .margin({ top: 14 })
          }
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