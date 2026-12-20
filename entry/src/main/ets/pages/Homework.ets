import { Homework, HomeworkStore } from '../data/HomeworkStore';
import { PageHeader } from '../views/PageHeader';
import { pal } from '../common/Theme';
import { back, confirmDialog, go, goWith, toast } from '../common/Ui';

/** 学习通作业（对应 Android HomeworkActivity） */
@Entry
@Component
struct HomeworkPage {
  @StorageProp('isDark') isDark: boolean = false;
  @State list: Homework[] = [];
  @State summary: string = '';
  @State imported: string = '';

  aboutToAppear(): void {
    this.reload();
  }

  onPageShow(): void {
    this.reload();
  }

  private reload(): void {
    const all = HomeworkStore.load();
    const now = Date.now();
    all.sort((a: Homework, b: Homework) => {
      const ra = this.rank(a, now);
      const rb = this.rank(b, now);
      if (ra !== rb) {
        return ra - rb;
      }
      return a.dueAt - b.dueAt;
    });
    this.list = all;
    this.summary = HomeworkStore.summary(now);
    this.imported = HomeworkStore.importedText();
  }

  private rank(h: Homework, now: number): number {
    if (!h.isDone() && h.dueAt > 0 && h.dueAt <= now) {
      return 0;
    }
    if (!h.isDone() && h.dueAt > now) {
      return 1;
    }
    if (!h.isDone() && h.dueAt === 0) {
      return 2;
    }
    return 3;
  }

  private pendingCount(): number {
    const now = Date.now();
    let n = 0;
    for (let i = 0; i < this.list.length; i++) {
      const h = this.list[i];
      if (!h.isDone() && (h.dueAt === 0 || h.dueAt > now)) {
        n++;
      }
    }
    return n;
  }

  private overdueCount(): number {
    const now = Date.now();
    let n = 0;
    for (let i = 0; i < this.list.length; i++) {
      const h = this.list[i];
      if (!h.isDone() && h.dueAt > 0 && h.dueAt <= now) {
        n++;
      }
    }
    return n;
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

  private open(h: Homework): void {
    if (h.url.length > 0) {
      goWith('pages/Browser', { 'url': h.url });
    } else {
      toast(h.displayName() + ' · ' + HomeworkStore.countdownText(h.dueAt));
    }
  }

  private async askDelete(h: Homework): Promise<void> {
    const ok = await confirmDialog('删除作业', '只删除本机这条提醒，不影响学习通。');
    if (!ok) {
      return;
    }
    HomeworkStore.remove(h);
    this.reload();
    toast('已删除');
  }

  @Builder
  statCell(label: string, value: string, color: string) {
    Column() {
      Text(value)
        .fontSize(18)
        .fontWeight(FontWeight.Medium)
        .fontColor(color)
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
      PageHeader({ title: '学习通作业', subtitle: '只做截止提醒 · 作答跳回学习通' })
      Scroll() {
        Column() {
          // 概览
          Column() {
            Text('HOMEWORK · 学习通')
              .fontSize(10)
              .letterSpacing(2)
              .fontColor('#99FFFFFF')
            Row() {
              Text('' + this.pendingCount())
                .fontSize(36)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
              Text(' 条待交作业')
                .fontSize(12)
                .fontColor('#99FFFFFF')
                .margin({ left: 4, bottom: 8 })
            }
            .alignItems(VerticalAlign.Bottom)
            .margin({ top: 4 })
            Row() {
              this.statCell('已过期', '' + this.overdueCount(), this.overdueCount() > 0 ? '#FF8A65' : '#FFFFFF')
              this.statCell('总数', '' + this.list.length, '#FFFFFF')
              this.statCell('导入时间', this.imported, '#FFFFFF')
            }
            .width('100%')
            .margin({ top: 10 })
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
              Text(this.list.length > 0 ? this.imported : '尚未导入')
                .fontSize(13)
                .fontColor(this.ink())
              Text('只存提醒信息，答案不在本机')
                .fontSize(11)
                .fontColor(this.ink3())
                .margin({ top: 3 })
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)

            Text('从学习通导入')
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

          Text('导入全部学科作业 →')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accent())
            .width('100%')
            .textAlign(TextAlign.Center)
            .height(44)
            .backgroundColor(pal(this.isDark).card)
            .borderRadius(14)
            .margin({ top: 10 })
            .onClick(() => {
              goWith('pages/Browser', { 'url': 'https://mooc1.chaoxing.com/visit/interaction' });
            })

          Text('点一条作业会在内置浏览器里打开学习通原页面，答题、提交都在学习通完成；长按可删除提醒。')
            .fontSize(11)
            .fontColor(this.ink3())
            .lineHeight(17)
            .width('100%')
            .margin({ top: 12 })

          // 列表 / 空态
          if (this.list.length === 0) {
            Column() {
              Text('还没有作业')
                .fontSize(17)
                .fontWeight(FontWeight.Bold)
                .fontColor(this.ink())
              Text('点右上「从学习通导入」，登录后在课程里打开作业列表，\n回到这页点「导入作业」；已登录可直接点「导入全部学科作业」。\n只存提醒信息，答案不在本机。')
                .fontSize(12)
                .fontColor(this.ink3())
                .textAlign(TextAlign.Center)
                .lineHeight(19)
                .margin({ top: 10 })
              Text('去学习通导入')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(pal(this.isDark).onInk)
                .padding({ left: 18, right: 18, top: 10, bottom: 10 })
                .backgroundColor(this.ink())
                .borderRadius(12)
                .margin({ top: 16 })
                .onClick(() => {
                  goWith('pages/Browser', { 'url': 'https://i.chaoxing.com' });
                })
            }
            .width('100%')
            .padding({ top: 40, bottom: 30 })
          } else {
            Column() {
              ForEach(this.list, (h: Homework, idx: number) => {
                Column() {
                  Row() {
                    Column() {
                      Text(h.displayName())
                        .fontSize(14)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.ink())
                        .maxLines(2)
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text((h.course.length > 0 ? h.course + ' · ' : '') + HomeworkStore.dueText(h.dueAt))
                        .fontSize(10.5)
                        .fontColor(this.ink3())
                        .margin({ top: 4 })
                      Text(h.isDone() ? HomeworkStore.statusLabel(h.status) : HomeworkStore.countdownText(h.dueAt))
                        .fontSize(11.5)
                        .fontColor(h.isOverdue() ? this.accent() : (h.isDone() ? this.ink3() : this.ink2()))
                        .margin({ top: 4 })
                    }
                    .alignItems(HorizontalAlign.Start)
                    .layoutWeight(1)

                    Text(h.isDone() ? HomeworkStore.statusLabel(h.status) : (h.isOverdue() ? '已截止' : '待交'))
                      .fontSize(11)
                      .fontColor(h.isDone() ? this.ink3() : (h.isOverdue() ? this.accent() : '#2F7D4F'))
                      .padding({ left: 10, right: 10, top: 4, bottom: 4 })
                      .backgroundColor(h.isDone() ? pal(this.isDark).card2 : (h.isOverdue() ? '#FBE2DA' : '#DCECDF'))
                      .borderRadius(999)

                    Text('→')
                      .fontSize(15)
                      .fontColor(this.ink3())
                      .margin({ left: 8 })
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)
                  .padding({ top: 12, bottom: 12 })
                }
                .width('100%')
                .onClick(() => {
                  this.open(h);
                })
                .gesture(
                  LongPressGesture({ repeat: false })
                    .onAction(() => {
                      this.askDelete(h);
                    })
                )
              }, (h: Homework, idx: number) => idx + '-' + h.course + '-' + h.title + '-' + h.dueAt)
            }
            .width('100%')
            .padding({ left: 14, right: 14, top: 4, bottom: 4 })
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