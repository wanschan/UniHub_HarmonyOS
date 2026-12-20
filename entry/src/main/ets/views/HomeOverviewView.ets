import { Homework, HomeworkStore } from '../data/HomeworkStore';
import { HomeGroups } from '../data/HomeGroups';
import { Plugins } from '../data/Plugins';
import { TimetableStore, Upcoming } from '../data/TimetableStore';
import { pal, TINT_BG } from '../common/Theme';
import { go } from '../common/Ui';
import { ToolVisuals } from '../common/ToolVisuals';

const CELL_MORE: string = '__more__';

/**
 * 首页总览（对应 Android HomeOverviewPage）：
 * 在「首页」Tab 上再点一次时叠在首页之上（导航条保持不动）。
 * 最近的作业大字 + 最近要上的课横向卡片 + 常用插件网格（含更多）。
 */
@Component
export struct HomeOverviewView {
  @StorageProp('isDark') isDark: boolean = false;
  @Prop @Watch('onTickChange') tick: number = 0;
  @State hwName: string = '';
  @State hwDueText: string = '';
  @State hwCountdown: string = '';
  @State upcoming: Upcoming[] = [];
  @State plugins: string[] = [];
  onOpenItem: (id: string) => void = (id: string): void => {};
  onOpenMore: () => void = (): void => {};

  aboutToAppear(): void {
    this.reload();
  }

  onTickChange(): void {
    this.reload();
  }

  private reload(): void {
    Plugins.syncRemote();
    const hw: Homework = HomeworkStore.nearest() !== null ? HomeworkStore.nearest() as Homework : HomeworkStore.demo();
    this.hwName = hw.displayName();
    this.hwDueText = HomeworkStore.dueText(hw.dueAt);
    this.hwCountdown = HomeworkStore.countdownText(hw.dueAt);
    this.upcoming = TimetableStore.upcoming(4);
    // 总览层的插件网格只展示 Today 页里「设为常用」的插件（HomeGroups.favorites），
    // 未设为常用的已获取插件留在 Today 页的「插件」分组里。
    this.plugins = HomeGroups.favorites();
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

  private cardBg(): string {
    return this.isDark ? pal(true).card : '#FFFFFF';
  }

  private accentRes(): Resource {
    return this.isDark ? $r('app.media.ic_ai_sparkle_dark') : $r('app.media.ic_ai_sparkle_accent');
  }

  private cells(): string[] {
    const out: string[] = [];
    for (let i = 0; i < this.plugins.length; i++) {
      out.push(this.plugins[i]);
    }
    out.push(CELL_MORE);
    return out;
  }

  private chunk4(items: string[]): string[][] {
    const rows: string[][] = [];
    for (let i = 0; i < items.length; i += 4) {
      const row: string[] = [];
      for (let j = i; j < i + 4 && j < items.length; j++) {
        row.push(items[j]);
      }
      rows.push(row);
    }
    return rows;
  }

  // ------------------------------------------------------------ 作业大字

  @Builder
  headline(text: string) {
    Text(text)
      .fontSize(30)
      .fontWeight(FontWeight.Bold)
      .fontColor(this.ink())
      .textAlign(TextAlign.Center)
      .lineHeight(34)
      .maxLines(2)
      .width('100%')
  }

  // ------------------------------------------------------------ 最近要上的课

  @Builder
  courseCard(item: Upcoming) {
    Column() {
      Text(item.dayLabel)
        .fontSize(10)
        .fontWeight(FontWeight.Medium)
        .fontColor('#463264')
        .padding({ left: 8, right: 8, top: 3, bottom: 3 })
        .borderRadius(8)
        .backgroundColor('#ECE1F6')

      Text(item.course.name)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.ink())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 11 })
        .width('100%')

      Text(item.course.place.trim().length === 0 ?
        '第 ' + item.course.start + ' 节起' :
        '第 ' + item.course.start + ' 节起 · ' + item.course.place.trim())
        .fontFamily('monospace')
        .fontSize(11)
        .fontColor(this.ink3())
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 6 })
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width(198)
    .padding({ left: 15, right: 15, top: 13, bottom: 15 })
    .borderRadius(18)
    .backgroundColor(this.cardBg())
    .border({ width: this.isDark ? 1 : 0, color: pal(true).hairline2 })
  }

  @Builder
  emptyCourseCard() {
    Column() {
      Text('还没有课表')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.ink())
      Text('课表页导入后，这里显示最近要上的课')
        .fontFamily('monospace')
        .fontSize(11)
        .fontColor(this.ink3())
        .margin({ top: 7 })
        .width('100%')
    }
    .alignItems(HorizontalAlign.Start)
    .width(260)
    .padding({ left: 16, right: 16, top: 16, bottom: 18 })
    .borderRadius(18)
    .backgroundColor(this.cardBg())
    .border({ width: this.isDark ? 1 : 0, color: pal(true).hairline2 })
  }

  @Builder
  courseRail() {
    Scroll() {
      Row() {
        if (this.upcoming.length === 0) {
          this.emptyCourseCard()
        } else {
          ForEach(this.upcoming, (item: Upcoming, index: number) => {
            Column() {
              this.courseCard(item)
            }
            .margin({ left: index > 0 ? 10 : 0 })
          }, (item: Upcoming, index: number) => index + '-' + item.course.name + '-' + item.course.start + '-' + item.dayLabel)
        }
      }
      .padding({ left: 4, right: 4, top: 4, bottom: 4 })
    }
    .width('100%')
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
  }

  // ------------------------------------------------------------ 工具启动

  @Builder
  sq() {
    Column()
      .width(9)
      .height(9)
      .borderRadius(3)
      .backgroundColor(this.isDark ? pal(true).ink2 : pal(false).ink2)
  }

  @Builder
  moreGlyph() {
    Column({ space: 3 }) {
      Row({ space: 3 }) {
        this.sq()
        this.sq()
      }

      Row({ space: 3 }) {
        this.sq()
        this.sq()
      }
    }
    .width(21)
    .height(21)
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  toolCell(id: string) {
    Column() {
      Stack() {
        if (id === CELL_MORE) {
          this.moreGlyph()
        } else {
          Image(ToolVisuals.icon(id, ToolVisuals.tint(id)))
            .width(24)
            .height(24)
        }
      }
      .width(48)
      .height(48)
      .borderRadius(13)
      .backgroundColor(id === CELL_MORE ? pal(this.isDark).card2 : TINT_BG[ToolVisuals.tint(id)])

      Text(id === CELL_MORE ? '更多' : ToolVisuals.title(id))
        .fontSize(12)
        .fontColor(this.ink2())
        .textAlign(TextAlign.Center)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 9 })
        .width('100%')
    }
    .alignItems(HorizontalAlign.Center)
    .layoutWeight(1)
    .onClick(() => {
      if (id === CELL_MORE) {
        this.onOpenMore();
      } else {
        this.onOpenItem(id);
      }
    })
  }

  @Builder
  toolGrid() {
    Column() {
      ForEach(this.chunk4(this.cells()), (row: string[], rIdx: number) => {
        Row() {
          ForEach(row, (id: string, cIdx: number) => {
            this.toolCell(id)
          }, (id: string, cIdx: number) => id + '-' + cIdx)
          if (row.length < 4) {
            Blank().layoutWeight(1)
            if (row.length < 3) {
              Blank().layoutWeight(1)
            }
            if (row.length < 2) {
              Blank().layoutWeight(1)
            }
          }
        }
        .width('100%')
        .alignItems(VerticalAlign.Top)
        .margin({ top: rIdx > 0 ? 18 : 0 })
      }, (row: string[], rIdx: number) => 'r' + rIdx + '-' + row.join('|'))
    }
    .width('100%')
  }

  build() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Scroll() {
        Column() {
          // 1) 最近的作业（点击进作业清单）
          Column() {
            this.headline('最近的作业')
            Column() {
              this.headline(this.hwCountdown)
            }
            .width('100%')
            .padding({ top: 2 })
            .onClick(() => {
              go('pages/Homework');
            })

            Text(this.hwName + ' · ' + this.hwDueText)
              .fontSize(13)
              .fontColor(this.ink3())
              .textAlign(TextAlign.Center)
              .letterSpacing(0.13)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .width('100%')
              .margin({ top: 14 })
              .onClick(() => {
                go('pages/Homework');
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)

          // 3) 最近要上的课
          Column() {
            this.courseRail()
          }
          .width('100%')
          .margin({ top: 24 })

          // 4) 插件
          Text('插件')
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.ink2())
            .width('100%')
            .margin({ top: 30 })

          if (this.plugins.length === 0) {
            Text('还没有常用插件 · 在首页长按插件可设为常用')
              .fontSize(12)
              .fontColor(this.ink3())
              .width('100%')
              .margin({ top: 8 })
          }

          Column() {
            this.toolGrid()
          }
          .width('100%')
          .margin({ top: 14 })
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 22, right: 22, top: 96, bottom: 130 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .align(Alignment.Top)

      // 右上角 AI 助手入口
      Stack() {
        Image(this.accentRes())
          .width(22)
          .height(22)
      }
      .width(44)
      .height(44)
      .borderRadius(22)
      .backgroundColor(this.cardBg())
      .border({ width: 1, color: this.isDark ? pal(true).hairline2 : pal(false).hairline })
      .margin({ top: 44, right: 20 })
      .onClick(() => {
        go('pages/AiAssistant');
      })
    }
    .width('100%')
    .height('100%')
  }
}
