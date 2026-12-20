import { notificationManager } from '@kit.NotificationKit';
import { PageHeader } from '../views/PageHeader';
import { pal } from '../common/Theme';
import { back, toast } from '../common/Ui';
import { AppCtx } from '../common/AppCtx';
import { FluidCloud, FluidSnapshot } from '../data/FluidCloud';
import { TimetableStore } from '../data/TimetableStore';

const NOTIFY_ID: number = 1001;

/** 开发者测试：课程表流体云预览（对应 Android DevTestActivity） */
@Entry
@Component
struct DevTest {
  @StorageProp('isDark') isDark: boolean = false;
  @State snap: FluidSnapshot = FluidSnapshot.empty();
  @State summary: string = '';
  @State pushed: boolean = false;
  private timer: number = -1;

  aboutToAppear(): void {
    this.refresh();
    this.timer = setInterval(() => {
      this.refresh();
    }, 60000);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private ink(): string {
    return pal(this.isDark).ink;
  }

  private ink3(): string {
    return pal(this.isDark).ink3;
  }

  private accent(): string {
    return pal(this.isDark).accent;
  }

  private card(): string {
    return pal(this.isDark).card;
  }

  private line(): string {
    return pal(this.isDark).line;
  }

  private refresh(): void {
    this.snap = FluidCloud.snapshot();
    this.summary = TimetableStore.summary();
  }

  private async togglePush(): Promise<void> {
    if (this.pushed) {
      try {
        await notificationManager.cancel(NOTIFY_ID);
      } catch (e) {
      }
      this.pushed = false;
      toast('已从通知栏移除');
      return;
    }
    try {
      const ctx = AppCtx.get();
      if (ctx !== null) {
        await notificationManager.requestEnableNotification(ctx);
      }
      const d = this.snap;
      const request: notificationManager.NotificationRequest = {
        id: NOTIFY_ID,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: '课程表流体云 · ' + d.time,
            text: d.place + ' · ' + d.course + ' · ' + d.countdown
          }
        }
      };
      await notificationManager.publish(request);
      this.pushed = true;
      toast('已推送到通知栏');
    } catch (e) {
      const err = e as Error;
      toast('推送失败：' + (err.message.length > 0 ? err.message : '未授权通知'));
    }
  }

  build() {
    Column() {
      PageHeader({ title: '开发者测试', subtitle: '课程表流体云 · 预览测试台' })
      Scroll() {
        Column() {
          Text('FLUID CLOUD · 课程表流体云')
            .fontSize(10.5)
            .letterSpacing(1)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 18, bottom: 9 })

          Text('读取已导入课表的下一节课，模拟系统「流体云 / 灵动岛」的展示效果；也可推送到系统通知栏。')
            .fontSize(13)
            .fontColor(this.ink3())
            .lineHeight(19)
            .width('100%')
            .margin({ bottom: 14 })

          Text('测试课程表流体云')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
            .textAlign(TextAlign.Center)
            .height(48)
            .width('100%')
            .backgroundColor(this.accent())
            .borderRadius(14)
            .onClick(() => {
              this.refresh();
              toast('已重新读取课表');
            })

          Text(this.pushed ? '从通知栏移除流体云' : '推送流体云到系统通知栏')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.accent())
            .textAlign(TextAlign.Center)
            .height(48)
            .width('100%')
            .borderRadius(14)
            .border({ width: 1.2, color: this.accent() })
            .margin({ top: 10 })
            .onClick(() => {
              this.togglePush();
            })

          Text(this.snap.empty ? '未检测到已导入的课表 · 以下为占位显示' : '来源：' + this.summary)
            .fontSize(12)
            .fontColor(this.ink3())
            .width('100%')
            .margin({ top: 12, bottom: 8 })

          // 流体云卡片
          Column() {
            Row() {
              Row()
                .width(7)
                .height(7)
                .borderRadius(4)
                .backgroundColor(this.accent())
              Text('  课程表流体云')
                .fontSize(11)
                .letterSpacing(0.8)
                .fontColor('#9AA0AC')
            }
            .alignItems(VerticalAlign.Center)
            .margin({ bottom: 14 })

            Text(this.snap.time)
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#FFFFFF')
              .textAlign(TextAlign.Center)
              .width('100%')

            Text(this.snap.place)
              .fontSize(23)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 4 })

            Text(this.snap.course)
              .fontSize(13)
              .fontColor('#9AA0AC')
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 6 })

            Text(this.snap.countdown)
              .fontSize(21)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.accent())
              .textAlign(TextAlign.Center)
              .width('100%')
              .margin({ top: 16 })

            Divider()
              .color('#2E313A')
              .strokeWidth(1)
              .margin({ top: 18, bottom: 14 })

            Text('免打扰由系统通知设置控制')
              .fontSize(12)
              .fontColor('#9AA0AC')
              .textAlign(TextAlign.Center)
              .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ left: 22, right: 22, top: 22, bottom: 20 })
          .backgroundColor('#17191F')
          .border({ width: 1, color: '#2E313A' })
          .borderRadius(24)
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